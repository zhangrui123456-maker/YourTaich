import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum RuntimePhase {
  unknown,
  unavailable,
  notInstalled,
  installing,
  installed,
  starting,
  running,
  stopping,
  error,
}

class RuntimeStatus {
  final RuntimePhase phase;
  final double progress;
  final String? url;
  final String? message;
  final String? version;
  final String? abi;

  const RuntimeStatus({
    this.phase = RuntimePhase.unknown,
    this.progress = 0,
    this.url,
    this.message,
    this.version,
    this.abi,
  });

  bool get isBusy =>
      phase == RuntimePhase.installing || phase == RuntimePhase.starting || phase == RuntimePhase.stopping;

  bool get isRunning => phase == RuntimePhase.running && url != null;

  RuntimeStatus copyWith({
    RuntimePhase? phase,
    double? progress,
    String? url,
    String? message,
    String? version,
    String? abi,
  }) {
    return RuntimeStatus(
      phase: phase ?? this.phase,
      progress: progress ?? this.progress,
      url: url ?? this.url,
      message: message ?? this.message,
      version: version ?? this.version,
      abi: abi ?? this.abi,
    );
  }

  factory RuntimeStatus.fromMap(Map<Object?, Object?> map) {
    final raw = (map['phase'] as String?) ?? 'unknown';
    final phase = switch (raw) {
      'unavailable' => RuntimePhase.unavailable,
      'not_installed' || 'notInstalled' => RuntimePhase.notInstalled,
      'installing' => RuntimePhase.installing,
      'installed' => RuntimePhase.installed,
      'starting' => RuntimePhase.starting,
      'running' => RuntimePhase.running,
      'stopping' => RuntimePhase.stopping,
      'error' => RuntimePhase.error,
      _ => RuntimePhase.unknown,
    };
    return RuntimeStatus(
      phase: phase,
      progress: ((map['progress'] as num?) ?? 0).toDouble(),
      url: map['url'] as String?,
      message: map['message'] as String?,
      version: map['version'] as String?,
      abi: map['abi'] as String?,
    );
  }
}

class RuntimeController extends ChangeNotifier {
  static const _channel = MethodChannel('ai.yourtaich/runtime');
  static const _workspaceChannel = MethodChannel('ai.yourtaich/workspace');
  static const _events = EventChannel('ai.yourtaich/runtime_events');

  RuntimeStatus _status = const RuntimeStatus();
  RuntimeStatus get status => _status;

  StreamSubscription<dynamic>? _sub;
  bool _supported = false;
  final List<String> _recentLogs = [];

  bool get supported => _supported;
  List<String> get recentLogs => List.unmodifiable(_recentLogs);

  bool get supportedPlatform =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android);

  Future<void> init() async {
    if (!supportedPlatform) {
      _supported = false;
      _status = const RuntimeStatus(
        phase: RuntimePhase.unavailable,
        message: 'The on-device runtime is only available on Android. Use a computer connection on this platform.',
      );
      notifyListeners();
      return;
    }
    _supported = true;
    try {
      _sub = _events.receiveBroadcastStream().listen(
        (event) {
          if (event is Map) {
            _apply(event);
          }
        },
        onError: (Object e) {
          _appendLog('event error: $e');
        },
      );
      await refresh();
    } on PlatformException catch (e) {
      _supported = false;
      _status = RuntimeStatus(phase: RuntimePhase.unavailable, message: e.message);
      notifyListeners();
    }
  }

  void _apply(Map<Object?, Object?> map) {
    final type = map['type'] as String?;
    if (type == 'log') {
      final line = map['line'] as String?;
      if (line != null) _appendLog(line);
      return;
    }
    if (type == 'status' && map['status'] is Map) {
      _status = RuntimeStatus.fromMap(map['status'] as Map<Object?, Object?>);
    } else {
      _status = RuntimeStatus.fromMap(map);
    }
    notifyListeners();
  }

  void _appendLog(String line) {
    _recentLogs.add(line);
    if (_recentLogs.length > 400) _recentLogs.removeRange(0, _recentLogs.length - 400);
  }

  Future<void> refresh() async {
    if (!_supported) return;
    try {
      final result = await _channel.invokeMethod<Map<Object?, Object?>>('status');
      if (result != null) {
        _status = RuntimeStatus.fromMap(result);
        notifyListeners();
      }
    } on PlatformException catch (e) {
      _status = RuntimeStatus(phase: RuntimePhase.error, message: e.message);
      notifyListeners();
    }
  }

  Future<void> install() async {
    if (!_supported) return;
    _status = _status.copyWith(phase: RuntimePhase.installing, progress: 0, message: null);
    notifyListeners();
    try {
      final result = await _channel.invokeMethod<Map<Object?, Object?>>('install');
      if (result != null) _status = RuntimeStatus.fromMap(result);
    } on PlatformException catch (e) {
      _status = RuntimeStatus(phase: RuntimePhase.error, message: _humanize(e.message));
    }
    notifyListeners();
  }

  Future<void> start() async {
    if (!_supported) return;
    _status = _status.copyWith(phase: RuntimePhase.starting, message: null);
    notifyListeners();
    try {
      final result = await _channel.invokeMethod<Map<Object?, Object?>>('start');
      if (result != null) _status = RuntimeStatus.fromMap(result);
    } on PlatformException catch (e) {
      _status = RuntimeStatus(phase: RuntimePhase.error, message: _humanize(e.message));
    }
    notifyListeners();
  }

  Future<void> stop() async {
    if (!_supported) return;
    _status = _status.copyWith(phase: RuntimePhase.stopping);
    notifyListeners();
    try {
      final result = await _channel.invokeMethod<Map<Object?, Object?>>('stop');
      if (result != null) _status = RuntimeStatus.fromMap(result);
    } on PlatformException catch (e) {
      _status = RuntimeStatus(phase: RuntimePhase.error, message: _humanize(e.message));
    }
    notifyListeners();
  }

  Future<void> restart() async {
    await stop();
    await start();
  }

  Future<void> reset() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('reset');
      await refresh();
    } on PlatformException catch (e) {
      _status = RuntimeStatus(phase: RuntimePhase.error, message: _humanize(e.message));
      notifyListeners();
    }
  }

  Future<List<String>> importFiles(List<String> paths) async {
    if (!_supported || paths.isEmpty) return const [];
    try {
      final result = await _channel.invokeMethod<List<Object?>>('importFiles', {'paths': paths});
      return (result ?? const []).whereType<String>().toList();
    } on PlatformException {
      return const [];
    }
  }

  /// Copies a phone folder into the runtime as a safe workspace and returns
  /// the guest path (null on failure).
  Future<Map<String, Object?>> importFolder(String path) async {
    if (!_supported || path.isEmpty) return const {'ok': false};
    try {
      final result = await _channel.invokeMethod<Map<Object?, Object?>>('importFolder', {'path': path});
      return result == null ? const {'ok': false} : result.map((k, v) => MapEntry('$k', v));
    } on PlatformException catch (e) {
      return {'ok': false, 'message': e.message};
    }
  }

  /// Opens the system folder picker (SAF) and copies the chosen tree into the
  /// runtime's /root/workspace. Returns {ok, path, files, bytes} or an error.
  Future<Map<String, Object?>> pickWorkspaceFolder() async {
    if (!_supported) return const {'ok': false};
    try {
      final result = await _workspaceChannel.invokeMethod<Map<Object?, Object?>>('pickFolder');
      return result == null ? const {'ok': false} : result.map((k, v) => MapEntry('$k', v));
    } on PlatformException catch (e) {
      return {'ok': false, 'message': e.message};
    }
  }

  Future<Map<String, Object?>> installPlugin(String path) async {
    if (!_supported) return {'ok': false};
    try {
      final result = await _channel.invokeMethod<Map<Object?, Object?>>('installPlugin', {'path': path});
      return result == null ? {'ok': false} : result.map((k, v) => MapEntry('$k', v));
    } on PlatformException catch (e) {
      return {'ok': false, 'message': e.message};
    }
  }

  Future<String> logs() async {
    if (!_supported) return '';
    try {
      final text = await _channel.invokeMethod<String>('logs');
      return text ?? '';
    } on PlatformException catch (e) {
      return e.message ?? '';
    }
  }

  String _humanize(String? raw) {
    if (raw == null) return 'Unknown runtime error';
    if (raw.contains('runtime_missing')) {
      return 'This build has no bundled runtime. Connect to a computer, or rebuild with runtime assets.';
    }
    return raw;
  }

  bool get platformIsAndroid => !kIsWeb && Platform.isAndroid;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
