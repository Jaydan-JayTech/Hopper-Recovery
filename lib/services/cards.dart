import 'dart:convert';
import 'dart:io';

import 'bytes.dart';

/// The biggest card Hopper Recovery will touch: 512 GB cards, with a little room.
/// Anything bigger (a 1 TB card, an external drive) is refused.
const maxCardBytes = 520 * 1000 * 1000 * 1000;

/// A card in a card reader, found by its whole-disk device (not its volume).
class CardInfo {
  CardInfo({
    required this.id,
    required this.name,
    required this.size,
    required this.bus,
    required this.locked,
    this.serial = '',
  });

  /// macOS: "disk4". Windows: the disk number, e.g. "2".
  final String id;
  final String name;
  final int size;
  final String bus;

  /// The lock switch is on (or the reader says the card is read-only).
  final bool locked;
  final String serial;

  bool get tooBig => size > maxCardBytes;

  /// Same card in the same slot (used to notice when it comes out).
  String get key => '$id|$size|$serial';

  String get sizeLabel => formatBytes(size);

  /// The card's raw device, read directly so the computer's own file system
  /// (which likes to write hidden files) is never involved.
  String get rawPath => Platform.isWindows ? r'\\.\PhysicalDrive' + id : '/dev/r$id';

  static bool validId(String id) =>
      Platform.isWindows ? RegExp(r'^\d{1,3}$').hasMatch(id) : RegExp(r'^disk\d{1,3}$').hasMatch(id);
}

/// Finds cards. Only removable or external disks that aren't the computer's
/// own start-up disk are listed. Size is checked later so a too-big card can
/// be explained instead of just ignored.
class Cards {
  static Future<List<CardInfo>> list() async {
    try {
      if (Platform.isMacOS) return await _mac();
      if (Platform.isWindows) return await _windows();
    } catch (_) {}
    return [];
  }

  // ---------------------------------------------------------------- macOS
  static Future<List<CardInfo>> _mac() async {
    final r = await Process.run('diskutil', ['list', '-plist', 'physical']);
    if (r.exitCode != 0) return [];
    final xml = r.stdout as String;
    final whole = RegExp(r'<key>WholeDisks</key>\s*<array>(.*?)</array>', dotAll: true).firstMatch(xml);
    if (whole == null) return [];
    final ids = RegExp(r'<string>(disk\d+)</string>').allMatches(whole.group(1)!).map((m) => m.group(1)!).toList();
    final out = <CardInfo>[];
    for (final id in ids) {
      if (id == 'disk0') continue; // always the built-in drive
      final info = await Process.run('diskutil', ['info', '-plist', id]);
      if (info.exitCode != 0) continue;
      final x = info.stdout as String;
      final internal = plistBool(x, 'Internal') ?? true;
      final removable = (plistBool(x, 'RemovableMedia') ?? false) || (plistBool(x, 'Removable') ?? false);
      final ejectable = plistBool(x, 'Ejectable') ?? false;
      final bus = plistString(x, 'BusProtocol') ?? '';
      final size = plistInt(x, 'TotalSize') ?? plistInt(x, 'Size') ?? 0;
      final virtual = (plistString(x, 'VirtualOrPhysical') ?? '').toLowerCase() == 'virtual';
      if (virtual || size <= 0) continue;
      // Cards have removable media. External SSDs and hard drives don't, so a
      // staff member's own drive is never mistaken for a card.
      final cardLike = removable || bus == 'Secure Digital';
      if (!cardLike) continue;
      if (internal && !removable && bus != 'Secure Digital') continue; // built-in drives
      if (!ejectable && !removable && internal) continue;
      out.add(CardInfo(
        id: id,
        name: _niceName(plistString(x, 'MediaName') ?? '', bus),
        size: size,
        bus: bus == 'Secure Digital' ? 'SD slot' : bus,
        locked: plistBool(x, 'WritableMedia') == false,
      ));
    }
    return out;
  }

  // -------------------------------------------------------------- Windows
  static Future<List<CardInfo>> _windows() async {
    const script = r'''
# Card readers report "Removable Media". External SSDs and hard drives don't,
# so a staff member's own drive is never mistaken for a card.
$rem = @{}
Get-CimInstance Win32_DiskDrive | ForEach-Object { $rem[[int]$_.Index] = "$($_.MediaType)" }
$d = @(Get-Disk | Where-Object { -not $_.IsBoot -and -not $_.IsSystem -and $_.Size -gt 0 -and (("$($_.BusType)" -in @('SD','MMC')) -or ("$($_.BusType)" -eq 'USB' -and $rem[[int]$_.Number] -like 'Removable*')) } |
  Select-Object Number, FriendlyName, Size, @{n='Bus';e={"$($_.BusType)"}}, IsReadOnly, SerialNumber)
ConvertTo-Json -InputObject $d -Compress
''';
    final r = await Process.run('powershell', ['-NoProfile', '-NonInteractive', '-Command', script]);
    if (r.exitCode != 0) return [];
    final text = (r.stdout as String).trim();
    if (text.isEmpty) return [];
    final decoded = jsonDecode(text);
    final list = decoded is List ? decoded : [decoded];
    final out = <CardInfo>[];
    for (final e in list) {
      if (e is! Map) continue;
      final number = (e['Number'] as num?)?.toInt();
      final size = (e['Size'] as num?)?.toInt() ?? 0;
      if (number == null || size <= 0) continue;
      final bus = '${e['Bus'] ?? ''}';
      out.add(CardInfo(
        id: '$number',
        name: _niceName('${e['FriendlyName'] ?? ''}', bus),
        size: size,
        bus: bus == 'SD' || bus == 'MMC' ? 'SD slot' : bus,
        locked: e['IsReadOnly'] == true,
        serial: '${e['SerialNumber'] ?? ''}'.trim(),
      ));
    }
    return out;
  }

  static String _niceName(String raw, String bus) {
    final n = raw.trim();
    if (n.isEmpty || n.toLowerCase().contains('reader') || n.toLowerCase().contains('generic')) {
      return bus == 'USB' ? 'Card in a USB reader' : 'SD card';
    }
    return n;
  }

  /// The whole disk that holds [path] ("disk5" / "3"), so we can refuse to save
  /// onto the card we are recovering from. Null if it can't be worked out.
  static Future<String?> diskOfPath(String path) async {
    try {
      if (Platform.isMacOS) {
        final r = await Process.run('df', [path]);
        final m = RegExp(r'/dev/(disk\d+)').firstMatch(r.stdout as String);
        return m?.group(1);
      }
      if (Platform.isWindows) {
        final m = RegExp(r'^([A-Za-z]):').firstMatch(path);
        if (m == null) return null; // network share: never a card
        final r = await Process.run('powershell', [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          '(Get-Partition -DriveLetter ${m.group(1)} -ErrorAction SilentlyContinue).DiskNumber'
        ]);
        final t = (r.stdout as String).trim();
        return RegExp(r'^\d+$').hasMatch(t) ? t : null;
      }
    } catch (_) {}
    return null;
  }

  /// Free bytes on the drive holding [path], or null if unknown.
  static Future<int?> freeSpace(String path) async {
    try {
      if (Platform.isMacOS) {
        final r = await Process.run('df', ['-k', path]);
        final lines = (r.stdout as String).trim().split('\n');
        if (lines.length < 2) return null;
        final parts = lines[1].split(RegExp(r'\s+'));
        if (parts.length < 4) return null;
        return int.parse(parts[3]) * 1024;
      }
      if (Platform.isWindows) {
        final m = RegExp(r'^([A-Za-z]):').firstMatch(path);
        if (m == null) return null;
        final r = await Process.run('powershell', [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          '(Get-PSDrive ${m.group(1)}).Free'
        ]);
        return int.tryParse((r.stdout as String).trim());
      }
    } catch (_) {}
    return null;
  }

  static Future<void> openFolder(String path) async {
    try {
      await Process.run(Platform.isWindows ? 'explorer' : 'open', [path]);
    } catch (_) {}
  }

  /// macOS: lets go of the card so it can be pulled out. Windows: nothing to do
  /// (we never opened the card's drive letter).
  static Future<void> eject(CardInfo card) async {
    if (!Platform.isMacOS || !CardInfo.validId(card.id)) return;
    try {
      await Process.run('diskutil', ['eject', '/dev/${card.id}']);
    } catch (_) {}
  }
}

// Tiny readers for the flat plists that `diskutil info -plist` prints.
String? plistString(String xml, String key) {
  final m = RegExp('<key>${RegExp.escape(key)}</key>\\s*<string>([^<]*)</string>').firstMatch(xml);
  if (m == null) return null;
  return m.group(1)!.replaceAll('&amp;', '&').replaceAll('&lt;', '<').replaceAll('&gt;', '>');
}

int? plistInt(String xml, String key) {
  final m = RegExp('<key>${RegExp.escape(key)}</key>\\s*<integer>(-?\\d+)</integer>').firstMatch(xml);
  return m == null ? null : int.tryParse(m.group(1)!);
}

bool? plistBool(String xml, String key) {
  final m = RegExp('<key>${RegExp.escape(key)}</key>\\s*<(true|false)/>').firstMatch(xml);
  return m == null ? null : m.group(1) == 'true';
}
