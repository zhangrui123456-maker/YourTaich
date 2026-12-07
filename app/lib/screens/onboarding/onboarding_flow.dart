import 'dart:async';

import 'package:flutter/material.dart';
import '../../l10n/strings.dart';
import '../../runtime/runtime_controller.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../util/probe.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/brand_mark.dart';

/// First-run flow. Host choice starts the local runtime install immediately so
/// the wait overlaps the remaining steps (the dsh-Go onboarding pattern).
class OnboardingFlow extends StatefulWidget {
  final AppState state;
  final Strings strings;
  const OnboardingFlow({super.key, required this.state, required this.strings});

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  final PageController _page = PageController();
  int _index = 0;
  bool _installRequested = false;
  final _remoteController = TextEditingController();
  bool _testing = false;
  String? _testError;
  bool _testedOk = false;

  Strings get s => widget.strings;
  AppState get app => widget.state;

  @override
  void initState() {
    super.initState();
    _remoteController.text = app.remoteUrl;
    app.runtime.addListener(_onRuntime);
  }

  @override
  void dispose() {
    app.runtime.removeListener(_onRuntime);
    _page.dispose();
    _remoteController.dispose();
    super.dispose();
  }

  void _onRuntime() {
    if (mounted) setState(() {});
  }

  void _next() {
    if (_index < 3) {
      _page.animateToPage(_index + 1,
          duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    }
  }

  void _back() {
    if (_index > 0) {
      _page.animateToPage(_index - 1,
          duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
    }
  }

  Future<void> _chooseLocal() async {
    await app.setHostMode('local');
    _startInstallIfNeeded();
    _next();
  }

  Future<void> _chooseRemote() async {
    await app.setHostMode('remote');
    _next();
  }

  void _startInstallIfNeeded() {
    final status = app.runtime.status;
    if (status.phase == RuntimePhase.notInstalled && !_installRequested) {
      _installRequested = true;
      app.runtime.install();
    } else if (status.phase == RuntimePhase.installed && !status.isRunning) {
      app.runtime.start();
    }
  }

  Future<void> _finish() async {
    if (app.hostMode == 'remote') {
      final url = AppState.normalizeUrl(_remoteController.text);
      if (url.isEmpty) return;
      await app.setRemoteUrl(url);
      if (!_testedOk) {
        final ok = await _test(url, silent: true);
        if (!ok) return;
      }
    } else {
      _startInstallIfNeeded();
    }
    await app.setOnboardingDone(true);
  }

  Future<bool> _test(String url, {bool silent = false}) async {
    setState(() {
      _testing = true;
      _testError = null;
    });
    final ok = await ServerProbe.check(url);
    if (!mounted) return ok;
    setState(() {
      _testing = false;
      _testedOk = ok;
      _testError = ok ? null : s.t('remote.failed');
    });
    if (!ok && !silent) {
      // The inline error is enough.
    }
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
              child: Row(
                children: [
                  if (_index > 0 && _index < 3)
                    IconButton(
                      onPressed: _back,
                      icon: const Icon(Icons.arrow_back_rounded),
                      tooltip: s.t('common.back'),
                    )
                  else
                    const SizedBox(width: 8),
                  const Spacer(),
                  for (var i = 0; i < 4; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.only(left: 6),
                      width: i == _index ? 22 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: i == _index
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outline.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _page,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _index = i),
                children: [
                  _WelcomeStep(strings: s, onNext: _next),
                  _HostStep(
                    strings: s,
                    hostMode: app.hostMode,
                    onLocal: _chooseLocal,
                    onRemote: _chooseRemote,
                  ),
                  _AppearanceStep(state: app, strings: s, onNext: _next),
                  _FinishStep(
                    state: app,
                    strings: s,
                    remoteController: _remoteController,
                    testing: _testing,
                    testError: _testError,
                    onTest: () => _test(AppState.normalizeUrl(_remoteController.text)),
                    onFinish: _finish,
                    onInstall: _startInstallIfNeeded,
                    onLogs: () => _showLogs(context),
                    onUseRemote: () async {
                      await app.setHostMode('remote');
                      setState(() {});
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showLogs(BuildContext context) async {
    final text = await app.runtime.logs();
    if (!context.mounted) return;
    await showAppSheet<void>(
      context,
      child: _LogsSheet(title: s.t('engine.logs'), text: text),
    );
  }
}

class _LogsSheet extends StatelessWidget {
  final String title;
  final String text;
  const _LogsSheet({required this.title, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.7,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Text(title, style: theme.textTheme.titleLarge),
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0C0F14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: SingleChildScrollView(
                child: Text(
                  text.isEmpty ? '—' : text,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    height: 1.5,
                    color: Color(0xFFC8D0DE),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeStep extends StatelessWidget {
  final Strings strings;
  final VoidCallback onNext;
  const _WelcomeStep({required this.strings, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Spacer(),
          const BrandMark(size: 76),
          const SizedBox(height: 28),
          Text('YourTaich', style: theme.textTheme.displaySmall),
          const SizedBox(height: 10),
          Text(
            strings.t('welcome.tagline'),
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.primary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          Text(strings.t('welcome.body'), style: theme.textTheme.bodyLarge),
          const Spacer(),
          Text(
            strings.t('welcome.source'),
            style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: onNext, child: Text(strings.t('welcome.start'))),
        ],
      ),
    );
  }
}

class _HostStep extends StatelessWidget {
  final Strings strings;
  final String hostMode;
  final VoidCallback onLocal;
  final VoidCallback onRemote;
  const _HostStep({
    required this.strings,
    required this.hostMode,
    required this.onLocal,
    required this.onRemote,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.t('host.title'), style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(strings.t('host.body'), style: theme.textTheme.bodyLarge),
          const SizedBox(height: 26),
          _HostCard(
            icon: Icons.phone_iphone_rounded,
            title: strings.t('host.local'),
            body: strings.t('host.local.body'),
            selected: hostMode == 'local',
            onTap: onLocal,
          ),
          const SizedBox(height: 14),
          _HostCard(
            icon: Icons.computer_rounded,
            title: strings.t('host.remote'),
            body: strings.t('host.remote.body'),
            selected: hostMode == 'remote',
            onTap: onRemote,
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

class _HostCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final bool selected;
  final VoidCallback onTap;
  const _HostCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radius),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: selected
              ? theme.colorScheme.primary.withValues(alpha: 0.10)
              : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radius),
          border: Border.all(
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.outline.withValues(alpha: 0.8),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 26, color: theme.colorScheme.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 3),
                  Text(body, style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13)),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurface.withValues(alpha: 0.3),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppearanceStep extends StatelessWidget {
  final AppState state;
  final Strings strings;
  final VoidCallback onNext;
  const _AppearanceStep({required this.state, required this.strings, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.t('appearance.title'), style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(strings.t('appearance.body'), style: theme.textTheme.bodyLarge),
          const SizedBox(height: 26),
          Text(strings.t('appearance.mode'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: ThemeMode.system, label: Text(strings.t('appearance.system'))),
              ButtonSegment(value: ThemeMode.light, label: Text(strings.t('appearance.light'))),
              ButtonSegment(value: ThemeMode.dark, label: Text(strings.t('appearance.dark'))),
            ],
            selected: {state.themeMode},
            onSelectionChanged: (v) => state.setThemeMode(v.first),
          ),
          const SizedBox(height: 26),
          Text(strings.t('appearance.accent'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final accent in Accents.list)
                _AccentDot(
                  accent: accent,
                  selected: state.accent == accent.id,
                  onTap: () => state.setAccent(accent.id),
                ),
            ],
          ),
          const Spacer(),
          FilledButton(onPressed: onNext, child: Text(strings.t('appearance.continue'))),
        ],
      ),
    );
  }
}

class _AccentDot extends StatelessWidget {
  final AccentPreset accent;
  final bool selected;
  final VoidCallback onTap;
  const _AccentDot({required this.accent, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.color,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? Theme.of(context).colorScheme.onSurface : Colors.transparent,
                width: 2.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.color.withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: selected
                ? const Icon(Icons.check_rounded, size: 19, color: Colors.white)
                : null,
          ),
          const SizedBox(height: 6),
          Text(
            accent.zh,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _FinishStep extends StatelessWidget {
  final AppState state;
  final Strings strings;
  final TextEditingController remoteController;
  final bool testing;
  final String? testError;
  final VoidCallback onTest;
  final Future<void> Function() onFinish;
  final VoidCallback onInstall;
  final VoidCallback onLogs;
  final VoidCallback onUseRemote;
  const _FinishStep({
    required this.state,
    required this.strings,
    required this.remoteController,
    required this.testing,
    required this.testError,
    required this.onTest,
    required this.onFinish,
    required this.onInstall,
    required this.onLogs,
    required this.onUseRemote,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = state.runtime.status;
    final remote = state.hostMode == 'remote';

    if (remote) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strings.t('remote.title'), style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(strings.t('remote.body'), style: theme.textTheme.bodyLarge),
            const SizedBox(height: 22),
            TextField(
              controller: remoteController,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: strings.t('remote.url'),
                hintText: 'http://192.168.1.20:3000',
              ),
            ),
            if (testError != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  testError!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                    fontSize: 13,
                  ),
                ),
              ),
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: testing ? null : onTest,
              child: testing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(strings.t('remote.test')),
            ),
            const Spacer(),
            FilledButton(
              onPressed: onFinish,
              child: Text(strings.t('setup.enter')),
            ),
          ],
        ),
      );
    }

    final phase = status.phase;
    final running = status.isRunning;
    final failed = phase == RuntimePhase.error || phase == RuntimePhase.unavailable;
    final missing = phase == RuntimePhase.unavailable;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.t('setup.title'), style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(strings.t('setup.body'), style: theme.textTheme.bodyLarge),
          const SizedBox(height: 26),
          Center(
            child: ProgressHalo(
              value: running
                  ? 1
                  : phase == RuntimePhase.starting
                      ? 0.98
                      : status.progress,
              label: running
                  ? strings.t('setup.ready')
                  : phase == RuntimePhase.starting
                      ? strings.t('setup.starting')
                      : phase == RuntimePhase.installing
                          ? strings.t('setup.installing')
                          : failed
                              ? strings.t('engine.error')
                              : null,
            ),
          ),
          const SizedBox(height: 22),
          if (running)
            Center(
              child: Text(
                strings.t('setup.ready'),
                style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.primary),
              ),
            ),
          if (failed)
            ShellSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    missing ? strings.t('setup.missing') : (status.message ?? strings.t('engine.error')),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      TextButton(onPressed: onLogs, child: Text(strings.t('setup.viewLogs'))),
                      const Spacer(),
                      TextButton(onPressed: onInstall, child: Text(strings.t('setup.retry'))),
                    ],
                  ),
                ],
              ),
            ),
          const Spacer(),
          if (!running && !failed)
            FilledButton(
              onPressed: status.isBusy ? null : onInstall,
              child: Text(
                phase == RuntimePhase.installed
                    ? strings.t('setup.starting')
                    : strings.t('setup.installing'),
              ),
            )
          else
            FilledButton(onPressed: onFinish, child: Text(strings.t('setup.enter'))),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: onFinish,
                child: Text(strings.t('setup.later')),
              ),
              TextButton(
                onPressed: onUseRemote,
                child: Text(strings.t('setup.remoteHint')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
