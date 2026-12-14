import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../services/saver.dart';
import '../services/settings.dart';
import '../services/updater.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'update_dialog.dart';


Future<void> showSettings(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => AppScope(state: AppScope.read(context), child: const _SettingsDialog()));

class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog();

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  int _page = 0;
  String? _ffprobe;
  bool _looked = false;

  static const _pages = [
    (Icons.palette_outlined, 'Look & sound', 'How Hopper Recovery looks and sounds.'),
    (Icons.folder_outlined, 'Saving', 'Where card copies and found footage go.'),
    (Icons.system_update_alt_rounded, 'Updates', 'How Hopper Recovery keeps itself up to date.'),
    (Icons.info_outline_rounded, 'About & help', 'Version, limits and FFmpeg.'),
  ];

  @override
  void initState() {
    super.initState();
    Saver.findFfprobe().then((v) {
      if (mounted) {
        setState(() {
          _ffprobe = v;
          _looked = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    // Rebuild when a setting changes (the dialog sits outside the app's screens).
    return ListenableBuilder(listenable: state.settings, builder: (context, _) => _build(context, state));
  }

  Widget _build(BuildContext context, AppState state) {
    final c = HopperColors.of(context);
    final s = state.settings;
    // Classic: an ink sidebar with paper text. Pro: graphite, like main Hopper.
    final side = c.pro ? const Color(0xFF1B1C20) : c.ink;
    final onSide = c.pro ? c.ink : c.inkOnInk;
    final (_, title, subtitle) = _pages[_page];
    return Dialog(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 900,
        height: 560,
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            width: 250,
            decoration: BoxDecoration(color: side, border: c.pro ? Border(right: BorderSide(color: c.line)) : null),
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 18),
                child: Row(children: [
                  const LogoMark(size: 26),
                  const SizedBox(width: 10),
                  Text('Settings', style: display(24, onSide)),
                ]),
              ),
              for (final (i, (icon, label, _)) in _pages.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Material(
                    color: i == _page ? c.accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _page = i),
                      child: SizedBox(
                        height: 44,
                        child: Row(children: [
                          const SizedBox(width: 12),
                          Icon(icon, size: 20, color: i == _page ? c.onAccent : onSide),
                          const SizedBox(width: 10),
                          Text(label, style: body(15, i == _page ? c.onAccent : onSide, weight: FontWeight.w600)),
                        ]),
                      ),
                    ),
                  ),
                ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: onSide.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.pro ? 'Staff only' : 'STAFF ONLY', style: mono(12, c.accent, weight: FontWeight.w700, letterSpacing: 1)),
                  const SizedBox(height: 4),
                  Text('Hopper Recovery $appVersion', style: body(12, onSide.withValues(alpha: 0.75), height: 1.5)),
                ]),
              ),
            ]),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                padding: const EdgeInsets.fromLTRB(32, 26, 32, 14),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line, width: c.pro ? 1 : 2))),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: display(34, c.ink)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: body(14, c.soft)),
                    ]),
                  ),
                  ChunkyButton(label: 'Done', kind: ButtonStyleKind.primary, height: 44, fontSize: 17, onPressed: () => Navigator.of(context).pop()),
                ]),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(32, 20, 32, 20), children: [
                  if (_page == 0) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                      decoration: BoxDecoration(color: c.panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.pro ? c.line : c.lineSoft, width: c.pro ? 1 : 2)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text('Design', style: body(15, c.ink, weight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text('Changes straight away. Each computer remembers its own choice.', style: body(13, c.soft, height: 1.4)),
                        const SizedBox(height: 12),
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(
                            child: _DesignChoice(
                              title: 'Classic',
                              sub: 'Cream and orange with chunky buttons. Light or dark.',
                              preview: const _DesignPreview(pro: false),
                              selected: !s.pro,
                              onTap: () => s.update((x) => x.design = 'classic'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _DesignChoice(
                              title: 'Pro',
                              sub: 'Dark, calm and clean, like an editing app. The start screen becomes a dashboard.',
                              preview: const _DesignPreview(pro: true),
                              selected: s.pro,
                              onTap: () => s.update((x) => x.design = 'pro'),
                            ),
                          ),
                        ]),
                      ]),
                    ),
                    _Row(
                      title: 'Light or dark',
                      sub: s.pro ? 'Pro is always dark.' : 'Auto follows the computer',
                      trailing: IgnorePointer(
                        ignoring: s.pro,
                        child: Opacity(
                          opacity: s.pro ? 0.45 : 1,
                          child: Segmented<ThemeMode>(
                            options: const [(ThemeMode.system, 'Auto'), (ThemeMode.light, 'Light'), (ThemeMode.dark, 'Dark')],
                            value: s.pro ? ThemeMode.dark : s.themeMode,
                            onChanged: (v) => s.update((x) => x.themeMode = v),
                          ),
                        ),
                      ),
                    ),
                    _Row(
                      title: 'Reduce motion',
                      sub: 'Fewer animations',
                      trailing: HopperSwitch(value: s.reduceMotion, onChanged: (v) => s.update((x) => x.reduceMotion = v)),
                    ),
                    _Row(
                      title: 'Play a sound when finished',
                      sub: 'When the card has been read and when saving is done',
                      trailing: HopperSwitch(value: s.sounds, onChanged: (v) => s.update((x) => x.sounds = v)),
                    ),
                  ],
                  if (_page == 1) ...[
                    _Row(
                      title: 'Folder',
                      sub: s.destination.isEmpty ? 'Not picked yet' : s.destination,
                      trailing: ChunkyButton(
                        label: s.destination.isEmpty ? 'Pick' : 'Change',
                        height: 40,
                        onPressed: () async {
                          final picked = await getDirectoryPath(confirmButtonText: 'Use this folder');
                          if (picked == null) return;
                          await s.update((x) => x.destination = picked);
                          state.destination = picked;
                        },
                      ),
                    ),
                    _Row(
                      title: 'Keep card copies',
                      sub: 'Off: the card copy is deleted when you press Done. On: kept in Recovered/_card copies.',
                      trailing: HopperSwitch(value: s.keepCardCopy, onChanged: (v) => s.update((x) => x.keepCardCopy = v)),
                    ),
                    const _Row(
                      title: 'Never save to the card being recovered',
                      sub: 'Always on. This one can’t be turned off.',
                      trailing: HopperSwitch(value: true, onChanged: null),
                    ),
                  ],
                  if (_page == 2) ...[
                    Padding(padding: const EdgeInsets.only(bottom: 12), child: UpdateRow(updater: state.updater)),
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                      decoration: BoxDecoration(color: c.panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.pro ? c.line : c.lineSoft, width: c.pro ? 1 : 2)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text('Automatic updates', style: body(15, c.ink, weight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(
                          switch (s.updateMode) {
                            'auto' => 'Installs new versions by itself while nobody’s using it, inside the hours below. Never while a card is being read or saved.',
                            'ask' => 'Shows an orange Update button. Nothing installs until someone presses it.',
                            _ => 'Never checks by itself.',
                          },
                          style: body(13, c.soft, height: 1.4),
                        ),
                        const SizedBox(height: 10),
                        Segmented<String>(
                          options: const [('auto', 'Automatic'), ('ask', 'Ask staff first'), ('off', 'Off')],
                          value: s.updateMode,
                          onChanged: (v) => s.update((x) => x.updateMode = v),
                          pill: false,
                          height: 42,
                          expand: true,
                        ),
                        if (s.updateMode == 'auto') ...[
                          const SizedBox(height: 10),
                          Row(children: [
                            Expanded(child: Text('Install between', style: body(14, c.ink, weight: FontWeight.w600))),
                            _HourPicker(value: s.updateStartHour, onChanged: (h) => s.update((x) => x.updateStartHour = h)),
                            Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text('and', style: body(14, c.muted))),
                            _HourPicker(value: s.updateEndHour, onChanged: (h) => s.update((x) => x.updateEndHour = h)),
                          ]),
                        ],
                      ]),
                    ),
                    _Row(
                      title: 'Undo a bad update',
                      sub: 'Puts the old version back if a new one won’t open.',
                      trailing: HopperSwitch(value: s.undoBadUpdate, onChanged: (v) => s.update((x) => x.undoBadUpdate = v)),
                    ),
                    _Row(
                      title: 'Beta versions',
                      sub: 'Try new features early.',
                      trailing: HopperSwitch(value: s.betaUpdates, onChanged: (v) => s.update((x) => x.betaUpdates = v)),
                    ),
                    _Row(
                      title: 'Show “what’s new”',
                      sub: 'A small note on the start screen after an update.',
                      trailing: HopperSwitch(value: s.showWhatsNew, onChanged: (v) => s.update((x) => x.showWhatsNew = v)),
                    ),
                    if (state.updater.enabled)
                      _Row(
                        title: 'Go back to an older version',
                        sub: 'Settings are kept.',
                        trailing: ChunkyButton(
                          label: 'Choose…',
                          icon: Icons.history,
                          height: 40,
                          onPressed: () => showRollbackDialog(context, s, state.updater),
                        ),
                      ),
                  ],
                  if (_page == 3) ...[
                    const _Row(
                      title: 'Cards up to 512 GB',
                      sub: 'Bigger cards and external drives are refused.',
                      trailing: SizedBox.shrink(),
                    ),
                    const _Row(
                      title: 'Only reads cards',
                      sub: 'One copy of the whole card is made, then everything works from that copy. Nothing is written to the card.',
                      trailing: SizedBox.shrink(),
                    ),
                    _Row(
                      title: 'FFmpeg',
                      sub: !_looked
                          ? 'Looking…'
                          : _ffprobe == null
                              ? 'Not found. Install it from Hopper’s settings: Hopper Recovery uses the same copy to check videos open.'
                              : 'Found · used to check saved videos open',
                      trailing: const SizedBox.shrink(),
                    ),
                    const _Row(
                      title: 'Hopper Recovery $appVersion',
                      sub: 'Part of the Hopper collection',
                      trailing: SizedBox.shrink(),
                    ),
                  ],
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.title, required this.sub, required this.trailing});
  final String title;
  final String sub;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(color: c.panel, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.pro ? c.line : c.lineSoft, width: c.pro ? 1 : 2)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: body(15, c.ink, weight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(sub, style: body(13, c.soft, height: 1.4)),
          ]),
        ),
        const SizedBox(width: 16),
        trailing,
      ]),
    );
  }
}

class _HourPicker extends StatelessWidget {
  const _HourPicker({required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(color: c.panel, borderRadius: BorderRadius.circular(8), border: c.border(2)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: value.clamp(0, 23),
          dropdownColor: c.panel,
          style: mono(14, c.ink),
          items: [for (var h = 0; h < 24; h++) DropdownMenuItem(value: h, child: Text('${h.toString().padLeft(2, '0')}:00'))],
          onChanged: (h) {
            if (h != null) onChanged(h);
          },
        ),
      ),
    );
  }
}

/// Go back to an older Hopper Recovery from GitHub Releases. Switches
/// automatic updates to "Ask staff first" so it doesn't jump straight back.
Future<void> showRollbackDialog(BuildContext context, Settings settings, Updater updater) async {
  final releases = await updater.listReleases();
  if (!context.mounted) return;
  await showDialog<void>(context: context, builder: (_) => _RollbackDialog(settings: settings, updater: updater, releases: releases));
}

class _RollbackDialog extends StatefulWidget {
  const _RollbackDialog({required this.settings, required this.updater, required this.releases});
  final Settings settings;
  final Updater updater;
  final List<UpdateInfo> releases;

  @override
  State<_RollbackDialog> createState() => _RollbackDialogState();
}

class _RollbackDialogState extends State<_RollbackDialog> {
  UpdateInfo? _pick;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final u = widget.updater;
    return ListenableBuilder(
      listenable: u,
      builder: (context, _) => AlertDialog(
        backgroundColor: c.bg,
        title: Text('Go back to an older version', style: display(24, c.ink)),
        content: SizedBox(
          width: 520,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('You’re on $appVersion. Settings and saved footage are kept.', style: body(14, c.soft)),
            const SizedBox(height: 12),
            if (widget.releases.isEmpty)
              Text('Couldn’t get the list of versions. Is this computer online?', style: body(14, c.warnInk, weight: FontWeight.w600))
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView(shrinkWrap: true, children: [
                  for (final r in widget.releases)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: r.version == appVersion || u.busy ? null : () => setState(() => _pick = r),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: c.panel,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _pick == r ? c.ink : c.line, width: _pick == r ? 3 : 2),
                          ),
                          child: Row(children: [
                            SizedBox(width: 70, child: Text(r.version, style: display(18, c.ink))),
                            Expanded(child: Text(r.notes, maxLines: 1, overflow: TextOverflow.ellipsis, style: body(13, c.soft))),
                            if (r.version == appVersion) Text('This version', style: body(12, c.successInk, weight: FontWeight.w700)),
                          ]),
                        ),
                      ),
                    ),
                ]),
              ),
            if (u.busy) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(value: u.stage == UpdateStage.downloading ? u.progress : null, color: c.accent, backgroundColor: c.line),
              const SizedBox(height: 6),
              Text(u.stage == UpdateStage.downloading ? 'Downloading…' : 'Installing… Hopper Recovery will restart.', style: body(13, c.soft)),
            ],
            if (u.error != null) ...[
              const SizedBox(height: 8),
              Text(u.error!, style: body(13, c.warnInk, weight: FontWeight.w600)),
            ],
            const SizedBox(height: 10),
            Text('Automatic updates switch to “Ask staff first”, so it stays on this version until someone updates it.',
                style: body(12, c.muted, height: 1.4)),
          ]),
        ),
        actions: [
          TextButton(onPressed: u.busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: _pick == null || u.busy
                ? null
                : () async {
                    final target = _pick!;
                    await widget.settings.update((x) => x.updateMode = 'ask');
                    await u.installVersion(target);
                  },
            child: Text(_pick == null ? 'Pick a version' : 'Go back to ${_pick!.version}'),
          ),
        ],
      ),
    );
  }
}

/// One of the two designs, with a little drawing of it (same as main Hopper's picker).
class _DesignChoice extends StatelessWidget {
  const _DesignChoice({required this.title, required this.sub, required this.preview, required this.selected, required this.onTap});
  final String title;
  final String sub;
  final Widget preview;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '$title design',
      child: Material(
        color: c.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: selected ? BorderSide(color: c.accent, width: 3) : BorderSide(color: c.line, width: c.pro ? 1 : 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ExcludeSemantics(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                preview,
                const SizedBox(height: 10),
                Row(children: [
                  Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 20, color: selected ? c.accent : c.muted),
                  const SizedBox(width: 8),
                  Expanded(child: Text(title, style: body(16, c.ink, weight: FontWeight.w700))),
                  if (selected) Text('In use', style: body(12, c.accent, weight: FontWeight.w700)),
                ]),
                const SizedBox(height: 4),
                Text(sub, style: body(13, c.soft, height: 1.4)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A tiny drawing of each design's waiting screen.
class _DesignPreview extends StatelessWidget {
  const _DesignPreview({required this.pro});
  final bool pro;

  @override
  Widget build(BuildContext context) {
    final c = pro ? HopperColors.proDark : HopperColors.light;
    final outline = pro ? Border.all(color: c.edge) : Border.all(color: c.ink, width: 1.5);
    Widget block({double? w, double h = 8, Color? color}) =>
        Container(width: w, height: h, decoration: BoxDecoration(color: color ?? c.ink, borderRadius: BorderRadius.circular(3)));
    Widget panel(Widget child) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: c.panel,
              borderRadius: BorderRadius.circular(8),
              border: outline,
              boxShadow: pro ? null : [BoxShadow(color: c.ink, offset: const Offset(3, 3))],
            ),
            child: child,
          ),
        );
    return Container(
      height: 120,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(10), border: outline),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [block(w: 10, h: 10, color: c.accent), const SizedBox(width: 6), block(w: 40, h: 6), const Spacer(), block(w: 26, h: 10)]),
        const SizedBox(height: 10),
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [block(w: 18, h: 22, color: c.accent), const Spacer(), block(w: 60, h: 6)])),
            const SizedBox(width: 8),
            panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [block(w: 40, h: 6), const Spacer(), block(h: 10, color: c.accent)])),
          ]),
        ),
      ]),
    );
  }
}
