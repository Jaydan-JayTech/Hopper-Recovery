import 'package:flutter/material.dart';

import '../app_state.dart';
import '../services/bytes.dart';
import '../services/cards.dart';
import '../services/platform.dart';
import '../services/saver.dart';
import '../services/updater.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'shared.dart';

const _noWrites =
    'We read it, we never change it. The footage on it stays as it is.';

String get _formatTip => onWindows
    ? '**If Windows asks “Do you want to format it?”, press Cancel.** Formatting makes footage much harder to get back. Tip: slide the card’s lock switch down to LOCK before putting it in.'
    : '**If the Mac says the disk isn’t readable, press Ignore.** Never Initialize. Tip: slide the card’s lock switch down to LOCK before putting it in.';

/// Classic's "Put the card in." (Pro shows [ProStartScreen] instead.)
class WaitingScreen extends StatelessWidget {
  const WaitingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    final compact = isCompact(context);
    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Heading(
          label: 'Hopper Recovery · SD card help',
          title: 'Put the card in.',
          sub:
              'Hopper Recovery checks the card and finds footage that’s been deleted or lost. It only ever reads the card.',
          size: 72,
        ),
        SizedBox(height: compact ? 18 : 28),
        Expanded(
          child: CustomPaint(
            painter: _DashedBox(color: c.line, radius: 22),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.sd_card_outlined,
                    size: compact ? 48 : 64, color: c.ink),
                SizedBox(height: compact ? 10 : 14),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  PulseDot(color: c.accent),
                  const SizedBox(width: 8),
                  Text(
                      state.cardStillIn
                          ? 'Take the last card out…'
                          : 'Waiting for a card…',
                      style: body(20, c.ink, weight: FontWeight.w700)),
                ]),
                const SizedBox(height: 8),
                Text(
                    'Cards up to 512 GB. If it has a lock switch, slide it down to LOCK first.',
                    style: body(14, c.muted)),
              ]),
            ),
          ),
        ),
        SizedBox(height: compact ? 14 : 20),
        const WarnBox(
          child: Said(
              '**Lost something?** Stop filming on that card now and don’t format it. Every new clip can write over what we’re trying to get back.'),
        ),
      ]),
      right: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SmallLabel('The rules'),
        const SizedBox(height: 12),
        const InfoCard(
            icon: Icons.shield_outlined,
            title: 'Nothing is written to the card',
            text: _noWrites),
        const SizedBox(height: 12),
        const InfoCard(
            icon: Icons.save_alt_rounded,
            title: 'Copies go somewhere else',
            text:
                'Found footage goes to this computer or a drive you pick, never back onto the card.'),
        const SizedBox(height: 12),
        const InfoCard(
            icon: Icons.cloud_off_rounded,
            title: 'Nothing leaves this computer',
            text: 'No uploads, no names, no logins.'),
        const Spacer(),
        if (state.showWhatsNewNote)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Cards.openFolder(state.releasePageUrl),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                  color: c.successSoft,
                  borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Icon(Icons.auto_awesome_outlined,
                    size: 18, color: c.successInk),
                const SizedBox(width: 10),
                Expanded(
                    child: Text('Updated to $appVersion · What’s new',
                        style:
                            body(14, c.successInk, weight: FontWeight.w600))),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _DashedBox extends CustomPainter {
  _DashedBox({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    final path = Path()
      ..addRRect(
          RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 10), paint);
        d += 18;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBox old) => old.color != color;
}

/// "What do you need?" once a card is in.
class CardScreen extends StatelessWidget {
  const CardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    final compact = isCompact(context);
    final card = state.card;
    if (card == null) return const SizedBox.shrink();
    if (card.tooBig) return _TooBig(card: card);
    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading(
          label: c.pro ? state.stepLabel() : 'Card found · ${card.name}',
          title: 'What do you need?',
          sub: '${card.name} · ${card.sizeLabel}, in the ${card.bus}.',
          size: 68,
        ),
        SizedBox(height: compact ? 20 : 28),
        SizedBox(
          height: c.pro ? (compact ? 200 : 230) : (compact ? 196 : 236),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: PopIn(
                child: ChoiceCard(
                  primary: true,
                  icon: Icons.search_rounded,
                  title: 'Find lost footage',
                  text:
                      'Deleted clips, a card that says it’s empty, or files that won’t open.',
                  tag: 'Also checks the card’s health',
                  onTap: () => state.choose(Goal.find),
                ),
              ),
            ),
            SizedBox(width: c.pro ? 16 : 20),
            Expanded(
              child: PopIn(
                delay: const Duration(milliseconds: 60),
                child: ChoiceCard(
                  icon: Icons.speed_rounded,
                  title: 'Check the card’s health',
                  text: 'Is it slow, damaged or fake? A plain-English check.',
                  tag: 'Only reads the card',
                  onTap: () => state.choose(Goal.health),
                ),
              ),
            ),
          ]),
        ),
        if (state.cards.length > 1) ...[
          SizedBox(height: compact ? 14 : 20),
          Text('More than one card is in. Which one?',
              style: body(14, c.muted, weight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final other in state.cards)
              ChunkyButton(
                label: '${other.name} · ${other.sizeLabel}',
                height: 40,
                kind: other.key == card.key
                    ? ButtonStyleKind.dark
                    : ButtonStyleKind.secondary,
                onPressed: () => state.pickCard(other),
              ),
          ]),
        ],
        const Spacer(),
        if (!card.locked) WarnBox(child: Said(_formatTip)),
      ]),
      right: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SmallLabel(c.pro ? 'This card' : 'About this card'),
        const SizedBox(height: 12),
        if (c.pro) ...[
          Text(card.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: display(20, c.ink)),
          const SizedBox(height: 8),
          KeyValues([
            ('Size', card.sizeLabel),
            ('Reader', card.bus),
            ('Lock switch', card.locked ? 'Locked ✓' : 'Not locked')
          ]),
        ] else
          InkBox(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
            child: KeyValues([
              ('Size', card.sizeLabel),
              ('Reader', card.bus),
              ('Lock switch', card.locked ? 'Locked ✓' : 'Not locked')
            ]),
          ),
        const SizedBox(height: 12),
        Container(
          padding: c.pro ? EdgeInsets.zero : const EdgeInsets.all(14),
          decoration: c.pro
              ? null
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.line, width: 2)),
          child: Said(
              '**Nothing is moved:** Hopper Recovery makes one copy of the whole card, then works from that copy.',
              size: c.pro ? 13 : 14,
              color: c.soft),
        ),
        const Spacer(),
        if (c.pro)
          Text('Nothing is written to the card. Nothing is uploaded.',
              style: body(12, c.muted)),
      ]),
    );
  }
}

class _TooBig extends StatelessWidget {
  const _TooBig({required this.card});
  final CardInfo card;

  @override
  Widget build(BuildContext context) {
    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading(
          label: 'Card found · ${card.sizeLabel}',
          title: 'This card is too big.',
          sub:
              'Hopper Recovery only works with cards up to 512 GB. This one is ${card.sizeLabel}, so it won’t be touched.',
        ),
        const Spacer(),
      ]),
      right: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InfoCard(
                icon: Icons.info_outline_rounded,
                title: 'Is it a drive, not a card?',
                text:
                    'External drives and SSDs aren’t for Hopper Recovery. Take it out to go back to the start.'),
          ]),
    );
  }
}

/// Pick where the card copy and the found footage go.
class WhereToScreen extends StatelessWidget {
  const WhereToScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    final compact = isCompact(context);
    final card = state.card;
    if (card == null) return const SizedBox.shrink();
    final ok = state.destProblem == null &&
        !state.checkingDest &&
        state.destination.isNotEmpty;
    final find = state.goal == Goal.find;
    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading(
          label: c.pro
              ? state.stepLabel()
              : (find
                  ? 'Find lost footage · step 1 of 3'
                  : 'Health check · step 1 of 2'),
          title: 'Where should the copies go?',
          sub: 'First we make one copy of the whole card (${card.sizeLabel}). '
              '${find ? 'Found footage is saved next to it.' : 'The health check reads that copy.'}',
        ),
        SizedBox(height: compact ? 18 : 28),
        InkBox(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          shadow: ok && !c.pro ? c.accent : null,
          borderColor: ok && c.pro ? c.accent : null,
          radius: c.pro ? 14 : 12,
          child: Row(children: [
            Icon(Icons.folder_outlined, size: 30, color: c.ink),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        state.destination.isEmpty
                            ? 'No folder picked yet'
                            : state.destination,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: mono(15, c.ink, weight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(
                      state.checkingDest
                          ? 'Checking…'
                          : state.destFree == null
                              ? 'A “Recovered” folder is made inside it.'
                              : '${formatBytes(state.destFree!)} free · a “Recovered” folder is made inside it.',
                      style: body(14, c.muted),
                    ),
                  ]),
            ),
            const SizedBox(width: 14),
            ChunkyButton(
                label: state.destination.isEmpty ? 'Pick a folder' : 'Change',
                height: c.pro ? 40 : 46,
                onPressed: state.chooseFolder),
          ]),
        ),
        if (state.destProblem != null) ...[
          const SizedBox(height: 14),
          WarnBox(child: Text(state.destProblem!)),
        ],
        const SizedBox(height: 14),
        Text(
            'Needs about ${formatBytes(spaceToRead(card.size))} free. Use the footage drive or a big SSD. Never the card itself.',
            style: body(14, c.muted)),
        const Spacer(),
        ActionBar(children: [
          ChunkyButton(
            label: 'Start reading the card',
            kind: ButtonStyleKind.primary,
            icon: Icons.arrow_forward_rounded,
            trailingIcon: true,
            height: c.pro ? 44 : (compact ? 64 : 76),
            fontSize: c.pro ? 15 : (compact ? 21 : 24),
            onPressed: ok ? state.startReading : null,
          ),
          const Spacer(),
          ChunkyButton(
              label: 'Back',
              height: c.pro ? 44 : 54,
              onPressed: state.backToCard),
        ]),
      ]),
      right: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SmallLabel('What happens next'),
        const SizedBox(height: 12),
        InfoCard(
          icon: Icons.lock_outline_rounded,
          title: onWindows ? 'Windows asks once' : 'Your Mac asks once',
          text: onWindows
              ? 'Reading a card directly needs an admin. Say Yes when Windows asks.'
              : 'Reading a card directly needs an admin password. It only lets Hopper Recovery read this card.',
        ),
        const SizedBox(height: 12),
        const InfoCard(
            icon: Icons.content_copy_rounded,
            title: 'The card is read once',
            text:
                'One careful copy, so a failing card isn’t worn out. Everything else works from the copy.'),
        if (!compact) ...[
          const SizedBox(height: 12),
          const InfoCard(
              icon: Icons.shield_outlined,
              title: 'Nothing is written to the card',
              text: _noWrites),
        ],
      ]),
    );
  }
}

/// Something went wrong. Plain English, and a way back.
class ProblemScreen extends StatelessWidget {
  const ProblemScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading(
            label: 'Something went wrong',
            title: state.problemTitle,
            sub: state.problemText),
        const SizedBox(height: 22),
        const WarnBox(
            child: Said(
                '**Don’t format the card.** Your footage may still be on it. Try again, or try another card reader.')),
        const Spacer(),
        ActionBar(children: [
          ChunkyButton(
            label: 'OK',
            kind: ButtonStyleKind.primary,
            height: c.pro ? 44 : 64,
            fontSize: c.pro ? 15 : 22,
            onPressed: state.leaveProblem,
          ),
        ]),
      ]),
      right: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SmallLabel('Things to try'),
        const SizedBox(height: 12),
        PopIn(
          child: InkBox(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, t) in const [
                    'Take the card out and put it back in, all the way.',
                    'Try the other card reader.',
                    'Check there’s space on the drive you picked.',
                  ].indexed) ...[
                    if (i > 0) const SizedBox(height: 12),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Num(i + 1),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Text(t,
                                  style: body(c.pro ? 14 : 15, c.ink,
                                      height: 1.4))),
                        ]),
                  ],
                ]),
          ),
        ),
      ]),
    );
  }
}

class _Num extends StatelessWidget {
  const _Num(this.n);
  final int n;
  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: c.pro ? c.lineSoft : c.ink, shape: BoxShape.circle),
      child: Text('$n', style: display(14, c.pro ? c.ink : c.inkOnInk)),
    );
  }
}
