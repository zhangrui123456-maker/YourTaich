import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../l10n/strings.dart';
import '../../state/app_state.dart';
import '../../util/probe.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/brand_mark.dart';
import '../settings/about_page.dart';
import '../settings/engine_page.dart';
import '../settings/remote_page.dart';
import '../settings/settings_hub.dart';

class WebHome extends StatefulWidget {
  final AppState state;
  final Strings strings;
  final String baseUrl;
  final bool remote;
  const WebHome({
    super.key,
    required this.state,
    required this.strings,
    required this.baseUrl,
    required this.remote,
  });

  @override
  State<WebHome> createState() => _WebHomeState();
}

class _WebHomeState extends State<WebHome> with WidgetsBindingObserver {
  WebViewController? _controller;
  double _progress = 0;
  bool _loading = true;
  String? _error;
  final bool _handleVisible = true;
  DateTime? _pausedAt;

  AppState get app => widget.state;
  Strings get s => widget.strings;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _createController();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _createController() {
    if (widget.baseUrl.isEmpty) {
      _error = s.t('home.unreachable');
      _loading = false;
      return;
    }
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(_background())
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) {
            if (!mounted) return;
            setState(() {
              _progress = p / 100.0;
              if (p >= 100) _loading = false;
            });
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _loading = true;
              _error = null;
            });
          },
          onPageFinished: (url) async {
            if (!mounted) return;
            setState(() {
              _loading = false;
              _error = null;
            });
            await _injectShellHooks();
          },
          onWebResourceError: (err) {
            if (err.isForMainFrame != true) return;
            if (!mounted) return;
            setState(() {
              _loading = false;
              _error = err.description;
            });
          },
          onNavigationRequest: (request) => _onNavigation(request),
        ),
      )
      ..addJavaScriptChannel(
        'YourTaich',
        onMessageReceived: (message) => _onJsMessage(message.message),
      );

    controller.loadRequest(Uri.parse(widget.baseUrl));
    _controller = controller;
    _loading = true;
  }

  Color _background() {
    final dark =
        WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
    return dark ? const Color(0xFF12141B) : const Color(0xFFF3F4FB);
  }

  Future<void> _injectShellHooks() async {
    final controller = _controller;
    if (controller == null) return;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final remote = widget.remote;
    final script = '''
(function () {
  if (window.__yourtaichShell) return;
  window.__yourtaichShell = true;
  document.documentElement.dataset.yourtaich = '1';
  document.documentElement.style.colorScheme = '${dark ? 'dark' : 'light'}';
  const meta = document.querySelector('meta[name=theme-color]');
  if (meta) meta.setAttribute('content', '${dark ? '#12141B' : '#F3F4FB'}');
  document.addEventListener('click', function (e) {
    const a = e.target && e.target.closest ? e.target.closest('a[target=_blank]') : null;
    if (a && window.YourTaich) window.YourTaich.postMessage(JSON.stringify({type:'external', href:a.href}));
  }, true);
  const remote = ${remote ? 'true' : 'false'};
  if (!remote) {
    // The web paperclip is desktop-only (window.lh.getPathForFile). In the
    // phone shell it hands off to the native picker, which copies files into
    // the runtime and inserts the guest paths back into the editor.
    const enableAttach = function () {
      document.querySelectorAll('[data-testid="attach-files"]').forEach(function (el) {
        if (el.getAttribute('aria-disabled') !== 'false') {
          el.setAttribute('aria-disabled', 'false');
          el.removeAttribute('title');
        }
      });
    };
    enableAttach();
    try {
      new MutationObserver(enableAttach).observe(document.documentElement, {
        childList: true, subtree: true, attributes: true, attributeFilter: ['aria-disabled']
      });
    } catch (e) {}
    document.addEventListener('click', function (e) {
      const b = e.target && e.target.closest ? e.target.closest('[data-testid="attach-files"]') : null;
      if (!b) return;
      e.preventDefault();
      e.stopPropagation();
      if (window.YourTaich) window.YourTaich.postMessage(JSON.stringify({type:'attach'}));
    }, true);
  }
})();
''';
    try {
      await controller.runJavaScript(script);
    } catch (_) {}
  }

  NavigationDecision _onNavigation(NavigationRequest request) {
    final target = request.url;
    if (target.startsWith('about:') || target.startsWith('data:') || target.startsWith('blob:')) {
      return NavigationDecision.navigate;
    }
    final base = Uri.tryParse(widget.baseUrl);
    final uri = Uri.tryParse(target);
    if (base == null || uri == null) return NavigationDecision.prevent;
    if (uri.host == base.host && uri.port == base.port) {
      return NavigationDecision.navigate;
    }
    // Authentication and external references leave the shell.
    launchUrl(uri, mode: LaunchMode.externalApplication);
    return NavigationDecision.prevent;
  }

  void _onJsMessage(String raw) {
    // The web runtime may ask the shell for small native services: external
    // links leave the WebView, and the desktop-only paperclip becomes the
    // native file/workspace picker.
    Map<String, dynamic>? message;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        message = decoded.map((key, value) => MapEntry('$key', value));
      }
    } catch (_) {}
    final type = message?['type'];
    if (type == 'attach') {
      _openAttachChooser();
      return;
    }
    if (type == 'external') {
      final href = message?['href'];
      if (href is String) {
        final uri = Uri.tryParse(href);
        if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }
    if (raw.contains('"external"')) {
      try {
        final match = RegExp(r'https?://[^"\\]+').firstMatch(raw);
        if (match != null) {
          final uri = Uri.tryParse(match.group(0)!);
          if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      } catch (_) {}
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final paused = _pausedAt;
      if (paused != null && DateTime.now().difference(paused).inSeconds > 90) {
        _controller?.reload();
      }
      _pausedAt = null;
    }
  }

  Future<void> _reload() async {
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      await _controller?.reload();
    } catch (_) {
      _createController();
      setState(() {});
    }
  }

  Future<void> _retry() async {
    final ok = await ServerProbe.check(widget.baseUrl);
    if (!mounted) return;
    if (ok) {
      await _reload();
    } else {
      setState(() => _error = s.t('home.unreachable'));
    }
  }

  Future<void> _bringFiles() async {
    if (widget.remote) {
      _snack(s.t('files.localOnly'));
      return;
    }
    final result = await FilePicker.platform.pickFiles(allowMultiple: true);
    if (result == null || !mounted) return;
    final paths = result.files.map((f) => f.path).whereType<String>().toList();
    if (paths.isEmpty) return;
    final guest = await app.runtime.importFiles(paths);
    if (!mounted) return;
    if (guest.isEmpty) {
      _snack(s.t('files.none'));
      return;
    }
    final inserted = await _insertFilePaths(guest);
    _snack(inserted ? s.t('files.added') : s.t('files.none'));
  }

  Future<void> _pickWorkspace() async {
    if (widget.remote) {
      _snack(s.t('files.localOnly'));
      return;
    }
    final outcome = await app.runtime.pickWorkspaceFolder();
    if (!mounted) return;
    if (outcome['ok'] == true) {
      final path = outcome['path'];
      final inserted = path is String ? await _insertFilePaths([path]) : false;
      _snack(inserted ? s.t('workspace.added') : '${s.t('workspace.added')}: $path');
      return;
    }
    if (outcome['canceled'] == true) {
      _snack(s.t('workspace.canceled'));
      return;
    }
    if (outcome['empty'] == true) {
      _snack(s.t('workspace.empty'));
      return;
    }
    final detail = outcome['message'];
    _snack('${s.t('workspace.failed')}${detail is String && detail.isNotEmpty ? ': $detail' : ''}');
  }

  Future<void> _openAttachChooser() async {
    if (widget.remote) {
      _snack(s.t('files.localOnly'));
      return;
    }
    await showAppSheet<void>(
      context,
      child: _AttachSheet(
        strings: s,
        onFiles: () {
          Navigator.of(context).pop();
          _bringFiles();
        },
        onFolder: () {
          Navigator.of(context).pop();
          _pickWorkspace();
        },
      ),
    );
  }

  Future<bool> _insertFilePaths(List<String> paths) async {
    final controller = _controller;
    if (controller == null) return false;
    final script = '''
(function (paths) {
  try {
    var all = [].slice.call(document.querySelectorAll('[contenteditable="true"]'));
    var editable = all.filter(function (e) { return e.offsetParent !== null; })[0];
    if (!editable) return false;
    editable.focus();
    editable.dispatchEvent(new CustomEvent('lh:insert-file-paths', {
      detail: paths, bubbles: true, cancelable: true
    }));
    return true;
  } catch (e) { return false; }
})(${jsonEncode(paths)});
''';
    try {
      final value = await controller.runJavaScriptReturningResult(script);
      return value == true || value == 'true';
    } catch (_) {
      return false;
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _installPlugin() async {
    if (widget.remote) {
      _snack(s.t('files.localOnly'));
      return;
    }
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
    final path = result?.files.single.path;
    if (path == null) return;
    final outcome = await app.runtime.installPlugin(path);
    if (!mounted) return;
    if (outcome['ok'] == true) {
      _snack(s.t('plugins.installed'));
    } else {
      _snack("${s.t('plugins.failed')}: ${outcome['message'] ?? ''}");
    }
  }

  Future<void> _openHandleSheet() async {
    await showAppSheet<void>(
      context,
      child: _HandleSheet(
        strings: s,
        remote: widget.remote,
        baseUrl: widget.baseUrl,
        onBringFiles: () {
          Navigator.of(context).pop();
          _bringFiles();
        },
        onWorkspace: () {
          Navigator.of(context).pop();
          _pickWorkspace();
        },
        onInstallPlugin: () {
          Navigator.of(context).pop();
          _installPlugin();
        },
        onSettings: () {
          Navigator.of(context).pop();
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => SettingsHub(state: app, strings: s),
            ),
          );
        },
        onEngine: () {
          Navigator.of(context).pop();
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => EnginePage(state: app, strings: s),
            ),
          );
        },
        onSwitchHost: () {
          Navigator.of(context).pop();
          _showHostSheet();
        },
        onReload: () {
          Navigator.of(context).pop();
          _reload();
        },
        onBrowser: () {
          Navigator.of(context).pop();
          launchUrl(Uri.parse(widget.baseUrl), mode: LaunchMode.externalApplication);
        },
        onAbout: () {
          Navigator.of(context).pop();
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => AboutPage(strings: s),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showHostSheet() async {
    await showAppSheet<void>(
      context,
      child: _HostSheet(
        strings: s,
        state: app,
        onLocal: () async {
          await app.setHostMode('local');
          if (mounted) Navigator.of(context).pop();
        },
        onRemote: () async {
          await app.setHostMode('remote');
          if (mounted) Navigator.of(context).pop();
          if (mounted) {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => RemoteSettingsPage(state: app, strings: s),
              ),
            );
          }
        },
      ),
    );
  }

  Future<void> _confirmExit() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.t('home.exitTitle')),
        content: Text(s.t('home.exitBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(s.t('home.stay')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(s.t('home.leave')),
          ),
        ],
      ),
    );
    if (leave == true && mounted) {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final controller = _controller;
        if (controller != null && await controller.canGoBack()) {
          await controller.goBack();
        } else {
          await _confirmExit();
        }
      },
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: SafeArea(
                bottom: false,
                child: _error != null
                    ? _ErrorView(
                        strings: s,
                        message: _error!,
                        onRetry: _retry,
                        onSettings: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => RemoteSettingsPage(state: app, strings: s),
                          ),
                        ),
                      )
                    : (_controller == null
                        ? Center(child: Text(s.t('home.loading')))
                        : WebViewWidget(controller: _controller!)),
              ),
            ),
            if (_loading && _error == null)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: LinearProgressIndicator(
                    value: _progress > 0 && _progress < 1 ? _progress : null,
                    minHeight: 2,
                    backgroundColor: Colors.transparent,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            if (_handleVisible)
              Positioned.fill(
                child: _FloatingHandle(
                  state: app,
                  label: widget.remote
                      ? (Uri.tryParse(widget.baseUrl)?.host ?? 'remote')
                      : s.t('host.local'),
                  onOpen: _openHandleSheet,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Draggable runtime handle. Release near an edge to dock; a docked handle
/// collapses into a compact mark that tucks slightly into the edge, so it no
/// longer sits on top of the web app's own bottom controls. Tap to expand,
/// tap again to open the menu, or drag it anywhere along either edge.
class _FloatingHandle extends StatefulWidget {
  final AppState state;
  final String label;
  final VoidCallback onOpen;
  const _FloatingHandle({
    required this.state,
    required this.label,
    required this.onOpen,
  });

  @override
  State<_FloatingHandle> createState() => _FloatingHandleState();
}

class _FloatingHandleState extends State<_FloatingHandle> with WidgetsBindingObserver {
  static const double _edge = 8;
  static const double _margin = 8;
  static const double _collapsedPeek = 18;
  static const Duration _autoCollapse = Duration(seconds: 5);

  final GlobalKey _key = GlobalKey();
  Offset? _pos;
  Size _size = const Size(38, 38);
  bool _collapsed = true;
  bool _dragging = false;
  Timer? _collapseTimer;

  AppState get app => widget.state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _snap());
  }

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_dragging) _snap();
    });
  }

  @override
  void didUpdateWidget(covariant _FloatingHandle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.label != widget.label) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _snap());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _collapseTimer?.cancel();
    super.dispose();
  }

  double get _screenHeight {
    final media = MediaQuery.of(context);
    return media.size.height - media.viewInsets.bottom;
  }

  double get _minY => MediaQuery.viewPaddingOf(context).top + _margin;

  double get _maxY {
    final media = MediaQuery.of(context);
    return (_screenHeight - media.viewPadding.bottom - _size.height - _margin)
        .clamp(_minY, _screenHeight)
        .toDouble();
  }

  void _snap() {
    if (!mounted) return;
    final box = _key.currentContext?.findRenderObject() as RenderBox?;
    final size = (box != null && box.hasSize) ? box.size : _size;
    final media = MediaQuery.of(context);
    final screenW = media.size.width;
    final screenH = _screenHeight;
    final minY = media.viewPadding.top + _margin;
    final maxY = (screenH - media.viewPadding.bottom - size.height - _margin)
        .clamp(minY, screenH)
        .toDouble();
    final dockLeft = app.handleDock != 'right';
    final tuck = _collapsed ? size.width - _collapsedPeek : _edge;
    final x = dockLeft ? -tuck : screenW - size.width + tuck;
    final y = (screenH * app.handleY - size.height / 2)
        .clamp(minY, maxY)
        .toDouble();
    setState(() {
      _size = size;
      _pos = Offset(x, y);
    });
  }

  void _scheduleCollapse() {
    _collapseTimer?.cancel();
    _collapseTimer = Timer(_autoCollapse, () {
      if (!mounted || _dragging || _collapsed) return;
      setState(() => _collapsed = true);
      WidgetsBinding.instance.addPostFrameCallback((_) => _snap());
    });
  }

  void _onTap() {
    if (_dragging) return;
    if (_collapsed) {
      HapticFeedback.selectionClick();
      setState(() => _collapsed = false);
      WidgetsBinding.instance.addPostFrameCallback((_) => _snap());
      _scheduleCollapse();
    } else {
      _collapseTimer?.cancel();
      setState(() => _collapsed = true);
      WidgetsBinding.instance.addPostFrameCallback((_) => _snap());
      widget.onOpen();
    }
  }

  void _onDragStart(DragStartDetails details) {
    _collapseTimer?.cancel();
    if (_pos == null) {
      final media = MediaQuery.of(context);
      final dockLeft = app.handleDock != 'right';
      final tuck = _collapsed ? _size.width - _collapsedPeek : _edge;
      final x = dockLeft ? -tuck : media.size.width - _size.width + tuck;
      final y = (_screenHeight * app.handleY - _size.height / 2)
          .clamp(_minY, _maxY)
          .toDouble();
      _pos = Offset(x, y);
    }
    setState(() => _dragging = true);
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final media = MediaQuery.of(context);
    final screenW = media.size.width;
    final minX = _edge;
    final maxX = (screenW - _size.width - _edge).clamp(minX, screenW).toDouble();
    final next = (_pos ?? Offset.zero) + details.delta;
    setState(() {
      _pos = Offset(
        next.dx.clamp(minX, maxX).toDouble(),
        next.dy.clamp(_minY, _maxY).toDouble(),
      );
    });
  }

  void _onDragEnd(DragEndDetails details) {
    final media = MediaQuery.of(context);
    final screenW = media.size.width;
    final screenH = _screenHeight;
    final pos = _pos ?? Offset.zero;
    final dockLeft = pos.dx + _size.width / 2 < screenW / 2;
    final centerY = pos.dy + _size.height / 2;
    app.setHandleAnchor(
      dock: dockLeft ? 'left' : 'right',
      y: (centerY / screenH).clamp(0.1, 0.9).toDouble(),
    );
    HapticFeedback.selectionClick();
    setState(() {
      _dragging = false;
      _collapsed = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _snap());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    final screenW = media.size.width;
    final screenH = _screenHeight;
    final minY = media.viewPadding.top + _margin;
    final maxY = (screenH - media.viewPadding.bottom - _size.height - _margin)
        .clamp(minY, screenH)
        .toDouble();
    final dockLeft = app.handleDock != 'right';
    final tuck = _collapsed ? _size.width - _collapsedPeek : _edge;
    final fallback = Offset(
      dockLeft ? -tuck : screenW - _size.width + tuck,
      (screenH * app.handleY - _size.height / 2).clamp(minY, maxY).toDouble(),
    );
    final pos = _pos ?? fallback;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedPositioned(
          duration: _dragging ? Duration.zero : const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          left: pos.dx,
          top: pos.dy,
          child: GestureDetector(
            key: _key,
            behavior: HitTestBehavior.opaque,
            onTap: _onTap,
            onPanStart: _onDragStart,
            onPanUpdate: _onDragUpdate,
            onPanEnd: _onDragEnd,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 160),
              opacity: _collapsed ? 0.82 : 1,
              child: AnimatedScale(
                scale: _dragging ? 1.04 : 1,
                duration: const Duration(milliseconds: 140),
                child: _collapsed
                  ? const GlassPill(
                      padding: EdgeInsets.all(8),
                      child: BrandMark(size: 22),
                    )
                  : GlassPill(
                      padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const BrandMark(size: 22),
                          const SizedBox(width: 8),
                          Text(
                            widget.label,
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontSize: 12.5),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.unfold_more_rounded,
                            size: 15,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.4),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
  }
}

class _ErrorView extends StatelessWidget {
  final Strings strings;
  final String message;
  final Future<void> Function() onRetry;
  final VoidCallback onSettings;
  const _ErrorView({
    required this.strings,
    required this.message,
    required this.onRetry,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 44, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(strings.t('home.unreachable'), style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12.5),
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: onRetry, child: Text(strings.t('home.retry'))),
            const SizedBox(height: 8),
            TextButton(onPressed: onSettings, child: Text(strings.t('settings.remote'))),
          ],
        ),
      ),
    );
  }
}

class _AttachSheet extends StatelessWidget {
  final Strings strings;
  final VoidCallback onFiles;
  final VoidCallback onFolder;
  const _AttachSheet({
    required this.strings,
    required this.onFiles,
    required this.onFolder,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(strings.t('attach.title'), style: theme.textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              strings.t('attach.hint'),
              style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            _SheetAction(
              icon: Icons.insert_drive_file_rounded,
              label: strings.t('attach.files'),
              onTap: onFiles,
            ),
            _SheetAction(
              icon: Icons.folder_open_rounded,
              label: strings.t('attach.folder'),
              onTap: onFolder,
            ),
          ],
        ),
      ),
    );
  }
}

class _HandleSheet extends StatelessWidget {
  final Strings strings;
  final bool remote;
  final String baseUrl;
  final VoidCallback onBringFiles;
  final VoidCallback onWorkspace;
  final VoidCallback onInstallPlugin;
  final VoidCallback onSettings;
  final VoidCallback onEngine;
  final VoidCallback onSwitchHost;
  final VoidCallback onReload;
  final VoidCallback onBrowser;
  final VoidCallback onAbout;
  const _HandleSheet({
    required this.strings,
    required this.remote,
    required this.baseUrl,
    required this.onBringFiles,
    required this.onWorkspace,
    required this.onInstallPlugin,
    required this.onSettings,
    required this.onEngine,
    required this.onSwitchHost,
    required this.onReload,
    required this.onBrowser,
    required this.onAbout,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const BrandMark(size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('YourTaich', style: theme.textTheme.titleLarge),
                      Text(
                        remote ? strings.t('host.remote') : strings.t('host.local'),
                        style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _SheetAction(icon: Icons.attach_file_rounded, label: strings.t('files.bring'), onTap: onBringFiles),
            _SheetAction(icon: Icons.folder_open_rounded, label: strings.t('attach.folder'), onTap: onWorkspace),
            _SheetAction(icon: Icons.extension_rounded, label: strings.t('plugins.install'), onTap: onInstallPlugin),
            _SheetAction(icon: Icons.settings_rounded, label: strings.t('home.settings'), onTap: onSettings),
            _SheetAction(icon: Icons.dns_rounded, label: strings.t('home.engine'), onTap: onEngine),
            _SheetAction(icon: Icons.swap_horiz_rounded, label: strings.t('home.switchHost'), onTap: onSwitchHost),
            _SheetAction(icon: Icons.refresh_rounded, label: strings.t('home.reload'), onTap: onReload),
            _SheetAction(icon: Icons.open_in_browser_rounded, label: strings.t('home.openBrowser'), onTap: onBrowser),
            _SheetAction(icon: Icons.info_outline_rounded, label: strings.t('home.about'), onTap: onAbout),
          ],
        ),
      ),
    );
  }
}

class _SheetAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _SheetAction({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 14),
            Text(label, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}

class _HostSheet extends StatelessWidget {
  final Strings strings;
  final AppState state;
  final Future<void> Function() onLocal;
  final Future<void> Function() onRemote;
  const _HostSheet({
    required this.strings,
    required this.state,
    required this.onLocal,
    required this.onRemote,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(strings.t('home.switchHost'), style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            _HostChoice(
              icon: Icons.phone_iphone_rounded,
              title: strings.t('host.local'),
              body: strings.t('host.local.body'),
              selected: state.hostMode == 'local',
              onTap: onLocal,
            ),
            const SizedBox(height: 10),
            _HostChoice(
              icon: Icons.computer_rounded,
              title: strings.t('host.remote'),
              body: state.remoteUrl.isEmpty ? strings.t('host.remote.body') : state.remoteUrl,
              selected: state.hostMode == 'remote',
              onTap: onRemote,
            ),
          ],
        ),
      ),
    );
  }
}

class _HostChoice extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final bool selected;
  final Future<void> Function() onTap;
  const _HostChoice({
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
      borderRadius: BorderRadius.circular(16),
      onTap: () => onTap(),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? theme.colorScheme.primary.withValues(alpha: 0.10) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? theme.colorScheme.primary : theme.colorScheme.outline,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  Text(body, style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12.5)),
                ],
              ),
            ),
            if (selected) Icon(Icons.check_rounded, size: 18, color: theme.colorScheme.primary),
          ],
        ),
      ),
    );
  }
}
