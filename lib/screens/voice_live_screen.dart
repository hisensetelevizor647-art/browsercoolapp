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

  String _latestCaption(GeminiLiveService live) {
    if (live.pendingAiTranscript.trim().isNotEmpty) {
      return live.pendingAiTranscript.trim();
    }
    if (live.pendingUserTranscript.trim().isNotEmpty) {
      return live.pendingUserTranscript.trim();
    }
    if (live.transcripts.isNotEmpty) {
      return live.transcripts.last.text;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final layout = DeviceLayout.of(context, isRoundWatch: widget.isRound);
    final settings = Provider.of<SettingsService>(context);
    final l10n = AppLocalizer.fromCode(settings.language);

    return ChangeNotifierProvider.value(
      value: _liveService,
      child: Consumer<GeminiLiveService>(
        builder: (context, live, _) {
          final orbState = _mapOrbState(live.state);
          final orbSize = layout.isPhone
              ? 200.0
              : (layout.isRound ? (layout.height < 210 ? 72.0 : 88.0) : 104.0);
          final isError = live.state == LiveSessionState.error;
          final statusColor =
              isError ? WatchTheme.dangerRed : Colors.white;
          final caption = _latestCaption(live);

          return Scaffold(
            backgroundColor: Colors.black,
            body: SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  layout.horizontalPadding,
                  layout.topArcPadding,
                  layout.horizontalPadding,
                  layout.bottomArcPadding,
                ),
                child: Column(
                  children: [
                    // Centered top pill on round watches; split bar on phones
                    if (layout.isRound)
                      Center(
                        child: InkWell(
                          onTap: _showVoicePicker,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF141414),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFF2C2C2C),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: statusColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'LIVE · ${settings.liveVoice}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF141414),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFF2C2C2C),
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
                                const Text(
                                  'LIVE',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.2,
                                    color: Colors.white,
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
                                color: const Color(0xFF141414),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFF2C2C2C),
                                ),
                              ),
                              child: Text(
                                settings.liveVoice,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          if (layout.isPhone) ...[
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
                                color: const Color(0xFF9E9E9E),
                              ),
                            ),
                          ],
                        ],
                      ),

                    // Center 3D Monochrome Rotating Orb + Status
                    Expanded(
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
                          const SizedBox(height: 2),
                          Text(
                            _statusLabel(l10n, live.state),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: layout.isPhone ? 13 : 9.5,
                              fontWeight: FontWeight.w600,
                              color: statusColor.withValues(alpha: 0.9),
                            ),
                          ),
                          if (layout.isWatch && caption.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              caption,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 9,
                                color: Color(0xFF9E9E9E),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Full transcript card on phones only (keeps round watch uncluttered!)
                    if (layout.isPhone && _showTranscript) ...[
                      _buildTranscriptCard(theme, l10n, live, height: 150),
                      const SizedBox(height: 12),
                    ],

                    // Bottom controls: tight 3-button arc on round watch, 4 on phone
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _LiveActionCircle(
                          size: layout.isPhone ? 50 : 36,
                          color: WatchTheme.dangerRed,
                          filled: true,
                          onTap: () async {
                            await _liveService.disconnect();
                            if (context.mounted) {
                              Navigator.of(context).pop();
                            }
                          },
                          child: const Icon(
                            Icons.call_end_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: layout.isPhone ? 16 : 10),
                        _LiveActionCircle(
                          size: layout.isPhone ? 54 : 44,
                          color: live.isMicMuted
                              ? const Color(0xFF262626)
                              : Colors.white,
                          filled: true,
                          onTap: live.toggleMicMute,
                          child: AppIcon(
                            AppIconType.micWave,
                            size: layout.isPhone ? 20 : 18,
                            color: live.isMicMuted
                                ? WatchTheme.dangerRed
                                : Colors.black,
                          ),
                        ),
                        if (layout.isPhone) ...[
                          const SizedBox(width: 16),
                          _LiveActionCircle(
                            size: 50,
                            color: const Color(0xFF1A1A1A),
                            filled: false,
                            onTap: live.toggleSpeakerMute,
                            child: AppIcon(
                              AppIconType.speaker,
                              size: 18,
                              color: live.isSpeakerMuted
                                  ? WatchTheme.dangerRed
                                  : Colors.white,
                            ),
                          ),
                        ],
                        SizedBox(width: layout.isPhone ? 16 : 10),
                        _LiveActionCircle(
                          size: layout.isPhone ? 50 : 36,
                          color: const Color(0xFF1A1A1A),
                          filled: false,
                          onTap: () => _sendTextPrompt(layout.isWatch),
                          child: const AppIcon(
                            AppIconType.keyboard,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF111111),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF2C2C2C)),
      ),
      child: items.isEmpty
          ? Center(
              child: Text(
                l10n.subtitlesPlaceholder,
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF8E8E8E),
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
                    padding: const EdgeInsets.only(bottom: 5),
                    child: RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text:
                                '${item.isUser ? l10n.youLabel : l10n.aiLabel}: ',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: item.isUser
                                  ? Colors.white
                                  : const Color(0xFFBDBDBD),
                            ),
                          ),
                          TextSpan(
                            text: item.text,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFFE5E5E5),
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
    return Material(
      color: filled ? color : const Color(0xFF1A1A1A),
      shape: CircleBorder(
        side: filled
            ? BorderSide.none
            : const BorderSide(color: Color(0xFF2C2C2C)),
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
