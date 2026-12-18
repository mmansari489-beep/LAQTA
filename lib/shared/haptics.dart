import 'package:flutter/services.dart';

/// Small, safe haptic helpers. Never throws (no vibrator, tests, web).
abstract final class Haptics {
  /// Light tick: buttons, chips, toggles.
  static void tap() => _run(HapticFeedback.selectionClick);

  /// Firm bump: a main action finished (ad ready, copied, saved).
  static void success() => _run(HapticFeedback.mediumImpact);

  /// Heavy bump: something went wrong.
  static void warning() => _run(HapticFeedback.heavyImpact);

  static Future<void> _run(Future<void> Function() f) async {
    try {
      await f();
    } on Object {
      // ignore: haptics are best-effort
    }
  }
}
