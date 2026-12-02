import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../services/app_localizer.dart';
import '../services/chat_history_service.dart';
import '../services/gemini_live_service.dart';
import '../services/gemini_service.dart';
import '../services/settings_service.dart';
import '../theme/watch_theme.dart';
import '../utils/device_layout.dart';
import '../widgets/app_icons.dart';
import '../widgets/rotary_scroll_wrapper.dart';
import '../widgets/smart_input_sheet.dart';
import '../widgets/voice_orb.dart';

class VoiceLiveScreen extends StatefulWidget {
  const VoiceLiveScreen({super.key, this.isRound = false});

  final bool isRound;

  @override
  State<VoiceLiveScreen> createState() => _VoiceLiveScreenState();
}

class _VoiceLiveScreenState extends State<VoiceLiveScreen> {
  final GeminiLiveService _liveService = GeminiLiveService();
  final ScrollController _transcriptController = ScrollController();
  bool _showTranscript = true;

  @override
  void initState() {
    super.initState();
    _liveService.onTurnCommitted = _onTurnCommitted;
    _liveService.addListener(_onLiveChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startLiveSession();
    });
  }

  void _onLiveChanged() {
    if (!mounted) return;
    if (_showTranscript && _transcriptController.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_transcriptController.hasClients) return;
        _transcriptController.animateTo(
          _transcriptController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      });
    }
  }

  Future<void> _onTurnCommitted(String userText, String aiText) async {
    if (!mounted) return;
    final history = Provider.of<ChatHistoryService>(context, listen: false);
    if (history.currentSessionId == null) {
      final settings = Provider.of<SettingsService>(context, listen: false);
      final l10n = AppLocalizer.fromCode(settings.language);
      await history.createNewSession(title: l10n.voiceSessionTitle);
    }
    if (userText.isNotEmpty) {
      await history.addMessageToCurrentSession('user', userText);
    }
    if (aiText.isNotEmpty) {
      await history.addMessageToCurrentSession('model', aiText);
    }
  }

  Future<void> _startLiveSession() async {
    final settings = Provider.of<SettingsService>(context, listen: false);
    final gemini = Provider.of<GeminiService>(context, listen: false);
    final l10n = AppLocalizer.fromCode(settings.language);

    final micStatus = await Permission.microphone.request();
    if (!mounted) return;
    if (micStatus != PermissionStatus.granted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.micPermissionRequired)),
      );
      return;
    }

    await _liveService.connect(
      apiKey: gemini.effectiveGeminiApiKey,
      voiceName: settings.liveVoice,
      languageCode: settings.language,
    );
  }

  @override
  void dispose() {
    _liveService.removeListener(_onLiveChanged);
    _liveService.dispose();
    _transcriptController.dispose();
    super.dispose();
  }

  VoiceOrbState _mapOrbState(LiveSessionState s) {
    if (_liveService.isMicMuted && s == LiveSessionState.listening) {
      return VoiceOrbState.muted;
    }
    return switch (s) {
      LiveSessionState.connecting => VoiceOrbState.connecting,
      LiveSessionState.listening => VoiceOrbState.listening,
      LiveSessionState.thinking => VoiceOrbState.thinking,
      LiveSessionState.speaking => VoiceOrbState.speaking,
      LiveSessionState.error => VoiceOrbState.error,
      LiveSessionState.disconnected => VoiceOrbState.idle,
    };
  }

  String _statusLabel(AppLocalizer l10n, LiveSessionState s) {
    if (_liveService.isMicMuted && s == LiveSessionState.listening) {
      return l10n.muted;
    }
    return switch (s) {
      LiveSessionState.connecting => l10n.connecting,
      LiveSessionState.listening => l10n.listening,
      LiveSessionState.thinking => l10n.thinking,
      LiveSessionState.speaking => l10n.speaking,
      LiveSessionState.error =>
        _liveService.errorMessage.isNotEmpty
            ? _liveService.errorMessage
            : l10n.tapOrbToReconnect,
      LiveSessionState.disconnected => l10n.tapOrbToReconnect,
    };
  }

  Future<void> _showVoicePicker() async {
    final settings = Provider.of<SettingsService>(context, listen: false);
    final theme = Theme.of(context);
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: SettingsService.availableLiveVoices.map((voice) {
                final isSelected = settings.liveVoice == voice;
                return ChoiceChip(
                  label: Text(voice, style: const TextStyle(fontSize: 12)),
                  selected: isSelected,
                  onSelected: (_) => Navigator.of(ctx).pop(voice),
                );
              }).toList(),
            ),
          ),
        );
      },
    );

    if (selected != null && selected != settings.liveVoice && mounted) {
      await settings.setLiveVoice(selected);
      await _liveService.switchVoice(selected, settings.language);
    }
  }

  Future<void> _sendTextPrompt(bool isWatch) async {
    final settings = Provider.of<SettingsService>(context, listen: false);
    final l10n = AppLocalizer.fromCode(settings.language);
    final text = await SmartInputHelper.show(
      context,
      hint: l10n.chatPromptHint,
      isWatch: isWatch,
    );
    if (text != null && text.isNotEmpty && mounted) {
      await _liveService.sendText(text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final layout = DeviceLayout.of(context, isRoundWatch: widget.isRound);
    final settings = Provider.of<SettingsService>(context);
    final l10n = AppLocalizer.fromCode(settings.language);
    final isDark = theme.brightness == Brightness.dark;

    return ChangeNotifierProvider.value(
      value: _liveService,
      child: Consumer<GeminiLiveService>(
        builder: (context, live, _) {
          final orbState = _mapOrbState(live.state);
          final orbSize = layout.isPhone ? 210.0 : (layout.isRound ? 124.0 : 132.0);
          final statusColor = switch (live.state) {
            LiveSessionState.speaking => WatchTheme.emeraldAccent,
            LiveSessionState.listening =>
              live.isMicMuted ? theme.colorScheme.onSurfaceVariant : WatchTheme.cyanPrimary,
            LiveSessionState.thinking ||
            LiveSessionState.connecting =>
              WatchTheme.violetSecondary,
            LiveSessionState.error => WatchTheme.coralAccent,
            LiveSessionState.disconnected => theme.colorScheme.onSurfaceVariant,
          };

          return Scaffold(
            backgroundColor: Colors.black,
            body: Stack(
              children: [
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
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      layout.horizontalPadding,
                      layout.topPadding,
                      layout.horizontalPadding,
                      layout.bottomPadding,
                    ),
                    child: Column(
                      children: [
                        // Top Bar
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: statusColor.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: statusColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'LIVE',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.2,
                                      color: statusColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            InkWell(
                              onTap: _showVoicePicker,
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surfaceContainer,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: theme.colorScheme.outline,
                                  ),
                                ),
                                child: Text(
                                  settings.liveVoice,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                              ),
                            ),
                            if (!layout.isWatch) ...[
                              const SizedBox(width: 6),
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 30,
                                  minHeight: 30,
                                ),
                                onPressed: () => setState(
                                  () => _showTranscript = !_showTranscript,
                                ),
                                icon: Icon(
                                  _showTranscript
                                      ? Icons.subtitles_rounded
                                      : Icons.subtitles_off_rounded,
                                  size: 16,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),

                        // Center 3D Rotating Orb + Status
                        Expanded(
                          flex: layout.isPhone ? 5 : 4,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              VoiceOrb(
                                state: orbState,
                                level: live.activeLevel,
                                size: orbSize,
                                onTap: () {
                                  if (live.state == LiveSessionState.speaking) {
                                    live.interrupt();
                                  } else if (live.state ==
                                          LiveSessionState.error ||
                                      live.state ==
                                          LiveSessionState.disconnected) {
                                    _startLiveSession();
                                  }
                                },
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _statusLabel(l10n, live.state),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: layout.isPhone ? 13 : 10,
                                  fontWeight: FontWeight.w500,
                                  color: statusColor,
                                ),
                              ),
                              if (live.state == LiveSessionState.speaking)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    l10n.tapOrbToInterrupt,
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),

                        // Live Transcript Card
                        if (_showTranscript) ...[
                          _buildTranscriptCard(
                            theme,
                            l10n,
                            live,
                            height: layout.isPhone ? 150 : 66,
                          ),
                          const SizedBox(height: 8),
                        ],

                        // Bottom Controls
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _LiveActionCircle(
                              size: layout.isPhone ? 50 : 40,
                              color: WatchTheme.coralAccent,
                              filled: true,
                              onTap: () async {
                                await _liveService.disconnect();
                                if (context.mounted) {
                                  Navigator.of(context).pop();
                                }
                              },
                              child: const Icon(
                                Icons.call_end_rounded,
                                size: 20,
                                color: Colors.white,
                              ),
                            ),
                            _LiveActionCircle(
                              size: layout.isPhone ? 52 : 42,
                              color: live.isMicMuted
                                  ? WatchTheme.coralAccent
                                  : WatchTheme.cyanPrimary,
                              filled: !live.isMicMuted,
                              onTap: live.toggleMicMute,
                              child: AppIcon(
                                AppIconType.micWave,
                                size: 18,
                                color: live.isMicMuted
                                    ? WatchTheme.coralAccent
                                    : Colors.black,
                              ),
                            ),
                            _LiveActionCircle(
                              size: layout.isPhone ? 50 : 40,
                              color: live.isSpeakerMuted
                                  ? theme.colorScheme.onSurfaceVariant
                                  : theme.colorScheme.onSurface,
                              filled: false,
                              onTap: live.toggleSpeakerMute,
                              child: AppIcon(
                                AppIconType.speaker,
                                size: 17,
                                color: live.isSpeakerMuted
                                    ? WatchTheme.coralAccent
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                            _LiveActionCircle(
                              size: layout.isPhone ? 50 : 40,
                              color: theme.colorScheme.onSurface,
                              filled: false,
                              onTap: () => _sendTextPrompt(layout.isWatch),
                              child: AppIcon(
                                AppIconType.keyboard,
                                size: 17,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTranscriptCard(
    ThemeData theme,
    AppLocalizer l10n,
    GeminiLiveService live, {
    required double height,
  }) {
    final items = <LiveTranscriptItem>[
      ...live.transcripts,
      if (live.pendingUserTranscript.trim().isNotEmpty)
        LiveTranscriptItem(
          text: live.pendingUserTranscript.trim(),
          isUser: true,
          timestamp: DateTime.now(),
        ),
      if (live.pendingAiTranscript.trim().isNotEmpty)
        LiveTranscriptItem(
          text: live.pendingAiTranscript.trim(),
          isUser: false,
          timestamp: DateTime.now(),
        ),
    ];

    return Container(
      height: height,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: items.isEmpty
          ? Center(
              child: Text(
                l10n.subtitlesPlaceholder,
                style: TextStyle(
                  fontSize: 10,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : RotaryScrollWrapper(
              controller: _transcriptController,
              child: ListView.builder(
                controller: _transcriptController,
                padding: EdgeInsets.zero,
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text:
                                '${item.isUser ? l10n.youLabel : l10n.aiLabel}: ',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: item.isUser
                                  ? WatchTheme.cyanPrimary
                                  : WatchTheme.emeraldAccent,
                            ),
                          ),
                          TextSpan(
                            text: item.text,
                            style: TextStyle(
                              fontSize: 10,
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.9,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

class _LiveActionCircle extends StatelessWidget {
  const _LiveActionCircle({
    required this.size,
    required this.color,
    required this.filled,
    required this.onTap,
    required this.child,
  });

  final double size;
  final Color color;
  final bool filled;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: filled ? color : theme.colorScheme.surfaceContainer,
      shape: CircleBorder(
        side: filled
            ? BorderSide.none
            : BorderSide(color: theme.colorScheme.outline),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Center(child: child),
        ),
      ),
    );
  }
}
