import 'dart:async';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../app_state.dart';
import '../services/bytes.dart';
import '../services/platform.dart';
import '../services/updater.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'settings_dialog.dart';
import 'shared.dart';
import 'update_dialog.dart';

// The Pro design, the same layout as main Hopper's: a calm dashboard before a
// card goes in, then a sidebar with the steps down the left, like an editing app.

/// Every step screen sits inside this in Pro.
class ProShell extends StatelessWidget {
  const ProShell({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      color: c.bg,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const _ProSidebar(),
        Expanded(child: child),
      ]),
    );
  }
}

class _ProSidebar extends StatelessWidget {
  const _ProSidebar();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    final steps = state.steps;
    final step = state.stepIndex;
    final compact = isCompact(context);

    Widget stepRow(int i) {
      final active = i == step;
      final done = i < step;
      return Semantics(
        label: '${steps[i]}${active ? ', current step' : done ? ', done' : ''}',
        child: ExcludeSemantics(
          child: Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: EdgeInsets.symmetric(
                horizontal: 12, vertical: compact ? 8 : 10),
            decoration: BoxDecoration(
                color: active ? c.lineSoft : null,
                borderRadius: BorderRadius.circular(8)),
            child: Row(children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: active ? c.accent : (done ? c.success : null),
                  border: active || done ? null : Border.all(color: c.edge),
                ),
                child: done
                    ? Icon(Icons.check, size: 14, color: c.bg)
                    : Text('${i + 1}',
                        style: body(12, active ? c.onAccent : c.muted,
                            weight: FontWeight.w700)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(steps[i],
                    style: body(14, active || done ? c.ink : c.muted,
                        weight: active ? FontWeight.w700 : FontWeight.w500)),
              ),
            ]),
          ),
        ),
      );
    }

    final dest = state.settings.destination;
    return Container(
      width: 236,
      padding:
          EdgeInsets.fromLTRB(14, compact ? 14 : 18, 14, compact ? 12 : 16),
      decoration: BoxDecoration(
          color: const Color(0xFF1B1C20),
          border: Border(right: BorderSide(color: c.line))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
          child: Row(children: [
            const LogoMark(),
            const SizedBox(width: 10),
            Expanded(
                child: Text('Hopper Recovery',
                    overflow: TextOverflow.ellipsis,
                    style: body(17, c.ink, weight: FontWeight.w700))),
          ]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(8, 0, 8, compact ? 12 : 18),
          child: Text('Staff only · SD card help',
              overflow: TextOverflow.ellipsis,
              style: body(12, c.muted, weight: FontWeight.w600)),
        ),
        for (var i = 0; i < steps.length; i++) stepRow(i),
        const Spacer(),
        if (dest.isNotEmpty) ...[
          _SpaceBox(name: p.basename(dest), free: state.homeFree),
          const SizedBox(height: 8),
        ],
        ChunkyButton(
          label: 'Settings',
          icon: Icons.settings_outlined,
          kind: ButtonStyleKind.quiet,
          height: 40,
          expand: true,
          onPressed: state.busy ? null : () => showSettings(context),
        ),
      ]),
    );
  }
}

class _SpaceBox extends StatelessWidget {
  const _SpaceBox({required this.name, required this.free});
  final String name;
  final int? free;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: c.panel,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: c.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(name.isEmpty ? 'Copies folder' : name,
            overflow: TextOverflow.ellipsis,
            style: body(13, c.ink, weight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(free == null ? 'Copies go here' : '${formatBytes(free!)} free',
            style: body(12, c.soft)),
      ]),
    );
  }
}

/// The thin bar across the top of the Pro start screen.
class ProTopBar extends StatelessWidget {
  const ProTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 36),
      decoration:
          BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Row(children: [
        const LogoMark(size: 26),
        const SizedBox(width: 10),
        Text('Hopper Recovery',
            style: body(17, c.ink, weight: FontWeight.w700)),
        const SizedBox(width: 10),
        Tag('STAFF ONLY', bg: c.accent, fg: c.onAccent),
        const Spacer(),
        if (state.updater.available != null) ...[
          ChunkyButton(
            label: 'Update ${state.updater.available!.version}',
            icon: Icons.system_update_alt,
            kind: ButtonStyleKind.primary,
            height: 38,
            fontSize: 14,
            onPressed: () => showUpdateDialog(context, state.updater),
          ),
          const SizedBox(width: 10),
        ],
        ChunkyButton(
            label: 'Settings',
            icon: Icons.settings_outlined,
            height: 38,
            fontSize: 14,
            onPressed: () => showSettings(context)),
      ]),
    );
  }
}

const _tips = [
  (
    'Lock the card first',
    'Slide the switch down so the computer can’t write to it.'
  ),
  (
    'Stop filming on it',
    'Every new clip can write over what you’re trying to get back.'
  ),
  (
    'Never format it yet',
    'Get the footage off first. Format in the camera afterwards.'
  ),
  (
    'One copy, read once',
    'The card is read once. Everything else works from the copy.'
  ),
];

/// Pro's waiting screen: a calm dashboard shown before a card goes in.
class ProStartScreen extends StatefulWidget {
  const ProStartScreen({super.key});
  @override
  State<ProStartScreen> createState() => _ProStartScreenState();
}

class _ProStartScreenState extends State<ProStartScreen> {
  Timer? _t;
  int _tip = 0;
  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday'
  ];
  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December'
  ];

  @override
  void initState() {
    super.initState();
    _tip = DateTime.now().minute % _tips.length;
    var ticks = 0;
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (++ticks % 12 == 0) _tip = (_tip + 1) % _tips.length;
      });
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    final s = state.settings;
    final now = DateTime.now();
    final compact = isCompact(context);
    final greeting = now.hour < 12
        ? 'Good morning'
        : (now.hour < 17 ? 'Good afternoon' : 'Good evening');
    String two(int v) => v.toString().padLeft(2, '0');
    final (tipTitle, tipText) = _tips[_tip];
    final last = DateTime.tryParse(s.lastRecoveryAt);

    Widget tile(String label, String big, String sub, {Color? bigColor}) =>
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            decoration: BoxDecoration(
                color: c.panel,
                borderRadius: BorderRadius.circular(12),
                border: c.border(2)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: body(12, c.muted, weight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(big,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: body(17, bigColor ?? c.ink, weight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(sub,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: body(13, c.soft)),
            ]),
          ),
        );

    Widget panel({required Widget child, int flex = 4}) => Expanded(
          flex: flex,
          child: Container(
            padding: EdgeInsets.all(compact ? 20 : 26),
            decoration: BoxDecoration(
                color: c.panel,
                borderRadius: BorderRadius.circular(18),
                border: c.border(2)),
            child: child,
          ),
        );

    final cardPanel = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (!compact) ...[
            const _CardSlot(),
            const SizedBox(height: 20),
          ],
          Text(state.cardStillIn ? 'Take the last card out' : 'Put a card in',
              style: display(compact ? 26 : 32, c.ink)),
          const SizedBox(height: 6),
          Text(
              'Check its health or find lost footage. Hopper Recovery reads the card once and never writes to it.',
              style: body(15, c.soft, height: 1.5)),
          const SizedBox(height: 14),
          Text('Cards up to 512 GB. Slide the lock switch down first.',
              style: body(13, c.muted)),
        ]);

    final folderPanel =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Copies go to', style: body(13, c.muted, weight: FontWeight.w600)),
      const SizedBox(height: 10),
      Row(children: [
        Icon(Icons.folder_outlined, size: 24, color: c.ink),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
              s.destination.isEmpty
                  ? 'Not picked yet'
                  : p.basename(s.destination),
              overflow: TextOverflow.ellipsis,
              style: display(22, c.ink)),
        ),
      ]),
      const SizedBox(height: 6),
      Text(
          s.destination.isEmpty
              ? 'Pick a folder on the footage drive or a big SSD.'
              : s.destination,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: body(13, c.soft)),
      const SizedBox(height: 10),
      Text(
          state.homeFree == null
              ? 'A card copy needs up to 512 GB.'
              : '${formatBytes(state.homeFree!)} free · a card copy needs up to 512 GB',
          style: body(
              13,
              state.homeFree != null && state.homeFree! < 520000000000
                  ? c.warnInk
                  : c.soft)),
      const Spacer(),
      ChunkyButton(
          label: s.destination.isEmpty ? 'Pick a folder' : 'Change folder',
          height: 42,
          expand: true,
          onPressed: state.chooseFolder),
    ]);

    final lostPanel =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Lost something?',
          style: body(13, c.muted, weight: FontWeight.w600)),
      const SizedBox(height: 10),
      Text('Don’t format the card', style: display(compact ? 20 : 24, c.ink)),
      const SizedBox(height: 8),
      Text(
          'Stop filming on it too. Every new clip can write over what we’re trying to get back.',
          style: body(14, c.soft, height: 1.5)),
      const Spacer(),
      WarnBox(
        child: Said(onWindows
            ? 'If Windows asks “Do you want to format it?”, press **Cancel**.'
            : 'If the Mac says the disk isn’t readable, press **Ignore**. Never Initialize.'),
      ),
    ]);

    return Container(
      color: c.bg,
      child: Column(children: [
        const ProTopBar(),
        Expanded(
          child: Padding(
            padding: compact
                ? const EdgeInsets.fromLTRB(36, 16, 36, 16)
                : const EdgeInsets.fromLTRB(48, 28, 48, 26),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                '${_days[now.weekday - 1]} ${now.day} ${_months[now.month - 1]}',
                                style:
                                    body(14, c.muted, weight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text(greeting,
                                style: display(compact ? 30 : 38, c.ink)),
                          ]),
                    ),
                    Text('${two(now.hour)}:${two(now.minute)}',
                        style: display(compact ? 52 : 68, c.ink, height: 1)
                            .copyWith(fontFeatures: const [
                          FontFeature.tabularFigures()
                        ])),
                  ]),
                  SizedBox(height: compact ? 12 : 20),
                  Expanded(
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          panel(flex: 5, child: cardPanel),
                          const SizedBox(width: 16),
                          panel(child: folderPanel),
                          const SizedBox(width: 16),
                          panel(child: lostPanel),
                        ]),
                  ),
                  SizedBox(height: compact ? 12 : 16),
                  IntrinsicHeight(
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          tile(
                              'Last recovery',
                              s.lastRecovery.isEmpty
                                  ? 'None yet'
                                  : s.lastRecovery,
                              last == null
                                  ? 'Found footage gets a code, like Hopper'
                                  : '${last.day}/${last.month}/${last.year} · every file checked'),
                          const SizedBox(width: 14),
                          tile('Cards', 'Up to 512 GB',
                              'Bigger cards and external drives are refused'),
                          const SizedBox(width: 14),
                          tile('Tip', tipTitle, tipText),
                        ]),
                  ),
                  if (state.showWhatsNewNote) ...[
                    const SizedBox(height: 10),
                    Text(
                        'Updated to $appVersion · What’s new is on GitHub',
                        style: body(12, c.successInk, weight: FontWeight.w600)),
                  ],
                ]),
          ),
        ),
      ]),
    );
  }
}

/// A card dropping into a slot, the same drawing as main Hopper's.
class _CardSlot extends StatelessWidget {
  const _CardSlot();

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      width: 150,
      height: 104,
      decoration: BoxDecoration(
          color: c.lineSoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.line)),
      child: Stack(children: [
        Positioned(
          left: 46,
          top: 14,
          child: Container(
            width: 58,
            height: 76,
            decoration: BoxDecoration(
              color: c.accent,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(6),
                bottomLeft: Radius.circular(6),
                bottomRight: Radius.circular(6),
              ),
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 12,
          child: Container(
              height: 6,
              decoration: BoxDecoration(
                  color: const Color(0xFF0E0F11),
                  borderRadius: BorderRadius.circular(9))),
        ),
      ]),
    );
  }
}
