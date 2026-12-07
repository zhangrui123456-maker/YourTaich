import 'package:flutter/material.dart';

import 'l10n/strings.dart';
import 'screens/root_gate.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

class YourTaichApp extends StatefulWidget {
  const YourTaichApp({super.key});

  @override
  State<YourTaichApp> createState() => _YourTaichAppState();
}

class _YourTaichAppState extends State<YourTaichApp> {
  late final AppState _state;

  @override
  void initState() {
    super.initState();
    _state = AppState();
    _state.init();
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _state,
      builder: (context, _) {
        final s = Strings(_state.language);
        return MaterialApp(
          title: 'YourTaich',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(_state.accent, Brightness.light),
          darkTheme: AppTheme.build(_state.accent, Brightness.dark),
          themeMode: _state.themeMode,
          locale: Locale(_state.language),
          builder: (context, child) {
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              child: child,
            );
          },
          home: RootGate(state: _state, strings: s),
        );
      },
    );
  }
}
