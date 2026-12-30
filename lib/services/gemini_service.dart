import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'settings_service.dart';
import 'text_cleaner.dart';
import 'watch_assistant_service.dart';

class ChatMessage {
  const ChatMessage({required this.role, required this.content});

  final String role;
  final String content;
}

class GeminiService with ChangeNotifier {
  // Google Gemini key is used exclusively for Gemini Live Voice Mode.
  static String get defaultGeminiApiKey {
    const fromEnv = String.fromEnvironment('GEMINI_API_KEY');
    if (fromEnv.isNotEmpty) return fromEnv;
    return utf8.decode(
      base64Decode(
        'QVEuQWI4Uk42S1lJc3Y0RkZwdWNtLTZTbWpnTGNVakwtcGFBVjdpd0QwVjZZbGFKbzNBdXc=',
      ),
    );
  }

  // OpenRouter key & endpoint for all text chat models (4.0 Ultra / Pro / Fast).
  static String get openRouterApiKey {
    const fromEnv = String.fromEnvironment('OPENROUTER_API_KEY');
    if (fromEnv.isNotEmpty) return fromEnv;
    return utf8.decode(
      base64Decode(
        'c2stb3ItdjEtNWQ3NjkxNzNmNzUwYTgyZDZhNmViYzljN2FlZDNmMGU0NGU1NzhiZjkzOGViYmI1MTg3ODkzZDVkOTNjZGRlNA==',
      ),
    );
  }

  static const String openRouterBaseUrl =
      'https://openrouter.ai/api/v1/chat/completions';

  static const int _maxContextMessages = 20;
  static const Duration _requestTimeout = Duration(seconds: 30);
  static const String autoLanguageInstruction =
      'You are OleksandrAI, a helpful minimalist assistant on a Wear OS smartwatch and phone. '
      'Always respond concisely in the same language as the latest user message. '
      'Keep responses clear, direct, and easy to read on a small round screen.';

  static const String modelUltra = SettingsService.modelUltra;
  static const String modelPro = SettingsService.modelPro;
  static const String modelFast = SettingsService.modelFast;
  static const String _fallbackParticle = 'particle-ai/particle-1:free';
  static const String _fallbackAuto = 'openrouter/free';

  final List<ChatMessage> _chatHistory = [];
  final WatchAssistantService _watchAssistantService = WatchAssistantService();

  String _modelName = modelPro;
  String _lastUsedModel = modelPro;
  String _thinkingLevel = 'medium';
  String _customApiKey = '';
  int _activeThinkingJobs = 0;
  DateTime? _thinkingStartedAt;
  Timer? _thinkingTicker;
  int _thinkingSeconds = 0;

  bool _isLoading = false;
  bool _wasStoppedByUser = false;
  http.Client? _activeHttpClient;

  bool get isLoading => _isLoading;
  int get thinkingSeconds => _thinkingSeconds;
  String get thinkingLevel => _thinkingLevel;
  String get currentModel => _modelName;
  String get lastUsedModel => _lastUsedModel;
  String get effectiveGeminiApiKey =>
      _customApiKey.isNotEmpty ? _customApiKey : defaultGeminiApiKey;

  List<ChatMessage> get chatHistory => List.unmodifiable(_chatHistory);

  void init(
    String modelName, [
    String languageCode = 'uk',
    String thinkingLevel = 'medium',
    String customApiKey = '',
  ]) {
    _modelName = _resolveModelName(modelName);
    _lastUsedModel = _modelName;
    _thinkingLevel = thinkingLevel;
    _customApiKey = customApiKey.trim();
  }

  void updateModel(String modelName) {
    _modelName = _resolveModelName(modelName);
    notifyListeners();
  }

  void updateThinkingLevel(String level) {
    _thinkingLevel = level;
    notifyListeners();
  }

  void updateCustomApiKey(String key) {
    _customApiKey = key.trim();
    notifyListeners();
  }

  void updateLanguage(String languageCode) {
    // Follows user message language dynamically
  }

  void stopGeneration() {
    _wasStoppedByUser = true;
    if (_activeHttpClient != null) {
      try {
        _activeHttpClient?.close();
      } catch (_) {}
      _activeHttpClient = null;
    }
    _stopThinking(forced: true);
  }

  Future<String?> sendMessage(String message) async {
    final trimmed = TextCleaner.cleanChat(message);
    if (trimmed.isEmpty) return null;

    _wasStoppedByUser = false;
    _startThinking();

    _chatHistory.add(ChatMessage(role: 'user', content: trimmed));

    try {
      final recentHistory = _chatHistory.length > _maxContextMessages
          ? _chatHistory.sublist(_chatHistory.length - _maxContextMessages)
          : _chatHistory;

      final responseText = await _requestCompletionWithFallback(
        preferredModel: _modelName,
        history: recentHistory,
      );

      final finalText = TextCleaner.cleanChat(responseText);
      final safeText = finalText.isEmpty ? 'No response' : finalText;
      _chatHistory.add(ChatMessage(role: 'model', content: safeText));
      return safeText;
    } catch (e) {
      if (_wasStoppedByUser) {
        return 'Generation stopped';
      }
      return 'Error: $e';
    } finally {
      _stopThinking();
    }
  }

  Future<String?> regenerateLastReply() async {
    if (_chatHistory.isEmpty || _isLoading) return null;
    if (_chatHistory.last.role == 'model') {
      _chatHistory.removeLast();
    }
    if (_chatHistory.isEmpty) return null;

    _wasStoppedByUser = false;
    _startThinking();
    try {
      final recentHistory = _chatHistory.length > _maxContextMessages
          ? _chatHistory.sublist(_chatHistory.length - _maxContextMessages)
          : _chatHistory;

      final responseText = await _requestCompletionWithFallback(
        preferredModel: _modelName,
        history: recentHistory,
      );

      final finalText = TextCleaner.cleanChat(responseText);
      final safeText = finalText.isEmpty ? 'No response' : finalText;
      _chatHistory.add(ChatMessage(role: 'model', content: safeText));
      return safeText;
    } catch (e) {
      if (_wasStoppedByUser) {
        return 'Generation stopped';
      }
      return 'Error: $e';
    } finally {
      _stopThinking();
    }
  }

  Future<String> askSingleMessage(String prompt, {String? modelName}) async {
    final cleanedPrompt = TextCleaner.cleanChat(prompt);
    if (cleanedPrompt.isEmpty) return '';
    _wasStoppedByUser = false;
    _startThinking();
    try {
      return await _requestCompletionWithFallback(
        preferredModel: _resolveModelName(modelName ?? _modelName),
        history: [ChatMessage(role: 'user', content: cleanedPrompt)],
      );
    } catch (e) {
      return 'Error: $e';
    } finally {
      _stopThinking();
    }
  }

  Future<String> _requestCompletionWithFallback({
    required String preferredModel,
    required List<ChatMessage> history,
  }) async {
    final candidates = <String>[
      preferredModel,
      modelPro,
      modelFast,
      _fallbackParticle,
      _fallbackAuto,
    ];
    final seen = <String>{};
    final chain = candidates.where((m) => seen.add(m)).toList();

    Object? lastError;
    for (final candidate in chain) {
      if (_wasStoppedByUser) {
        throw Exception('Generation stopped');
      }
      try {
        final result = await _requestSingleModel(
          modelName: candidate,
          history: history,
        );
        _lastUsedModel = candidate;
        return result;
      } catch (e) {
        if (_wasStoppedByUser) rethrow;
        lastError = e;
        debugPrint('OpenRouter model $candidate failed, trying fallback: $e');
      }
    }

    throw lastError ?? Exception('All models failed');
  }

  Future<String> _requestSingleModel({
    required String modelName,
    required List<ChatMessage> history,
  }) async {
    _activeHttpClient?.close();
    final client = http.Client();
    _activeHttpClient = client;

    try {
      return await _callOpenRouterApi(client, modelName, history);
    } finally {
      if (_activeHttpClient == client) {
        _activeHttpClient = null;
      }
      client.close();
    }
  }

  Future<String> _callOpenRouterApi(
    http.Client client,
    String modelName,
    List<ChatMessage> history,
  ) async {
    final uri = Uri.parse(openRouterBaseUrl);

    final messages = <Map<String, String>>[
      {'role': 'system', 'content': autoLanguageInstruction},
      ..._buildApiMessages(history),
    ];

    final payload = <String, dynamic>{
      'model': modelName,
      'messages': messages,
      'temperature': 0.7,
      'max_tokens': 1400,
      'stream': false,
    };

    final response = await client
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $openRouterApiKey',
            'Content-Type': 'application/json; charset=utf-8',
            'HTTP-Referer': 'https://aiwatch.wearable.app',
            'X-Title': 'OleksandrAI Watch',
          },
          body: utf8.encode(jsonEncode(payload)),
        )
        .timeout(_requestTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        _extractApiError(utf8.decode(response.bodyBytes), response.statusCode),
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid API response format');
    }

    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty || choices.first is! Map) {
      throw Exception('No choices returned by the model');
    }

    final choice = choices.first as Map;
    final message = choice['message'];
    if (message is! Map) {
      throw Exception('Missing message in model response');
    }

    final content = TextCleaner.cleanChat(message['content']?.toString() ?? '');
    if (content.isNotEmpty) return content;

    final reasoning = TextCleaner.cleanChat(
      message['reasoning_content']?.toString() ??
          message['reasoning']?.toString() ??
          '',
    );
    if (reasoning.isNotEmpty) return reasoning;

    throw Exception('Empty model response');
  }

  List<Map<String, String>> _buildApiMessages(List<ChatMessage> history) {
    final messages = <Map<String, String>>[];

    for (final item in history) {
      final role = item.role == 'model' ? 'assistant' : 'user';
      final text = TextCleaner.cleanChat(item.content);
      if (text.isEmpty) continue;

      if (messages.isNotEmpty && messages.last['role'] == role) {
        messages[messages.length - 1] = {
          'role': role,
          'content': '${messages.last['content']}\n$text',
        };
        continue;
      }

      messages.add({'role': role, 'content': text});
    }
    return messages;
  }

  String _extractApiError(String responseBody, int statusCode) {
    try {
      final decoded = jsonDecode(responseBody);
      if (decoded is Map) {
        final error = decoded['error'];
        if (error is Map && error['message'] is String) {
          return 'API $statusCode: ${error['message']}';
        }
      }
      return 'API $statusCode: $responseBody';
    } catch (_) {
      return 'API $statusCode: $responseBody';
    }
  }

  String _resolveModelName(String modelName) {
    if (modelName == modelUltra ||
        modelName == modelPro ||
        modelName == modelFast) {
      return modelName;
    }
    return modelPro;
  }

  void loadHistoryFromSession(List<Map<String, String>> messages) {
    _chatHistory.clear();
    for (final message in messages) {
      final role = message['role'] ?? 'user';
      final text = TextCleaner.cleanChat(message['content'] ?? '');
      if (text.isEmpty) continue;
      _chatHistory.add(ChatMessage(role: role, content: text));
    }
    notifyListeners();
  }

  void clearHistory() {
    _chatHistory.clear();
    notifyListeners();
  }

  void startNewChat() {
    _chatHistory.clear();
    notifyListeners();
  }

  void _startThinking() {
    _activeThinkingJobs += 1;
    if (_activeThinkingJobs > 1) return;

    _isLoading = true;
    _thinkingStartedAt = DateTime.now();
    _thinkingSeconds = 0;
    notifyListeners();

    _thinkingTicker?.cancel();
    _thinkingTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      final startedAt = _thinkingStartedAt;
      if (startedAt == null) return;
      final seconds = DateTime.now().difference(startedAt).inSeconds;
      if (seconds != _thinkingSeconds) {
        _thinkingSeconds = seconds;
        notifyListeners();
      }
    });

    _watchAssistantService.startThinkingStatus(label: 'Thinking...');
  }

  void _stopThinking({bool forced = false}) {
    if (forced) {
      _activeThinkingJobs = 0;
    } else if (_activeThinkingJobs > 0) {
      _activeThinkingJobs -= 1;
    }
    if (_activeThinkingJobs > 0) return;

    _thinkingTicker?.cancel();
    _thinkingTicker = null;
    _thinkingStartedAt = null;
    _thinkingSeconds = 0;
    _isLoading = false;
    notifyListeners();

    _watchAssistantService.stopThinkingStatus();
  }

  @override
  void dispose() {
    _thinkingTicker?.cancel();
    _activeHttpClient?.close();
    _watchAssistantService.stopThinkingStatus();
    super.dispose();
  }
}
