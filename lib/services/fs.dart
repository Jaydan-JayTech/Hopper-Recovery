import 'dart:math';
import 'dart:typed_data';

import 'bytes.dart';
import 'found.dart';

/// The card's file system (exFAT, FAT32 or FAT16), read from the card copy.
class Volume {
  Volume({
    required this.kind,
    required this.offset,
    required this.clusterSize,
    required this.heapStart,
    required this.clusterCount,
    required this.entryBytes,
    required this.rootCluster,
    required this.rootDirStart,
    required this.rootDirBytes,
    required this.sizeBytes,
  });

  /// 'exFAT', 'FAT32' or 'FAT16'.
  final String kind;

  /// Where the file system starts in the card copy.
  final int offset;
  final int clusterSize;

  /// Where cluster 2 (the first one) starts in the card copy.
  final int heapStart;
  final int clusterCount;

  /// Bytes per FAT entry: 4 (exFAT, FAT32) or 2 (FAT16).
  final int entryBytes;
  final int rootCluster;

  /// FAT16 only: the fixed root folder.
  final int rootDirStart;
  final int rootDirBytes;

  /// How big the file system says it is.
  final int sizeBytes;

  Uint8List fat = Uint8List(0);

  /// exFAT only: one bit per cluster, set if the cluster is in use.
  Uint8List? bitmap;

  /// Plain-English problems found while reading it.
  final List<String> problems = [];

  bool get isExfat => kind == 'exFAT';

  int clusterAt(int c) => heapStart + (c - 2) * clusterSize;
  bool valid(int c) => c >= 2 && c < clusterCount + 2;

  /// The next cluster in a chain, from the FAT.
  int next(int c) {
    final o = c * entryBytes;
    if (o < 0 || o + entryBytes > fat.length) return 0;
    if (entryBytes == 2) return u16(fat, o);
    final v = u32(fat, o);
    return isExfat ? v : v & 0x0FFFFFFF;
  }

  bool isEnd(int v) => entryBytes == 2 ? v >= 0xFFF8 : (isExfat ? v >= 0xFFFFFFF8 : v >= 0x0FFFFFF8);

  /// Is this cluster used by a file that still exists?
  bool inUse(int c) {
    final bm = bitmap;
    if (bm != null) {
      final i = c - 2;
      if (i < 0 || (i >> 3) >= bm.length) return false;
      return (bm[i >> 3] >> (i & 7)) & 1 == 1;
    }
    return next(c) != 0;
  }

  /// Follows a chain of clusters, stopping at the end, a loop or a bad value.
  List<int> chain(int start, {int max = 1 << 20}) {
    final out = <int>[];
    final seen = <int>{};
    var c = start;
    while (valid(c) && out.length < max && seen.add(c)) {
      out.add(c);
      final n = next(c);
      if (isEnd(n) || !valid(n)) break;
      c = n;
    }
    return out;
  }
}

/// What reading the file system found.
class FsScan {
  FsScan(this.volume, this.deleted, this.liveFiles);
  final Volume? volume;
  final List<FoundFile> deleted;
  final int liveFiles;
}

/// Finds where the file system starts: straight away (no partition table),
/// in an MBR partition, or in a GPT partition. Returns -1 if none is found.
Future<int> findVolumeOffset(ByteSource src) async {
  final s0 = await src.read(0, 512);
  if (s0.length < 512) return -1;
  if (_isBootSector(s0)) return 0;
  if (s0[510] != 0x55 || s0[511] != 0xAA) return -1;
  for (var i = 0; i < 4; i++) {
    final e = 446 + 16 * i;
    final type = s0[e + 4];
    final lba = u32(s0, e + 8);
    if (type == 0xEE) {
      final gpt = await _gptOffset(src);
      if (gpt >= 0) return gpt;
      continue;
    }
    if (type == 0 || lba == 0) continue;
    final at = lba * 512;
    if (_isBootSector(await src.read(at, 512))) return at;
  }
  return -1;
}

Future<int> _gptOffset(ByteSource src) async {
  final h = await src.read(512, 512);
  if (ascii(h, 0, 8) != 'EFI PART') return -1;
  final entriesLba = u64(h, 72);
  final count = min(u32(h, 80), 32);
  final size = u32(h, 84);
  if (size < 128 || size > 1024) return -1;
  final table = await src.read(entriesLba * 512, count * size);
  for (var i = 0; i < count; i++) {
    final e = i * size;
    if (e + 48 > table.length) break;
    var empty = true;
    for (var k = 0; k < 16; k++) {
      if (table[e + k] != 0) empty = false;
    }
    if (empty) continue;
    final at = u64(table, e + 32) * 512;
    if (_isBootSector(await src.read(at, 512))) return at;
  }
  return -1;
}

bool _isBootSector(Uint8List b) {
  if (b.length < 512) return false;
  if (ascii(b, 3, 8) == 'EXFAT   ') return true;
  if (b[510] != 0x55 || b[511] != 0xAA) return false;
  return ascii(b, 82, 5) == 'FAT32' || ascii(b, 54, 4) == 'FAT1';
}

/// Reads the file system and lists deleted photo, video and sound files.
/// Never throws for a damaged card: problems end up in [Volume.problems],
/// or the volume is null if there's no file system at all.
Future<FsScan> scanFileSystem(ByteSource src, {bool Function()? cancelled}) async {
  final at = await findVolumeOffset(src);
  if (at < 0) return FsScan(null, [], 0);
  final boot = await src.read(at, 512);
  final vol = ascii(boot, 3, 8) == 'EXFAT   ' ? await _openExfat(src, at, boot) : await _openFat(src, at, boot);
  if (vol == null) return FsScan(null, [], 0);
  final walker = _Walker(src, vol, cancelled ?? () => false);
  if (vol.isExfat) {
    final root = vol.chain(vol.rootCluster, max: 4096);
    await walker.exfatDir(await walker.readClusters(root), '', false, 0, isRoot: true);
  } else if (vol.rootCluster != 0) {
    final root = vol.chain(vol.rootCluster, max: 4096);
    await walker.fatDir(await walker.readClusters(root), '', false, 0);
  } else {
    await walker.fatDir(await src.read(vol.rootDirStart, vol.rootDirBytes), '', false, 0);
  }
  await walker.loadBitmapIfAny();
  await walker.checkDeleted();
  return FsScan(vol, walker.found, walker.live);
}

Future<Volume?> _openExfat(ByteSource src, int at, Uint8List b) async {
  final bpsShift = u8(b, 108);
  final spcShift = u8(b, 109);
  if (bpsShift < 9 || bpsShift > 12 || spcShift > 25 - bpsShift) return null;
  final bps = 1 << bpsShift;
  final cs = bps << spcShift;
  final vol = Volume(
    kind: 'exFAT',
    offset: at,
    clusterSize: cs,
    heapStart: at + u32(b, 88) * bps,
    clusterCount: u32(b, 92),
    entryBytes: 4,
    rootCluster: u32(b, 96),
    rootDirStart: 0,
    rootDirBytes: 0,
    sizeBytes: u64(b, 72) * bps,
  );
  final fatStart = at + u32(b, 80) * bps;
  final fatBytes = min(u32(b, 84) * bps, min((vol.clusterCount + 2) * 4, 64 * 1024 * 1024));
  vol.fat = await src.read(fatStart, fatBytes);
  if (b[510] != 0x55 || b[511] != 0xAA) vol.problems.add('The start of the card (boot sector) is damaged.');
  _checkSize(vol, src);
  // exFAT keeps a backup boot sector 12 sectors in. They should match.
  final backup = await src.read(at + 12 * bps, 512);
  if (backup.length == 512 && !sameBytes(Uint8List.sublistView(b, 0, 106), Uint8List.sublistView(backup, 0, 106))) {
    vol.problems.add('The backup copy of the card’s start doesn’t match.');
  }
  return vol;
}

Future<Volume?> _openFat(ByteSource src, int at, Uint8List b) async {
  final bps = u16(b, 11);
  final spc = u8(b, 13);
  final reserved = u16(b, 14);
  final fats = u8(b, 16);
  final rootEntries = u16(b, 17);
  final fatSectors = u16(b, 22) != 0 ? u16(b, 22) : u32(b, 36);
  final total = u16(b, 19) != 0 ? u16(b, 19) : u32(b, 32);
  if (![512, 1024, 2048, 4096].contains(bps) || spc == 0 || (spc & (spc - 1)) != 0) return null;
  if (reserved == 0 || fats == 0 || fats > 2 || fatSectors == 0) return null;
  final rootDirSectors = (rootEntries * 32 + bps - 1) ~/ bps;
  final dataStart = reserved + fats * fatSectors + rootDirSectors;
  if (total <= dataStart) return null;
  final count = (total - dataStart) ~/ spc;
  if (count < 4085) return null; // FAT12: floppy-sized, not a camera card
  final fat16 = count < 65525;
  final vol = Volume(
    kind: fat16 ? 'FAT16' : 'FAT32',
    offset: at,
    clusterSize: bps * spc,
    heapStart: at + dataStart * bps,
    clusterCount: count,
    entryBytes: fat16 ? 2 : 4,
    rootCluster: fat16 ? 0 : u32(b, 44),
    rootDirStart: at + (reserved + fats * fatSectors) * bps,
    rootDirBytes: rootEntries * 32,
    sizeBytes: total * bps,
  );
  vol.fat = await src.read(at + reserved * bps, min(fatSectors * bps, min((count + 2) * vol.entryBytes, 64 * 1024 * 1024)));
  _checkSize(vol, src);
  if (fats == 2 && fatSectors * bps <= 4 * 1024 * 1024) {
    final second = await src.read(at + (reserved + fatSectors) * bps, fatSectors * bps);
    if (second.length == vol.fat.length && !sameBytes(second, vol.fat)) {
      vol.problems.add('The card keeps two copies of its file list, and they don’t match.');
    }
  }
  return vol;
}

void _checkSize(Volume vol, ByteSource src) {
  if (vol.offset + vol.sizeBytes > src.length + 1024 * 1024) {
    vol.problems.add('The file system says the card is ${formatBytes(vol.sizeBytes)}, but only ${formatBytes(src.length)} is there.');
  }
}

DateTime? _dosTime(int date, int time) {
  final y = 1980 + (date >> 9);
  final mo = (date >> 5) & 15;
  final d = date & 31;
  if (mo < 1 || mo > 12 || d < 1) return null;
  return DateTime(y, mo, d, (time >> 11) & 31, (time >> 5) & 63, (time & 31) * 2);
}

/// exFAT and FAT both pack date and time the same way (date in the top half).
DateTime? packedTime(int v) => _dosTime(v >> 16, v & 0xFFFF);

/// FAT's separate date and time fields.
DateTime? fatTime(int date, int time) => _dosTime(date, time);

class _Walker {
  _Walker(this.src, this.vol, this.cancelled);
  final ByteSource src;
  final Volume vol;
  final bool Function() cancelled;
  final List<FoundFile> found = [];
  int live = 0;
  int _entries = 0;
  int _bitmapCluster = 0;
  int _bitmapBytes = 0;

  static const _maxEntries = 400000;
  static const _maxDirBytes = 32 * 1024 * 1024;

  Future<Uint8List> readClusters(List<int> clusters) async {
    final total = min(clusters.length * vol.clusterSize, _maxDirBytes);
    final out = Uint8List(total);
    var o = 0;
    for (final c in clusters) {
      if (o >= total) break;
      final part = await src.read(vol.clusterAt(c), min(vol.clusterSize, total - o));
      out.setRange(o, o + part.length, part);
      o += vol.clusterSize;
    }
    return out;
  }

  /// [first] and the clusters right after it, enough for [bytes].
  List<int> contiguous(int first, int bytes) {
    final n = max(1, (bytes + vol.clusterSize - 1) ~/ vol.clusterSize);
    return [for (var c = first; c < first + n && vol.valid(c); c++) c];
  }

  // ------------------------------------------------------------- exFAT
  Future<void> exfatDir(Uint8List data, String path, bool parentDeleted, int depth, {bool isRoot = false}) async {
    var i = 0;
    while (i + 32 <= data.length && _entries < _maxEntries && !cancelled()) {
      final t = data[i];
      if (t == 0x00) break; // end of the folder
      if (isRoot && t == 0x81 && _bitmapCluster == 0) {
        _bitmapCluster = u32(data, i + 20);
        _bitmapBytes = u64(data, i + 24);
      }
      if (t != 0x85 && t != 0x05) {
        i += 32;
        continue;
      }
      _entries++;
      final setDeleted = t == 0x05;
      final count = data[i + 1];
      if (count < 2 || count > 18 || i + 32 * (count + 1) > data.length) {
        i += 32;
        continue;
      }
      // Every part of the set must agree: all in use, or all deleted.
      final wantBit = setDeleted ? 0 : 0x80;
      final st = i + 32;
      if ((data[st] & 0x7F) != 0x40 || (data[st] & 0x80) != wantBit) {
        i += 32;
        continue;
      }
      final attrs = u16(data, i + 4);
      final modified = packedTime(u32(data, i + 12));
      final flags = data[st + 1];
      final nameLen = data[st + 3];
      final first = u32(data, st + 20);
      final length = u64(data, st + 24);
      final units = <int>[];
      for (var k = 2; k <= count; k++) {
        final e = i + 32 * k;
        if ((data[e] & 0x7F) != 0x41 || (data[e] & 0x80) != wantBit) break;
        for (var c = 0; c < 15; c++) {
          units.add(u16(data, e + 2 + c * 2));
        }
      }
      final name = String.fromCharCodes(units.take(min(nameLen, units.length)));
      final isDir = attrs & 0x10 != 0;
      final deleted = setDeleted || parentDeleted;
      final noFatChain = flags & 0x02 != 0;
      if (isDir) {
        if (depth < 10 && vol.valid(first) && name != '.' && name != '..') {
          final clusters = noFatChain || deleted
              ? contiguous(first, length > 0 ? length : vol.clusterSize)
              : vol.chain(first, max: _maxDirBytes ~/ vol.clusterSize);
          await exfatDir(await readClusters(clusters), '$path$name/', deleted, depth + 1);
        }
      } else if (deleted) {
        _addDeleted(name, path, first, length, modified);
      } else {
        live++;
      }
      i += 32 * (count + 1);
    }
  }

  Future<void> loadBitmapIfAny() async {
    if (!vol.isExfat || !vol.valid(_bitmapCluster) || _bitmapBytes <= 0) return;
    final need = min(_bitmapBytes, (vol.clusterCount + 7) ~/ 8);
    final clusters = vol.chain(_bitmapCluster, max: (need + vol.clusterSize - 1) ~/ vol.clusterSize + 1);
    final out = Uint8List(need);
    var o = 0;
    for (final c in clusters) {
      if (o >= need) break;
      final part = await src.read(vol.clusterAt(c), min(vol.clusterSize, need - o));
      out.setRange(o, o + part.length, part);
      o += vol.clusterSize;
    }
    vol.bitmap = out;
  }

  // --------------------------------------------------------------- FAT
  Future<void> fatDir(Uint8List data, String path, bool parentDeleted, int depth) async {
    final lfn = <String>[];
    for (var i = 0; i + 32 <= data.length && _entries < _maxEntries && !cancelled(); i += 32) {
      final first = data[i];
      if (first == 0x00) break;
      final attr = data[i + 11];
      if (attr == 0x0F) {
        lfn.add(_lfnPart(data, i));
        continue;
      }
      _entries++;
      if (attr & 0x08 != 0) {
        lfn.clear();
        continue;
      }
      var base = ascii(data, i, 8).trimRight();
      final ext = ascii(data, i + 8, 3).trimRight();
      if (base == '.' || base == '..') {
        lfn.clear();
        continue;
      }
      final deleted = first == 0xE5 || parentDeleted;
      if (first == 0xE5 && base.isNotEmpty) base = '_${base.substring(1)}';
      final name = lfn.isNotEmpty ? lfn.reversed.join() : (ext.isEmpty ? base : '$base.$ext');
      lfn.clear();
      final cluster = (u16(data, i + 20) << 16) | u16(data, i + 26);
      final size = u32(data, i + 28);
      final modified = fatTime(u16(data, i + 24), u16(data, i + 22));
      if (attr & 0x10 != 0) {
        if (depth < 10 && vol.valid(cluster)) {
          final clusters = deleted ? contiguous(cluster, 16 * vol.clusterSize) : vol.chain(cluster, max: 4096);
          await fatDir(await readClusters(clusters), '$path$name/', deleted, depth + 1);
        }
      } else if (deleted) {
        _addDeleted(name, path, cluster, size, modified, fatHighWordMayBeLost: vol.entryBytes == 4);
      } else {
        live++;
      }
    }
  }

  static String _lfnPart(Uint8List d, int i) {
    final units = <int>[];
    for (final (o, n) in const [(1, 5), (14, 6), (28, 2)]) {
      for (var k = 0; k < n; k++) {
        final u = u16(d, i + o + k * 2);
        if (u == 0 || u == 0xFFFF) return String.fromCharCodes(units);
        units.add(u);
      }
    }
    return String.fromCharCodes(units);
  }

  // ------------------------------------------------------- deleted files
  final List<(String, String, int, int, DateTime?, bool)> _pending = [];

  void _addDeleted(String name, String path, int first, int length, DateTime? date, {bool fatHighWordMayBeLost = false}) {
    if (mediaTypeOf(name) == null || length <= 0) return;
    _pending.add((name, path, first, length, date, fatHighWordMayBeLost));
  }

  /// Works out, for each deleted file, whether it's still all there.
  /// Done after the bitmap is loaded so "in use" is known.
  Future<void> checkDeleted() async {
    for (final (name, _, firstIn, length, date, highLost) in _pending) {
      if (cancelled()) return;
      var first = firstIn;
      final type = mediaTypeOf(name)!;
      var startsRight = vol.valid(first) && await startsLikeMedia(src, vol.clusterAt(first), name);
      // Some systems wipe the top half of a FAT32 cluster number on delete.
      // Try the likely values and keep the one where the file starts properly.
      if (!startsRight && highLost && first < 0x10000) {
        for (var hi = 1; (hi << 16) < vol.clusterCount + 2; hi++) {
          final c = (hi << 16) | first;
          if (vol.valid(c) && !vol.inUse(c) && await startsLikeMedia(src, vol.clusterAt(c), name)) {
            first = c;
            startsRight = true;
            break;
          }
        }
      }
      if (!vol.valid(first)) continue;
      final clusters = (length + vol.clusterSize - 1) ~/ vol.clusterSize;
      var used = 0;
      for (var c = first; c < first + clusters; c++) {
        if (!vol.valid(c) || vol.inUse(c)) used++;
      }
      if (used == clusters) continue; // all written over: nothing left to save
      final offset = vol.clusterAt(first);
      final avail = max(0, min(length, src.length - offset));
      if (avail <= 0) continue;
      final f = FoundFile(name: name, type: type, offset: offset, length: avail, fromList: true, date: date);
      if (used > 0 || !startsRight || avail < length) {
        f.state = FoundState.part;
        f.note = used > 0
            ? 'Some of it has been written over by newer files.'
            : (!startsRight ? 'It doesn’t start the way it should. It may have been written over.' : 'The end of it is missing.');
      }
      found.add(f);
    }
  }
}

/// A quick look at the first bytes: do they match what this kind of file
/// should start with? Unknown kinds count as yes.
Future<bool> startsLikeMedia(ByteSource src, int offset, String name) async {
  final h = await src.read(offset, 16);
  if (h.length < 12) return false;
  final ext = name.contains('.') ? name.substring(name.lastIndexOf('.') + 1).toUpperCase() : '';
  switch (ext) {
    case 'MP4' || 'MOV' || 'M4A' || 'CR3' || 'HEIC' || 'HIF' || 'HEIF' || 'LRV' || 'INSV' || 'CRM':
      return const {'ftyp', 'wide', 'mdat', 'moov', 'free', 'skip'}.contains(ascii(h, 4, 4));
    case 'JPG' || 'JPEG':
      return h[0] == 0xFF && h[1] == 0xD8;
    case 'WAV' || 'BWF':
      return ascii(h, 0, 4) == 'RIFF' || ascii(h, 0, 4) == 'RF64';
    case 'ARW' || 'CR2' || 'NEF' || 'NRW' || 'DNG' || 'RW2' || 'ORF' || 'GPR':
      return (h[0] == 0x49 && h[1] == 0x49) || (h[0] == 0x4D && h[1] == 0x4D);
    case 'MXF':
      return h[0] == 0x06 && h[1] == 0x0E && h[2] == 0x2B && h[3] == 0x34;
    case 'RAF':
      return ascii(h, 0, 8) == 'FUJIFILM';
    default:
      return !allSame(h);
  }
}
