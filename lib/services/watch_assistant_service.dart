import 'package:flutter/services.dart';

class WatchAppInfo {
  const WatchAppInfo({required this.packageName, required this.appName});

  final String packageName;
  final String appName;

  factory WatchAppInfo.fromMap(Map<dynamic, dynamic> map) {
    return WatchAppInfo(
      packageName: map['packageName']?.toString() ?? '',
      appName: map['appName']?.toString() ?? '',
    );
  }
}

class WatchAssistantService {
  static const MethodChannel _channel = MethodChannel(
    'ai_watch/watch_assistant',
  );

  Future<List<WatchAppInfo>> getLaunchableApps() async {
    try {
      final result = await _channel.invokeMethod<List<dynamic>>(
        'getLaunchableApps',
      );
      if (result == null) return const [];
      return result
          .whereType<Map<dynamic, dynamic>>()
          .map(WatchAppInfo.fromMap)
          .where((app) => app.packageName.isNotEmpty && app.appName.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<bool> openApp(String packageName) async {
    if (packageName.trim().isEmpty) return false;
    try {
      final result = await _channel.invokeMethod<bool>('openApp', {
        'packageName': packageName,
      });
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> startThinkingStatus({String label = 'Thinking...'}) async {
    try {
      final result = await _channel.invokeMethod<bool>('startThinkingStatus', {
        'label': label,
      });
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> stopThinkingStatus() async {
    try {
      final result = await _channel.invokeMethod<bool>('stopThinkingStatus');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openAssistantSettings() async {
    try {
      final result = await _channel.invokeMethod<bool>('openAssistantSettings');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isWatchDevice() async {
    try {
      final result = await _channel.invokeMethod<bool>('isWatchDevice');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Launches Wear OS native RemoteInput keyboard activity.
  /// Returns null if unavailable, '__CANCELLED__' if user backed out, or the entered string.
  Future<String?> openRemoteInput({required String hint}) async {
    try {
      return await _channel.invokeMethod<String>('openRemoteInput', {
        'hint': hint,
      });
    } catch (_) {
      return null;
    }
  }

  /// Launches Android's native RecognizerIntent speech prompt as a fallback.
  Future<String?> startSystemVoiceInput({
    required String locale,
    required String prompt,
  }) async {
    try {
      return await _channel.invokeMethod<String>('startSystemVoiceInput', {
        'locale': locale,
        'prompt': prompt,
      });
    } catch (_) {
      return null;
    }
  }
}
