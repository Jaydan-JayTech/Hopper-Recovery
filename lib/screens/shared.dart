import 'package:flutter/material.dart';

import '../services/health.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';

/// A room-style screen: big left column, 360 px right column, 56 px sides.
class RoomPage extends StatelessWidget {
  const RoomPage({super.key, required this.left, this.right, this.rightWidth = 360});
  final Widget left;
  final Widget? right;
  final double rightWidth;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(56, 40, 56, 32),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: FadeSlideIn(child: left)),
        if (right != null) ...[
          const SizedBox(width: 40),
          SizedBox(width: rightWidth, child: FadeSlideIn(delay: const Duration(milliseconds: 60), child: right!)),
        ],
      ]),
    );
  }
}

/// Mono label, big heading, sub-line.
class Heading extends StatelessWidget {
  const Heading({super.key, required this.label, required this.title, this.sub, this.size = 62});
  final String label;
  final String title;
  final String? sub;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      MonoLabel(label),
      const SizedBox(height: 8),
      Text(title, style: display(size, c.ink, height: 1.0)),
      if (sub != null) ...[
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Text(sub!, style: body(18, c.soft, height: 1.4)),
        ),
      ],
    ]);
  }
}

/// White card with a small orange-tinted icon square, a bold line and a note.
class InfoCard extends StatelessWidget {
  const InfoCard({super.key, required this.icon, required this.title, required this.text});
  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(color: c.panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.ink, width: 2)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 20, color: c.ink),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: body(16, c.ink, weight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(text, style: body(14, c.soft, height: 1.4)),
          ]),
        ),
      ]),
    );
  }
}

/// Yellow "wait / check this" box.
class WarnBox extends StatelessWidget {
  const WarnBox({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(color: c.warnBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.ink, width: 2)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.warning_amber_rounded, size: 22, color: c.warnInk),
        const SizedBox(width: 12),
        Expanded(child: DefaultTextStyle(style: body(15, c.warnInk, height: 1.45), child: child)),
      ]),
    );
  }
}

/// Rich text helper: plain text with **bold** parts.
class Said extends StatelessWidget {
  const Said(this.text, {super.key, this.size = 15, this.color});
  final String text;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final base = DefaultTextStyle.of(context).style.merge(body(size, color ?? DefaultTextStyle.of(context).style.color ?? c.ink, height: 1.45));
    final parts = text.split('**');
    return Text.rich(TextSpan(children: [
      for (var i = 0; i < parts.length; i++)
        TextSpan(text: parts[i], style: i.isOdd ? base.merge(body(size, base.color ?? c.ink, weight: FontWeight.w700)) : base),
    ]));
  }
}

/// One line of a result list: tick / warning / cross in a circle, title, note.
class ResultRow extends StatelessWidget {
  const ResultRow({super.key, required this.mark, required this.title, required this.text});
  final Mark mark;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final (IconData icon, Color fg, Color bg) = switch (mark) {
      Mark.ok => (Icons.check_rounded, c.success, c.successSoft),
      Mark.warn => (Icons.priority_high_rounded, c.warnInk, c.warnBg),
      Mark.bad => (Icons.close_rounded, c.danger, c.danger.withValues(alpha: 0.14)),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(color: c.panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.lineSoft, width: 2)),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: Icon(icon, size: 22, color: fg),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: body(17, c.ink, weight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(text, style: body(15, c.soft, height: 1.4)),
          ]),
        ),
      ]),
    );
  }
}

/// The rubber stamp: "SAFE TO USE", "DON’T USE THIS CARD".
class Stamp extends StatelessWidget {
  const Stamp({super.key, required this.text, required this.color, this.size = 38});
  final String text;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return StampIn(
      child: Transform.rotate(
        angle: -0.07,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: BoxDecoration(color: c.panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: color, width: 4)),
          child: Text(text, textAlign: TextAlign.center, style: display(size, color, height: 1.05)),
        ),
      ),
    );
  }
}

/// A small white box with a big number and a label under it.
class StatBox extends StatelessWidget {
  const StatBox({super.key, required this.big, required this.small, this.color, this.icon});
  final String big;
  final String small;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(color: c.panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.ink, width: 2)),
      child: Row(children: [
        if (icon != null) ...[Icon(icon, size: 28, color: c.ink), const SizedBox(width: 12)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(big, style: display(30, color ?? c.ink))),
            Text(small, style: body(13, c.muted)),
          ]),
        ),
      ]),
    );
  }
}

/// A big choice button (orange for the main one), as on the card screen.
class ChoiceCard extends StatefulWidget {
  const ChoiceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    required this.tag,
    required this.onTap,
    this.primary = false,
  });
  final IconData icon;
  final String title;
  final String text;
  final String tag;
  final VoidCallback onTap;
  final bool primary;

  @override
  State<ChoiceCard> createState() => _ChoiceCardState();
}

class _ChoiceCardState extends State<ChoiceCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final fg = widget.primary ? c.onAccent : c.ink;
    final shadowOn = widget.primary && !_down;
    return Semantics(
      button: true,
      label: widget.title,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: Motion.d(context, 80),
            transform: Matrix4.translationValues(_down ? 3 : 0, _down ? 3 : 0, 0),
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: widget.primary ? c.accent : c.panel,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: widget.primary ? c.onAccent : c.ink, width: 3),
              boxShadow: shadowOn ? [BoxShadow(color: c.shadow, offset: const Offset(5, 5))] : null,
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(widget.icon, size: 34, color: fg),
              const SizedBox(height: 12),
              Text(widget.title, style: display(30, fg)),
              const SizedBox(height: 8),
              Text(widget.text, style: body(16, fg, height: 1.4)),
              const Spacer(),
              Text(widget.tag, style: mono(11, fg, weight: FontWeight.w600, letterSpacing: 0.5)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "1 Read › 2 Look › 3 Save" step pills.
class StepPills extends StatelessWidget {
  const StepPills({super.key, required this.labels, required this.active});
  final List<String> labels;
  final int active;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final children = <Widget>[];
    for (var i = 0; i < labels.length; i++) {
      if (i > 0) {
        children.add(Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Icon(Icons.chevron_right, size: 18, color: c.muted),
        ));
      }
      final isDone = i < active;
      final isActive = i == active;
      children.add(Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isDone ? c.successSoft : (isActive ? c.ink : Colors.transparent),
          borderRadius: BorderRadius.circular(999),
          border: isDone || isActive ? null : Border.all(color: c.line, width: 2),
        ),
        child: Text(
          isDone ? '✓ ${labels[i]}' : '${i + 1} ${labels[i]}',
          style: body(14, isDone ? c.successInk : (isActive ? c.inkOnInk : c.soft), weight: FontWeight.w600),
        ),
      ));
    }
    return Row(mainAxisSize: MainAxisSize.min, children: children);
  }
}

String plural(int n, String one, String many) => n == 1 ? '$n $one' : '$n $many';

/// "About 4 minutes left" from how much is done and how long it's taken.
String timeLeft(int done, int total, DateTime? started) {
  if (started == null || done <= 0 || total <= 0) return 'Working out how long…';
  final secs = DateTime.now().difference(started).inMilliseconds / 1000;
  if (secs < 3) return 'Working out how long…';
  final left = (total - done) / (done / secs);
  if (left < 60) return 'Less than a minute left';
  final mins = (left / 60).round();
  if (mins < 90) return 'About ${plural(mins, 'minute', 'minutes')} left';
  return 'About ${(mins / 60).toStringAsFixed(1)} hours left';
}
