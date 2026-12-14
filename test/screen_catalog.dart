// Every screen of Hopper Recovery with made-up data, for the layout tests.
// Nothing here touches a card or the disk.

import 'package:flutter/widgets.dart';
import 'package:hopper_recovery/app_state.dart';
import 'package:hopper_recovery/main.dart';
import 'package:hopper_recovery/services/cards.dart';
import 'package:hopper_recovery/services/found.dart';
import 'package:hopper_recovery/services/health.dart';
import 'package:hopper_recovery/services/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

const scenarios = [
  'waiting',
  'card',
  'card-two',
  'card-too-big',
  'where-to',
  'where-to-problem',
  'reading',
  'health-bad',
  'health-good',
  'looking',
  'pick',
  'pick-nothing',
  'saving',
  'done',
  'problem',
];

const _gb = 1000 * 1000 * 1000;

CardInfo _card(
        {String id = 'disk4',
        String name = 'SanDisk Extreme PRO',
        int size = 128 * _gb}) =>
    CardInfo(id: id, name: name, size: size, bus: 'SD slot', locked: false);

List<FoundFile> _files(int n) => [
      for (var i = 0; i < n; i++)
        FoundFile(
          name: i % 7 == 6
              ? 'Found ${(i + 1).toString().padLeft(4, '0')}.MP4'
              : 'C00${(41 - i).toString().padLeft(2, '0')}.MP4',
          type: i % 9 == 8
              ? MediaType.photo
              : (i % 11 == 10 ? MediaType.audio : MediaType.video),
          offset: i * 3 * _gb,
          length: (1.2 * _gb).round() + i * 37000000,
          fromList: i % 7 != 6,
          date: i % 7 == 6 ? null : DateTime(2026, 12, 10, 14, i),
          state: i % 5 == 2
              ? FoundState.part
              : (i % 13 == 12 ? FoundState.unfinished : FoundState.whole),
          note: i % 5 == 2
              ? 'Some of it has been written over by newer files.'
              : '',
        )..selected = i < 8,
    ];

HealthReport _health({required bool bad}) => HealthReport([
      if (bad) ...[
        HealthRow(Mark.bad, 'Real size: only about 32 GB works',
            'It says it’s 256 GB. This looks like a fake card. Anything past 32 GB gets lost.'),
        HealthRow(Mark.bad, 'Bad areas: 37 found',
            '1.2 GB couldn’t be read. Anything stored there can’t be saved.'),
      ] else ...[
        HealthRow(Mark.ok, 'Bad areas: none',
            'Every part of the card read without a problem.'),
        HealthRow(Mark.ok, 'Real size: no sign of a fake',
            'It reads as 128 GB. Only a full write test can be 100% sure, and that wipes the card, so it isn’t done here.'),
      ],
      HealthRow(Mark.ok, 'Read speed: 64 MB/s',
          'How fast the card gave its footage back, in this card reader. (Recording speed isn’t tested.)'),
      HealthRow(Mark.warn, 'File system: exFAT, with problems',
          'The backup copy of the card’s start doesn’t match. Once your footage is saved, format the card in the camera.'),
    ]);

/// Builds the whole app on one screen. [design] is 'classic' or 'pro'.
Future<Widget> scenarioApp(String name, String design,
    {bool dark = false}) async {
  SharedPreferences.setMockInitialValues({
    'design': design,
    'reduceMotion': true,
    'themeMode': dark ? 2 : 1,
    'destination': '/Volumes/Media/Footage',
    'lastRecovery': 'GREEN-FOX-18 · 36 files',
    'lastRecoveryAt': '2026-12-12T15:20:00',
  });
  final settings = Settings();
  await settings.load();
  final s = AppState(settings)
    ..destination = settings.destination
    ..homeFree = 1400 * _gb
    ..code = 'GREEN-FOX-18'
    ..shootFolder =
        '/Volumes/Media/Footage/Recovered/2026-12-13 GREEN-FOX-18 - Recovered';

  void withCard() {
    s.card = _card();
    s.cards = [s.card!];
  }

  switch (name) {
    case 'waiting':
      s.stage = Stage.waiting;
    case 'card':
      withCard();
      s.stage = Stage.card;
    case 'card-two':
      withCard();
      s.cards = [
        s.card!,
        _card(id: 'disk5', name: 'Lexar Professional', size: 64 * _gb)
      ];
      s.stage = Stage.card;
    case 'card-too-big':
      s.card = _card(name: 'Samsung T7', size: 1000 * _gb);
      s.cards = [s.card!];
      s.stage = Stage.card;
    case 'where-to':
      withCard();
      s.destFree = 1400 * _gb;
      s.stage = Stage.whereTo;
    case 'where-to-problem':
      withCard();
      s.destFree = 90 * _gb;
      s.destProblem = 'Not enough space. It needs 130 GB free and has 90 GB.';
      s.stage = Stage.whereTo;
    case 'reading':
      withCard();
      s.readDone = 71600000000;
      s.readBad = 0;
      s.readStarted = DateTime.now().subtract(const Duration(seconds: 820));
      s.readPhase = 'Reading the card';
      s.stage = Stage.reading;
    case 'health-bad':
      withCard();
      s.goal = Goal.health;
      s.health = _health(bad: true);
      s.stage = Stage.health;
    case 'health-good':
      withCard();
      s.goal = Goal.health;
      s.health = _health(bad: false);
      s.stage = Stage.health;
    case 'looking':
      withCard();
      s.found = _files(9);
      s.lookProgress = 0.41;
      s.stage = Stage.looking;
    case 'pick':
      withCard();
      s.found = _files(30);
      s.stage = Stage.pick;
    case 'pick-nothing':
      withCard();
      s.found = [];
      s.health = _health(bad: false);
      s.stage = Stage.pick;
    case 'saving':
      withCard();
      s.found = _files(30);
      s.saveDone = 2 * 9 * _gb;
      s.saveTotal = 2 * 18 * _gb;
      s.saving = s.found[3];
      s.stage = Stage.saving;
    case 'done':
      withCard();
      s.saved = _files(12)
        ..forEach((f) {
          f.copyMatches = true;
          f.opens = 'opens';
        });
      s.stage = Stage.done;
    case 'problem':
      withCard();
      s.problemTitle = 'We couldn’t read the card.';
      s.problemText = 'The card came out. Put it back in and start again.';
      s.stage = Stage.problem;
  }
  return RecoveryApp(settings: settings, state: s);
}
