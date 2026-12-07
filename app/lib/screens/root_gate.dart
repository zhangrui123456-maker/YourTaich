import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/brand_mark.dart';
import 'home/web_home.dart';
import 'local_runtime_gate.dart';
import 'onboarding/onboarding_flow.dart';

class RootGate extends StatelessWidget {
  final AppState state;
  final Strings strings;
  const RootGate({super.key, required this.state, required this.strings});

  @override
  Widget build(BuildContext context) {
    if (!state.loaded) {
      return const _Splash();
    }
    if (!state.onboardingDone) {
      return OnboardingFlow(state: state, strings: strings);
    }
    if (state.hostMode == 'remote') {
      return WebHome(
        key: ValueKey('remote-${state.remoteUrl}'),
        state: state,
        strings: strings,
        baseUrl: AppState.normalizeUrl(state.remoteUrl),
        remote: true,
      );
    }
    final status = state.runtime.status;
    if (status.isRunning) {
      return WebHome(
        key: ValueKey('local-${status.url}'),
        state: state,
        strings: strings,
        baseUrl: status.url!,
        remote: false,
      );
    }
    return LocalRuntimeGate(state: state, strings: strings);
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BrandMark(size: 64),
            const SizedBox(height: 18),
            Text('YourTaich', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: theme.colorScheme.primary.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
