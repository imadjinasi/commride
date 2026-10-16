import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Light/dark choice: follows the phone by default, and the Rider can pin
/// Terang or Gelap from Profile. Stored on the device only.
class AppearanceController extends ChangeNotifier {
  AppearanceController({ThemeMode initial = ThemeMode.system, this.persist})
    : _mode = initial;

  static const String _key = 'commride.theme_mode';

  /// Saves the choice; null in tests.
  final Future<void> Function(ThemeMode mode)? persist;
  ThemeMode _mode;

  ThemeMode get mode => _mode;

  static Future<AppearanceController> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final ThemeMode initial = ThemeMode.values.firstWhere(
        (ThemeMode mode) => mode.name == prefs.getString(_key),
        orElse: () => ThemeMode.system,
      );
      return AppearanceController(
        initial: initial,
        persist: (ThemeMode mode) => prefs.setString(_key, mode.name),
      );
    } catch (_) {
      return AppearanceController();
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) {
      return;
    }
    _mode = mode;
    notifyListeners();
    try {
      await persist?.call(mode);
    } catch (_) {
      // The choice still applies for this session.
    }
  }
}

class AppearanceScope extends InheritedNotifier<AppearanceController> {
  const AppearanceScope({
    required AppearanceController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  static AppearanceController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppearanceScope>()?.notifier;
}
