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
    final h = state.health;
    if (h == null) return const SizedBox.shrink();
    final stampColour = switch (h.overall) {
      Mark.ok => c.success,
      Mark.warn => c.ink,
      Mark.bad => c.danger,
    };
    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading(label: 'HEALTH CHECK · DONE', title: h.headline, sub: h.subline, size: 62),
        const SizedBox(height: 22),
        Expanded(
          child: ListView(children: [
            for (final (i, r) in h.rows.indexed) ...[
              if (i > 0) const SizedBox(height: 10),
              FadeSlideIn(
                delay: Duration(milliseconds: 60 * i),
                child: ResultRow(mark: r.mark, title: r.title, text: r.text),
              ),
            ],
          ]),
        ),
      ]),
      right: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: 160, child: Center(child: Stamp(text: h.stamp, color: stampColour, size: h.overall == Mark.ok ? 40 : 34))),
        const MonoLabel('What now?'),
        const SizedBox(height: 12),
        ChunkyButton(
          label: 'Find lost footage',
          kind: ButtonStyleKind.primary,
          icon: Icons.arrow_forward_rounded,
          trailingIcon: true,
          height: 64,
          fontSize: 20,
          expand: true,
          onPressed: state.startLooking,
        ),
        const SizedBox(height: 12),
        Text(
          h.overall == Mark.bad ? 'Then give the card to staff to be thrown away, so nobody films on it again.' : 'The card copy is used, so the card isn’t read again.',
          style: body(14, c.soft, height: 1.45),
        ),
        const Spacer(),
        ChunkyButton(label: 'Done', height: 54, expand: true, onPressed: state.finish),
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
    if (state.found.isEmpty) return const _NothingFound();
    final shown = state.shown;
    final picked = state.selected;
    final allShownPicked = shown.isNotEmpty && shown.every((f) => f.selected);
    return Padding(
      padding: const EdgeInsets.fromLTRB(56, 32, 56, 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Heading(
              label: 'FOUND ${plural(state.found.length, 'FILE', 'FILES')} · STEP 2 OF 3',
              title: 'Pick what to save.',
              size: 52,
            ),
          ),
          const SizedBox(width: 20),
          Segmented<MediaType?>(
            options: [
              (null, 'All ${state.found.length}'),
              for (final t in MediaType.values)
                if (state.countOf(t) > 0) (t, '${t == MediaType.audio ? 'Sound' : (t == MediaType.photo ? 'Photos' : 'Videos')} ${state.countOf(t)}'),
            ],
            value: state.filter,
            onChanged: state.setFilter,
          ),
        ]),
        const SizedBox(height: 20),
        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 220,
              mainAxisExtent: 168,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: shown.length,
            itemBuilder: (context, i) => _Tile(file: shown[i], index: i, onTap: () => state.toggle(shown[i])),
          ),
        ),
        const SizedBox(height: 12),
        Text('Part means some of it was lost or written over: we save what’s there. Unfinished means the camera never closed the file.',
            style: body(13, c.muted)),
        const SizedBox(height: 16),
        Row(children: [
          ChunkyButton(
            label: picked.isEmpty ? 'Pick something to save' : 'Save ${plural(picked.length, 'file', 'files')}',
            kind: ButtonStyleKind.primary,
            icon: Icons.arrow_forward_rounded,
            trailingIcon: true,
            height: 76,
            fontSize: 24,
            onPressed: picked.isEmpty ? null : state.startSaving,
          ),
          const SizedBox(width: 22),
          Expanded(child: Text('${plural(picked.length, 'file', 'files')} · ${sizeOf(picked)} picked', style: body(16, c.soft))),
          ChunkyButton(
            label: allShownPicked ? 'Pick none' : 'Pick all',
            kind: ButtonStyleKind.quiet,
            height: 50,
            onPressed: () => state.selectShown(!allShownPicked),
          ),
          const SizedBox(width: 12),
          ChunkyButton(label: 'Done', height: 50, onPressed: state.finish),
        ]),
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
    return Semantics(
      button: true,
      selected: sel,
      label: file.name,
      child: Material(
        color: c.panel,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: sel ? c.ink : c.lineSoft, width: 2)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: Stack(children: [
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(color: c.tints[index % c.tints.length], borderRadius: BorderRadius.circular(8)),
                      child: Icon(iconFor(file.type), size: 30, color: c.soft),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: sel ? c.accent : c.panel,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: c.ink, width: 2),
                      ),
                      child: sel ? Icon(Icons.check_rounded, size: 16, color: c.onAccent) : null,
                    ),
                  ),
                  if (file.note.isNotEmpty)
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: Tooltip(message: file.note, child: Icon(Icons.info_outline_rounded, size: 18, color: c.soft)),
                    ),
                ]),
              ),
              const SizedBox(height: 6),
              Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: mono(12, c.ink, weight: FontWeight.w600)),
              const SizedBox(height: 4),
              Row(children: [
                Expanded(
                  child: Text(
                    date == null ? file.sizeLabel : '${file.sizeLabel} · ${date.day}/${date.month}/${date.year}',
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
    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Heading(
          label: 'FIND LOST FOOTAGE · DONE',
          title: 'We didn’t find any lost footage.',
          sub: 'Every free part of the card was searched. If footage was recorded over, or the card was fully wiped, it can’t come back.',
        ),
        const SizedBox(height: 24),
        if (state.health != null)
          for (final r in state.health!.rows) ...[
            ResultRow(mark: r.mark, title: r.title, text: r.text),
            const SizedBox(height: 10),
          ],
        const Spacer(),
        Row(children: [
          ChunkyButton(label: 'Done', kind: ButtonStyleKind.primary, height: 64, fontSize: 22, onPressed: state.finish),
        ]),
      ]),
      right: const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InfoCard(
          icon: Icons.info_outline_rounded,
          title: 'Files still on the card',
          text: 'Files the card still lists aren’t lost, so they aren’t shown here. Copy them with Hopper.',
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
    final saved = state.saved;
    final whole = saved.where((f) => f.state == FoundState.whole && f.opens != 'won’t open').length;
    final rest = saved.length - whole;
    final mismatched = saved.where((f) => f.copyMatches != true).length;
    final title = saved.isEmpty
        ? 'Nothing was saved.'
        : rest == 0
            ? '${plural(saved.length, 'file', 'files')} back.'
            : '${plural(whole, 'file', 'files')} back.\n$rest only partly.';
    return RoomPage(
      left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading(
          label: mismatched == 0 ? 'SAVED · EVERY FILE CHECKED' : 'SAVED · $mismatched DIDN’T CHECK OUT',
          title: title,
          sub: rest > 0
              ? 'The part ones may stop early or show glitches. That’s the bit that was lost.'
              : 'Open a few to check they’re what you were looking for.',
          size: 62,
        ),
        const SizedBox(height: 22),
        PopIn(
          child: InkBox(
            shadow: c.shadow,
            radius: 18,
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
            child: Row(children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const MonoLabel('Code'),
                Text(state.code, style: display(54, c.ink, height: 1.05)),
              ]),
              const SizedBox(width: 24),
              Expanded(
                child: Said('Write it down. **Find my footage** in Hopper finds this folder with the same code.', size: 15, color: c.soft),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        InkBox(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: Text(state.shootFolder, maxLines: 2, overflow: TextOverflow.ellipsis, style: mono(14, c.ink, weight: FontWeight.w600)),
        ),
        const SizedBox(height: 16),
        ToggleRow(
          label: 'Keep the card copy',
          hint: 'so you can look again later (${state.card?.sizeLabel ?? ''})',
          value: state.keepCopy,
          onChanged: state.setKeepCopy,
        ),
      ]),
      right: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: c.successSoft, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.success, width: 2)),
          child: Column(children: [
            Text(sizeOf(saved), style: display(44, c.success)),
            Text(mismatched == 0 ? '${plural(saved.length, 'file', 'files')} · all checked' : '$mismatched copies didn’t match',
                style: body(15, c.successInk, weight: FontWeight.w600)),
          ]),
        ),
        const SizedBox(height: 12),
        const WarnBox(child: Said('**Don’t format the card yet.** Open a few files first and check they play.')),
        const SizedBox(height: 12),
        ChunkyButton(label: 'Open the folder', icon: Icons.folder_open_rounded, height: 54, expand: true, onPressed: state.openShootFolder),
        const Spacer(),
        ChunkyButton(label: 'Done', kind: ButtonStyleKind.primary, height: 64, fontSize: 22, expand: true, onPressed: state.finish),
        const SizedBox(height: 8),
        Text(state.keepCopy ? 'The card copy is kept.' : 'The card copy is deleted when you press Done.',
            textAlign: TextAlign.center, style: body(12, c.muted)),
      ]),
    );
  }
}
