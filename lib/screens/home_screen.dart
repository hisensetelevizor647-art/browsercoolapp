import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../services/app_localizer.dart';
import '../services/chat_history_service.dart';
import '../services/gemini_service.dart';
import '../services/settings_service.dart';
import '../services/text_cleaner.dart';
import '../services/tts_service.dart';
import '../services/watch_assistant_service.dart';
import '../theme/watch_theme.dart';
import '../utils/device_layout.dart';
import '../widgets/app_icons.dart';
import '../widgets/history_drawer.dart';
import '../widgets/rotary_scroll_wrapper.dart';
import '../widgets/smart_input_sheet.dart';
import '../widgets/voice_orb.dart';
import 'settings_screen.dart';
import 'voice_live_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.openKeyboardOnStart = false,
    this.startInVoiceMode = false,
    this.isRound = false,
  });

  final bool openKeyboardOnStart;
  final bool startInVoiceMode;
  final bool isRound;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _chatScrollController = ScrollController();
  final TextEditingController _phoneInputController = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final TtsService _ttsService = TtsService();
  final WatchAssistantService _watchAssistant = WatchAssistantService();

  bool _isDrawerOpen = false;
  bool _isDictating = false;
  double _dictationSoundLevel = 0.0;
  String _dictatedText = '';
  int _dictationSeconds = 0;
  Timer? _dictationTimer;
  int _lastChatCount = 0;

  @override
  void initState() {
    super.initState();
    _ttsService.init();

    if (widget.openKeyboardOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openWatchKeyboardInput();
      });
    } else if (widget.startInVoiceMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openVoiceLiveMode();
      });
    }
  }

  @override
  void dispose() {
    _dictationTimer?.cancel();
    _speech.stop();
    _ttsService.stop();
    _chatScrollController.dispose();
    _phoneInputController.dispose();
    super.dispose();
  }

  AppLocalizer _l10n(BuildContext context) {
    final lang = Provider.of<SettingsService>(context, listen: false).language;
    return AppLocalizer.fromCode(lang);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_chatScrollController.hasClients) return;
      _chatScrollController.animateTo(
        _chatScrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _startNewChat() async {
    final l10n = _l10n(context);
    final gemini = Provider.of<GeminiService>(context, listen: false);
    final history = Provider.of<ChatHistoryService>(context, listen: false);
    gemini.startNewChat();
    await history.createNewSession(title: l10n.newChat);
    if (!mounted) return;
    if (_isDrawerOpen) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _selectChatSession(ChatSession session) async {
    final gemini = Provider.of<GeminiService>(context, listen: false);
    final history = Provider.of<ChatHistoryService>(context, listen: false);
    gemini.loadHistoryFromSession(session.messages);
    await history.setCurrentSession(session.id);
    if (!mounted) return;
    if (_isDrawerOpen) {
      Navigator.of(context).pop();
    }
    _scrollToBottom();
  }

  Future<void> _openSettings() async {
    if (_isDrawerOpen) {
      Navigator.of(context).pop();
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(isRound: widget.isRound),
      ),
    );
  }

  Future<void> _openVoiceLiveMode() async {
    if (_isDictating) {
      await _cancelDictation();
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, _, _) => VoiceLiveScreen(isRound: widget.isRound),
        transitionsBuilder: (_, anim, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: anim, curve: Curves.easeInOut),
          child: child,
        ),
        transitionDuration: const Duration(milliseconds: 220),
      ),
    );
  }

  Future<void> _sendMessage(String rawText) async {
    final text = TextCleaner.cleanChat(rawText);
    if (text.isEmpty) return;

    final gemini = Provider.of<GeminiService>(context, listen: false);
    final history = Provider.of<ChatHistoryService>(context, listen: false);

    _phoneInputController.clear();
    await history.addMessageToCurrentSession('user', text);
    _scrollToBottom();

    final reply = await gemini.sendMessage(text);
    if (!mounted) return;
    if (reply != null &&
        !reply.startsWith('Error:') &&
        reply != 'Generation stopped') {
      await history.addMessageToCurrentSession('model', reply);
    }
    _scrollToBottom();
  }

  Future<void> _openWatchKeyboardInput() async {
    final l10n = _l10n(context);
    final layout = DeviceLayout.of(context, isRoundWatch: widget.isRound);
    final text = await SmartInputHelper.show(
      context,
      hint: l10n.chatPromptHint,
      isWatch: layout.isWatch,
    );
    if (text != null && text.isNotEmpty && mounted) {
      await _sendMessage(text);
    }
  }

  // ── Simple Mic Dictation (STT into text chat) ───────────

  Future<void> _startDictation() async {
    if (_isDictating) {
      await _finishDictation();
      return;
    }

    final l10n = _l10n(context);
    final micStatus = await Permission.microphone.request();
    if (!mounted) return;
    if (micStatus != PermissionStatus.granted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.micPermissionRequired)),
      );
      return;
    }

    bool sttAvailable = false;
    try {
      sttAvailable = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && _isDictating) {
            _finishDictation();
          }
        },
        onError: (_) {
          if (mounted && _isDictating) {
            _finishDictation();
          }
        },
      );
    } catch (_) {
      sttAvailable = false;
    }

    if (!mounted) return;

    if (!sttAvailable) {
      final nativeText = await _watchAssistant.startSystemVoiceInput(
        locale: l10n.speechLocale,
        prompt: l10n.listening,
      );
      if (nativeText != null && nativeText.trim().isNotEmpty && mounted) {
        await _sendMessage(nativeText);
      }
      return;
    }

    setState(() {
      _isDictating = true;
      _dictatedText = '';
      _dictationSeconds = 0;
      _dictationSoundLevel = 0.15;
    });

    _dictationTimer?.cancel();
    _dictationTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _dictationSeconds = t.tick);
    });

    await _speech.listen(
      localeId: l10n.speechLocale,
      listenOptions: stt.SpeechListenOptions(
        listenMode: stt.ListenMode.dictation,
        onDevice: false,
        partialResults: true,
      ),
      onSoundLevelChange: (level) {
        if (!mounted || !_isDictating) return;
        final norm = ((level + 2) / 12).clamp(0.05, 1.0);
        setState(() => _dictationSoundLevel = norm);
      },
      onResult: (result) {
        if (!mounted) return;
        setState(() {
          _dictatedText = TextCleaner.clean(result.recognizedWords);
        });
        if (result.finalResult && _isDictating) {
          _finishDictation();
        }
      },
    );
  }

  Future<void> _finishDictation() async {
    if (!_isDictating) return;
    _dictationTimer?.cancel();
    _dictationTimer = null;
    final captured = TextCleaner.clean(_dictatedText);
    setState(() {
      _isDictating = false;
      _dictatedText = '';
      _dictationSoundLevel = 0.0;
    });
    try {
      await _speech.stop();
    } catch (_) {}

    if (captured.isNotEmpty && mounted) {
      await _sendMessage(captured);
    }
  }

  Future<void> _cancelDictation() async {
    _dictationTimer?.cancel();
    _dictationTimer = null;
    setState(() {
      _isDictating = false;
      _dictatedText = '';
      _dictationSoundLevel = 0.0;
    });
    try {
      await _speech.cancel();
    } catch (_) {}
  }

  Future<void> _showMessageActions(
    ChatMessage message,
    bool isLastModelMessage,
  ) async {
    final l10n = _l10n(context);
    final theme = Theme.of(context);
    final settings = Provider.of<SettingsService>(context, listen: false);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                ActionChip(
                  avatar: AppIcon(
                    AppIconType.speaker,
                    size: 14,
                    color: theme.colorScheme.onSurface,
                  ),
                  label: Text(l10n.speak, style: const TextStyle(fontSize: 11)),
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    await _ttsService.setLanguageCode(settings.language);
                    await _ttsService.speak(message.content);
                  },
                ),
                ActionChip(
                  avatar: Icon(
                    Icons.copy_rounded,
                    size: 14,
                    color: theme.colorScheme.onSurface,
                  ),
                  label: Text(l10n.copy, style: const TextStyle(fontSize: 11)),
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: message.content),
                    );
                    if (!ctx.mounted) return;
                    Navigator.of(ctx).pop();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.copied)),
                    );
                  },
                ),
                if (isLastModelMessage)
                  ActionChip(
                    avatar: Icon(
                      Icons.refresh_rounded,
                      size: 14,
                      color: theme.colorScheme.onSurface,
                    ),
                    label: Text(
                      l10n.regenerate,
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      final gemini = Provider.of<GeminiService>(
                        context,
                        listen: false,
                      );
                      final history = Provider.of<ChatHistoryService>(
                        context,
                        listen: false,
                      );
                      final reply = await gemini.regenerateLastReply();
                      if (reply != null &&
                          !reply.startsWith('Error:') &&
                          reply != 'Generation stopped' &&
                          mounted) {
                        await history.addMessageToCurrentSession(
                          'model',
                          reply,
                        );
                      }
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showQuickModelPicker() async {
    final settings = Provider.of<SettingsService>(context, listen: false);
    final gemini = Provider.of<GeminiService>(context, listen: false);
    final theme = Theme.of(context);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: SettingsService.availableModels.map((m) {
                final id = m['id']!;
                final name = m['name']!;
                final selected = settings.model == id;
                return ListTile(
                  dense: true,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 16,
                    color: selected
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  title: Text(
                    name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  onTap: () {
                    settings.setModel(id);
                    gemini.updateModel(id);
                    Navigator.of(ctx).pop();
                  },
                );
              }).toList(),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final layout = DeviceLayout.of(context, isRoundWatch: widget.isRound);
    final isDark = theme.brightness == Brightness.dark;

    return Consumer2<GeminiService, SettingsService>(
      builder: (context, gemini, settings, _) {
        final l10n = AppLocalizer.fromCode(settings.language);
        if (gemini.chatHistory.length != _lastChatCount) {
          _lastChatCount = gemini.chatHistory.length;
          _scrollToBottom();
        }

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: theme.scaffoldBackgroundColor,
          resizeToAvoidBottomInset: layout.isPhone,
          endDrawerEnableOpenDragGesture: true,
          drawerEdgeDragWidth: layout.isWatch ? layout.width * 0.42 : 72,
          onEndDrawerChanged: (isOpened) {
            if (_isDrawerOpen != isOpened) {
              setState(() => _isDrawerOpen = isOpened);
            }
          },
          endDrawer: HistoryDrawer(
            isRoundWatch: widget.isRound,
            isRotaryActive: _isDrawerOpen,
            onSelectSession: _selectChatSession,
            onNewChat: _startNewChat,
            onOpenSettings: _openSettings,
          ),
          body: Stack(
            children: [
              // Monochrome background
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: WatchTheme.getGradientColors(
                        settings.backgroundTheme,
                        isDark,
                      ),
                    ),
                  ),
                ),
              ),

              SafeArea(
                child: Column(
                  children: [
                    _buildTopBar(theme, settings, layout),
                    Expanded(
                      child: _buildChatBody(
                        theme,
                        gemini,
                        settings,
                        l10n,
                        layout,
                      ),
                    ),
                    if (layout.isPhone)
                      _buildPhoneComposer(theme, gemini, l10n)
                    else
                      _buildWatchBottomDock(theme, gemini, layout),
                  ],
                ),
              ),

              // Subtle right-edge swipe pill for History Drawer
              Positioned(
                right: 2,
                top: 0,
                bottom: 0,
                child: Center(
                  child: GestureDetector(
                    onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
                    child: Container(
                      width: 3,
                      height: layout.isWatch ? 28 : 42,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.38,
                        ),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),

              if (_isDictating) _buildDictationOverlay(theme, l10n, layout),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTopBar(
    ThemeData theme,
    SettingsService settings,
    DeviceLayout layout,
  ) {
    final onSurface = theme.colorScheme.onSurface;

    if (layout.isRound) {
      // Round Wear OS guideline: single narrow centered pill inside top safe arc.
      return Padding(
        padding: EdgeInsets.only(top: layout.topArcPadding, bottom: 2),
        child: Center(
          child: InkWell(
            onTap: _showQuickModelPicker,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.colorScheme.outline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      settings.modelDisplayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 12,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        layout.horizontalPadding,
        layout.isWatch ? 6 : 10,
        layout.horizontalPadding,
        6,
      ),
      child: Row(
        children: [
          if (layout.isPhone) ...[
            Container(
              width: 28,
              height: 28,
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/icon/app_icon.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          InkWell(
            onTap: _showQuickModelPicker,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.colorScheme.outline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    settings.modelDisplayName,
                    style: TextStyle(
                      fontSize: layout.isWatch ? 10 : 12,
                      fontWeight: FontWeight.w600,
                      color: onSurface,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 13,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          _TopIconButton(
            onTap: _startNewChat,
            child: AppIcon(AppIconType.newChat, size: 14, color: onSurface),
          ),
          const SizedBox(width: 6),
          _TopIconButton(
            onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
            child: AppIcon(
              AppIconType.historyPanel,
              size: 14,
              color: onSurface,
            ),
          ),
          if (layout.isPhone) ...[
            const SizedBox(width: 6),
            _TopIconButton(
              onTap: _openSettings,
              child: AppIcon(AppIconType.settings, size: 14, color: onSurface),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChatBody(
    ThemeData theme,
    GeminiService gemini,
    SettingsService settings,
    AppLocalizer l10n,
    DeviceLayout layout,
  ) {
    final onSurface = theme.colorScheme.onSurface;
    final logoSize = layout.isPhone ? 74.0 : (layout.height < 210 ? 44.0 : 50.0);

    if (gemini.chatHistory.isEmpty && !gemini.isLoading) {
      return Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: layout.horizontalPadding),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Signature OleksandrAI OA logo
                GestureDetector(
                  onTap: _openVoiceLiveMode,
                  child: Container(
                    width: logoSize,
                    height: logoSize,
                    padding: EdgeInsets.all(logoSize * 0.16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: theme.colorScheme.outline.withValues(alpha: 0.45),
                        width: 1,
                      ),
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/icon/app_icon.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: layout.isPhone ? 12 : 5),
                Text(
                  'OleksandrAI',
                  style: TextStyle(
                    fontSize: layout.isPhone ? 18 : 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                    color: onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.tapToSpeak,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: layout.isPhone ? 13 : 9.5,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (layout.isPhone) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: l10n.quickPrompts.map((prompt) {
                      return InkWell(
                        onTap: () => _sendMessage(prompt),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainer,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: theme.colorScheme.outline),
                          ),
                          child: Text(
                            prompt,
                            style: TextStyle(fontSize: 12, color: onSurface),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return RotaryScrollWrapper(
      controller: _chatScrollController,
      enabled: !_isDrawerOpen,
      child: ListView.builder(
        controller: _chatScrollController,
        padding: EdgeInsets.fromLTRB(
          layout.horizontalPadding,
          layout.isRound ? 6 : 8,
          layout.horizontalPadding,
          layout.isRound ? 10 : 14,
        ),
        itemCount: gemini.chatHistory.length + (gemini.isLoading ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == gemini.chatHistory.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: theme.colorScheme.outline),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          l10n.thinkingForSeconds(gemini.thinkingSeconds),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: layout.isPhone ? 12 : 9.5,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final msg = gemini.chatHistory[index];
          final isUser = msg.role != 'model';
          final isLastModel =
              !isUser && index == gemini.chatHistory.length - 1;

          return Align(
            alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
            child: GestureDetector(
              onTap: isUser
                  ? null
                  : () => _showMessageActions(msg, isLastModel),
              onLongPress: () => _showMessageActions(msg, isLastModel),
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 3),
                padding: EdgeInsets.symmetric(
                  horizontal: layout.isPhone ? 14 : 10,
                  vertical: layout.isPhone ? 10 : 7,
                ),
                constraints: BoxConstraints(
                  maxWidth: layout.width * (layout.isPhone ? 0.78 : 0.78),
                ),
                decoration: BoxDecoration(
                  color: isUser
                      ? theme.colorScheme.primary
                      : theme.colorScheme.surface,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(14),
                    topRight: const Radius.circular(14),
                    bottomLeft: Radius.circular(isUser ? 14 : 4),
                    bottomRight: Radius.circular(isUser ? 4 : 14),
                  ),
                  border: isUser
                      ? null
                      : Border.all(
                          color: theme.colorScheme.outline,
                          width: 0.9,
                        ),
                ),
                child: Text(
                  msg.content,
                  style: TextStyle(
                    fontSize: layout.isPhone ? 14 : 11,
                    height: 1.32,
                    color: isUser
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildWatchBottomDock(
    ThemeData theme,
    GeminiService gemini,
    DeviceLayout layout,
  ) {
    final primary = theme.colorScheme.primary;
    final onPrimary = theme.colorScheme.onPrimary;
    final onSurface = theme.colorScheme.onSurface;
    final sideSize = layout.isRound ? 36.0 : 38.0;
    final micSize = layout.isRound ? 46.0 : 48.0;

    return Padding(
      padding: EdgeInsets.only(
        top: 4,
        bottom: layout.bottomArcPadding,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // 1. Live Voice Mode button (Orb)
          Material(
            color: theme.colorScheme.surfaceContainer,
            shape: CircleBorder(
              side: BorderSide(color: theme.colorScheme.outline),
            ),
            child: InkWell(
              onTap: _openVoiceLiveMode,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: sideSize,
                height: sideSize,
                child: Center(
                  child: AppIcon(
                    AppIconType.voiceOrb,
                    size: 17,
                    color: onSurface,
                    secondaryColor: onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          // 2. Simple Mic Dictation (solid white/black hero button)
          Material(
            color: primary,
            shape: const CircleBorder(),
            child: InkWell(
              onTap: _startDictation,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: micSize,
                height: micSize,
                child: Center(
                  child: AppIcon(
                    AppIconType.micWave,
                    size: 21,
                    color: onPrimary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          // 3. Keyboard or Stop button
          if (gemini.isLoading)
            Material(
              color: WatchTheme.dangerRed,
              shape: const CircleBorder(),
              child: InkWell(
                onTap: gemini.stopGeneration,
                customBorder: const CircleBorder(),
                child: SizedBox(
                  width: sideSize,
                  height: sideSize,
                  child: const Center(
                    child: AppIcon(
                      AppIconType.stop,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            )
          else
            Material(
              color: theme.colorScheme.surfaceContainer,
              shape: CircleBorder(
                side: BorderSide(color: theme.colorScheme.outline),
              ),
              child: InkWell(
                onTap: _openWatchKeyboardInput,
                customBorder: const CircleBorder(),
                child: SizedBox(
                  width: sideSize,
                  height: sideSize,
                  child: Center(
                    child: AppIcon(
                      AppIconType.keyboard,
                      size: 16,
                      color: onSurface,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPhoneComposer(
    ThemeData theme,
    GeminiService gemini,
    AppLocalizer l10n,
  ) {
    final primary = theme.colorScheme.primary;
    final onPrimary = theme.colorScheme.onPrimary;
    final onSurface = theme.colorScheme.onSurface;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        border: Border(top: BorderSide(color: theme.colorScheme.outline)),
      ),
      child: Row(
        children: [
          Material(
            color: theme.colorScheme.surfaceContainer,
            shape: CircleBorder(
              side: BorderSide(color: theme.colorScheme.outline),
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _openVoiceLiveMode,
              child: SizedBox(
                width: 42,
                height: 42,
                child: Center(
                  child: AppIcon(
                    AppIconType.voiceOrb,
                    size: 19,
                    color: onSurface,
                    secondaryColor: onSurface.withValues(alpha: 0.5),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _phoneInputController,
              textInputAction: TextInputAction.send,
              onSubmitted: _sendMessage,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                isDense: true,
                hintText: l10n.chatPromptHint,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                suffixIcon: IconButton(
                  onPressed: _startDictation,
                  icon: AppIcon(
                    AppIconType.micWave,
                    size: 18,
                    color: onSurface,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: gemini.isLoading ? WatchTheme.dangerRed : primary,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: gemini.isLoading
                  ? gemini.stopGeneration
                  : () => _sendMessage(_phoneInputController.text),
              child: SizedBox(
                width: 42,
                height: 42,
                child: Center(
                  child: AppIcon(
                    gemini.isLoading ? AppIconType.stop : AppIconType.send,
                    size: 17,
                    color: gemini.isLoading ? Colors.white : onPrimary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDictationOverlay(
    ThemeData theme,
    AppLocalizer l10n,
    DeviceLayout layout,
  ) {
    final m = (_dictationSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_dictationSeconds % 60).toString().padLeft(2, '0');

    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.92),
        padding: EdgeInsets.symmetric(horizontal: layout.horizontalPadding),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${l10n.dictate}  $m:$s',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: WatchTheme.dangerRed,
                ),
              ),
              const SizedBox(height: 6),
              VoiceOrb(
                state: VoiceOrbState.listening,
                level: _dictationSoundLevel,
                size: layout.isPhone ? 120 : 78,
                onTap: _finishDictation,
              ),
              const SizedBox(height: 6),
              Text(
                _dictatedText.isEmpty ? l10n.listening : _dictatedText,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: layout.isPhone ? 14 : 11,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: _cancelDictation,
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      side: const BorderSide(color: Color(0xFF404040)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: Text(
                      l10n.cancel,
                      style: const TextStyle(fontSize: 10, color: Colors.white),
                    ),
                  ),
                  FilledButton(
                    onPressed: _finishDictation,
                    style: FilledButton.styleFrom(
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: Text(
                      l10n.send,
                      style: const TextStyle(fontSize: 10),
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
}

class _TopIconButton extends StatelessWidget {
  const _TopIconButton({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainer,
      shape: CircleBorder(
        side: BorderSide(color: theme.colorScheme.outline),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 30,
          height: 30,
          child: Center(child: child),
        ),
      ),
    );
  }
}
