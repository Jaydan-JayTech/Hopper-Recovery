import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'cards.dart';

/// Something went wrong reading the card. [message] is plain English for staff.
class ReadFailed implements Exception {
  const ReadFailed(this.message, {this.cancelled = false});
  final String message;

  /// The admin password / Windows "Yes" was turned down.
  final bool cancelled;
  @override
  String toString() => message;
}

/// What happened while copying the whole card.
class ReadResult {
  ReadResult({required this.bytes, required this.bad, required this.took, required this.stopped});
  final int bytes;

  /// Parts that couldn't be read, as (start, length). They're zeros in the copy.
  final List<(int, int)> bad;
  final Duration took;
  final bool stopped;

  int get badBytes => bad.fold<int>(0, (a, r) => a + r.$2);

  /// Average read speed in MB/s (1 MB = 1,000,000 bytes, like card labels).
  double get mbPerSecond => took.inMilliseconds <= 0 ? 0 : bytes / 1e6 / (took.inMilliseconds / 1000);
}

/// Copies every byte of a card into one file (the "card copy"), once.
/// Everything after this works from the copy, so the card is read a single time
/// and never written to. Unreadable parts are filled with zeros and listed.
class CardReader {
  CardReader(this.card, this.imagePath);
  final CardInfo card;
  final String imagePath;

  bool _stop = false;
  void stop() => _stop = true;

  static const _chunk = 4 * 1024 * 1024;
  static const _sector = 512;

  /// After this many unreadable sectors in a row, skip the rest of the chunk:
  /// good parts first, so a dying card gives up what it can quickly.
  static const _badRunSkip = 64;

  Future<ReadResult> run(void Function(int done, int badBytes) onProgress) async {
    if (!CardInfo.validId(card.id)) throw const ReadFailed('That doesn’t look like a card Hopper Recovery can read.');
    if (card.tooBig) throw const ReadFailed('This card is bigger than 512 GB, so Hopper Recovery won’t touch it.');
    await Directory(p.dirname(imagePath)).create(recursive: true);
    if (Platform.isMacOS) return _mac(onProgress);
    if (Platform.isWindows) return _windows(onProgress);
    throw const ReadFailed('Hopper Recovery only runs on macOS and Windows.');
  }

  // ---------------------------------------------------------------- macOS
  Future<ReadResult> _mac(void Function(int, int) onProgress) async {
    // 1. Unmount the card's volumes so macOS stops writing its hidden files.
    await Process.run('diskutil', ['unmountDisk', '/dev/${card.id}']);

    // 2. Raw devices belong to root. Ask for an admin password once and give
    //    this user read access to this one card. It resets when the card comes out.
    final uid = (await Process.run('id', ['-u'])).stdout.toString().trim();
    if (!RegExp(r'^\d+$').hasMatch(uid)) throw const ReadFailed('Couldn’t work out who is signed in.');
    final raw = '/dev/r${card.id}'; // card.id is checked: "disk" + digits only
    final script = 'do shell script "/usr/sbin/chown $uid $raw" with prompt '
        '"Hopper Recovery needs an admin password to read the card. It only reads it, it never writes to it." '
        'with administrator privileges';
    final r = await Process.run('osascript', ['-e', script]);
    if (r.exitCode != 0) {
      final cancelled = '${r.stderr}'.contains('-128');
      throw ReadFailed(
          cancelled ? 'The card wasn’t read, because the admin password was cancelled.' : 'macOS wouldn’t let Hopper Recovery read the card.',
          cancelled: cancelled);
    }

    final RandomAccessFile src;
    try {
      src = await File(raw).open();
    } catch (_) {
      throw const ReadFailed('The card is there, but it can’t be read at all. It may be badly damaged.');
    }
    final out = await File(imagePath).open(mode: FileMode.write);
    final started = DateTime.now();
    final bad = <(int, int)>[];
    var badBytes = 0;
    var pos = 0;
    final size = card.size;
    final zeros = Uint8List(_chunk);
    var lastReport = DateTime(2000);

    Future<Uint8List?> readAt(int at, int n) async {
      try {
        await src.setPosition(at);
        final d = await src.read(n);
        return d.length == n ? d : null;
      } catch (_) {
        return null;
      }
    }

    try {
      while (pos < size && !_stop) {
        final n = min(_chunk, size - pos);
        await out.setPosition(pos);
        final data = await readAt(pos, n);
        if (data != null) {
          await out.writeFrom(data);
          pos += n;
        } else {
          // Slow path: sector by sector, so one bad spot doesn't lose 4 MB.
          final end = pos + n;
          var run = 0;
          while (pos < end && !_stop) {
            final s = await readAt(pos, _sector);
            if (s != null) {
              await out.setPosition(pos);
              await out.writeFrom(s);
              pos += _sector;
              run = 0;
            } else {
              final skip = run >= _badRunSkip ? end - pos : _sector;
              await out.setPosition(pos);
              await out.writeFrom(zeros, 0, skip);
              _addBad(bad, pos, skip);
              badBytes += skip;
              pos += skip;
              run++;
              if (run == _badRunSkip && !File(raw).existsSync()) {
                throw const ReadFailed('The card came out. Put it back in and start again.');
              }
            }
          }
        }
        final now = DateTime.now();
        if (now.difference(lastReport).inMilliseconds > 250) {
          lastReport = now;
          onProgress(pos, badBytes);
        }
      }
    } finally {
      await src.close();
      await out.close();
    }
    onProgress(pos, badBytes);
    return ReadResult(bytes: pos, bad: bad, took: DateTime.now().difference(started), stopped: _stop);
  }

  static void _addBad(List<(int, int)> bad, int start, int len) {
    if (bad.isNotEmpty && bad.last.$1 + bad.last.$2 == start) {
      bad[bad.length - 1] = (bad.last.$1, bad.last.$2 + len);
    } else {
      bad.add((start, len));
    }
  }

  // -------------------------------------------------------------- Windows
  //
  // Reading \\.\PhysicalDriveN needs admin rights. Hopper Recovery itself runs
  // as a normal app; only this small reader is started "as administrator", so
  // Windows asks a staff member to say yes. It talks back through files in a
  // job folder: progress.txt (state,bytes,bad), bad.txt, and stop.flag.
  Future<ReadResult> _windows(void Function(int, int) onProgress) async {
    final job = Directory(p.join(p.dirname(imagePath), '.reader-${DateTime.now().millisecondsSinceEpoch}'));
    await job.create(recursive: true);
    final prog = p.join(job.path, 'progress.txt');
    final stopFlag = p.join(job.path, 'stop.flag');
    String q(String s) => s.replaceAll("'", "''"); // PowerShell single-quoted string
    final script = _windowsScript
        .replaceAll('__DISK__', card.id)
        .replaceAll('__SIZE__', '${card.size}')
        .replaceAll('__OUT__', q(imagePath))
        .replaceAll('__PROG__', q(prog))
        .replaceAll('__STOP__', q(stopFlag));
    // -EncodedCommand is Base64 of UTF-16LE: no quoting problems with spaces in paths.
    final utf16 = <int>[];
    for (final unit in script.codeUnits) {
      utf16
        ..add(unit & 0xff)
        ..add(unit >> 8);
    }
    final encoded = base64Encode(utf16);
    final started = DateTime.now();
    final launch = await Process.run('powershell', [
      '-NoProfile',
      '-NonInteractive',
      '-Command',
      "try { Start-Process powershell -Verb RunAs -WindowStyle Hidden -ArgumentList '-NoProfile','-NonInteractive','-ExecutionPolicy','Bypass','-EncodedCommand','$encoded' } catch { exit 5 }"
    ]);
    if (launch.exitCode != 0) {
      await _tidy(job);
      throw const ReadFailed('The card wasn’t read, because Windows wasn’t given permission.', cancelled: true);
    }

    var waited = 0;
    var stopSent = false;
    try {
      while (true) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        if (_stop && !stopSent) {
          stopSent = true;
          await File(stopFlag).writeAsString('stop');
        }
        String text;
        try {
          text = File(prog).existsSync() ? File(prog).readAsStringSync().trim() : '';
        } catch (_) {
          continue; // being replaced right now
        }
        if (text.isEmpty) {
          waited += 300;
          if (waited > 90000) throw const ReadFailed('The card reader didn’t start. Try again.');
          continue;
        }
        final parts = text.split(',');
        final state = parts.first;
        if (state == 'error') {
          final why = parts.skip(1).join(',');
          if (why.contains('CARD_GONE')) throw const ReadFailed('The card came out. Put it back in and start again.');
          if (why.contains('OPEN_FAILED')) {
            throw const ReadFailed('The card is there, but it can’t be read at all. It may be badly damaged.');
          }
          throw ReadFailed('Reading the card stopped: $why');
        }
        final done = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
        final badBytes = parts.length > 2 ? int.tryParse(parts[2]) ?? 0 : 0;
        onProgress(done, badBytes);
        if (state == 'done' || state == 'stopped') {
          final bad = <(int, int)>[];
          final badFile = File(p.join(job.path, 'bad.txt'));
          if (badFile.existsSync()) {
            for (final line in badFile.readAsLinesSync()) {
              final b = line.split(',');
              if (b.length != 2) continue;
              final s = int.tryParse(b[0]);
              final l = int.tryParse(b[1]);
              if (s != null && l != null) _addBad(bad, s, l);
            }
          }
          return ReadResult(bytes: done, bad: bad, took: DateTime.now().difference(started), stopped: state == 'stopped');
        }
      }
    } finally {
      await _tidy(job);
    }
  }

  static Future<void> _tidy(Directory d) async {
    try {
      await d.delete(recursive: true);
    } catch (_) {}
  }
}

/// The Windows reader: PowerShell with a few lines of C# to read the raw disk.
/// Opened with read access only (GENERIC_READ), so it can't write to the card.
const _windowsScript = r'''
$ErrorActionPreference = 'Stop'
$prog = '__PROG__'
try {
Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Text;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class HrReader {
  [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
  static extern SafeFileHandle CreateFile(string name, uint access, uint share, IntPtr sa, uint disposition, uint flags, IntPtr template);
  [DllImport("kernel32.dll", SetLastError = true)]
  static extern bool ReadFile(SafeFileHandle h, byte[] buffer, int count, out int read, IntPtr overlapped);
  [DllImport("kernel32.dll", SetLastError = true)]
  static extern bool SetFilePointerEx(SafeFileHandle h, long distance, out long newPos, uint method);
  const uint GENERIC_READ = 0x80000000;
  const uint SHARE_READ_WRITE = 3;
  const uint OPEN_EXISTING = 3;

  static SafeFileHandle Open(int disk) {
    return CreateFile(@"\\.\PhysicalDrive" + disk, GENERIC_READ, SHARE_READ_WRITE, IntPtr.Zero, OPEN_EXISTING, 0, IntPtr.Zero);
  }
  static bool ReadAt(SafeFileHandle h, long pos, byte[] buf, int n) {
    long np; int got;
    return SetFilePointerEx(h, pos, out np, 0) && ReadFile(h, buf, n, out got, IntPtr.Zero) && got == n;
  }
  static void Say(string path, string text) {
    string tmp = path + ".tmp";
    File.WriteAllText(tmp, text);
    if (File.Exists(path)) File.Delete(path);
    File.Move(tmp, path);
  }
  public static void Run(int disk, long size, string outPath, string prog, string stop) {
    SafeFileHandle h = Open(disk);
    if (h.IsInvalid) throw new IOException("OPEN_FAILED " + Marshal.GetLastWin32Error());
    const int chunk = 4 * 1024 * 1024;
    const int sector = 512;
    byte[] buf = new byte[chunk];
    byte[] sec = new byte[sector];
    byte[] zeros = new byte[chunk];
    long pos = 0, bad = 0;
    StringBuilder badList = new StringBuilder();
    DateTime last = DateTime.MinValue;
    string state = "done";
    using (FileStream o = new FileStream(outPath, FileMode.Create, FileAccess.Write, FileShare.Read, 1 << 20)) {
      while (pos < size) {
        if (File.Exists(stop)) { state = "stopped"; break; }
        int n = (int)Math.Min(chunk, size - pos);
        if (ReadAt(h, pos, buf, n)) { o.Write(buf, 0, n); pos += n; }
        else {
          long end = pos + n; int run = 0;
          while (pos < end) {
            if (ReadAt(h, pos, sec, sector)) { o.Write(sec, 0, sector); pos += sector; run = 0; }
            else {
              long skip = run >= 64 ? end - pos : sector;
              o.Write(zeros, 0, (int)skip);
              badList.Append(pos).Append(',').Append(skip).Append('\n');
              bad += skip; pos += skip; run++;
              if (run == 64) {
                using (SafeFileHandle again = Open(disk)) { if (again.IsInvalid) throw new IOException("CARD_GONE"); }
              }
            }
          }
        }
        if ((DateTime.UtcNow - last).TotalMilliseconds > 300) { Say(prog, "running," + pos + "," + bad); last = DateTime.UtcNow; }
      }
    }
    h.Close();
    File.WriteAllText(Path.Combine(Path.GetDirectoryName(prog), "bad.txt"), badList.ToString());
    Say(prog, state + "," + pos + "," + bad);
  }
}
"@
[HrReader]::Run(__DISK__, __SIZE__, '__OUT__', $prog, '__STOP__')
} catch {
  Set-Content -LiteralPath $prog -Value ('error,' + $_.Exception.Message)
}
''';
