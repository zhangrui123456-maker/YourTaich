import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../runtime/runtime_controller.dart';
import '../state/app_state.dart';
import '../widgets/app_widgets.dart';
import '../widgets/brand_mark.dart';
import 'settings/engine_page.dart';
import 'settings/remote_page.dart';

/// Shown while the on-device runtime is not yet running. Owns the auto-start
/// handshake so RootGate can stay a pure router.
class LocalRuntimeGate extends StatefulWidget {
  final AppState state;
  final Strings strings;
  const LocalRuntimeGate({super.key, required this.state, required this.strings});

  @override
  State<LocalRuntimeGate> createState() => _LocalRuntimeGateState();
}

class _LocalRuntimeGateState extends State<LocalRuntimeGate> {
  bool _startRequested = false;

  AppState get app => widget.state;
  Strings get s => widget.strings;

  @override
  void initState() {
    super.initState();
    app.runtime.addListener(_onChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAutoStart());
  }

  @override
  void dispose() {
    app.runtime.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {});
    _maybeAutoStart();
  }

  void _maybeAutoStart() {
    final status = app.runtime.status;
    if (!mounted || _startRequested) return;
    if (status.phase == RuntimePhase.installed && !status.isRunning) {
      _startRequested = true;
      app.runtime.start().whenComplete(() {
        if (mounted) setState(() => _startRequested = false);
      });
    }
  }

  Future<void> _install() async {
    _startRequested = false;
    await app.runtime.install();
    _maybeAutoStart();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = app.runtime.status;

    if (status.phase == RuntimePhase.unavailable || !app.runtime.supported) {
      return _Shell(
        children: [
          const BrandMark(size: 56),
          const SizedBox(height: 22),
          Text(s.t('engine.title'), style: theme.textTheme.headlineSmall),
          const SizedBox(height: 10),
          Text(
            status.message ?? s.t('common.notAvailable'),
            style: theme.textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => RemoteSettingsPage(state: app, strings: s),
              ),
            ),
            child: Text(s.t('host.remote')),
          ),
        ],
      );
    }

    final failed = status.phase == RuntimePhase.error;
    final notInstalled = status.phase == RuntimePhase.notInstalled;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BrandMark(size: 56),
                  const SizedBox(height: 26),
                  if (notInstalled) ...[
                    Text(s.t('setup.title'), style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
                    const SizedBox(height: 10),
                    Text(
                      s.t('setup.body'),
                      style: theme.textTheme.bodyLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 26),
                    FilledButton(
                      onPressed: _install,
                      child: Text(s.t('engine.install')),
                    ),
                  ] else if (failed) ...[
                    ProgressHalo(value: 0, label: s.t('engine.error')),
                    const SizedBox(height: 18),
                    Text(
                      status.message ?? s.t('engine.error'),
                      style: theme.textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    FilledButton(onPressed: _install, child: Text(s.t('setup.retry'))),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () => _showLogs(context),
                      child: Text(s.t('setup.viewLogs')),
                    ),
                  ] else ...[
                    ProgressHalo(
                      value: status.phase == RuntimePhase.starting ? 0.98 : status.progress,
                      label: status.phase == RuntimePhase.starting
                          ? s.t('setup.starting')
                          : s.t('setup.installing'),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      status.phase == RuntimePhase.starting
                          ? s.t('setup.starting')
                          : s.t('setup.installing'),
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${(status.progress * 100).clamp(0, 100).toStringAsFixed(0)}%',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                  const SizedBox(height: 22),
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => EnginePage(state: app, strings: s),
                      ),
                    ),
                    child: Text(s.t('home.engine')),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () async {
                      await app.setHostMode('remote');
                    },
                    child: Text(s.t('host.remote')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showLogs(BuildContext context) async {
    final text = await app.runtime.logs();
    if (!context.mounted) return;
    await showAppSheet<void>(
      context,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text(s.t('engine.logs'), style: Theme.of(context).textTheme.titleLarge),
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
      ),
    );
  }
}

class _Shell extends StatelessWidget {
  final List<Widget> children;
  const _Shell({required this.children});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(mainAxisSize: MainAxisSize.min, children: children),
            ),
          ),
        ),
      ),
    );
  }
}
