import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import '../../runtime/runtime_controller.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/brand_mark.dart';
import 'about_page.dart';
import 'engine_page.dart';
import 'remote_page.dart';

class SettingsHub extends StatelessWidget {
  final AppState state;
  final Strings strings;
  const SettingsHub({super.key, required this.state, required this.strings});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final s = strings;
        final status = state.runtime.status;
        return AppPage(
          title: s.t('settings.title'),
          children: [
            SettingsGroup(
              title: s.t('settings.appearance'),
              children: [
                SettingsTile(
                  icon: Icons.contrast_rounded,
                  title: s.t('appearance.mode'),
                  value: switch (state.themeMode) {
                    ThemeMode.light => s.t('appearance.light'),
                    ThemeMode.dark => s.t('appearance.dark'),
                    ThemeMode.system => s.t('appearance.system'),
                  },
                  onTap: () => _pickThemeMode(context, s),
                ),
                SettingsTile(
                  icon: Icons.palette_outlined,
                  title: s.t('appearance.accent'),
                  value: Accents.byId(state.accent).zh,
                  onTap: () => _pickAccent(context),
                ),
                SettingsTile(
                  icon: Icons.translate_rounded,
                  title: s.t('settings.language'),
                  value: state.language == 'zh' ? '中文' : 'English',
                  onTap: () => _pickLanguage(context),
                ),
              ],
            ),
            SettingsGroup(
              title: s.t('home.switchHost'),
              children: [
                SettingsTile(
                  icon: Icons.phone_iphone_rounded,
                  title: s.t('host.local'),
                  value: state.hostMode == 'local' ? '✓' : null,
                  onTap: () => state.setHostMode('local'),
                ),
                SettingsTile(
                  icon: Icons.computer_rounded,
                  title: s.t('host.remote'),
                  subtitle: state.remoteUrl.isEmpty ? null : state.remoteUrl,
                  value: state.hostMode == 'remote' ? '✓' : null,
                  onTap: () async {
                    await state.setHostMode('remote');
                    if (!context.mounted) return;
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RemoteSettingsPage(state: state, strings: s),
                      ),
                    );
                  },
                ),
              ],
            ),
            SettingsGroup(
              title: s.t('settings.engine'),
              children: [
                SettingsTile(
                  icon: Icons.memory_rounded,
                  title: s.t('engine.title'),
                  subtitle: _statusLabel(status, s),
                  value: status.isRunning ? '●' : null,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => EnginePage(state: state, strings: s),
                    ),
                  ),
                ),
              ],
            ),
            SettingsGroup(
              title: s.t('about.title'),
              children: [
                SettingsTile(
                  icon: Icons.info_outline_rounded,
                  title: s.t('settings.about'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => AboutPage(strings: s)),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 2, 6, 18),
              child: Text(
                s.t('settings.data'),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
              ),
            ),
            Center(child: BrandMark(size: 30, color: Theme.of(context).colorScheme.outline)),
          ],
        );
      },
    );
  }

  String _statusLabel(RuntimeStatus status, Strings s) {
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

  Future<void> _pickThemeMode(BuildContext context, Strings s) async {
    await showAppSheet<void>(
      context,
      child: _ChoiceSheet<ThemeMode>(
        title: s.t('appearance.mode'),
        options: [
          (ThemeMode.system, s.t('appearance.system')),
          (ThemeMode.light, s.t('appearance.light')),
          (ThemeMode.dark, s.t('appearance.dark')),
        ],
        selected: state.themeMode,
        onSelected: (v) {
          state.setThemeMode(v);
          Navigator.of(context).pop();
        },
      ),
    );
  }

  Future<void> _pickAccent(BuildContext context) async {
    await showAppSheet<void>(
      context,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(strings.t('appearance.accent'), style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 18),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (final accent in Accents.list)
                    GestureDetector(
                      onTap: () {
                        state.setAccent(accent.id);
                        Navigator.of(context).pop();
                      },
                      child: Column(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: accent.color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: state.accent == accent.id
                                    ? Theme.of(context).colorScheme.onSurface
                                    : Colors.transparent,
                                width: 2.2,
                              ),
                            ),
                            child: state.accent == accent.id
                                ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
                                : null,
                          ),
                          const SizedBox(height: 6),
                          Text(accent.zh, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12)),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickLanguage(BuildContext context) async {
    await showAppSheet<void>(
      context,
      child: _ChoiceSheet<String>(
        title: strings.t('settings.language'),
        options: const [('zh', '中文'), ('en', 'English')],
        selected: state.language,
        onSelected: (v) {
          state.setLanguage(v);
          Navigator.of(context).pop();
        },
      ),
    );
  }
}

class _ChoiceSheet<T> extends StatelessWidget {
  final String title;
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;
  const _ChoiceSheet({
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
              child: Text(title, style: theme.textTheme.titleLarge),
            ),
            for (final option in options)
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                title: Text(option.$2),
                trailing: option.$1 == selected
                    ? Icon(Icons.check_rounded, color: theme.colorScheme.primary)
                    : null,
                onTap: () => onSelected(option.$1),
              ),
          ],
        ),
      ),
    );
  }
}
