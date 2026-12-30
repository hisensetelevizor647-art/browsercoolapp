import 'package:ai_watch/screens/home_screen.dart';
import 'package:ai_watch/screens/settings_screen.dart';
import 'package:ai_watch/services/chat_history_service.dart';
import 'package:ai_watch/services/gemini_service.dart';
import 'package:ai_watch/services/settings_service.dart';
import 'package:ai_watch/services/text_cleaner.dart';
import 'package:ai_watch/widgets/history_drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('TextCleaner.cleanChat preserves newlines and collapses excess blanks', () {
    const raw = 'Line 1\r\n\r\n\r\nLine 2\uFFFD  ';
    expect(TextCleaner.cleanChat(raw), 'Line 1\n\nLine 2');
  });

  test('GeminiService resolves OpenRouter 4.0 models and defaults unknown', () {
    final gemini = GeminiService();
    gemini.init(SettingsService.modelFast, 'uk', 'high');
    expect(gemini.currentModel, SettingsService.modelFast);

    gemini.init('non-existent-model');
    expect(gemini.currentModel, SettingsService.modelPro);
    expect(
      GeminiService.openRouterApiKey,
      startsWith('sk-or-v1-5d769173f7'),
    );
    expect(
      GeminiService.defaultGeminiApiKey,
      startsWith('AQ.Ab8RN6KYIs'),
    );
  });

  testWidgets('HomeScreen shows OA logo, OleksandrAI, and opens HistoryDrawer',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});

    final settingsService = SettingsService();
    await settingsService.init();

    final chatHistoryService = ChatHistoryService();
    await tester.runAsync(() => chatHistoryService.init());

    final geminiService = GeminiService()
      ..init(settingsService.model, settingsService.language);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settingsService),
          ChangeNotifierProvider.value(value: chatHistoryService),
          ChangeNotifierProvider.value(value: geminiService),
        ],
        child: const MaterialApp(home: HomeScreen(isRound: true)),
      ),
    );

    await tester.pump();
    expect(find.text('OleksandrAI'), findsOneWidget);
    expect(find.text('Tap to speak'), findsOneWidget);
    expect(find.text('4.0 Pro'), findsOneWidget);

    final scaffoldState = tester.state<ScaffoldState>(find.byType(Scaffold));
    scaffoldState.openEndDrawer();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(HistoryDrawer), findsOneWidget);
    expect(find.text('Chats'), findsOneWidget);
  }, timeout: const Timeout(Duration(seconds: 20)));

  testWidgets('SettingsScreen renders OpenRouter 4.0 models and Live voices',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});

    final settingsService = SettingsService();
    await settingsService.init();

    final geminiService = GeminiService()
      ..init(settingsService.model, settingsService.language);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settingsService),
          ChangeNotifierProvider.value(value: geminiService),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );

    await tester.pump();
    expect(find.text('4.0 Ultra'), findsOneWidget);
    expect(find.text('4.0 Pro'), findsOneWidget);
    expect(find.text('4.0 Fast'), findsOneWidget);
    expect(find.text('Puck'), findsOneWidget);

    await tester.tap(find.text('Kore'));
    await tester.pump();
    expect(settingsService.liveVoice, 'Kore');
  });
}
