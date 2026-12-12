import 'dart:math';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../services/bytes.dart';
import '../services/found.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'shared.dart';

List<String> _steps(Goal g) => g == Goal.find ? const ['Read', 'Look', 'Save'] : const ['Read', 'Check'];

/// Making the one copy of the card.
class ReadingScreen extends StatelessWidget {
  const ReadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    final size = state.card?.size ?? 1;
    final frac = (state.readDone / max(1, size)).clamp(0.0, 1.0);
    final checking = state.readPhase != 'Reading the card';
    final secs = state.readStarted == null ? 0.0 : DateTime.now().difference(state.readStarted!).inMilliseconds / 1000;
    final speed = secs > 1 ? state.readDone / 1e6 / secs : 0.0;
    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading(
          label: 'READING THE CARD · ONLY READING',
          title: checking ? 'Checking what we read…' : 'Reading the card…',
          sub: checking ? 'Nearly there.' : '${timeLeft(state.readDone, size, state.readStarted)}. Leave the card in.',
          size: 68,
        ),
        const SizedBox(height: 26),
        Align(alignment: Alignment.centerLeft, child: StepPills(labels: _steps(state.goal), active: checking && state.goal == Goal.health ? 1 : 0)),
        const SizedBox(height: 22),
        ShimmerBar(fraction: checking ? 1 : frac, color: c.accent, height: 26),
        const SizedBox(height: 22),
        Row(children: [
          Expanded(child: StatBox(big: '${speed.toStringAsFixed(0)} MB/s', small: 'reading now')),
          const SizedBox(width: 12),
          Expanded(child: StatBox(big: formatBytes(state.readDone), small: 'of ${formatBytes(size)} read')),
          const SizedBox(width: 12),
          Expanded(
            child: StatBox(
              big: state.readBad == 0 ? '0' : formatBytes(state.readBad),
              small: state.readBad == 0 ? 'bad areas so far' : 'couldn’t be read',
              color: state.readBad == 0 ? c.success : c.danger,
            ),
          ),
        ]),
        const Spacer(),
        Text('${(state.card?.name ?? 'SD CARD').toUpperCase()} · ${formatBytes(size)}', style: mono(13, c.muted)),
      ]),
      right: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const MonoLabel('While you wait'),
        const SizedBox(height: 12),
        const InfoCard(
          icon: Icons.shield_outlined,
          title: 'The card isn’t touched',
          text: 'We’re only reading it. If a part won’t read, we note it and carry on, so you still get everything else.',
        ),
        const SizedBox(height: 12),
        const InfoCard(
          icon: Icons.content_copy_rounded,
          title: 'One careful copy',
          text: 'Everything after this works from the copy, so the card is only read once.',
        ),
        const Spacer(),
        ChunkyButton(label: 'Stop', height: 54, onPressed: checking ? null : state.stopReading),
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
    final recent = state.found.reversed.take(4).toList();
    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading(
          label: 'FIND LOST FOOTAGE · ONLY READING THE COPY',
          title: 'Looking for your footage…',
          sub: 'Searching every part of the card. Things turn up here as we find them.',
          size: 64,
        ),
        const SizedBox(height: 22),
        Align(alignment: Alignment.centerLeft, child: StepPills(labels: _steps(Goal.find), active: 1)),
        const SizedBox(height: 22),
        ShimmerBar(fraction: state.lookProgress, color: c.accent, height: 26),
        const SizedBox(height: 18),
        Row(children: [
          for (final (i, t) in MediaType.values.indexed) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(
              child: StatBox(
                icon: _icon(t),
                big: '${state.countOf(t)}',
                small: t == MediaType.video ? 'videos' : (t == MediaType.photo ? 'photos' : 'sound files'),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 16),
        if (recent.isNotEmpty)
          InkBox(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 4),
            child: Column(children: [for (final f in recent) _FoundLine(file: f)]),
          ),
      ]),
      right: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const MonoLabel('How it works'),
        const SizedBox(height: 12),
        const InfoCard(
          icon: Icons.list_alt_rounded,
          title: 'Files the card remembers',
          text: 'Deleted files still on the card’s list come back with their real names.',
        ),
        const SizedBox(height: 12),
        const InfoCard(
          icon: Icons.manage_search_rounded,
          title: 'Files it forgot',
          text: 'We also search every free part of the card for the start of a video, photo or sound file. These are called “Found 0001” and so on.',
        ),
        const Spacer(),
        ChunkyButton(label: 'Stop and keep what’s found', height: 54, onPressed: state.stopLooking),
      ]),
    );
  }
}

IconData _icon(MediaType t) => switch (t) {
      MediaType.video => Icons.movie_outlined,
      MediaType.photo => Icons.photo_outlined,
      MediaType.audio => Icons.graphic_eq_rounded,
    };

IconData iconFor(MediaType t) => _icon(t);

class _FoundLine extends StatelessWidget {
  const _FoundLine({required this.file});
  final FoundFile file;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.lineSoft))),
      child: Row(children: [
        Icon(_icon(file.type), size: 18, color: c.muted),
        const SizedBox(width: 12),
        Expanded(child: Text(file.name, overflow: TextOverflow.ellipsis, style: mono(14, c.ink))),
        Text(file.sizeLabel, style: body(13, c.muted)),
        const SizedBox(width: 12),
        StateTag(file: file),
      ]),
    );
  }
}

/// WHOLE / PART / UNFINISHED.
class StateTag extends StatelessWidget {
  const StateTag({super.key, required this.file});
  final FoundFile file;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return switch (file.state) {
      FoundState.whole => Tag('WHOLE', bg: c.successSoft, fg: c.successInk),
      FoundState.part => Tag('PART', bg: c.warnBg, fg: c.warnInk),
      FoundState.unfinished => Tag('UNFINISHED', bg: c.warnBg, fg: c.warnInk),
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
    final files = state.selected;
    final frac = state.saveTotal == 0 ? 0.0 : (state.saveDone / state.saveTotal).clamp(0.0, 1.0);
    final current = state.saving;
    final index = current == null ? 0 : files.indexOf(current) + 1;
    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading(
          label: 'SAVING · ${state.code}',
          title: 'Saving your footage…',
          sub: 'Each file is saved, then read back to check it matches. Leave the drive in.',
          size: 68,
        ),
        const SizedBox(height: 24),
        Align(alignment: Alignment.centerLeft, child: StepPills(labels: _steps(Goal.find), active: 2)),
        const SizedBox(height: 22),
        ShimmerBar(fraction: frac, color: c.accent, height: 26),
        const SizedBox(height: 22),
        Row(children: [
          Expanded(child: StatBox(big: '$index of ${files.length}', small: 'files')),
          const SizedBox(width: 12),
          Expanded(child: StatBox(big: formatBytes(state.saveDone ~/ 2), small: 'of ${formatBytes(state.saveTotal ~/ 2)}')),
        ]),
        const SizedBox(height: 16),
        if (current != null)
          InkBox(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            child: Row(children: [
              PulseDot(color: c.accent),
              const SizedBox(width: 12),
              Expanded(child: Text(current.name, overflow: TextOverflow.ellipsis, style: mono(14, c.ink))),
            ]),
          ),
      ]),
      right: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const MonoLabel('While you wait'),
        const SizedBox(height: 12),
        const InfoCard(
          icon: Icons.verified_outlined,
          title: 'Every copy checked',
          text: 'Each saved file is read back and compared with the card copy, byte for byte.',
        ),
        const Spacer(),
        ChunkyButton(label: 'Stop', height: 54, onPressed: state.stopSaving),
      ]),
    );
  }
}
