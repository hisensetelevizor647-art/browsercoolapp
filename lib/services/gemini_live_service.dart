import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'text_cleaner.dart';

enum LiveSessionState {
  disconnected,
  connecting,
  listening,
  thinking,
  speaking,
  error,
}

class LiveTranscriptItem {
  const LiveTranscriptItem({
    required this.text,
    required this.isUser,
    required this.timestamp,
  });

  final String text;
  final bool isUser;
  final DateTime timestamp;
}

class GeminiLiveService with ChangeNotifier {
  static const MethodChannel _audioChannel = MethodChannel('ai_watch/live_audio');
  static const EventChannel _audioEventsChannel = EventChannel(
    'ai_watch/live_audio_events',
  );

  static const String _primaryLiveModel = 'models/gemini-3.1-flash-live-preview';
  static const String _fallbackLiveModel =
      'models/gemini-2.5-flash-native-audio-latest';

  WebSocket? _socket;
  StreamSubscription? _socketSub;
  StreamSubscription? _audioEventsSub;
  Timer? _decayTimer;

  LiveSessionState _state = LiveSessionState.disconnected;
  String _errorMessage = '';
  String _voiceName = 'Puck';
  String _apiKey = '';
  String _systemInstruction = '';

  bool _setupComplete = false;
  bool _isMicMuted = false;
  bool _isSpeakerMuted = false;
  bool _isDisposed = false;
  bool _triedFallbackModel = false;
  String _activeModel = _primaryLiveModel;

  double _micLevel = 0.0;
  double _aiLevel = 0.0;
  DateTime _lastLevelNotify = DateTime.fromMillisecondsSinceEpoch(0);

  String _pendingUserTranscript = '';
  String _pendingAiTranscript = '';
  final List<LiveTranscriptItem> _transcripts = [];

  void Function(String userText, String aiText)? onTurnCommitted;

  LiveSessionState get state => _state;
  String get errorMessage => _errorMessage;
  String get voiceName => _voiceName;
  bool get isMicMuted => _isMicMuted;
  bool get isSpeakerMuted => _isSpeakerMuted;
  bool get isConnected =>
      _state == LiveSessionState.listening ||
      _state == LiveSessionState.thinking ||
      _state == LiveSessionState.speaking;
  double get micLevel => _micLevel;
  double get aiLevel => _aiLevel;
  double get activeLevel =>
      _state == LiveSessionState.speaking ? _aiLevel : _micLevel;

  String get pendingUserTranscript => _pendingUserTranscript;
  String get pendingAiTranscript => _pendingAiTranscript;
  List<LiveTranscriptItem> get transcripts => List.unmodifiable(_transcripts);

  Future<void> connect({
    required String apiKey,
    required String voiceName,
    required String languageCode,
  }) async {
    await disconnect(notify: false);
    if (_isDisposed) return;

    _apiKey = apiKey.trim();
    _voiceName = voiceName;
    _triedFallbackModel = false;
    _activeModel = _primaryLiveModel;
    _errorMessage = '';
    _pendingUserTranscript = '';
    _pendingAiTranscript = '';

    final langHint = switch (languageCode) {
      'uk' => 'Ukrainian',
      'sk' => 'Slovak',
      _ => 'English',
    };
    _systemInstruction =
        'You are OleksandrAI, a friendly, ultra-concise real-time voice assistant. '
        'Default to $langHint if the user starts speaking it, and always reply in the same language the user speaks. '
        'Keep spoken answers brief, natural, and direct.';

    await _connectWithModel(_activeModel);
  }

  Future<void> _connectWithModel(String modelUri) async {
    if (_isDisposed) return;
    _activeModel = modelUri;
    _setupComplete = false;
    _setState(LiveSessionState.connecting);

    final url =
        'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key=$_apiKey';

    try {
      final socket = await WebSocket.connect(url).timeout(
        const Duration(seconds: 12),
      );
      if (_isDisposed) {
        await socket.close();
        return;
      }

      _socket = socket;
      _socketSub = socket.listen(
        _onSocketData,
        onError: (err) {
          _handleSocketClosed('WebSocket error: $err');
        },
        onDone: () {
          final reason = socket.closeReason ?? '';
          _handleSocketClosed(reason);
        },
        cancelOnError: true,
      );

      _sendSetupMessage(modelUri);
    } catch (e) {
      _errorMessage = e.toString();
      _setState(LiveSessionState.error);
    }
  }

  void _sendSetupMessage(String modelUri) {
    final setupPayload = {
      'setup': {
        'model': modelUri,
        'generationConfig': {
          'responseModalities': ['AUDIO'],
          'speechConfig': {
            'voiceConfig': {
              'prebuiltVoiceConfig': {'voiceName': _voiceName},
            },
          },
        },
        'systemInstruction': {
          'parts': [
            {'text': _systemInstruction},
          ],
        },
        'inputAudioTranscription': <String, dynamic>{},
        'outputAudioTranscription': <String, dynamic>{},
        'realtimeInputConfig': {
          'automaticActivityDetection': {
            'disabled': false,
            'silenceDurationMs': 700,
            'prefixPaddingMs': 300,
          },
          'activityHandling': 'START_OF_ACTIVITY_INTERRUPTS',
          'turnCoverage': 'TURN_INCLUDES_ONLY_ACTIVITY',
        },
      },
    };
    _sendJson(setupPayload);
  }

  void _sendJson(Map<String, dynamic> payload) {
    final socket = _socket;
    if (socket == null || socket.readyState != WebSocket.open) return;
    try {
      socket.add(jsonEncode(payload));
    } catch (_) {}
  }

  Future<void> _onSocketData(dynamic event) async {
    if (_isDisposed) return;
    try {
      final raw = event is List<int> ? utf8.decode(event) : event.toString();
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;

      if (decoded.containsKey('setupComplete')) {
        _setupComplete = true;
        await _startNativeAudio();
        if (_state == LiveSessionState.connecting) {
          _setState(LiveSessionState.listening);
        }
        return;
      }

      if (decoded.containsKey('error')) {
        final err = decoded['error'];
        _errorMessage = err is Map
            ? (err['message']?.toString() ?? err.toString())
            : err.toString();
        _setState(LiveSessionState.error);
        return;
      }

      final serverContent = decoded['serverContent'] as Map<String, dynamic>?;
      if (serverContent == null) return;

      final modelTurn = serverContent['modelTurn'] as Map<String, dynamic>?;
      final parts = modelTurn?['parts'] as List<dynamic>?;
      if (parts != null) {
        for (final part in parts) {
          if (part is! Map<String, dynamic>) continue;
          final inlineData = part['inlineData'] as Map<String, dynamic>?;
          if (inlineData != null && inlineData['data'] is String) {
            final b64 = inlineData['data'] as String;
            if (b64.isNotEmpty) {
              if (_state != LiveSessionState.speaking) {
                _setState(LiveSessionState.speaking);
              }
              final bytes = base64Decode(b64);
              if (!_isSpeakerMuted) {
                _audioChannel.invokeMethod('playChunk', {'bytes': bytes});
              }
            }
          }
        }
      }

      final inputTrans =
          serverContent['inputTranscription'] as Map<String, dynamic>?;
      if (inputTrans != null) {
        final txt = inputTrans['text']?.toString() ?? '';
        if (txt.isNotEmpty) {
          _pendingUserTranscript += txt;
          notifyListeners();
        }
      }

      final outputTrans =
          serverContent['outputTranscription'] as Map<String, dynamic>?;
      if (outputTrans != null) {
        final txt = outputTrans['text']?.toString() ?? '';
        if (txt.isNotEmpty) {
          _pendingAiTranscript += txt;
          notifyListeners();
        }
      }

      if (serverContent['interrupted'] == true) {
        await _audioChannel.invokeMethod('interrupt');
        _commitPendingTurn();
        _aiLevel = 0.0;
        _setState(LiveSessionState.listening);
      }

      if (serverContent['turnComplete'] == true) {
        _commitPendingTurn();
        _aiLevel = 0.0;
        _setState(LiveSessionState.listening);
      }
    } catch (e) {
      debugPrint('Live parse error: $e');
    }
  }

  void _commitPendingTurn() {
    final userText = TextCleaner.clean(_pendingUserTranscript);
    final aiText = TextCleaner.clean(_pendingAiTranscript);
    _pendingUserTranscript = '';
    _pendingAiTranscript = '';

    if (userText.isNotEmpty) {
      _transcripts.add(
        LiveTranscriptItem(
          text: userText,
          isUser: true,
          timestamp: DateTime.now(),
        ),
      );
    }
    if (aiText.isNotEmpty) {
      _transcripts.add(
        LiveTranscriptItem(
          text: aiText,
          isUser: false,
          timestamp: DateTime.now(),
        ),
      );
    }
    if (_transcripts.length > 60) {
      _transcripts.removeRange(0, _transcripts.length - 60);
    }
    if (userText.isNotEmpty || aiText.isNotEmpty) {
      onTurnCommitted?.call(userText, aiText);
    }
    notifyListeners();
  }

  Future<void> _startNativeAudio() async {
    _audioEventsSub?.cancel();
    _audioEventsSub = _audioEventsChannel.receiveBroadcastStream().listen(
      (event) {
        if (_isDisposed || event is! Map) return;
        final type = event['type']?.toString();
        if (type == 'mic') {
          final level = (event['level'] as num?)?.toDouble() ?? 0.0;
          _micLevel = _isMicMuted ? 0.0 : level;
          final pcm = event['pcm'];
          if (_setupComplete &&
              !_isMicMuted &&
              pcm is Uint8List &&
              pcm.isNotEmpty) {
            final b64 = base64Encode(pcm);
            _sendJson({
              'realtimeInput': {
                'audio': {'mimeType': 'audio/pcm;rate=16000', 'data': b64},
              },
            });
          }
          _throttledLevelNotify();
        } else if (type == 'playback') {
          final level = (event['level'] as num?)?.toDouble() ?? 0.0;
          final isPlaying = event['isPlaying'] == true;
          _aiLevel = isPlaying ? level : 0.0;
          if (!isPlaying && _state == LiveSessionState.speaking) {
            _state = LiveSessionState.listening;
          }
          _throttledLevelNotify();
        }
      },
      onError: (err) {
        debugPrint('Live audio stream error: $err');
      },
    );

    final started = await _audioChannel.invokeMethod<bool>('start') ?? false;
    if (!started) {
      _errorMessage = 'Microphone hardware unavailable';
      _setState(LiveSessionState.error);
      return;
    }
    await _audioChannel.invokeMethod('setMicMuted', {'muted': _isMicMuted});
    await _audioChannel.invokeMethod('setSpeakerMuted', {
      'muted': _isSpeakerMuted,
    });

    _decayTimer?.cancel();
    _decayTimer = Timer.periodic(const Duration(milliseconds: 90), (_) {
      if (_isDisposed) return;
      if (_micLevel > 0.01 || _aiLevel > 0.01) {
        _micLevel *= 0.82;
        _aiLevel *= 0.82;
        if (_micLevel < 0.01) _micLevel = 0.0;
        if (_aiLevel < 0.01) _aiLevel = 0.0;
        notifyListeners();
      }
    });
  }

  void _throttledLevelNotify() {
    final now = DateTime.now();
    if (now.difference(_lastLevelNotify).inMilliseconds >= 32) {
      _lastLevelNotify = now;
      notifyListeners();
    }
  }

  Future<void> _handleSocketClosed(String reason) async {
    if (_isDisposed) return;
    if (_state == LiveSessionState.disconnected) return;

    if (!_setupComplete &&
        !_triedFallbackModel &&
        _activeModel == _primaryLiveModel) {
      _triedFallbackModel = true;
      await _cleanupConnectionOnly();
      await _connectWithModel(_fallbackLiveModel);
      return;
    }

    await _stopNativeAudio();
    if (reason.isNotEmpty) {
      _errorMessage = reason;
      _setState(LiveSessionState.error);
    } else {
      _setState(LiveSessionState.disconnected);
    }
  }

  Future<void> sendText(String text) async {
    final clean = TextCleaner.clean(text);
    if (clean.isEmpty || !_setupComplete) return;
    _transcripts.add(
      LiveTranscriptItem(
        text: clean,
        isUser: true,
        timestamp: DateTime.now(),
      ),
    );
    onTurnCommitted?.call(clean, '');
    _setState(LiveSessionState.thinking);
    _sendJson({
      'realtimeInput': {'text': clean},
    });
  }

  Future<void> toggleMicMute() async {
    _isMicMuted = !_isMicMuted;
    if (_isMicMuted) _micLevel = 0.0;
    try {
      await _audioChannel.invokeMethod('setMicMuted', {'muted': _isMicMuted});
    } catch (_) {}
    notifyListeners();
  }

  Future<void> toggleSpeakerMute() async {
    _isSpeakerMuted = !_isSpeakerMuted;
    if (_isSpeakerMuted) _aiLevel = 0.0;
    try {
      await _audioChannel.invokeMethod('setSpeakerMuted', {
        'muted': _isSpeakerMuted,
      });
    } catch (_) {}
    notifyListeners();
  }

  Future<void> interrupt() async {
    try {
      await _audioChannel.invokeMethod('interrupt');
    } catch (_) {}
    _aiLevel = 0.0;
    if (_state == LiveSessionState.speaking) {
      _setState(LiveSessionState.listening);
    }
  }

  Future<void> switchVoice(String newVoice, String languageCode) async {
    if (newVoice == _voiceName) return;
    await connect(
      apiKey: _apiKey,
      voiceName: newVoice,
      languageCode: languageCode,
    );
  }

  Future<void> disconnect({bool notify = true}) async {
    _setupComplete = false;
    await _cleanupConnectionOnly();
    await _stopNativeAudio();
    _micLevel = 0.0;
    _aiLevel = 0.0;
    if (notify && !_isDisposed) {
      _setState(LiveSessionState.disconnected);
    } else {
      _state = LiveSessionState.disconnected;
    }
  }

  Future<void> _cleanupConnectionOnly() async {
    await _socketSub?.cancel();
    _socketSub = null;
    try {
      await _socket?.close();
    } catch (_) {}
    _socket = null;
  }

  Future<void> _stopNativeAudio() async {
    _decayTimer?.cancel();
    _decayTimer = null;
    await _audioEventsSub?.cancel();
    _audioEventsSub = null;
    try {
      await _audioChannel.invokeMethod('stop');
    } catch (_) {}
  }

  void _setState(LiveSessionState next) {
    if (_isDisposed) return;
    _state = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _decayTimer?.cancel();
    _socketSub?.cancel();
    _audioEventsSub?.cancel();
    try {
      _socket?.close();
    } catch (_) {}
    try {
      _audioChannel.invokeMethod('stop');
    } catch (_) {}
    super.dispose();
  }
}
