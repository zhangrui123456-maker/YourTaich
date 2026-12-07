import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/strings.dart';
import '../../runtime/runtime_controller.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/brand_mark.dart';

class EnginePage extends StatelessWidget {
  final AppState state;
  final Strings strings;
  const EnginePage({super.key, required this.state, required this.strings});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final s = strings;
        final status = state.runtime.status;
        final busy = status.isBusy;
        final theme = Theme.of(context);
        return AppPage(
          title: s.t('engine.title'),
          children: [
            ShellSurface(
              child: Column(
                children: [
                  ProgressHalo(
                    value: status.isRunning ? 1 : status.progress,
                    size: 110,
                    label: _phaseLabel(status, s),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _phaseLabel(status, s),
                    style: theme.textTheme.titleMedium,
                  ),
                  if (status.version != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '${s.t('engine.version')} ${status.version}',
                        style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
                      ),
                    ),
                  if (status.isRunning && status.url != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: InkWell(
                        onTap: () => launchUrl(Uri.parse(status.url!)),
                        child: Text(
                          status.url!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 12.5,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                  if (status.phase == RuntimePhase.error && status.message != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        status.message!,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (status.phase == RuntimePhase.notInstalled)
              FilledButton(
                onPressed: busy ? null : () => state.runtime.install(),
                child: Text(s.t('engine.install')),
              )
            else if (status.isRunning)
              FilledButton(
                onPressed: busy ? null : () => state.runtime.stop(),
                child: Text(s.t('engine.stop')),
              )
            else
              FilledButton(
                onPressed: busy ? null : () => state.runtime.start(),
                child: Text(s.t('engine.start')),
              ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: busy ? null : () => state.runtime.restart(),
              child: Text(s.t('engine.restart')),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => _showLogs(context),
              child: Text(s.t('engine.logs')),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: busy ? null : () => _confirmReset(context),
              child: Text('Reset runtime', style: TextStyle(color: theme.colorScheme.error)),
            ),
            const SizedBox(height: 14),
            Text(
              'Data is preserved across runtime reinstalls only if you export it first. Runtime reset removes installed plugins and settings.',
              style: theme.textTheme.bodyMedium?.copyWith(fontSize: 11.5),
            ),
          ],
        );
      },
    );
  }

  String _phaseLabel(RuntimeStatus status, Strings s) {
    return switch (status.phase) {
      RuntimePhase.notInstalled => s.t('engine.notInstalled'),
      RuntimePhase.installing => '${s.t('engine.installing')} ${(status.progress * 100).round()}%',
      RuntimePhase.installed => s.t('engine.installed'),
      RuntimePhase.starting => s.t('engine.starting'),
      RuntimePhase.running => s.t('engine.running'),
      RuntimePhase.stopping => s.t('engine.stopping'),
      RuntimePhase.error => s.t('engine.error'),
      RuntimePhase.unavailable => s.t('common.notAvailable'),
      _ => '—',
    };
  }

  Future<void> _showLogs(BuildContext context) async {
    final text = await state.runtime.logs();
    if (!context.mounted) return;
    await showAppSheet<void>(
      context,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text(strings.t('engine.logs'), style: Theme.of(context).textTheme.titleLarge),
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

  Future<void> _confirmReset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset runtime?'),
        content: const Text(
          'This removes the installed Linux runtime, the LearnHarness server, plugins and app data inside it. Your chats and knowledge graph will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(strings.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(strings.t('common.done')),
          ),
        ],
      ),
    );
    if (ok == true) {
      await state.runtime.reset();
    }
  }
}
