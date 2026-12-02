class AppLocalizer {
  const AppLocalizer(this.languageCode);

  final String languageCode;

  static const _supported = {'en', 'uk', 'sk'};

  factory AppLocalizer.fromCode(String code) {
    return AppLocalizer(_supported.contains(code) ? code : 'en');
  }

  String _t({required String en, required String uk, required String sk}) {
    return switch (languageCode) {
      'uk' => uk,
      'sk' => sk,
      _ => en,
    };
  }

  String get tapToSpeak =>
      _t(en: 'Tap to speak', uk: 'Натисни для голосу', sk: 'Klepni pre hlas');

  String get tapToWake => _t(
    en: 'Tap to wake',
    uk: 'Натисни, щоб увімкнути',
    sk: 'Klepni na zobudenie',
  );

  String get settings =>
      _t(en: 'Settings', uk: 'Налаштування', sk: 'Nastavenia');

  String get aiModel => _t(en: 'AI Model', uk: 'Модель AI', sk: 'AI model');

  String get thinkingMode =>
      _t(en: 'Thinking Mode', uk: 'Режим мислення', sk: 'Režim premýšľania');

  String get thinkingOff =>
      _t(en: 'Off', uk: 'Вимкнено', sk: 'Vypnuté');
  String get thinkingLow => _t(en: 'Low', uk: 'Швидкий', sk: 'Nízky');
  String get thinkingMedium =>
      _t(en: 'Medium', uk: 'Баланс', sk: 'Stredný');
  String get thinkingHigh => _t(en: 'High', uk: 'Глибокий', sk: 'Hlboký');

  String get darkMode =>
      _t(en: 'Dark Mode', uk: 'Темна тема', sk: 'Tmavý režim');

  String get language => _t(en: 'Language', uk: 'Мова', sk: 'Jazyk');

  String get themeStyle => _t(en: 'Theme', uk: 'Тема', sk: 'Téma');

  String get back => _t(en: 'Back', uk: 'Назад', sk: 'Späť');

  String get chats => _t(en: 'Chats', uk: 'Чати', sk: 'Chaty');

  String get chatHistory =>
      _t(en: 'CHAT HISTORY', uk: 'ІСТОРІЯ ЧАТУ', sk: 'HISTÓRIA CHATU');

  String get noHistory =>
      _t(en: 'No chats yet', uk: 'Чатів ще немає', sk: 'Zatiaľ žiadne chaty');

  String get searchHistory =>
      _t(en: 'Search chats...', uk: 'Пошук чатів...', sk: 'Hľadať chaty...');

  String get deleteChat =>
      _t(en: 'Delete', uk: 'Видалити', sk: 'Vymazať');

  String get close => _t(en: 'Close', uk: 'Закрити', sk: 'Zavrieť');

  String get stop => _t(en: 'Stop', uk: 'Стоп', sk: 'Stop');

  String get cancel => _t(en: 'Cancel', uk: 'Скасувати', sk: 'Zrušiť');

  String get newChat =>
      _t(en: 'New chat', uk: 'Новий чат', sk: 'Nový chat');

  String get micPermissionRequired => _t(
    en: 'Microphone permission required',
    uk: 'Потрібен доступ до мікрофона',
    sk: 'Povolenie mikrofónu je potrebné',
  );

  String get listening =>
      _t(en: 'Listening...', uk: 'Слухаю...', sk: 'Počúvam...');

  String get connecting =>
      _t(en: 'Connecting...', uk: 'Підключення...', sk: 'Pripájam...');

  String get speaking =>
      _t(en: 'Speaking...', uk: 'Говорю...', sk: 'Hovorím...');

  String get muted =>
      _t(en: 'Mic muted', uk: 'Мікрофон вимкн.', sk: 'Mikrofón stlmený');

  String get tapOrbToInterrupt => _t(
    en: 'Tap orb to interrupt',
    uk: 'Натисни кулю щоб перебити',
    sk: 'Klepni na guľu pre prerušenie',
  );

  String get tapOrbToReconnect => _t(
    en: 'Tap orb to reconnect',
    uk: 'Натисни кулю для зʼєднання',
    sk: 'Klepni na guľu pre pripojenie',
  );

  String get thinking =>
      _t(en: 'Thinking...', uk: 'Думаю...', sk: 'Premýšľam...');

  String get noResponse =>
      _t(en: 'No response', uk: 'Немає відповіді', sk: 'Bez odpovede');

  String get replyError => _t(
    en: 'Error while generating reply',
    uk: 'Помилка під час відповіді',
    sk: 'Chyba pri generovaní odpovede',
  );

  String get chatPromptHint => _t(
    en: 'Message...',
    uk: 'Повідомлення...',
    sk: 'Správa...',
  );

  String get dictate =>
      _t(en: 'Dictate', uk: 'Диктування', sk: 'Diktovať');

  String get liveVoice =>
      _t(en: 'Live Voice', uk: 'Живий голос', sk: 'Živý hlas');

  String get liveVoiceSelector =>
      _t(en: 'Live Voice', uk: 'Голос Live', sk: 'Hlas Live');

  String get apiKeyLabel =>
      _t(en: 'Custom Gemini Key', uk: 'Свій Gemini ключ', sk: 'Vlastný Gemini kľúč');

  String get apiKeyDefault =>
      _t(en: 'Using built-in key', uk: 'Стандартний ключ', sk: 'Predvolený kľúč');

  String get clear =>
      _t(en: 'Clear', uk: 'Очистити', sk: 'Vymazať');

  String get send => _t(en: 'Send', uk: 'Надіслати', sk: 'Odoslať');

  String get open => _t(en: 'Open', uk: 'Відкрити', sk: 'Otvoriť');

  String get copy => _t(en: 'Copy', uk: 'Копіювати', sk: 'Kopírovať');

  String get copied => _t(en: 'Copied', uk: 'Скопійовано', sk: 'Skopírované');

  String get speak => _t(en: 'Speak', uk: 'Озвучити', sk: 'Prečítať');

  String get regenerate =>
      _t(en: 'Regenerate', uk: 'Ще раз', sk: 'Znova');

  String get chatInput =>
      _t(en: 'Type message', uk: 'Ввід тексту', sk: 'Zadať správu');

  String get idleAssistantHint => _t(
    en: 'Speak naturally',
    uk: 'Говоріть вільно',
    sk: 'Hovorte prirodzene',
  );

  String thinkingForSeconds(int seconds) => _t(
    en: 'Thinking: ${seconds}s',
    uk: 'Думаю: $secondsс',
    sk: 'Premýšľam: ${seconds}s',
  );

  String get setDefaultAssistant => _t(
    en: 'Default watch assistant',
    uk: 'Асистент за замовчуванням',
    sk: 'Predvolený asistent',
  );

  String get assistantSettingsOpened => _t(
    en: 'Assistant settings opened',
    uk: 'Налаштування відкрито',
    sk: 'Nastavenia otvorené',
  );

  String get assistantSettingsUnavailable => _t(
    en: 'Assistant settings unavailable',
    uk: 'Налаштування недоступні',
    sk: 'Nastavenia nedostupné',
  );

  String get voiceSessionTitle =>
      _t(en: 'Live Voice', uk: 'Живий голос', sk: 'Živý hlas');

  String get subtitlesPlaceholder => _t(
    en: 'Live transcript appears here',
    uk: 'Тут буде розшифровка розмови',
    sk: 'Tu sa zobrazí prepis',
  );

  String get youLabel => _t(en: 'You', uk: 'Ви', sk: 'Vy');

  String get aiLabel => _t(en: 'AI', uk: 'AI', sk: 'AI');

  List<String> get quickPrompts => switch (languageCode) {
    'uk' => const [
      'Коротко: що цікавого у світі науки?',
      'Поясни квантові компʼютери просто',
      'Дай ідею для продуктивного дня',
    ],
    'sk' => const [
      'Stručne: čo je nové vo vede?',
      'Vysvetli kvantové počítače jednoducho',
      'Daj tip na produktívny deň',
    ],
    _ => const [
      'Quick science fact today?',
      'Explain quantum computing simply',
      'Give me a productivity tip',
    ],
  };

  String get speechLocale => switch (languageCode) {
    'uk' => 'uk_UA',
    'sk' => 'sk_SK',
    _ => 'en_US',
  };
}
