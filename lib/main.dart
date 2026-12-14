import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'screens/pro_frame.dart';
import 'screens/result_screens.dart';
import 'screens/settings_dialog.dart';
import 'screens/start_screens.dart';
import 'screens/update_dialog.dart';
import 'screens/work_screens.dart';
import 'services/settings.dart';
import 'theme.dart';
import 'widgets/common.dart';
import 'widgets/motion.dart';
import 'widgets/top_bar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = Settings();
  await settings.load();
  final state = AppState(settings);
  runApp(RecoveryApp(settings: settings, state: state));
  await state.start();
}

class RecoveryApp extends StatelessWidget {
  const RecoveryApp({super.key, required this.settings, required this.state});
  final Settings settings;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        Motion.reduce = settings.reduceMotion;
        // Same switch as main Hopper: Pro is always dark, and its type is Inter.
        final pro = settings.design == 'pro';
        HopperType.pro = pro;
        return MaterialApp(
          title: 'Hopper Recovery',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light, pro: pro),
          darkTheme: buildTheme(Brightness.dark, pro: pro),
          themeMode: pro ? ThemeMode.dark : settings.themeMode,
          home: AppScope(state: state, child: const Shell()),
        );
      },
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  late final AppLifecycleListener _life;
  bool _asking = false;

  /// Closing while the card is being read or footage saved: check first.
  Future<AppExitResponse> _onExitRequested() async {
    final state = AppScope.read(context);
    if (!state.busy) return AppExitResponse.exit;
    if (_asking) return AppExitResponse.cancel;
    _asking = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        final c = HopperColors.of(context);
        return AlertDialog(
          title: Text('Stop and close?', style: display(26, c.ink)),
          content: Text('Hopper Recovery is still working. The card is fine, but you’ll need to start again.', style: body(15, c.soft)),
          actions: [
            ChunkyButton(label: 'Keep going', height: 44, onPressed: () => Navigator.of(context).pop(false)),
            ChunkyButton(label: 'Stop and close', kind: ButtonStyleKind.dark, height: 44, onPressed: () => Navigator.of(context).pop(true)),
          ],
        );
      },
    );
    _asking = false;
    if (ok != true) return AppExitResponse.cancel;
    state.stopReading();
    state.stopLooking();
    state.stopSaving();
    return AppExitResponse.exit;
  }

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onExitRequested: _onExitRequested);
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  static String _label(AppState s) => switch (s.stage) {
        Stage.waiting || Stage.card => 'STAFF · SD CARD HELP',
        Stage.whereTo => s.goal == Goal.find ? 'FIND LOST FOOTAGE' : 'HEALTH CHECK',
        Stage.reading => 'READING THE CARD',
        Stage.health => 'HEALTH CHECK',
        Stage.looking || Stage.pick || Stage.saving || Stage.done => 'FIND LOST FOOTAGE · ${s.code}',
        Stage.problem => 'SOMETHING WENT WRONG',
      };

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = HopperColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final Widget screen = switch (state.stage) {
      Stage.waiting => const WaitingScreen(),
      Stage.card => const CardScreen(),
      Stage.whereTo => const WhereToScreen(),
      Stage.reading => const ReadingScreen(),
      Stage.health => const HealthScreen(),
      Stage.looking => const LookingScreen(),
      Stage.pick => const PickScreen(),
      Stage.saving => const SavingScreen(),
      Stage.done => const DoneScreen(),
      Stage.problem => const ProblemScreen(),
    };
    if (c.pro) {
      // Pro: a dashboard before a card goes in, then the steps sidebar.
      final Widget body = state.stage == Stage.waiting ? const ProStartScreen() : ProShell(child: screen);
      return Scaffold(
        backgroundColor: c.bg,
        body: AnimatedSwitcher(
          duration: Motion.d(context, 320),
          transitionBuilder: Motion.screenTransition,
          child: KeyedSubtree(key: ValueKey('${state.stage}-${state.card?.key}'), child: body),
        ),
      );
    }
    return Scaffold(
      backgroundColor: c.bg,
      body: Column(children: [
        HopperTopBar(
          title: 'Hopper Recovery',
          middle: Text(_label(state), style: mono(13, c.muted)),
          trailing: [
            if (state.updater.available != null && !state.busy)
              ChunkyButton(
                label: 'Update ${state.updater.available!.version}',
                icon: Icons.system_update_alt,
                kind: ButtonStyleKind.primary,
                height: 44,
                onPressed: () => showUpdateDialog(context, state.updater),
              ),
            SquareIconButton(
              icon: dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              tooltip: dark ? 'Light mode' : 'Dark mode',
              onPressed: () => state.settings.update((s) => s.themeMode = dark ? ThemeMode.light : ThemeMode.dark),
            ),
            SquareIconButton(icon: Icons.settings_outlined, tooltip: 'Settings', onPressed: () => showSettings(context)),
          ],
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: Motion.d(context, 320),
            transitionBuilder: Motion.screenTransition,
            child: KeyedSubtree(key: ValueKey('${state.stage}-${state.card?.key}'), child: screen),
          ),
        ),
      ]),
    );
  }
}
