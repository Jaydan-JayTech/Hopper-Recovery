import 'package:flutter/material.dart';

import '../services/health.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';

/// Windows under 800 px tall (720p screens) get tighter spacing and smaller headings.
bool isCompact(BuildContext context) => MediaQuery.sizeOf(context).height < 800;

/// A step screen. Classic: big left column and a 360 px right column, 56 px sides.
/// Pro: the task in the middle and a details panel on the right (the steps
/// sidebar sits outside it, in the shell).
class RoomPage extends StatelessWidget {
  const RoomPage({super.key, required this.left, this.right});
  final Widget left;
  final Widget? right;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final compact = isCompact(context);
    if (c.pro) {
      return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Padding(
            padding: compact
                ? const EdgeInsets.fromLTRB(28, 20, 28, 16)
                : const EdgeInsets.fromLTRB(36, 28, 36, 24),
            child: FadeSlideIn(child: left),
          ),
        ),
        if (right != null)
          Container(
            width: 300,
            padding: compact
                ? const EdgeInsets.fromLTRB(20, 20, 20, 16)
                : const EdgeInsets.fromLTRB(22, 24, 22, 22),
            decoration: BoxDecoration(
                color: c.bg, border: Border(left: BorderSide(color: c.line))),
            child: FadeSlideIn(
                delay: const Duration(milliseconds: 60), child: right!),
          ),
      ]);
    }
    return Padding(
      padding: compact
          ? const EdgeInsets.fromLTRB(48, 24, 48, 20)
          : const EdgeInsets.fromLTRB(56, 40, 56, 32),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: FadeSlideIn(child: left)),
        if (right != null) ...[
          SizedBox(width: compact ? 32 : 40),
          SizedBox(
              width: compact ? 330 : 360,
              child: FadeSlideIn(
                  delay: const Duration(milliseconds: 60), child: right!)),
        ],
      ]),
    );
  }
}

/// A small label above things. Classic: UPPERCASE MONO. Pro: sentence case.
class SmallLabel extends StatelessWidget {
  const SmallLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    if (c.pro) {
      return Text(text, style: body(13, c.muted, weight: FontWeight.w600));
    }
    return MonoLabel(text);
  }
}

/// Label, heading, sub-line. [size] is the Classic size; Pro is calmer.
class Heading extends StatelessWidget {
  const Heading(
      {super.key,
      required this.label,
      required this.title,
      this.sub,
      this.size = 62});
  final String label;
  final String title;
  final String? sub;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final compact = isCompact(context);
    final titleSize =
        c.pro ? (compact ? 28.0 : 34.0) : (compact ? size * 0.78 : size);
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SmallLabel(label),
          SizedBox(height: c.pro ? 6 : 8),
          Text(title,
              style: display(titleSize, c.ink, height: c.pro ? 1.1 : 1.0)),
          if (sub != null) ...[
            SizedBox(height: c.pro ? 8 : (compact ? 8 : 12)),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Text(sub!,
                  style: body(c.pro ? 15 : (compact ? 16 : 18), c.soft,
                      height: c.pro ? 1.5 : 1.4)),
            ),
          ],
        ]);
  }
}

/// Card with a small icon square, a bold line and a note.
class InfoCard extends StatelessWidget {
  const InfoCard(
      {super.key, required this.icon, required this.title, required this.text});
  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
          color: c.panel,
          borderRadius: BorderRadius.circular(c.pro ? 12 : 16),
          border: c.border(2)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
              color: c.pro ? c.lineSoft : c.accentSoft,
              borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 20, color: c.pro ? c.accent : c.ink),
        ),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: body(c.pro ? 15 : 16, c.ink, weight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(text, style: body(c.pro ? 13 : 14, c.soft, height: 1.4)),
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
      decoration: BoxDecoration(
        color: c.warnBg,
        borderRadius: BorderRadius.circular(c.pro ? 12 : 14),
        border: c.pro ? null : c.border(2),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.warning_amber_rounded,
            size: c.pro ? 20 : 22, color: c.warnInk),
        const SizedBox(width: 12),
        Expanded(
            child: DefaultTextStyle(
                style: body(c.pro ? 14 : 15, c.warnInk,
                    height: c.pro ? 1.5 : 1.45),
                child: child)),
      ]),
    );
  }
}

/// Plain text with **bold** parts.
class Said extends StatelessWidget {
  const Said(this.text, {super.key, this.size, this.color});
  final String text;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final inherited = DefaultTextStyle.of(context).style;
    final s = size ?? inherited.fontSize ?? 15;
    final base = inherited
        .merge(body(s, color ?? inherited.color ?? c.ink, height: 1.45));
    final parts = text.split('**');
    return Text.rich(TextSpan(children: [
      for (var i = 0; i < parts.length; i++)
        TextSpan(
            text: parts[i],
            style: i.isOdd
                ? base.merge(
                    body(s, base.color ?? c.ink, weight: FontWeight.w700))
                : base),
    ]));
  }
}

/// One line of a result list: tick / warning / cross in a circle, title, note.
class ResultRow extends StatelessWidget {
  const ResultRow(
      {super.key, required this.mark, required this.title, required this.text});
  final Mark mark;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final (IconData icon, Color fg, Color bg) = switch (mark) {
      Mark.ok => (Icons.check_rounded, c.success, c.successSoft),
      Mark.warn => (Icons.priority_high_rounded, c.warnInk, c.warnBg),
      Mark.bad => (
          Icons.close_rounded,
          c.danger,
          c.danger.withValues(alpha: 0.14)
        ),
    };
    final dot = c.pro ? 34.0 : 40.0;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(
        color: c.panel,
        borderRadius: BorderRadius.circular(c.pro ? 12 : 16),
        border: Border.all(
            color: c.pro ? c.line : c.lineSoft, width: c.pro ? 1 : 2),
      ),
      child: Row(children: [
        Container(
            width: dot,
            height: dot,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(icon, size: dot * 0.55, color: fg)),
        const SizedBox(width: 14),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: body(c.pro ? 15 : 17, c.ink, weight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(text, style: body(c.pro ? 13 : 15, c.soft, height: 1.4)),
          ]),
        ),
      ]),
    );
  }
}

/// The rubber stamp: "SAFE TO USE", "DON’T USE THIS CARD".
class Stamp extends StatelessWidget {
  const Stamp(
      {super.key, required this.text, required this.color, this.size = 38});
  final String text;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final s = c.pro ? size * 0.7 : size;
    return StampIn(
      child: Transform.rotate(
        angle: c.pro ? -0.1 : -0.07,
        child: Container(
          padding: EdgeInsets.symmetric(
              horizontal: c.pro ? 16 : 20, vertical: c.pro ? 8 : 10),
          decoration: BoxDecoration(
            color: c.pro ? Colors.transparent : c.panel,
            borderRadius: BorderRadius.circular(c.pro ? 12 : 14),
            border: Border.all(color: color, width: c.pro ? 3 : 4),
          ),
          child: Text(text,
              textAlign: TextAlign.center,
              style: display(s, color, weight: FontWeight.w800, height: 1.05)),
        ),
      ),
    );
  }
}

/// A small box with a big number and a label under it.
class StatBox extends StatelessWidget {
  const StatBox(
      {super.key,
      required this.big,
      required this.small,
      this.color,
      this.icon});
  final String big;
  final String small;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(
          color: c.panel,
          borderRadius: BorderRadius.circular(c.pro ? 12 : 14),
          border: c.pro ? Border.all(color: c.line) : c.border(2)),
      child: Row(children: [
        if (icon != null) ...[
          Icon(icon, size: c.pro ? 24 : 28, color: c.pro ? c.soft : c.ink),
          const SizedBox(width: 12)
        ],
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child:
                    Text(big, style: display(c.pro ? 26 : 30, color ?? c.ink))),
            Text(small,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: body(13, c.muted)),
          ]),
        ),
      ]),
    );
  }
}

/// A big choice button (the main one stands out), as on the card screen.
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
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final compact = isCompact(context);
    final pro = c.pro;
    final fg = !pro && widget.primary ? c.onAccent : c.ink;
    final BoxDecoration deco;
    if (pro) {
      deco = BoxDecoration(
        color: widget.primary || _hover ? c.lineSoft : c.panel,
        borderRadius: BorderRadius.circular(16),
        border: widget.primary
            ? Border.all(color: c.accent, width: 2)
            : Border.all(color: c.edge),
      );
    } else {
      deco = BoxDecoration(
        color: widget.primary ? c.accent : c.panel,
        borderRadius: BorderRadius.circular(20),
        border:
            Border.all(color: widget.primary ? c.onAccent : c.ink, width: 3),
        boxShadow: widget.primary && !_down
            ? [BoxShadow(color: c.shadow, offset: const Offset(5, 5))]
            : null,
      );
    }
    final icon = pro
        ? Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
                color: widget.primary ? c.accent : c.lineSoft,
                borderRadius: BorderRadius.circular(12)),
            child: Icon(widget.icon,
                size: 22, color: widget.primary ? c.onAccent : c.ink),
          )
        : Icon(widget.icon, size: compact ? 28 : 34, color: fg);
    return Semantics(
      button: true,
      label: widget.title,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: Motion.d(context, 80),
            transform: Matrix4.translationValues(
                !pro && _down ? 3 : 0, !pro && _down ? 3 : 0, 0),
            padding: EdgeInsets.all(compact ? 18 : 22),
            decoration: deco,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              icon,
              SizedBox(height: compact ? 8 : 12),
              Text(widget.title,
                  style: display(pro ? 22 : (compact ? 26 : 30), fg)),
              const SizedBox(height: 6),
              Text(widget.text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: body(pro ? 14 : (compact ? 15 : 16), pro ? c.soft : fg,
                      height: 1.4)),
              const Spacer(),
              Text(
                pro ? widget.tag : widget.tag.toUpperCase(),
                style: pro
                    ? body(12, widget.primary ? c.accent : c.muted,
                        weight: FontWeight.w700)
                    : mono(11, fg, weight: FontWeight.w600, letterSpacing: 0.5),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "1 Read › 2 Look › 3 Save" step pills (Classic only: Pro has the sidebar).
class StepPills extends StatelessWidget {
  const StepPills({super.key, required this.labels, required this.active});
  final List<String> labels;
  final int active;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    if (c.pro) return const SizedBox.shrink();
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
          color:
              isDone ? c.successSoft : (isActive ? c.ink : Colors.transparent),
          borderRadius: BorderRadius.circular(999),
          border:
              isDone || isActive ? null : Border.all(color: c.line, width: 2),
        ),
        child: Text(
          isDone ? '✓ ${labels[i]}' : '${i + 1} ${labels[i]}',
          style: body(
              14, isDone ? c.successInk : (isActive ? c.inkOnInk : c.soft),
              weight: FontWeight.w600),
        ),
      ));
    }
    return Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(mainAxisSize: MainAxisSize.min, children: children));
  }
}

/// A row of label / value lines (the details panels).
class KeyValues extends StatelessWidget {
  const KeyValues(this.rows, {super.key});
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Column(children: [
      for (final (k, v) in rows)
        Container(
          padding: EdgeInsets.symmetric(vertical: c.pro ? 7 : 8),
          decoration: BoxDecoration(
              border: Border(
                  bottom: BorderSide(color: c.pro ? c.line : c.lineSoft))),
          child: Row(children: [
            Text(k, style: body(c.pro ? 13 : 14, c.muted)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(v,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: body(c.pro ? 13 : 14, c.ink, weight: FontWeight.w600)),
            ),
          ]),
        ),
    ]);
  }
}

/// Pro: the bar of buttons at the bottom of a step, with a thin line above.
/// Classic: just the row.
class ActionBar extends StatelessWidget {
  const ActionBar({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final row = Row(children: children);
    if (!c.pro) return row;
    return Container(
      padding: const EdgeInsets.only(top: 16),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
      child: row,
    );
  }
}

String plural(int n, String one, String many) =>
    n == 1 ? '$n $one' : '$n $many';

/// "About 4 minutes left" from how much is done and how long it's taken.
String timeLeft(int done, int total, DateTime? started) {
  if (started == null || done <= 0 || total <= 0) {
    return 'Working out how long…';
  }
  final secs = DateTime.now().difference(started).inMilliseconds / 1000;
  if (secs < 3) return 'Working out how long…';
  final left = (total - done) / (done / secs);
  if (left < 60) return 'Less than a minute left';
  final mins = (left / 60).round();
  if (mins < 90) return 'About ${plural(mins, 'minute', 'minutes')} left';
  return 'About ${(mins / 60).toStringAsFixed(1)} hours left';
}

/// "12:40" from how much is done (Pro's big countdown).
String clockLeft(int done, int total, DateTime? started) {
  if (started == null || done <= 0 || total <= 0) return '--:--';
  final secs = DateTime.now().difference(started).inMilliseconds / 1000;
  if (secs < 3) return '--:--';
  final left = ((total - done) / (done / secs)).round();
  final h = left ~/ 3600;
  final m = (left % 3600) ~/ 60;
  final s = left % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}
