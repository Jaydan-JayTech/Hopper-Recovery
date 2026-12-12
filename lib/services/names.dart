import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

// Same words and shape as Hopper's shoot codes, so Hopper's "Find my footage"
// can find recovered footage too.
const _colours = ['RED', 'ORANGE', 'YELLOW', 'GREEN', 'BLUE', 'PURPLE', 'PINK', 'BLACK'];
const _animals = ['FOX', 'OWL', 'CAT', 'DOG', 'BEAR', 'FROG', 'LION', 'DUCK', 'SHARK', 'BEE', 'WHALE', 'PANDA'];
final _rng = Random.secure();

/// A random, friendly code like GREEN-FOX-18.
String newCode() =>
    '${_colours[_rng.nextInt(_colours.length)]}-${_animals[_rng.nextInt(_animals.length)]}-${10 + _rng.nextInt(90)}';

String dateStamp(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "2026-12-12 GREEN-FOX-18 - Recovered", the same pattern as a Hopper shoot.
String recoveredFolderName(DateTime d, String code) => '${dateStamp(d)} $code - Recovered';

/// Picks a code whose folder doesn't exist yet under [recoveredRoot].
String freshCode(String recoveredRoot, DateTime d) {
  for (var i = 0; i < 50; i++) {
    final c = newCode();
    if (!Directory(p.join(recoveredRoot, recoveredFolderName(d, c))).existsSync()) return c;
  }
  return newCode();
}

const _reserved = {
  'CON', 'PRN', 'AUX', 'NUL', 'COM1', 'COM2', 'COM3', 'COM4', 'COM5', 'COM6', 'COM7', 'COM8', 'COM9',
  'LPT1', 'LPT2', 'LPT3', 'LPT4', 'LPT5', 'LPT6', 'LPT7', 'LPT8', 'LPT9'
};

/// Makes a file name from a damaged card safe to save on macOS and Windows:
/// no folders ("../"), no characters Windows refuses, no control characters,
/// no reserved names like CON, and not too long.
String safeFileName(String raw) {
  final buf = StringBuffer();
  for (final r in raw.runes) {
    if (r < 32 || r == 127 || '<>:"/\\|?*'.contains(String.fromCharCode(r))) {
      buf.write('_');
    } else {
      buf.writeCharCode(r);
    }
  }
  var name = buf.toString().trim();
  while (name.endsWith('.') || name.endsWith(' ')) {
    name = name.substring(0, name.length - 1);
  }
  while (name.startsWith('.')) {
    name = name.substring(1);
  }
  if (name.isEmpty) name = 'Found file';
  final dot = name.lastIndexOf('.');
  final base = dot > 0 ? name.substring(0, dot) : name;
  if (_reserved.contains(base.toUpperCase())) name = '_$name';
  if (name.length > 120) {
    final ext = dot > 0 && name.length - dot <= 8 ? name.substring(dot) : '';
    name = name.substring(0, 120 - ext.length) + ext;
  }
  return name;
}

/// [folder]/[name], or "name (2).ext" etc. if that's taken.
String uniquePath(String folder, String name) {
  var path = p.join(folder, name);
  if (!File(path).existsSync()) return path;
  final ext = p.extension(name);
  final base = p.basenameWithoutExtension(name);
  for (var i = 2; i < 10000; i++) {
    path = p.join(folder, '$base ($i)$ext');
    if (!File(path).existsSync()) return path;
  }
  return p.join(folder, '$base ${DateTime.now().millisecondsSinceEpoch}$ext');
}
