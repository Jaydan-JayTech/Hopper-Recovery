import 'dart:math';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../services/bytes.dart';
import '../services/found.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'shared.dart';

List<String> _pills(Goal g) =>
    g == Goal.find ? const ['Read', 'Look', 'Save'] : const ['Read', 'Check'];

/// Pro's big countdown line: "12:40  left · reading · 87 MB/s".
class _BigClock extends StatelessWidget {
  const _BigClock({required this.time, required this.text});
  final String time;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final compact = isCompact(context);
    return Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(time,
              style: display(compact ? 68 : 92, c.ink, height: 1).copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()])),
          const SizedBox(width: 14),
          Flexible(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: body(17, c.soft))),
        ]);
  }
}

/// Making the one copy of the card.
class ReadingScreen extends StatelessWidget {
  const ReadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    final compact = isCompact(context);
    final size = state.card?.size ?? 1;
    final frac = (state.readDone / max(1, size)).clamp(0.0, 1.0);
    final checking = state.readPhase != 'Reading the card';
    final secs = state.readStarted == null
        ? 0.0
        : DateTime.now().difference(state.readStarted!).inMilliseconds / 1000;
    final speed = secs > 1 ? state.readDone / 1e6 / secs : 0.0;
    final gap = SizedBox(height: compact ? 14 : 22);
    final stats = Row(children: [
      Expanded(
          child: StatBox(
              big: formatBytes(state.readDone),
              small: 'of ${formatBytes(size)} read')),
      const SizedBox(width: 12),
      Expanded(
          child: StatBox(
              big: '${speed.toStringAsFixed(0)} MB/s', small: 'reading now')),
      const SizedBox(width: 12),
      Expanded(
        child: StatBox(
          big: state.readBad == 0 ? '0' : formatBytes(state.readBad),
          small: state.readBad == 0 ? 'bad areas so far' : 'couldn’t be read',
          color: state.readBad == 0 ? c.success : c.danger,
        ),
      ),
    ]);
    final stop = ChunkyButton(
        label: 'Stop',
        height: c.pro ? 42 : 54,
        onPressed: checking ? null : state.stopReading);

    final Widget left;
    if (c.pro) {
      left = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SmallLabel(state.stepLabel(checking
            ? 'Checking what we read'
            : 'Reading the card · only reading')),
        const SizedBox(height: 6),
        _BigClock(
          time: checking
              ? '00:00'
              : clockLeft(state.readDone, size, state.readStarted),
          text: checking
              ? 'nearly there'
              : 'left · reading · ${speed.toStringAsFixed(0)} MB/s',
        ),
        gap,
        ShimmerBar(fraction: checking ? 1 : frac, color: c.accent, height: 12),
        gap,
        stats,
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          decoration: BoxDecoration(
              color: c.panel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.line)),
          child: Text(
              'We make one careful copy of the whole card. If a part won’t read, we note it and carry on, so you still get everything else.',
              style: body(14, c.soft, height: 1.5)),
        ),
        const Spacer(),
        ActionBar(children: [
          Expanded(
              child: Text('The card is only read once. Leave it in.',
                  style: body(13, c.muted))),
          stop,
        ]),
      ]);
    } else {
      left = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading(
          label: 'Reading the card · only reading',
          title: checking ? 'Checking what we read…' : 'Reading the card…',
          sub: checking
              ? 'Nearly there.'
              : '${timeLeft(state.readDone, size, state.readStarted)}. Leave the card in.',
          size: 68,
        ),
        SizedBox(height: compact ? 18 : 26),
        Align(
            alignment: Alignment.centerLeft,
            child: StepPills(
                labels: _pills(state.goal),
                active: checking && state.goal == Goal.health ? 1 : 0)),
        ShimmerBar(fraction: checking ? 1 : frac, color: c.accent, height: 26),
        gap,
        stats,
        const Spacer(),
        Text(
            '${(state.card?.name ?? 'SD card').toUpperCase()} · ${formatBytes(size)}',
            style: mono(13, c.muted)),
      ]);
    }

    return RoomPage(
      left: left,
      right: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (c.pro) ...[
          const SmallLabel('Code'),
          const SizedBox(height: 4),
          Text(state.code,
              style: display(28, c.accent, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
              'Found footage is saved with this code, so Hopper’s Find my footage can find it.',
              style: body(13, c.soft, height: 1.5)),
          const SizedBox(height: 10),
          KeyValues([
            (
              'Doing',
              state.goal == Goal.find ? 'Find lost footage' : 'Health check'
            ),
            ('Card', '${state.card?.name ?? 'SD card'} · ${formatBytes(size)}'),
            ('Card copy', formatBytes(size)),
          ]),
          const Spacer(),
          const WarnBox(
              child: Text(
                  'Leave the card in until Hopper Recovery says it’s done.')),
        ] else ...[
          const SmallLabel('While you wait'),
          const SizedBox(height: 12),
          const InfoCard(
            icon: Icons.shield_outlined,
            title: 'The card isn’t touched',
            text:
                'We’re only reading it. If a part won’t read, we note it and carry on, so you still get everything else.',
          ),
          const SizedBox(height: 12),
          const InfoCard(
            icon: Icons.content_copy_rounded,
            title: 'One careful copy',
            text:
                'Everything after this works from the copy, so the card is only read once.',
          ),
          const Spacer(),
          stop,
        ],
      ]),
    );
  }
}

/// Searching the copy for lost files.
class LookingScreen extends StatelessWidget {
  const LookingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    final compact = isCompact(context);
    final recent = state.found.reversed.take(compact ? 2 : 4).toList();
    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading(
          label: c.pro
              ? state.stepLabel('Looking · only reading the copy')
              : 'Find lost footage · only reading the copy',
          title: 'Looking for your footage…',
          sub:
              'Searching every part of the card. Things turn up here as we find them.',
          size: 64,
        ),
        SizedBox(height: compact ? 14 : 22),
        Align(
            alignment: Alignment.centerLeft,
            child: StepPills(labels: _pills(Goal.find), active: 1)),
        ShimmerBar(
            fraction: state.lookProgress,
            color: c.accent,
            height: c.pro ? 12 : 26),
        SizedBox(height: compact ? 14 : 18),
        Row(children: [
          for (final (i, t) in MediaType.values.indexed) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(
              child: StatBox(
                icon: iconFor(t),
                big: '${state.countOf(t)}',
                small: t == MediaType.video
                    ? 'videos'
                    : (t == MediaType.photo ? 'photos' : 'sound files'),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 14),
        if (recent.isNotEmpty)
          InkBox(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 4),
            radius: c.pro ? 12 : 12,
            child:
                Column(children: [for (final f in recent) _FoundLine(file: f)]),
          ),
        const Spacer(),
        if (c.pro)
          ActionBar(children: [
            const Spacer(),
            ChunkyButton(
                label: 'Stop and keep what’s found',
                height: 42,
                onPressed: state.stopLooking)
          ]),
      ]),
      right: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SmallLabel('How it works'),
        const SizedBox(height: 12),
        const InfoCard(
          icon: Icons.list_alt_rounded,
          title: 'Files the card remembers',
          text:
              'Deleted files still on the card’s list come back with their real names.',
        ),
        const SizedBox(height: 12),
        const InfoCard(
          icon: Icons.manage_search_rounded,
          title: 'Files it forgot',
          text:
              'We also search every free part of the card for the start of a video, photo or sound file. These are called “Found 0001” and so on.',
        ),
        const Spacer(),
        if (!c.pro)
          ChunkyButton(
              label: 'Stop and keep what’s found',
              height: 54,
              onPressed: state.stopLooking),
      ]),
    );
  }
}

IconData iconFor(MediaType t) => switch (t) {
      MediaType.video => Icons.movie_outlined,
      MediaType.photo => Icons.photo_outlined,
      MediaType.audio => Icons.graphic_eq_rounded,
    };

class _FoundLine extends StatelessWidget {
  const _FoundLine({required this.file});
  final FoundFile file;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
          border:
              Border(bottom: BorderSide(color: c.pro ? c.line : c.lineSoft))),
      child: Row(children: [
        Icon(iconFor(file.type), size: 18, color: c.muted),
        const SizedBox(width: 12),
        Expanded(
            child: Text(file.name,
                overflow: TextOverflow.ellipsis, style: mono(14, c.ink))),
        Text(file.sizeLabel, style: body(13, c.muted)),
        const SizedBox(width: 12),
        StateTag(file: file),
      ]),
    );
  }
}

/// WHOLE / PART / UNFINISHED (Pro: Whole / Part / Unfinished).
class StateTag extends StatelessWidget {
  const StateTag({super.key, required this.file});
  final FoundFile file;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    String t(String s) => c.pro ? '${s[0]}${s.substring(1).toLowerCase()}' : s;
    return switch (file.state) {
      FoundState.whole => Tag(t('WHOLE'), bg: c.successSoft, fg: c.successInk),
      FoundState.part => Tag(t('PART'), bg: c.warnBg, fg: c.warnInk),
      FoundState.unfinished =>
        Tag(t('UNFINISHED'), bg: c.warnBg, fg: c.warnInk),
    };
  }
}

/// Saving the picked files and checking each one.
class SavingScreen extends StatelessWidget {
  const SavingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    final compact = isCompact(context);
    final files = state.selected;
    final frac = state.saveTotal == 0
        ? 0.0
        : (state.saveDone / state.saveTotal).clamp(0.0, 1.0);
    final current = state.saving;
    final index = current == null ? 0 : files.indexOf(current) + 1;
    final stop = ChunkyButton(
        label: 'Stop', height: c.pro ? 42 : 54, onPressed: state.stopSaving);
    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading(
          label: c.pro
              ? state.stepLabel('Saving · ${state.code}')
              : 'Saving · ${state.code}',
          title: 'Saving your footage…',
          sub:
              'Each file is saved, then read back to check it matches. Leave the drive in.',
          size: 68,
        ),
        SizedBox(height: compact ? 16 : 24),
        Align(
            alignment: Alignment.centerLeft,
            child: StepPills(labels: _pills(Goal.find), active: 2)),
        ShimmerBar(fraction: frac, color: c.accent, height: c.pro ? 12 : 26),
        SizedBox(height: compact ? 14 : 22),
        Row(children: [
          Expanded(
              child: StatBox(big: '$index of ${files.length}', small: 'files')),
          const SizedBox(width: 12),
          Expanded(
              child: StatBox(
                  big: formatBytes(state.saveDone ~/ 2),
                  small: 'of ${formatBytes(state.saveTotal ~/ 2)}')),
        ]),
        const SizedBox(height: 14),
        if (current != null)
          InkBox(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            child: Row(children: [
              PulseDot(color: c.accent),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(current.name,
                      overflow: TextOverflow.ellipsis, style: mono(14, c.ink))),
            ]),
          ),
        const Spacer(),
        if (c.pro)
          ActionBar(children: [
            Expanded(
                child: Text('Every copy is checked before it counts as saved.',
                    style: body(13, c.muted))),
            stop
          ]),
      ]),
      right: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SmallLabel('While you wait'),
        const SizedBox(height: 12),
        const InfoCard(
          icon: Icons.verified_outlined,
          title: 'Every copy checked',
          text:
              'Each saved file is read back and compared with the card copy, byte for byte.',
        ),
        const Spacer(),
        if (!c.pro) stop,
      ]),
    );
  }
}
