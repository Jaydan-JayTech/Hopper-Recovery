import 'dart:math';
import 'dart:typed_data';

import 'bytes.dart';
import 'found.dart';
import 'fs.dart';

/// A file found by its own shape, without the card's file list.
class Carved {
  Carved(this.type, this.extension, this.length, {this.unfinished = false});
  final MediaType type;
  final String extension;
  final int length;

  /// The camera never finished writing it (no index at the end).
  final bool unfinished;
}

enum _Sig { bmff, jpeg, wav }

/// Searches every free part of the card copy for the start of a video, photo
/// or sound file, and works out how long each one is.
class Carver {
  Carver(this.src, this.volume, {required this.skip});
  final ByteSource src;
  final Volume? volume;

  /// Ranges (start, end) already found another way, e.g. from the deleted list.
  final List<(int, int)> skip;

  static const _block = 8 * 1024 * 1024;
  static const _minPhoto = 8 * 1024;
  static const _minOther = 64 * 1024;

  int _counter = 0;

  /// The parts of the card to search: free clusters if the file system could
  /// be read, otherwise everything.
  List<(int, int)> regions() {
    final v = volume;
    final out = <(int, int)>[];
    if (v == null) {
      out.add((0, src.length));
    } else {
      var runStart = -1;
      for (var c = 2; c < v.clusterCount + 2; c++) {
        final free = !v.inUse(c);
        if (free && runStart < 0) runStart = c;
        if (!free && runStart >= 0) {
          out.add((v.clusterAt(runStart), v.clusterAt(c)));
          runStart = -1;
        }
      }
      if (runStart >= 0) out.add((v.clusterAt(runStart), min(src.length, v.clusterAt(v.clusterCount + 2))));
    }
    return _minus(out, skip);
  }

  static List<(int, int)> _minus(List<(int, int)> regions, List<(int, int)> cut) {
    if (cut.isEmpty) return regions;
    final sorted = [...cut]..sort((a, b) => a.$1.compareTo(b.$1));
    final out = <(int, int)>[];
    for (final (s, e) in regions) {
      var start = s;
      for (final (cs, ce) in sorted) {
        if (ce <= start || cs >= e) continue;
        if (cs > start) out.add((start, cs));
        start = max(start, ce);
        if (start >= e) break;
      }
      if (start < e) out.add((start, e));
    }
    return out;
  }

  /// How far apart file starts can be: one cluster, or 512 bytes if unknown.
  int get step => volume?.clusterSize ?? 512;

  /// Runs the search. [onFound] gets each file; [onProgress] gets 0..1.
  Future<void> run({
    required void Function(FoundFile) onFound,
    required void Function(double) onProgress,
    required bool Function() cancelled,
  }) async {
    final regs = regions();
    final total = regs.fold<int>(0, (a, r) => a + (r.$2 - r.$1));
    var done = 0;
    final st = step;
    for (final (rs, re) in regs) {
      var pos = rs;
      while (pos < re) {
        if (cancelled()) return;
        final blockEnd = min(re, pos + _block);
        final block = await src.read(pos, blockEnd - pos + 16);
        if (block.isEmpty) break;
        var next = blockEnd;
        for (var at = pos; at < blockEnd; at += st) {
          final sig = _sniff(block, at - pos);
          if (sig == null) continue;
          final hit = await _carveAt(src, at, sig);
          if (hit == null) continue;
          final file = FoundFile(
            name: 'Found ${(++_counter).toString().padLeft(4, '0')}.${hit.extension}',
            type: hit.type,
            offset: at,
            length: hit.length,
            fromList: false,
          );
          if (hit.unfinished) {
            file.state = FoundState.unfinished;
            file.note = 'The camera didn’t finish this one, so it probably won’t play yet.';
          } else if (at + hit.length > re) {
            file.state = FoundState.part;
            file.note = 'It runs into space another file uses, so the end may be mixed up.';
          }
          onFound(file);
          // Carry on after this file, lined up to the next cluster.
          final after = at + hit.length;
          next = rs + ((after - rs + st - 1) ~/ st) * st;
          break;
        }
        done += min(next, re) - pos;
        pos = next;
        onProgress(total == 0 ? 1 : min(1, done / total));
      }
    }
    onProgress(1);
  }

  static _Sig? _sniff(Uint8List b, int o) {
    if (o + 12 > b.length) return null;
    final b0 = b[o];
    if (b0 == 0xFF && b[o + 1] == 0xD8 && b[o + 2] == 0xFF) {
      final m = b[o + 3];
      if (m == 0xE0 || m == 0xE1 || m == 0xDB || m == 0xEE || m == 0xE2) return _Sig.jpeg;
    }
    if (b[o + 4] == 0x66 && b[o + 5] == 0x74 && b[o + 6] == 0x79 && b[o + 7] == 0x70) {
      final size = be32(b, o);
      if (size >= 8 && size <= 512) return _Sig.bmff; // 'ftyp'
    }
    if (b0 == 0x52) {
      final head = ascii(b, o, 4);
      if ((head == 'RIFF' || head == 'RF64') && ascii(b, o + 8, 4) == 'WAVE') return _Sig.wav;
    }
    return null;
  }

  static Future<Carved?> _carveAt(ByteSource src, int at, _Sig sig) async {
    if (sig == _Sig.bmff) return _bmff(src, at);
    if (sig == _Sig.jpeg) {
      final n = await jpegLength(src, at);
      return n == null || n < _minPhoto ? null : Carved(MediaType.photo, 'JPG', n);
    }
    final w = await wavLength(src, at);
    return w == null || w < 1024 ? null : Carved(MediaType.audio, 'WAV', w);
  }

  static Future<Carved?> _bmff(ByteSource src, int at) async {
    final head = await src.read(at, 16);
    final brand = ascii(head, 8, 4);
    final r = await bmffLength(src, at);
    if (r == null) return null;
    final (len, hasMoov, hasMdat) = r;
    if (len < _minOther || (!hasMdat && !hasMoov)) return null;
    if (brand == 'crx ') return Carved(MediaType.photo, 'CR3', len);
    if (const {'heic', 'heix', 'mif1', 'msf1', 'hevc'}.contains(brand)) return Carved(MediaType.photo, 'HEIC', len);
    if (brand == 'M4A ') return Carved(MediaType.audio, 'M4A', len, unfinished: !hasMoov);
    return Carved(MediaType.video, brand == 'qt  ' ? 'MOV' : 'MP4', len, unfinished: !hasMoov);
  }
}

const _boxes = {
  'ftyp', 'moov', 'mdat', 'free', 'skip', 'wide', 'uuid', 'meta', 'udta', 'pdin', 'moof', 'mfra', 'styp', 'sidx', 'prfl', 'junk', 'pnot', 'PICT'
};

/// Walks the top-level boxes of an MP4 / MOV / CR3 / HEIC file.
/// Returns (length, has 'moov', has 'mdat'), or null if it isn't one.
/// A box of size 0 ("runs to the end") means an unfinished recording whose
/// length can't be known, so it returns null for now.
Future<(int, bool, bool)?> bmffLength(ByteSource src, int at) async {
  var pos = at;
  var hasMoov = false;
  var hasMdat = false;
  for (var count = 0; count < 64; count++) {
    final h = await src.read(pos, 16);
    if (h.length < 8) break;
    var size = be32(h, 0);
    final type = ascii(h, 4, 4);
    if (count == 0 && type != 'ftyp') return null;
    if (!_boxes.contains(type)) break;
    if (size == 1) size = be64(h, 8);
    if (size == 0) return null;
    if (size < 8) break;
    if (type == 'moov') hasMoov = true;
    if (type == 'mdat') hasMdat = true;
    if (pos + size > src.length) {
      pos = src.length; // cut off by the end of the card
      break;
    }
    pos += size;
  }
  final len = pos - at;
  return len > 8 ? (len, hasMoov, hasMdat) : null;
}

/// Follows a JPEG's markers to its end (FFD9). Null if it isn't a sensible JPEG.
Future<int?> jpegLength(ByteSource src, int at, {int limit = 80 * 1024 * 1024}) async {
  var pos = at + 2;
  final end = min(src.length, at + limit);
  while (pos + 2 <= end) {
    final h = await src.read(pos, 4);
    if (h.length < 2 || h[0] != 0xFF) return null;
    final m = h[1];
    if (m == 0xFF) {
      pos++;
      continue;
    }
    if (m == 0xD9) return pos + 2 - at;
    if (m == 0x01 || (m >= 0xD0 && m <= 0xD8)) {
      pos += 2;
      continue;
    }
    final segLen = be16(h, 2);
    if (segLen < 2) return null;
    pos += 2 + segLen;
    if (m != 0xDA) continue;
    // Start of scan: compressed picture data until the next real marker.
    final next = await _nextMarker(src, pos, end);
    if (next == null) return null;
    pos = next;
  }
  return null;
}

/// The next 0xFF that starts a marker (not FF00 or a restart marker FFD0–FFD7).
Future<int?> _nextMarker(ByteSource src, int from, int end) async {
  const chunk = 256 * 1024;
  var pos = from;
  while (pos < end) {
    final b = await src.read(pos, min(chunk, end - pos) + 1);
    if (b.length < 2) return null;
    for (var i = 0; i < b.length - 1; i++) {
      if (b[i] != 0xFF) continue;
      final n = b[i + 1];
      if (n == 0x00 || n == 0xFF || (n >= 0xD0 && n <= 0xD7)) continue;
      return pos + i;
    }
    pos += b.length - 1;
  }
  return null;
}

/// A WAV's length from its header (RIFF, or RF64 for files over 4 GB).
Future<int?> wavLength(ByteSource src, int at) async {
  final h = await src.read(at, 40);
  if (h.length < 12 || ascii(h, 8, 4) != 'WAVE') return null;
  final head = ascii(h, 0, 4);
  int len;
  if (head == 'RIFF') {
    len = u32(h, 4) + 8;
  } else if (head == 'RF64' && ascii(h, 12, 4) == 'ds64') {
    len = u64(h, 20) + 8;
  } else {
    return null;
  }
  if (len <= 12) return null;
  return min(len, src.length - at);
}
