import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hopper_recovery/services/bytes.dart';
import 'package:hopper_recovery/services/carver.dart';
import 'package:hopper_recovery/services/found.dart';
import 'package:hopper_recovery/services/names.dart';

/// A tiny JPEG-shaped file: SOI, one APP0 segment, SOS, two bytes of data, EOI.
List<int> fakeJpeg() => [
      0xFF, 0xD8, // SOI
      0xFF, 0xE0, 0x00, 0x04, 0x00, 0x00, // APP0, length 4
      0xFF, 0xDA, 0x00, 0x02, // SOS, length 2
      0x12, 0xFF, 0x00, 0x34, // picture data (FF00 is not a marker)
      0xFF, 0xD9, // EOI
    ];

void main() {
  test('safe file names', () {
    expect(safeFileName('C0001.MP4'), 'C0001.MP4');
    expect(safeFileName('../../evil.mp4'), '_.._evil.mp4');
    expect(safeFileName('a<b>c.jpg'), 'a_b_c.jpg');
    expect(safeFileName('CON.mp4'), '_CON.mp4');
    expect(safeFileName('   '), 'Found file');
    expect(safeFileName('name. '), 'name');
    expect(safeFileName('x' * 300).length, 120);
  });

  test('recovered folder matches Hopper’s shoot folder pattern', () {
    final hopper = RegExp(r'^(?:Day \d+ - )?(\d{4})-(\d{2})-(\d{2}) ([A-Z]+-[A-Z]+-\d{2})(?: - (.*))?$');
    final code = newCode();
    expect(RegExp(r'^[A-Z]+-[A-Z]+-\d{2}$').hasMatch(code), isTrue);
    expect(hopper.hasMatch(recoveredFolderName(DateTime(2026, 12, 12), code)), isTrue);
  });

  test('media types from names', () {
    expect(mediaTypeOf('C0001.MP4'), MediaType.video);
    expect(mediaTypeOf('DSC0001.ARW'), MediaType.photo);
    expect(mediaTypeOf('ZOOM0001.WAV'), MediaType.audio);
    expect(mediaTypeOf('C0001M01.XML'), isNull);
  });

  test('bytes helpers', () {
    final b = Uint8List.fromList([0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08]);
    expect(u16(b, 0), 0x0201);
    expect(u32(b, 0), 0x04030201);
    expect(be32(b, 0), 0x01020304);
    expect(u32(b, 6), 0); // runs off the end: 0, not a crash
    expect(formatBytes(61400000000), '61.4 GB');
  });

  test('JPEG length', () async {
    final bytes = Uint8List.fromList([...fakeJpeg(), 0xAA, 0xBB]);
    expect(await jpegLength(MemorySource(bytes), 0), fakeJpeg().length);
  });

  test('WAV length', () async {
    final b = Uint8List(100);
    b.setAll(0, 'RIFF'.codeUnits);
    b.setAll(4, [52, 0, 0, 0]); // 52 + 8 = 60
    b.setAll(8, 'WAVE'.codeUnits);
    expect(await wavLength(MemorySource(b), 0), 60);
  });

  test('MP4 boxes', () async {
    final b = Uint8List(200);
    // ftyp (24 bytes), mdat (100 bytes), moov (16 bytes), then junk.
    b.setAll(0, [0, 0, 0, 24, ...'ftyp'.codeUnits, ...'XAVC'.codeUnits]);
    b.setAll(24, [0, 0, 0, 100, ...'mdat'.codeUnits]);
    b.setAll(124, [0, 0, 0, 16, ...'moov'.codeUnits]);
    b.setAll(140, [0xDE, 0xAD, 0xBE, 0xEF, 0xDE, 0xAD, 0xBE, 0xEF]);
    final r = await bmffLength(MemorySource(b), 0);
    expect(r, isNotNull);
    final (len, moov, mdat) = r!;
    expect(len, 140);
    expect(moov, isTrue);
    expect(mdat, isTrue);
  });
}
