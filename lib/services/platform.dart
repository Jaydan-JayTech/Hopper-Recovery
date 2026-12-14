import 'dart:io' show Platform;

/// True on Windows. Safe to call anywhere (it is false in a web preview,
/// where Platform isn't available).
bool get onWindows {
  try {
    return Platform.isWindows;
  } catch (_) {
    return false;
  }
}
