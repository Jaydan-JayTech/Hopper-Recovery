import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'bytes.dart';
import 'found.dart';
import 'names.dart';

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

class SaveStopped implements Exception {
  const SaveStopped();
}

/// Copies found files out of the card copy into the recovered folder, then
/// reads each one back to check it matches, byte for byte.
class Saver {
  Saver(this.src, this.folder);
  final ByteSource src;
  final String folder;

  static const _chunk = 4 * 1024 * 1024;

  Future<void> save(
    List<FoundFile> files, {
    required void Function(int done, int total, FoundFile current) onProgress,
    required bool Function() cancelled,
  }) async {
    final total = files.fold<int>(0, (a, f) => a + f.length) * 2; // write + read back
    var done = 0;
    for (final f in files) {
      if (cancelled()) throw const SaveStopped();
      final dir = Directory(p.join(folder, f.type.folder));
      await dir.create(recursive: true);
      final path = uniquePath(dir.path, safeFileName(f.name));
      f.savedPath = path;

      // 1. Copy, hashing what we read from the card copy.
      final readSink = _DigestSink();
      final readHash = sha256.startChunkedConversion(readSink);
      final out = await File(path).open(mode: FileMode.writeOnly);
      try {
        var pos = f.offset;
        while (pos < f.end) {
          if (cancelled()) throw const SaveStopped();
          final bytes = await src.read(pos, min(_chunk, f.end - pos));
          if (bytes.isEmpty) break;
          await out.writeFrom(bytes);
          readHash.add(bytes);
          pos += bytes.length;
          done += bytes.length;
          onProgress(done, total, f);
        }
      } finally {
        await out.close();
      }
      readHash.close();

      // 2. Read the saved file back and compare.
      final backSink = _DigestSink();
      final backHash = sha256.startChunkedConversion(backSink);
      final back = await File(path).open();
      try {
        while (true) {
          if (cancelled()) throw const SaveStopped();
          final bytes = await back.read(_chunk);
          if (bytes.isEmpty) break;
          backHash.add(bytes);
          done += bytes.length;
          onProgress(done, total, f);
        }
      } finally {
        await back.close();
      }
      backHash.close();
      f.copyMatches = readSink.value != null && readSink.value == backSink.value;

      // 3. Does it open? (Needs FFmpeg for video and sound.)
      f.opens = await opensCheck(f, path);
    }
  }

  static String? _ffprobe;
  static bool _looked = false;

  /// FFmpeg's ffprobe: Hopper's own copy first (Hopper Recovery shares it),
  /// then the usual places.
  static Future<String?> findFfprobe() async {
    if (_looked) return _ffprobe;
    _looked = true;
    try {
      return await _lookForFfprobe();
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _lookForFfprobe() async {
    final exe = Platform.isWindows ? 'ffprobe.exe' : 'ffprobe';
    final home = Platform.environment['HOME'] ?? '';
    final local = Platform.environment['LOCALAPPDATA'] ?? '';
    final candidates = [
      if (Platform.isWindows && local.isNotEmpty) p.join(local, 'Hopper', 'ffmpeg', exe),
      if (Platform.isMacOS) p.join(home, 'Library', 'Application Support', 'Hopper', 'ffmpeg', exe),
      if (Platform.isMacOS) ...['/opt/homebrew/bin/ffprobe', '/usr/local/bin/ffprobe'],
    ];
    for (final c in candidates) {
      if (File(c).existsSync()) return _ffprobe = c;
    }
    try {
      final r = await Process.run(Platform.isWindows ? 'where' : 'which', ['ffprobe']);
      if (r.exitCode == 0) {
        final first = (r.stdout as String).trim().split(RegExp(r'[\r\n]+')).first.trim();
        if (first.isNotEmpty) return _ffprobe = first;
      }
    } catch (_) {}
    return null;
  }

  /// 'opens', 'won’t open', or null if it can't be tested here.
  static Future<String?> opensCheck(FoundFile f, String path) async {
    if (f.type == MediaType.photo) {
      if (f.extension != 'JPG' && f.extension != 'JPEG') return null;
      final file = await File(path).open();
      try {
        final len = await file.length();
        if (len < 4) return 'won’t open';
        final head = await file.read(2);
        await file.setPosition(len - 2);
        final tail = await file.read(2);
        return head[0] == 0xFF && head[1] == 0xD8 && tail[0] == 0xFF && tail[1] == 0xD9 ? 'opens' : 'won’t open';
      } finally {
        await file.close();
      }
    }
    final probe = await findFfprobe();
    if (probe == null) return null;
    try {
      final proc = await Process.start(probe, ['-v', 'error', '-show_entries', 'format=duration', '-of', 'default=nw=1:nk=1', path]);
      final out = proc.stdout.transform(const SystemEncoding().decoder).join();
      unawaited(proc.stderr.drain<void>());
      final code = await proc.exitCode.timeout(const Duration(seconds: 30), onTimeout: () {
        proc.kill(ProcessSignal.sigkill);
        return -1;
      });
      final seconds = double.tryParse((await out).trim()) ?? 0;
      return code == 0 && seconds > 0 ? 'opens' : 'won’t open';
    } catch (_) {
      return null;
    }
  }
}

/// Free space needed to start: the card copy plus 2 GB to spare. (Space for
/// the saved footage is checked again before saving.)
int spaceToRead(int cardSize) => cardSize + 2 * 1000 * 1000 * 1000;

/// Used when tidying up: how much the saved files add up to.
int totalBytes(Iterable<FoundFile> files) => files.fold<int>(0, (a, f) => a + f.length);

/// For the "Every file checked" line.
bool allMatch(Iterable<FoundFile> files) => files.every((f) => f.copyMatches == true);

/// Formats a count of files: "1 video", "3 photos".
String countLabel(int n, MediaType t) {
  final word = switch (t) {
    MediaType.video => n == 1 ? 'video' : 'videos',
    MediaType.photo => n == 1 ? 'photo' : 'photos',
    MediaType.audio => n == 1 ? 'sound file' : 'sound files',
  };
  return '$n $word';
}

String sizeOf(Iterable<FoundFile> files) => formatBytes(totalBytes(files));
