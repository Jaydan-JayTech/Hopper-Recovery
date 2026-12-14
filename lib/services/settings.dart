import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The few things staff might want to change once, then forget.
class Settings extends ChangeNotifier {
  late SharedPreferences _prefs;

  ThemeMode themeMode = ThemeMode.system;

  /// 'classic' (cream, chunky) or 'pro' (dark, like an editing app). Same as Hopper.
  String design = 'classic';
  bool get pro => design == 'pro';

  /// The last recovery, for the Pro start screen: "GREEN-FOX-18 · 36 files".
  String lastRecovery = '';
  String lastRecoveryAt = '';
  bool reduceMotion = false;
  bool sounds = true;

  /// Where card copies and recovered footage go (a "Recovered" folder is made inside).
  String destination = '';

  /// Keep the card copy after saving, so you can look again later.
  bool keepCardCopy = false;

  // Updates: the same choices as Hopper.
  String updateMode = 'auto'; // 'auto', 'ask' or 'off'
  int updateStartHour = 1;
  int updateEndHour = 5;
  bool betaUpdates = false;
  bool undoBadUpdate = true;
  bool showWhatsNew = true;
  String lastSeenVersion = '';
  String whatsNewUntil = '';

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    themeMode = ThemeMode.values[(_prefs.getInt('themeMode') ?? 0).clamp(0, ThemeMode.values.length - 1)];
    reduceMotion = _prefs.getBool('reduceMotion') ?? false;
    design = _prefs.getString('design') == 'pro' ? 'pro' : 'classic';
    lastRecovery = _prefs.getString('lastRecovery') ?? '';
    lastRecoveryAt = _prefs.getString('lastRecoveryAt') ?? '';
    sounds = _prefs.getBool('sounds') ?? true;
    destination = _prefs.getString('destination') ?? '';
    keepCardCopy = _prefs.getBool('keepCardCopy') ?? false;
    updateMode = _prefs.getString('updateMode') ?? 'auto';
    updateStartHour = (_prefs.getInt('updateStartHour') ?? 1).clamp(0, 23);
    updateEndHour = (_prefs.getInt('updateEndHour') ?? 5).clamp(0, 23);
    betaUpdates = _prefs.getBool('betaUpdates') ?? false;
    undoBadUpdate = _prefs.getBool('undoBadUpdate') ?? true;
    showWhatsNew = _prefs.getBool('showWhatsNew') ?? true;
    lastSeenVersion = _prefs.getString('lastSeenVersion') ?? '';
    whatsNewUntil = _prefs.getString('whatsNewUntil') ?? '';
  }

  Future<void> update(void Function(Settings s) change) async {
    change(this);
    await _prefs.setInt('themeMode', themeMode.index);
    await _prefs.setBool('reduceMotion', reduceMotion);
    await _prefs.setString('design', design);
    await _prefs.setString('lastRecovery', lastRecovery);
    await _prefs.setString('lastRecoveryAt', lastRecoveryAt);
    await _prefs.setBool('sounds', sounds);
    await _prefs.setString('destination', destination);
    await _prefs.setBool('keepCardCopy', keepCardCopy);
    await _prefs.setString('updateMode', updateMode);
    await _prefs.setInt('updateStartHour', updateStartHour);
    await _prefs.setInt('updateEndHour', updateEndHour);
    await _prefs.setBool('betaUpdates', betaUpdates);
    await _prefs.setBool('undoBadUpdate', undoBadUpdate);
    await _prefs.setBool('showWhatsNew', showWhatsNew);
    await _prefs.setString('lastSeenVersion', lastSeenVersion);
    await _prefs.setString('whatsNewUntil', whatsNewUntil);
    notifyListeners();
  }

  /// True if [now] is inside the overnight update window (it can wrap midnight).
  bool inUpdateWindow(DateTime now) {
    final h = now.hour;
    if (updateStartHour == updateEndHour) return true;
    return updateStartHour < updateEndHour
        ? h >= updateStartHour && h < updateEndHour
        : h >= updateStartHour || h < updateEndHour;
  }
}
