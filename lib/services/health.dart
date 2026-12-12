import 'dart:math';

import 'bytes.dart';
import 'card_reader.dart';
import 'fs.dart';

enum Mark { ok, warn, bad }

class HealthRow {
  HealthRow(this.mark, this.title, this.text);
  final Mark mark;
  final String title;
  final String text;
}

class HealthReport {
  HealthReport(this.rows);
  final List<HealthRow> rows;

  Mark get overall => rows.any((r) => r.mark == Mark.bad)
      ? Mark.bad
      : rows.any((r) => r.mark == Mark.warn)
          ? Mark.warn
          : Mark.ok;

  String get headline => switch (overall) {
        Mark.ok => 'This card is healthy.',
        Mark.warn => 'This card mostly looks OK.',
        Mark.bad => 'This card isn’t safe to film on.',
      };

  String get subline => switch (overall) {
        Mark.ok => 'Nothing to worry about. It’s fine to keep filming on it.',
        Mark.warn => 'Read the yellow line below. Save any footage you need first.',
        Mark.bad => 'Footage on it might still be fine. Get it off first, then stop using the card.',
      };

  String get stamp => switch (overall) {
        Mark.ok => 'SAFE TO USE',
        Mark.warn => 'CHECK\nTHIS CARD',
        Mark.bad => 'DON’T USE\nTHIS CARD',
      };
}

const _gib = 1024 * 1024 * 1024;

/// Works out the health check from the card copy. Nothing here touches the card.
Future<HealthReport> buildHealth({
  required int cardSize,
  required ReadResult read,
  required FsScan fs,
  required ByteSource src,
}) async {
  final rows = <HealthRow>[];

  // Read speed
  final mbps = read.mbPerSecond;
  rows.add(mbps >= 25
      ? HealthRow(Mark.ok, 'Read speed: ${mbps.toStringAsFixed(0)} MB/s',
          'How fast the card gave its footage back, in this card reader. (Recording speed isn’t tested.)')
      : HealthRow(Mark.warn, 'Read speed: ${mbps.toStringAsFixed(0)} MB/s',
          'Slow. It could be the card or the card reader. Try another reader to be sure.'));

  // Bad areas
  if (read.bad.isEmpty) {
    rows.add(HealthRow(Mark.ok, 'Bad areas: none', 'Every part of the card read without a problem.'));
  } else {
    final n = read.bad.length;
    rows.add(HealthRow(Mark.bad, 'Bad areas: $n found',
        '${formatBytes(read.badBytes)} couldn’t be read. Anything stored there can’t be saved.'));
  }

  // Real size (fake cards). Reading alone can't prove a card is genuine, so we
  // only ever say "no sign of a fake", never "not a fake".
  final fakeAt = _unreadableTail(read, cardSize) ?? await aliasedSize(src);
  if (fakeAt != null) {
    rows.add(HealthRow(Mark.bad, 'Real size: only about ${formatBytes(fakeAt)} works',
        'It says it’s ${formatBytes(cardSize)}. This looks like a fake card. Anything past ${formatBytes(fakeAt)} gets lost.'));
  } else {
    rows.add(HealthRow(Mark.ok, 'Real size: no sign of a fake',
        'It reads as ${formatBytes(cardSize)}. Only a full write test can be 100% sure, and that wipes the card, so it isn’t done here.'));
  }

  // File system
  final vol = fs.volume;
  if (vol == null) {
    rows.add(HealthRow(Mark.warn, 'File system: can’t find one',
        'The card’s list of files is missing or damaged. Once your footage is saved, format the card in the camera.'));
  } else if (vol.problems.isNotEmpty) {
    rows.add(HealthRow(Mark.warn, 'File system: ${vol.kind}, with problems',
        '${vol.problems.join(' ')} Once your footage is saved, format the card in the camera.'));
  } else {
    rows.add(HealthRow(Mark.ok, 'File system: ${vol.kind}, no problems', 'The card’s list of files reads properly.'));
  }
  return HealthReport(rows);
}

/// A fake card often can't be read at all past its real size. If the last
/// unreadable patch runs to the very end and is at least 5% of the card,
/// the start of it is about the real size.
int? _unreadableTail(ReadResult read, int cardSize) {
  if (read.bad.isEmpty) return null;
  final (start, len) = read.bad.last;
  if (start + len < cardSize) return null;
  if (len < cardSize * 0.05) return null;
  return start;
}

/// Other fakes "wrap round": past their real size, reads give back data from
/// the start again. Compares blocks that would match if the real size were
/// 1, 2, 4 … GB. Needs some footage on the card to tell; returns null if
/// there's no sign of it.
Future<int?> aliasedSize(ByteSource src) async {
  const block = 4096;
  for (var r = _gib; r < src.length; r *= 2) {
    var usable = 0;
    var same = 0;
    for (var k = 0; k < 24; k++) {
      final off = (r + (src.length - r) * k ~/ 24) & ~(block - 1);
      if (off + block > src.length) continue;
      final a = await src.read(off, block);
      if (allSame(a)) continue;
      final b = await src.read(off % r, block);
      usable++;
      if (sameBytes(a, b)) same++;
    }
    if (usable >= 6 && same >= max(6, (usable * 0.9).ceil())) return r;
  }
  return null;
}
