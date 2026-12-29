import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Appearance extends ValueNotifier<ThemeMode> {
  Appearance() : super(ThemeMode.dark);

  static const _key = 'resq.theme';
  late final _preferences = SharedPreferencesAsync();
  bool _selected = false;
  bool _disposed = false;

  Future<void> restore() async {
    try {
      final saved = await _preferences.getString(_key);
      if (!_disposed && !_selected && saved == 'light') value = ThemeMode.light;
    } catch (_) {
      // The default theme remains available if device storage is blocked.
    }
  }

  Future<void> toggle() async {
    _selected = true;
    value = value == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    try {
      await _preferences.setString(_key, value.name);
    } catch (_) {
      // The current session still keeps the selected appearance.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class AppearanceScope extends InheritedNotifier<Appearance> {
  const AppearanceScope({
    super.key,
    required Appearance appearance,
    required super.child,
  }) : super(notifier: appearance);

  static Appearance? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppearanceScope>()?.notifier;
}

class AppearanceButton extends StatelessWidget {
  const AppearanceButton({super.key});

  @override
  Widget build(BuildContext context) {
    final appearance = AppearanceScope.of(context);
    if (appearance == null) return const SizedBox.shrink();
    final dark = appearance.value == ThemeMode.dark;
    return IconButton(
      tooltip: dark ? 'Use light mode' : 'Use dark mode',
      onPressed: appearance.toggle,
      icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
    );
  }
}
