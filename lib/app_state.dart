import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import 'services/bytes.dart';
import 'services/card_reader.dart';
import 'services/cards.dart';
import 'services/carver.dart';
import 'services/found.dart';
import 'services/fs.dart';
import 'services/health.dart';
import 'services/names.dart';
import 'services/saver.dart';
import 'services/settings.dart';
import 'services/updater.dart';

enum Stage { waiting, card, whereTo, reading, health, looking, pick, saving, done, problem }

enum Goal { find, health }

/// Everything Hopper Recovery is doing right now. Screens read from this and
/// call its methods; it never touches the card except through [CardReader].
class AppState extends ChangeNotifier {
  AppState(this.settings) {
    updater.addListener(notifyListeners);
  }
  final Settings settings;

  /// Checks GitHub for new versions and installs them, like Hopper.
  final Updater updater = Updater();
  Timer? _updates;

  Stage stage = Stage.waiting;
  Goal goal = Goal.find;

  // Cards
  List<CardInfo> cards = [];
  CardInfo? card;
  Timer? _poll;
  bool _polling = false;

  /// A card we've finished with that's still in the reader (Windows can't
  /// eject it for us). Ignored until it comes out, so it doesn't start again.
  String? _doneWithKey;

  // Where to
  String destination = '';
  String? destProblem;
  int? destFree;
  bool checkingDest = false;

  // Reading
  CardReader? _reader;
  int readDone = 0;
  int readBad = 0;
  DateTime? readStarted;
  String readPhase = '';
  ReadResult? readResult;
  String code = '';
  String shootFolder = '';
  String imagePath = '';
  FileSource? _src;

  // Results
  FsScan? fsScan;
  HealthReport? health;

  // Looking
  double lookProgress = 0;
  List<FoundFile> found = [];
  bool _stopLooking = false;
  MediaType? filter;

  // Saving
  int saveDone = 0;
  int saveTotal = 0;
  FoundFile? saving;
  bool _stopSaving = false;
  List<FoundFile> saved = [];

  /// Free space where copies go, for the Pro start screen. Null until known.
  int? homeFree;

  // Problem screen
  String problemTitle = '';
  String problemText = '';

  /// Keep the card copy when pressing Done (starts from the setting).
  bool keepCopy = false;

  bool get busy => stage == Stage.reading || stage == Stage.looking || stage == Stage.saving;

  Future<void> start() async {
    destination = settings.destination;
    keepCopy = settings.keepCardCopy;
    _noteVersion();
    unawaited(refreshHomeFree());
    await _refreshCards();
    _poll = Timer.periodic(const Duration(seconds: 2), (_) => _refreshCards());
    Timer(const Duration(seconds: 4), _updateTick);
    _updates = Timer.periodic(const Duration(minutes: 10), (_) => _updateTick());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _updates?.cancel();
    updater.removeListener(notifyListeners);
    super.dispose();
  }

  // ---------------------------------------------------------- updates
  /// Nobody's using it: no card in, nothing running.
  bool get _idle => stage == Stage.waiting && cards.isEmpty;

  Future<void> _updateTick() async {
    updater.beta = settings.betaUpdates;
    updater.undoBadUpdate = settings.undoBadUpdate;
    if (settings.updateMode == 'off' || busy) return;
    final last = updater.lastChecked;
    if (last == null || DateTime.now().difference(last).inHours >= 6) {
      await updater.check();
    }
    // Never mid-way through reading or saving: only when it's sitting idle.
    if (settings.updateMode == 'auto' && updater.available != null && _idle && settings.inUpdateWindow(DateTime.now())) {
      await updater.downloadAndInstall();
    }
  }

  Future<void> checkForUpdatesNow() async {
    updater.beta = settings.betaUpdates;
    updater.undoBadUpdate = settings.undoBadUpdate;
    await updater.check();
  }

  void _noteVersion() {
    if (settings.lastSeenVersion.isEmpty) {
      settings.update((s) => s.lastSeenVersion = appVersion);
    } else if (settings.lastSeenVersion != appVersion) {
      final until = DateTime.now().add(const Duration(hours: 24)).toIso8601String();
      settings.update((s) {
        s.lastSeenVersion = appVersion;
        s.whatsNewUntil = until;
      });
    }
  }

  /// "Updated to 0.2.0 · What's new" on the start screen for a day after an update.
  bool get showWhatsNewNote {
    if (!settings.showWhatsNew) return false;
    final until = DateTime.tryParse(settings.whatsNewUntil);
    return until != null && DateTime.now().isBefore(until);
  }

  String get releasePageUrl => 'https://github.com/$githubRepo/releases/tag/v$appVersion';

  void _set(void Function() change) {
    change();
    notifyListeners();
  }

  Future<void> refreshHomeFree() async {
    final d = settings.destination;
    final free = d.isEmpty || !Directory(d).existsSync() ? null : await Cards.freeSpace(d);
    _set(() => homeFree = free);
  }

  // ------------------------------------------------------------ steps
  /// The steps down the left in the Pro design.
  List<String> get steps =>
      goal == Goal.health ? const ['Card', 'Where to', 'Read the card', 'Health check'] : const ['Card', 'Where to', 'Read the card', 'Find footage', 'Save', 'Done'];

  int _problemStep = 0;

  /// Which of [steps] we're on.
  int get stepIndex => switch (stage) {
        Stage.waiting || Stage.card => 0,
        Stage.whereTo => 1,
        Stage.reading => 2,
        Stage.health || Stage.looking || Stage.pick => 3,
        Stage.saving => 4,
        Stage.done => 5,
        Stage.problem => _problemStep,
      };

  /// "Step 2 of 6 · Where to" (Pro shows it as is, Classic in capitals).
  String stepLabel([String? what]) => 'Step ${stepIndex + 1} of ${steps.length} · ${what ?? steps[stepIndex]}';

  // ------------------------------------------------------------ cards
  Future<void> _refreshCards() async {
    if (_polling) return;
    if (stage != Stage.waiting && stage != Stage.card && stage != Stage.whereTo) return;
    _polling = true;
    try {
      final all = await Cards.list();
      if (stage != Stage.waiting && stage != Stage.card && stage != Stage.whereTo) return;
      if (!all.any((c) => c.key == _doneWithKey)) _doneWithKey = null;
      final list = all.where((c) => c.key != _doneWithKey).toList();
      cardStillIn = _doneWithKey != null;
      cards = list;
      final still = list.where((c) => c.key == card?.key).toList();
      if (still.isNotEmpty) {
        card = still.first;
      } else if (list.isNotEmpty) {
        card = list.first;
        stage = Stage.card;
      } else {
        card = null;
        stage = Stage.waiting;
      }
      notifyListeners();
    } finally {
      _polling = false;
    }
  }

  /// The last card is still in the reader after pressing Done.
  bool cardStillIn = false;

  void pickCard(CardInfo c) => _set(() {
        card = c;
        stage = Stage.card;
      });

  // --------------------------------------------------------- where to
  Future<void> choose(Goal g) async {
    _set(() {
      goal = g;
      stage = Stage.whereTo;
    });
    await checkDestination();
  }

  void backToCard() => _set(() => stage = card == null ? Stage.waiting : Stage.card);

  Future<void> chooseFolder() async {
    final picked = await getDirectoryPath(
      confirmButtonText: 'Use this folder',
      initialDirectory: destination.isNotEmpty && Directory(destination).existsSync() ? destination : null,
    );
    if (picked == null) return;
    destination = picked;
    await settings.update((s) => s.destination = picked);
    await checkDestination();
    await refreshHomeFree();
  }

  Future<void> checkDestination() async {
    final c = card;
    _set(() {
      checkingDest = true;
      destProblem = null;
      destFree = null;
    });
    String? problem;
    int? free;
    if (destination.isEmpty) {
      problem = 'Pick a folder on this computer or on a drive.';
    } else if (!Directory(destination).existsSync()) {
      problem = 'That folder isn’t there any more. Pick it again.';
    } else if (c != null) {
      final disk = await Cards.diskOfPath(destination);
      free = await Cards.freeSpace(destination);
      if (disk != null && disk == c.id) {
        problem = 'That folder is on the card itself. Saving there would write over what we’re trying to get back.';
      } else if (free != null && free < spaceToRead(c.size)) {
        problem = 'Not enough space. It needs ${formatBytes(spaceToRead(c.size))} free and has ${formatBytes(free)}.';
      } else if (!_canWrite(destination)) {
        problem = 'Hopper Recovery can’t save into that folder. Pick another one.';
      }
    }
    _set(() {
      checkingDest = false;
      destProblem = problem;
      destFree = free;
    });
  }

  static bool _canWrite(String folder) {
    try {
      final f = File(p.join(folder, '.hopper-recovery-test-${DateTime.now().microsecondsSinceEpoch}'));
      f.writeAsStringSync('ok');
      f.deleteSync();
      return true;
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------- reading
  Future<void> startReading() async {
    final c = card;
    if (c == null || destProblem != null || destination.isEmpty) return;
    final now = DateTime.now();
    final root = p.join(destination, 'Recovered');
    code = freshCode(root, now);
    shootFolder = p.join(root, recoveredFolderName(now, code));
    imagePath = p.join(root, '_card copies', '$code.img');
    _set(() {
      stage = Stage.reading;
      readDone = 0;
      readBad = 0;
      readStarted = DateTime.now();
      readPhase = 'Reading the card';
      readResult = null;
      fsScan = null;
      health = null;
      found = [];
      saved = [];
      filter = null;
    });
    _reader = CardReader(c, imagePath);
    late ReadResult result;
    try {
      result = await _reader!.run((done, bad) => _set(() {
            readDone = done;
            readBad = bad;
          }));
    } on ReadFailed catch (e) {
      await _deleteCopy();
      if (e.cancelled) {
        _set(() => stage = Stage.card);
      } else {
        _problem('We couldn’t read the card.', e.message);
      }
      return;
    } catch (e) {
      await _deleteCopy();
      _problem('We couldn’t read the card.', 'Something went wrong: $e');
      return;
    } finally {
      _reader = null;
    }
    if (result.stopped) {
      await _deleteCopy();
      _set(() => stage = card == null ? Stage.waiting : Stage.card);
      return;
    }
    readResult = result;
    _set(() => readPhase = 'Checking what we read');
    try {
      _src = await FileSource.open(imagePath);
      fsScan = await scanFileSystem(_src!);
      health = await buildHealth(cardSize: c.size, read: result, fs: fsScan!, src: _src!);
    } catch (e) {
      _problem('We read the card, but couldn’t check the copy.', 'Something went wrong: $e');
      return;
    }
    if (settings.sounds) _playSound(done: true);
    if (goal == Goal.health) {
      _set(() => stage = Stage.health);
    } else {
      await startLooking();
    }
  }

  void stopReading() => _reader?.stop();

  // ---------------------------------------------------------- looking
  Future<void> startLooking() async {
    final src = _src;
    final fs = fsScan;
    if (src == null || fs == null) return;
    _stopLooking = false;
    _set(() {
      goal = Goal.find;
      stage = Stage.looking;
      lookProgress = 0;
      found = [...fs.deleted];
    });
    final carver = Carver(src, fs.volume, skip: [for (final f in fs.deleted) (f.offset, f.end)]);
    try {
      await carver.run(
        onFound: (f) => _set(() => found.add(f)),
        onProgress: (v) {
          if ((v - lookProgress).abs() >= 0.005 || v >= 1) _set(() => lookProgress = v);
        },
        cancelled: () => _stopLooking,
      );
    } catch (e) {
      // Keep whatever was found before the problem.
    }
    // Things the card still remembers by name first, then by date.
    found.sort((a, b) {
      if (a.fromList != b.fromList) return a.fromList ? -1 : 1;
      return (a.date ?? DateTime(1980)).compareTo(b.date ?? DateTime(1980));
    });
    for (final f in found) {
      f.selected = f.state != FoundState.unfinished;
    }
    _set(() => stage = Stage.pick);
  }

  void stopLooking() => _stopLooking = true;

  // ------------------------------------------------------------- pick
  List<FoundFile> get shown => filter == null ? found : found.where((f) => f.type == filter).toList();
  List<FoundFile> get selected => found.where((f) => f.selected).toList();
  int countOf(MediaType t) => found.where((f) => f.type == t).length;

  void setFilter(MediaType? t) => _set(() => filter = t);
  void toggle(FoundFile f) => _set(() => f.selected = !f.selected);
  void selectShown(bool on) => _set(() {
        for (final f in shown) {
          f.selected = on;
        }
      });

  // ------------------------------------------------------------ saving
  Future<void> startSaving() async {
    final src = _src;
    final files = selected;
    if (src == null || files.isEmpty) return;
    final free = await Cards.freeSpace(destination);
    final need = totalBytes(files) + 1000 * 1000 * 1000;
    if (free != null && free < need) {
      _problem('Not enough space to save these.', 'They need ${formatBytes(need)} free, and the drive has ${formatBytes(free)}. Pick fewer files, or free up some space.',
          back: Stage.pick);
      return;
    }
    _stopSaving = false;
    _set(() {
      stage = Stage.saving;
      saveDone = 0;
      saveTotal = totalBytes(files) * 2;
      saving = files.first;
    });
    try {
      await Saver(src, shootFolder).save(
        files,
        onProgress: (done, total, f) {
          if (done - saveDone >= 8 * 1024 * 1024 || done == total || f != saving) {
            _set(() {
              saveDone = done;
              saveTotal = total;
              saving = f;
            });
          }
        },
        cancelled: () => _stopSaving,
      );
    } on SaveStopped {
      // Keep what's finished; the half-written one is removed below.
    } catch (e) {
      _problem('Saving stopped part-way.', 'Something went wrong: $e', back: Stage.pick);
      return;
    }
    saved = files.where((f) => f.copyMatches != null).toList();
    for (final f in files.where((f) => f.copyMatches == null && f.savedPath != null)) {
      try {
        File(f.savedPath!).deleteSync();
      } catch (_) {}
      f.savedPath = null;
    }
    await _writeNote();
    final now = DateTime.now();
    await settings.update((s) {
      s.lastRecovery = '$code · ${saved.length} ${saved.length == 1 ? 'file' : 'files'}';
      s.lastRecoveryAt = now.toIso8601String();
    });
    if (settings.sounds) _playSound(done: true);
    _set(() => stage = Stage.done);
  }

  void stopSaving() => _stopSaving = true;

  /// A short note in the recovered folder, so staff can see later what happened.
  /// No names: just the code, the card's results and the files.
  Future<void> _writeNote() async {
    try {
      final b = StringBuffer()
        ..writeln('Hopper Recovery')
        ..writeln('Code: $code')
        ..writeln('Date: ${DateTime.now()}')
        ..writeln('Card: ${card?.name ?? 'SD card'}, ${card?.sizeLabel ?? ''}')
        ..writeln();
      for (final r in health?.rows ?? <HealthRow>[]) {
        b.writeln('${r.mark.name.toUpperCase()}  ${r.title}');
      }
      b
        ..writeln()
        ..writeln('Files:');
      for (final f in saved) {
        final where = f.fromList ? 'from the card’s list' : 'found by searching';
        b.writeln('${p.basename(f.savedPath ?? f.name)}  ${f.sizeLabel}  ${f.copyMatches == true ? 'copy checked' : 'COPY DIDN’T MATCH'}'
            '${f.opens == null ? '' : '  ${f.opens}'}  ($where${f.note.isEmpty ? '' : '. ${f.note}'})');
      }
      await Directory(shootFolder).create(recursive: true);
      await File(p.join(shootFolder, 'About this recovery.txt')).writeAsString(b.toString());
    } catch (_) {}
  }

  // -------------------------------------------------------------- end
  /// Back to the start. Deletes the card copy unless [keepCopy], and lets go
  /// of the card so it can be taken out.
  Future<void> finish() async {
    if (!keepCopy) {
      await _deleteCopy();
    } else {
      await _src?.close();
      _src = null;
    }
    final c = card;
    if (c != null) {
      await Cards.eject(c);
      _doneWithKey = c.key;
    }
    _set(() {
      stage = Stage.waiting;
      card = null;
      found = [];
      saved = [];
      health = null;
      fsScan = null;
      readResult = null;
      keepCopy = settings.keepCardCopy;
    });
    unawaited(refreshHomeFree());
    await _refreshCards();
  }

  void setKeepCopy(bool v) => _set(() => keepCopy = v);

  Future<void> openShootFolder() => Cards.openFolder(Directory(shootFolder).existsSync() ? shootFolder : destination);

  Future<void> _deleteCopy() async {
    try {
      await _src?.close();
    } catch (_) {}
    _src = null;
    if (imagePath.isEmpty) return;
    try {
      final f = File(imagePath);
      if (f.existsSync()) await f.delete();
      final dir = Directory(p.dirname(imagePath));
      if (dir.existsSync() && dir.listSync().isEmpty) await dir.delete();
    } catch (_) {}
  }

  void _problem(String title, String text, {Stage? back}) => _set(() {
        _problemStep = stepIndex;
        problemTitle = title;
        problemText = text;
        _problemBack = back;
        stage = Stage.problem;
      });

  Stage? _problemBack;

  /// From the problem screen: back to where it makes sense.
  Future<void> leaveProblem() async {
    final back = _problemBack;
    _problemBack = null;
    if (back != null && _src != null) {
      _set(() => stage = back);
      return;
    }
    await _deleteCopy();
    _set(() => stage = card == null ? Stage.waiting : Stage.card);
    await _refreshCards();
  }

  static void _playSound({required bool done}) {
    try {
      if (Platform.isMacOS) {
        Process.start('afplay', [done ? '/System/Library/Sounds/Glass.aiff' : '/System/Library/Sounds/Basso.aiff'],
                mode: ProcessStartMode.detached)
            .ignore();
      } else if (Platform.isWindows) {
        Process.start('powershell', ['-NoProfile', '-Command', '[System.Media.SystemSounds]::Asterisk.Play(); Start-Sleep -m 800'],
                mode: ProcessStartMode.detached)
            .ignore();
      }
    } catch (_) {}
  }
}

/// Gives every screen access to [AppState] and rebuilds them when it changes.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
