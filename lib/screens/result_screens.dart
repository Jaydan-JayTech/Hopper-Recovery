import 'package:flutter/material.dart';

import '../app_state.dart';
import '../services/found.dart';
import '../services/health.dart';
import '../services/saver.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'shared.dart';
import 'work_screens.dart';

/// The health check results.
class HealthScreen extends StatelessWidget {
  const HealthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    final compact = isCompact(context);
    final h = state.health;
    if (h == null) return const SizedBox.shrink();
    final stampColour = switch (h.overall) {
      Mark.ok => c.success,
      Mark.warn => c.pro ? c.warnInk : c.ink,
      Mark.bad => c.danger,
    };
    final find = ChunkyButton(
      label: 'Find lost footage',
      kind: ButtonStyleKind.primary,
      icon: Icons.arrow_forward_rounded,
      trailingIcon: true,
      height: c.pro ? 44 : 64,
      fontSize: c.pro ? 15 : 20,
      expand: !c.pro,
      onPressed: state.startLooking,
    );
    final advice = h.overall == Mark.bad
        ? 'Then give the card to staff to be thrown away, so nobody films on it again.'
        : 'The card copy is used, so the card isn’t read again.';
    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading(
            label: c.pro ? state.stepLabel() : 'Health check · done',
            title: h.headline,
            sub: h.subline,
            size: 62),
        SizedBox(height: compact ? 14 : 22),
        Expanded(
          child: ListView(children: [
            for (final (i, r) in h.rows.indexed) ...[
              if (i > 0) const SizedBox(height: 10),
              FadeSlideIn(
                  delay: Duration(milliseconds: 60 * i),
                  child: ResultRow(mark: r.mark, title: r.title, text: r.text)),
            ],
          ]),
        ),
        if (c.pro) ...[
          const SizedBox(height: 12),
          ActionBar(children: [
            find,
            const SizedBox(width: 12),
            ChunkyButton(label: 'Done', height: 44, onPressed: state.finish)
          ]),
        ],
      ]),
      right: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (c.pro) const SmallLabel('Result'),
        SizedBox(
          height: compact ? 120 : 160,
          child: Center(
              child: Stamp(
                  text: h.stamp,
                  color: stampColour,
                  size: h.overall == Mark.ok ? 40 : 34)),
        ),
        if (!c.pro) ...[
          const SmallLabel('What now?'),
          const SizedBox(height: 12),
          find,
          const SizedBox(height: 12),
        ],
        Text(advice, style: body(c.pro ? 13 : 14, c.soft, height: 1.45)),
        const Spacer(),
        if (c.pro)
          Text(
              'Only a full write test can prove a card’s real size. It wipes the card, so it isn’t done here.',
              style: body(12, c.muted, height: 1.45))
        else
          ChunkyButton(
              label: 'Done', height: 54, expand: true, onPressed: state.finish),
      ]),
    );
  }
}

/// Pick what to save.
class PickScreen extends StatelessWidget {
  const PickScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    final compact = isCompact(context);
    if (state.found.isEmpty) return const _NothingFound();
    final shown = state.shown;
    final picked = state.selected;
    final allShownPicked = shown.isNotEmpty && shown.every((f) => f.selected);
    String word(MediaType t) => t == MediaType.audio
        ? 'Sound'
        : (t == MediaType.photo ? 'Photos' : 'Videos');

    final header = Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Expanded(
        child: Heading(
          label: c.pro
              ? state.stepLabel(
                  'Found ${plural(state.found.length, 'file', 'files')}')
              : 'Found ${plural(state.found.length, 'file', 'files')} · step 2 of 3',
          title: c.pro ? 'Pick what to save' : 'Pick what to save.',
          size: 52,
        ),
      ),
      const SizedBox(width: 16),
      Segmented<MediaType?>(
        options: [
          (null, 'All ${state.found.length}'),
          for (final t in MediaType.values)
            if (state.countOf(t) > 0) (t, '${word(t)} ${state.countOf(t)}'),
        ],
        value: state.filter,
        onChanged: state.setFilter,
        height: c.pro ? 34 : 36,
        pill: !c.pro,
      ),
    ]);

    final grid = GridView.builder(
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: c.pro ? 200 : 220,
        mainAxisExtent: compact ? 150 : 168,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: shown.length,
      itemBuilder: (context, i) =>
          _Tile(file: shown[i], index: i, onTap: () => state.toggle(shown[i])),
    );

    final actions = ActionBar(children: [
      ChunkyButton(
        label: picked.isEmpty
            ? 'Pick something to save'
            : 'Save ${plural(picked.length, 'file', 'files')}',
        kind: ButtonStyleKind.primary,
        icon: Icons.arrow_forward_rounded,
        trailingIcon: true,
        height: c.pro ? 44 : (compact ? 62 : 76),
        fontSize: c.pro ? 15 : (compact ? 21 : 24),
        onPressed: picked.isEmpty ? null : state.startSaving,
      ),
      const SizedBox(width: 18),
      Expanded(
        child: Text(
            '${plural(picked.length, 'file', 'files')} · ${sizeOf(picked)} picked',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: body(c.pro ? 14 : 16, c.soft)),
      ),
      ChunkyButton(
        label: allShownPicked ? 'Pick none' : 'Pick all',
        kind: ButtonStyleKind.quiet,
        height: c.pro ? 40 : 50,
        onPressed: () => state.selectShown(!allShownPicked),
      ),
      const SizedBox(width: 10),
      ChunkyButton(
          label: 'Done', height: c.pro ? 40 : 50, onPressed: state.finish),
    ]);

    final note = Text(
        'Part means some of it was lost or written over: we save what’s there. Unfinished means the camera never closed the file.',
        style: body(c.pro ? 12 : 13, c.muted));

    if (c.pro) {
      final focus = shown.isEmpty
          ? null
          : shown.firstWhere((f) => f.selected, orElse: () => shown.first);
      return RoomPage(
        left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          header,
          SizedBox(height: compact ? 14 : 20),
          Expanded(child: grid),
          const SizedBox(height: 12),
          actions,
        ]),
        right:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SmallLabel('Selected'),
          const SizedBox(height: 10),
          if (focus != null) ...[
            Container(
              height: compact ? 110 : 150,
              decoration: BoxDecoration(
                  color: c.tints[0], borderRadius: BorderRadius.circular(12)),
              child: Icon(iconFor(focus.type), size: 40, color: c.soft),
            ),
            const SizedBox(height: 10),
            Text(focus.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: display(18, c.ink)),
            const SizedBox(height: 6),
            KeyValues([
              ('Size', focus.sizeLabel),
              if (focus.date != null)
                (
                  'Filmed',
                  '${focus.date!.day}/${focus.date!.month}/${focus.date!.year}'
                ),
              ('Found by', focus.fromList ? 'The card’s list' : 'Searching'),
              (
                'State',
                switch (focus.state) {
                  FoundState.whole => 'Whole',
                  FoundState.part => 'Part',
                  FoundState.unfinished => 'Unfinished'
                }
              ),
            ]),
            if (focus.note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(focus.note, style: body(12, c.warnInk, height: 1.4)),
            ],
          ],
          const Spacer(),
          note,
        ]),
      );
    }

    return Padding(
      padding: compact
          ? const EdgeInsets.fromLTRB(48, 22, 48, 18)
          : const EdgeInsets.fromLTRB(56, 32, 56, 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        header,
        SizedBox(height: compact ? 14 : 20),
        Expanded(child: grid),
        const SizedBox(height: 10),
        note,
        SizedBox(height: compact ? 12 : 16),
        actions,
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.file, required this.index, required this.onTap});
  final FoundFile file;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = HopperColors.of(context);
    final sel = file.selected;
    final date = file.date;
    final BorderSide side = c.pro
        ? (sel
            ? BorderSide(color: c.accent, width: 2)
            : BorderSide(color: c.line))
        : BorderSide(color: sel ? c.ink : c.lineSoft, width: 2);
    return Semantics(
      button: true,
      selected: sel,
      label: file.name,
      child: Material(
        color: c.panel,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12), side: side),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Stack(children: [
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                              color: c.tints[index % c.tints.length],
                              borderRadius: BorderRadius.circular(8)),
                          child:
                              Icon(iconFor(file.type), size: 28, color: c.soft),
                        ),
                      ),
                      Positioned(
                        top: 7,
                        right: 7,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: sel ? c.accent : c.panel,
                            borderRadius: BorderRadius.circular(c.pro ? 6 : 8),
                            border: sel && c.pro ? null : c.border(2),
                          ),
                          child: sel
                              ? Icon(Icons.check_rounded,
                                  size: 16, color: c.onAccent)
                              : null,
                        ),
                      ),
                      if (file.note.isNotEmpty)
                        Positioned(
                          left: 6,
                          bottom: 6,
                          child: Tooltip(
                              message: file.note,
                              child: Icon(Icons.info_outline_rounded,
                                  size: 18, color: c.soft)),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 6),
                  Text(file.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: mono(12, c.ink, weight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Row(children: [
                    Expanded(
                      child: Text(
                        date == null
                            ? file.sizeLabel
                            : '${file.sizeLabel} · ${date.day}/${date.month}/${date.year}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: body(12, c.muted),
                      ),
                    ),
                    StateTag(file: file),
                  ]),
                ]),
          ),
        ),
      ),
    );
  }
}

class _NothingFound extends StatelessWidget {
  const _NothingFound();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading(
          label: c.pro ? state.stepLabel() : 'Find lost footage · done',
          title: 'We didn’t find any lost footage.',
          sub:
              'Every free part of the card was searched. If footage was recorded over, or the card was fully wiped, it can’t come back.',
        ),
        const SizedBox(height: 20),
        Expanded(
          child: ListView(children: [
            if (state.health != null)
              for (final r in state.health!.rows) ...[
                ResultRow(mark: r.mark, title: r.title, text: r.text),
                const SizedBox(height: 10),
              ],
          ]),
        ),
        const SizedBox(height: 12),
        ActionBar(children: [
          ChunkyButton(
              label: 'Done',
              kind: ButtonStyleKind.primary,
              height: c.pro ? 44 : 64,
              fontSize: c.pro ? 15 : 22,
              onPressed: state.finish),
        ]),
      ]),
      right: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InfoCard(
              icon: Icons.info_outline_rounded,
              title: 'Files still on the card',
              text:
                  'Files the card still lists aren’t lost, so they aren’t shown here. Copy them with Hopper.',
            ),
          ]),
    );
  }
}

/// Saved. The code, the folder and the "don't format yet" reminder.
class DoneScreen extends StatelessWidget {
  const DoneScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    final compact = isCompact(context);
    final saved = state.saved;
    final whole = saved
        .where((f) => f.state == FoundState.whole && f.opens != 'won’t open')
        .length;
    final rest = saved.length - whole;
    final mismatched = saved.where((f) => f.copyMatches != true).length;
    final title = saved.isEmpty
        ? 'Nothing was saved.'
        : rest == 0
            ? '${plural(saved.length, 'file', 'files')} back.'
            : '${plural(whole, 'file', 'files')} back.\n$rest only partly.';
    final sub = rest > 0
        ? 'The part ones may stop early or show glitches. That’s the bit that was lost.'
        : 'Open a few to check they’re what you were looking for.';
    final keep = ToggleRow(
      label: 'Keep the card copy',
      hint: state.card == null ? null : '(${state.card!.sizeLabel})',
      value: state.keepCopy,
      onChanged: state.setKeepCopy,
    );
    final copyNote = Text(
        state.keepCopy
            ? 'The card copy is kept.'
            : 'The card copy is deleted when you press Done.',
        textAlign: TextAlign.center,
        style: body(12, c.muted));
    final doneButton = ChunkyButton(
      label: 'Done',
      kind: c.pro ? ButtonStyleKind.dark : ButtonStyleKind.primary,
      height: c.pro ? 48 : (compact ? 56 : 64),
      fontSize: c.pro ? 16 : 22,
      expand: true,
      onPressed: state.finish,
    );

    if (c.pro) {
      final counts = [
        for (final t in MediaType.values)
          if (saved.any((f) => f.type == t))
            countLabel(saved.where((f) => f.type == t).length, t),
      ].join(', ');
      return RoomPage(
        left: Container(
          padding: compact
              ? const EdgeInsets.fromLTRB(24, 20, 24, 18)
              : const EdgeInsets.fromLTRB(32, 28, 32, 24),
          decoration: BoxDecoration(
              color: c.panel,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.line)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SmallLabel(mismatched == 0
                          ? 'Saved · every file checked'
                          : 'Saved · $mismatched didn’t check out'),
                      const SizedBox(height: 8),
                      Text(title,
                          style: display(compact ? 36 : 46, c.ink,
                              weight: FontWeight.w800, height: 1.05)),
                      const SizedBox(height: 10),
                      Text(sub, style: body(15, c.soft, height: 1.5)),
                    ]),
              ),
              if (mismatched == 0 && saved.isNotEmpty)
                Stamp(text: 'EVERY FILE\nCHECKED', color: c.success, size: 30),
            ]),
            SizedBox(height: compact ? 14 : 22),
            Expanded(
              child: ListView(children: [
                if (counts.isNotEmpty)
                  ResultRow(
                      mark: Mark.ok,
                      title: counts,
                      text:
                          '${sizeOf(saved)}, saved in ${state.shootFolder.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty).toList().reversed.take(2).toList().reversed.join(' / ')}'),
                const SizedBox(height: 10),
                ResultRow(
                  mark: mismatched == 0 ? Mark.ok : Mark.bad,
                  title: mismatched == 0
                      ? 'Every copy read back and compared'
                      : '$mismatched copies didn’t match',
                  text: 'Byte for byte, against the card copy',
                ),
                if (rest > 0) ...[
                  const SizedBox(height: 10),
                  ResultRow(
                      mark: Mark.warn,
                      title: '$rest only partly',
                      text: saved
                          .where((f) =>
                              f.state != FoundState.whole ||
                              f.opens == 'won’t open')
                          .map((f) => f.name)
                          .take(3)
                          .join(', ')),
                ],
              ]),
            ),
            const SizedBox(height: 12),
            const WarnBox(
                child: Said(
                    '**Don’t format the card yet.** Open a few files first and check they play.')),
          ]),
        ),
        right:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SmallLabel('Find it later'),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: const Color(0xFF101113),
                borderRadius: BorderRadius.circular(14)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Recovery code',
                  style: body(11, c.muted, weight: FontWeight.w600)),
              const SizedBox(height: 4),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(state.code,
                      style: display(28, c.accent, weight: FontWeight.w800))),
              const SizedBox(height: 6),
              Text(
                  'Find my footage in Hopper finds this folder with the same code.',
                  style: body(13, c.soft, height: 1.45)),
            ]),
          ),
          const SizedBox(height: 12),
          ChunkyButton(
              label: 'Open the folder',
              icon: Icons.folder_open_rounded,
              height: 44,
              expand: true,
              onPressed: state.openShootFolder),
          const SizedBox(height: 8),
          keep,
          const Spacer(),
          doneButton,
          const SizedBox(height: 8),
          copyNote,
        ]),
      );
    }

    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading(
          label: mismatched == 0
              ? 'Saved · every file checked'
              : 'Saved · $mismatched didn’t check out',
          title: title,
          sub: sub,
          size: 62,
        ),
        SizedBox(height: compact ? 14 : 22),
        PopIn(
          child: InkBox(
            shadow: c.shadow,
            radius: 18,
            padding: EdgeInsets.fromLTRB(
                22, compact ? 12 : 18, 22, compact ? 12 : 18),
            child: Row(children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const MonoLabel('Code'),
                Text(state.code,
                    style: display(compact ? 44 : 54, c.ink, height: 1.05)),
              ]),
              const SizedBox(width: 24),
              Expanded(
                child: Said(
                    'Write it down. **Find my footage** in Hopper finds this folder with the same code.',
                    size: 15,
                    color: c.soft),
              ),
            ]),
          ),
        ),
        SizedBox(height: compact ? 12 : 16),
        InkBox(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
          child: Text(state.shootFolder,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: mono(14, c.ink, weight: FontWeight.w600)),
        ),
        SizedBox(height: compact ? 10 : 16),
        keep,
      ]),
      right: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: EdgeInsets.all(compact ? 14 : 20),
          decoration: BoxDecoration(
              color: c.successSoft,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.success, width: 2)),
          child: Column(children: [
            Text(sizeOf(saved), style: display(compact ? 36 : 44, c.success)),
            Text(
                mismatched == 0
                    ? '${plural(saved.length, 'file', 'files')} · all checked'
                    : '$mismatched copies didn’t match',
                style: body(15, c.successInk, weight: FontWeight.w600)),
          ]),
        ),
        const SizedBox(height: 12),
        const WarnBox(
            child: Said(
                '**Don’t format the card yet.** Open a few files first and check they play.')),
        const SizedBox(height: 12),
        ChunkyButton(
            label: 'Open the folder',
            icon: Icons.folder_open_rounded,
            height: 54,
            expand: true,
            onPressed: state.openShootFolder),
        const Spacer(),
        doneButton,
        const SizedBox(height: 8),
        copyNote,
      ]),
    );
  }
}
