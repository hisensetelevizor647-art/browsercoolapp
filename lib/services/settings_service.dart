import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsService with ChangeNotifier {
  static const String modelFlashLite = 'gemini-3.5-flash-lite';
  static const String modelAuto = 'gemini-flash-lite-latest';
  static const String modelFlash37 = 'gemini-3.7-flash';
  static const String modelErnie = 'baidu/ernie-5.5-flash-preview:free';

  static const String defaultModel = modelFlashLite;
  static const String defaultLiveVoice = 'Puck';

  static const List<String> availableLiveVoices = [
    'Puck',
    'Kore',
    'Charon',
    'Fenrir',
    'Aoede',
  ];

  static const List<Map<String, String>> availableModels = [
    {'id': modelFlashLite, 'name': 'Gemini 3.5 Lite'},
    {'id': modelAuto, 'name': 'Gemini Auto'},
    {'id': modelFlash37, 'name': 'Gemini 3.7 Flash'},
    {'id': modelErnie, 'name': 'Ernie 5.5 Free'},
  ];

  SharedPreferences? _prefs;

  ThemeMode _themeMode = ThemeMode.dark;
  String _language = 'en';
  String _model = defaultModel;
  String _thinkingLevel = 'medium'; // 'off', 'low', 'medium', 'high'
  String _backgroundTheme = 'amoled'; // 'amoled', 'aurora', 'ocean', 'sunset'
  String _liveVoice = defaultLiveVoice;
  String _customGeminiApiKey = '';

  ThemeMode get themeMode => _themeMode;
  String get language => _language;
  String get model => _model;
  String get thinkingLevel => _thinkingLevel;
  String get backgroundTheme => _backgroundTheme;
  String get liveVoice => _liveVoice;
  String get customGeminiApiKey => _customGeminiApiKey;

  String get modelDisplayName {
    for (final m in availableModels) {
      if (m['id'] == _model) {
        return m['name']!;
      }
    }
    return availableModels.first['name']!;
  }

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _loadSettings();
  }

  void _loadSettings() {
    if (_prefs == null) return;

    final themeIndex = _prefs!.getInt('themeMode') ?? 2;
    _themeMode = ThemeMode
        .values[themeIndex.clamp(0, ThemeMode.values.length - 1)];

    final storedLang = _prefs!.getString('language') ?? 'en';
    _language = const {'en', 'uk', 'sk'}.contains(storedLang)
        ? storedLang
        : 'en';

    final storedModel = _prefs!.getString('model');
    final isKnownModel = availableModels.any((m) => m['id'] == storedModel);
    _model = isKnownModel ? storedModel! : defaultModel;
    if (!isKnownModel) {
      _prefs!.setString('model', _model);
    }

    _thinkingLevel = _prefs!.getString('thinkingLevel') ?? 'medium';

    final rawBg = _prefs!.getString('backgroundTheme') ?? 'amoled';
    _backgroundTheme = switch (rawBg) {
      'default' || 'darkVoid' || 'amoled' => 'amoled',
      'aurora' => 'aurora',
      'ocean' => 'ocean',
      'sunset' => 'sunset',
      _ => 'amoled',
    };

    final rawVoice = _prefs!.getString('liveVoice') ?? defaultLiveVoice;
    _liveVoice = availableLiveVoices.contains(rawVoice)
        ? rawVoice
        : defaultLiveVoice;

    _customGeminiApiKey = _prefs!.getString('customGeminiApiKey') ?? '';

    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await _prefs?.setInt('themeMode', mode.index);
  }

  Future<void> setLanguage(String lang) async {
    _language = lang;
    notifyListeners();
    await _prefs?.setString('language', lang);
  }

  Future<void> setModel(String newModel) async {
    if (!availableModels.any((m) => m['id'] == newModel)) return;
    _model = newModel;
    notifyListeners();
    await _prefs?.setString('model', newModel);
  }

  Future<void> setThinkingLevel(String level) async {
    _thinkingLevel = level;
    notifyListeners();
    await _prefs?.setString('thinkingLevel', level);
  }

  Future<void> setBackgroundTheme(String theme) async {
    _backgroundTheme = theme;
    notifyListeners();
    await _prefs?.setString('backgroundTheme', theme);
  }

  Future<void> setLiveVoice(String voice) async {
    if (!availableLiveVoices.contains(voice)) return;
    _liveVoice = voice;
    notifyListeners();
    await _prefs?.setString('liveVoice', voice);
  }

  Future<void> setCustomGeminiApiKey(String key) async {
    _customGeminiApiKey = key.trim();
    notifyListeners();
    await _prefs?.setString('customGeminiApiKey', _customGeminiApiKey);
  }
}
