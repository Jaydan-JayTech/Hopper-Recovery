import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// Something we can read bytes from at any position: the card copy on disk,
/// or a list of bytes in memory (tests).
abstract class ByteSource {
  int get length;

  /// Up to [count] bytes starting at [offset]. Fewer near the end; empty past it.
  Future<Uint8List> read(int offset, int count);

  Future<void> close() async {}
}

/// Bytes kept in memory. Used by the tests.
class MemorySource extends ByteSource {
  MemorySource(this.bytes);
  final Uint8List bytes;

  @override
  int get length => bytes.length;

  @override
  Future<Uint8List> read(int offset, int count) async {
    if (offset < 0 || offset >= bytes.length || count <= 0) return Uint8List(0);
    final end = min(bytes.length, offset + count);
    return Uint8List.sublistView(bytes, offset, end);
  }
}

/// The card copy (an image file). Only ever opened for reading.
class FileSource extends ByteSource {
  FileSource._(this._file, this.length);
  final RandomAccessFile _file;
  @override
  final int length;

  static Future<FileSource> open(String path) async {
    final f = await File(path).open();
    return FileSource._(f, await f.length());
  }

  @override
  Future<Uint8List> read(int offset, int count) async {
    if (offset < 0 || offset >= length || count <= 0) return Uint8List(0);
    await _file.setPosition(offset);
    return _file.read(min(count, length - offset));
  }

  @override
  Future<void> close() => _file.close();
}

// Little-endian helpers. They return 0 instead of throwing if the bytes run out,
// because everything we read comes from a card that may be damaged.
int u8(Uint8List b, int o) => o >= 0 && o < b.length ? b[o] : 0;
int u16(Uint8List b, int o) => o >= 0 && o + 2 <= b.length ? b[o] | (b[o + 1] << 8) : 0;
int u32(Uint8List b, int o) =>
    o >= 0 && o + 4 <= b.length ? b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24) : 0;
int u64(Uint8List b, int o) => o >= 0 && o + 8 <= b.length ? u32(b, o) + u32(b, o + 4) * 0x100000000 : 0;

// Big-endian (MP4/MOV boxes, JPEG).
int be16(Uint8List b, int o) => o >= 0 && o + 2 <= b.length ? (b[o] << 8) | b[o + 1] : 0;
int be32(Uint8List b, int o) =>
    o >= 0 && o + 4 <= b.length ? (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3] : 0;
int be64(Uint8List b, int o) => o >= 0 && o + 8 <= b.length ? be32(b, o) * 0x100000000 + be32(b, o + 4) : 0;

/// Plain ASCII text from [b], e.g. a 4-letter box type. Odd bytes become '?'.
String ascii(Uint8List b, int o, int n) {
  if (o < 0 || o + n > b.length) return '';
  final out = StringBuffer();
  for (var i = o; i < o + n; i++) {
    final c = b[i];
    out.writeCharCode(c >= 32 && c < 127 ? c : 63);
  }
  return out.toString();
}

/// True if every byte in [b] is the same (an empty or wiped block).
bool allSame(Uint8List b) {
  if (b.isEmpty) return true;
  final first = b[0];
  for (var i = 1; i < b.length; i++) {
    if (b[i] != first) return false;
  }
  return true;
}

bool sameBytes(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// "61.4 GB" (1000-based, like the labels on cards and drives).
String formatBytes(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var v = bytes.toDouble();
  var u = 0;
  while (v >= 1000 && u < units.length - 1) {
    v /= 1000;
    u++;
  }
  final s = u == 0 || v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
  return '$s ${units[u]}';
}
