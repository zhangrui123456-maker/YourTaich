import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../util/probe.dart';
import '../../widgets/app_widgets.dart';

class RemoteSettingsPage extends StatefulWidget {
  final AppState state;
  final Strings strings;
  const RemoteSettingsPage({super.key, required this.state, required this.strings});

  @override
  State<RemoteSettingsPage> createState() => _RemoteSettingsPageState();
}

class _RemoteSettingsPageState extends State<RemoteSettingsPage> {
  late final TextEditingController _controller;
  bool _testing = false;
  bool? _ok;
  String? _error;

  Strings get s => widget.strings;
  AppState get app => widget.state;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: app.remoteUrl);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    final url = AppState.normalizeUrl(_controller.text);
    setState(() {
      _testing = true;
      _error = null;
      _ok = null;
    });
    final ok = await ServerProbe.check(url);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _ok = ok;
      _error = ok ? null : s.t('remote.failed');
    });
  }

  Future<void> _save() async {
    final url = AppState.normalizeUrl(_controller.text);
    if (url.isEmpty) return;
    await app.setRemoteUrl(url);
    await app.setHostMode('remote');
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppPage(
      title: s.t('remote.title'),
      children: [
        Text(s.t('remote.body'), style: theme.textTheme.bodyLarge),
        const SizedBox(height: 18),
        TextField(
          controller: _controller,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: s.t('remote.url'),
            hintText: 'http://192.168.1.20:3000',
            suffixIcon: _ok == null
                ? null
                : Icon(
                    _ok! ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                    color: _ok! ? const Color(0xFF2AA79B) : theme.colorScheme.error,
                  ),
          ),
          onChanged: (_) => setState(() {
            _ok = null;
            _error = null;
          }),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              _error!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
                fontSize: 13,
              ),
            ),
          ),
        if (_ok == true)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              s.t('remote.connected'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: const Color(0xFF2AA79B),
                fontSize: 13,
              ),
            ),
          ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: _testing ? null : _test,
          child: _testing
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(s.t('remote.test')),
        ),
        const SizedBox(height: 10),
        FilledButton(onPressed: _save, child: Text(s.t('remote.save'))),
        const SizedBox(height: 22),
        ShellSurface(
          color: theme.colorScheme.primary.withValues(alpha: 0.06),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Start the server on your computer', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              SelectableText(
                'cd yourtaich/server\nnpm run build\nPORT=3000 HOSTNAME=0.0.0.0 node .next/standalone/server.js',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.6),
              ),
              const SizedBox(height: 8),
              Text(
                'The phone and the computer must be on the same network. Only run this on a network you trust.',
                style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'The server binds to 0.0.0.0 only for this LAN mode. For a private setup, keep it on 127.0.0.1 and use an SSH tunnel.',
          style: theme.textTheme.bodyMedium?.copyWith(fontSize: 11.5),
        ),
      ],
    );
  }
}
