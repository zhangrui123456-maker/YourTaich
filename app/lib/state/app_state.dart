import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../runtime/runtime_controller.dart';
import '../theme/app_theme.dart';

class AppState extends ChangeNotifier {
  static const _kOnboarding = 'onboarding_done';
  static const _kLanguage = 'language';
  static const _kThemeMode = 'theme_mode';
  static const _kAccent = 'accent';
  static const _kHostMode = 'host_mode';
  static const _kRemoteUrl = 'remote_url';
  static const _kHandleDock = 'handle_dock';
  static const _kHandleY = 'handle_y';

  final RuntimeController runtime = RuntimeController();

  bool loaded = false;
  bool onboardingDone = false;
  String language = 'zh';
  ThemeMode themeMode = ThemeMode.system;
  String accent = Accents.mist.id;
  String hostMode = 'local'; // local | remote
  String remoteUrl = '';
  String handleDock = 'left'; // left | right
  double handleY = 0.58;

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    onboardingDone = _prefs?.getBool(_kOnboarding) ?? false;
    language = _prefs?.getString(_kLanguage) ?? 'zh';
    themeMode = switch (_prefs?.getString(_kThemeMode)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    accent = _prefs?.getString(_kAccent) ?? Accents.mist.id;
    hostMode = _prefs?.getString(_kHostMode) ?? 'local';
    remoteUrl = _prefs?.getString(_kRemoteUrl) ?? '';
    handleDock = _prefs?.getString(_kHandleDock) ?? 'left';
    handleY = (_prefs?.getDouble(_kHandleY) ?? 0.58).clamp(0.1, 0.9);
    runtime.addListener(_onRuntime);
    await runtime.init();
    loaded = true;
    notifyListeners();
  }

  void _onRuntime() => notifyListeners();

  Future<void> setOnboardingDone(bool value) async {
    onboardingDone = value;
    await _prefs?.setBool(_kOnboarding, value);
    notifyListeners();
  }

  Future<void> setLanguage(String value) async {
    language = value;
    await _prefs?.setString(_kLanguage, value);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode value) async {
    themeMode = value;
    await _prefs?.setString(
      _kThemeMode,
      switch (value) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      },
    );
    notifyListeners();
  }

  Future<void> setAccent(String value) async {
    accent = value;
    await _prefs?.setString(_kAccent, value);
    notifyListeners();
  }

  Future<void> setHostMode(String value) async {
    hostMode = value;
    await _prefs?.setString(_kHostMode, value);
    notifyListeners();
  }

  Future<void> setRemoteUrl(String value) async {
    remoteUrl = value;
    await _prefs?.setString(_kRemoteUrl, value);
    notifyListeners();
  }

  Future<void> setHandleAnchor({required String dock, required double y}) async {
    final nextDock = dock == 'right' ? 'right' : 'left';
    final nextY = y.clamp(0.1, 0.9);
    if (nextDock == handleDock && (nextY - handleY).abs() < 0.001) return;
    handleDock = nextDock;
    handleY = nextY;
    await _prefs?.setString(_kHandleDock, nextDock);
    await _prefs?.setDouble(_kHandleY, nextY);
  }

  Future<void> resetOnboarding() async {
    onboardingDone = false;
    await _prefs?.setBool(_kOnboarding, false);
    notifyListeners();
  }

  String get effectiveBaseUrl {
    if (hostMode == 'remote') return normalizeUrl(remoteUrl);
    return runtime.status.url ?? 'http://127.0.0.1:3080';
  }

  static String normalizeUrl(String raw) {
    var value = raw.trim();
    if (value.isEmpty) return '';
    if (!value.startsWith('http://') && !value.startsWith('https://')) {
      value = 'http://$value';
    }
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    return value;
  }

  @override
  void dispose() {
    runtime.removeListener(_onRuntime);
    runtime.dispose();
    super.dispose();
  }
}
