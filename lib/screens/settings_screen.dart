import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_localizer.dart';
import '../services/gemini_service.dart';
import '../services/settings_service.dart';
import '../services/watch_assistant_service.dart';
import '../theme/watch_theme.dart';
import '../utils/device_layout.dart';
import '../widgets/app_icons.dart';
import '../widgets/rotary_scroll_wrapper.dart';
import '../widgets/smart_input_sheet.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.isRound = false});

  final bool isRound;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final ScrollController _scrollController = ScrollController();
  final WatchAssistantService _assistantBridge = WatchAssistantService();
  bool _isWatchHardware = false;

  @override
  void initState() {
    super.initState();
    _assistantBridge.isWatchDevice().then((value) {
      if (mounted) {
        setState(() => _isWatchHardware = value);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final layout = DeviceLayout.of(context, isRoundWatch: widget.isRound);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Consumer<SettingsService>(
        builder: (context, settings, _) {
          final l10n = AppLocalizer.fromCode(settings.language);

          return Stack(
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
                child: RotaryScrollWrapper(
                  controller: _scrollController,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    padding: EdgeInsets.fromLTRB(
                      layout.horizontalPadding,
                      layout.listTopPadding,
                      layout.horizontalPadding,
                      layout.listBottomPadding,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Centered header on round watch
                        Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppIcon(
                                AppIconType.settings,
                                size: 15,
                                color: theme.colorScheme.onSurface,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                l10n.settings,
                                style: TextStyle(
                                  fontSize: layout.isWatch ? 13 : 17,
                                  fontWeight: FontWeight.w700,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        // OpenRouter AI Models (4.0 Ultra / Pro / Fast)
                        _SectionCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _SectionLabel(label: l10n.aiModel),
                              const SizedBox(height: 8),
                              ...SettingsService.availableModels.map((m) {
                                final id = m['id']!;
                                final name = m['name']!;
                                final selected = settings.model == id;
                                return _SelectRow(
                                  label: name,
                                  selected: selected,
                                  onTap: () {
                                    settings.setModel(id);
                                    Provider.of<GeminiService>(
                                      context,
                                      listen: false,
                                    ).updateModel(id);
                                  },
                                );
                              }),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Live Voice Selector (Google Live API)
                        _SectionCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _SectionLabel(label: l10n.liveVoiceSelector),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: SettingsService.availableLiveVoices
                                    .map((voice) {
                                  return _ChoicePill(
                                    label: voice,
                                    selected: settings.liveVoice == voice,
                                    onTap: () => settings.setLiveVoice(voice),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Language
                        _SectionCard(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.language,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final code in ['uk', 'en', 'sk'])
                                    Padding(
                                      padding: const EdgeInsets.only(left: 4),
                                      child: _ChoicePill(
                                        label: code.toUpperCase(),
                                        selected: settings.language == code,
                                        onTap: () {
                                          settings.setLanguage(code);
                                          Provider.of<GeminiService>(
                                            context,
                                            listen: false,
                                          ).updateLanguage(code);
                                        },
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Dark Mode (Black & White AMOLED)
                        _SectionCard(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.darkMode,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              Switch(
                                value: settings.themeMode == ThemeMode.dark,
                                onChanged: (val) {
                                  settings.setThemeMode(
                                    val ? ThemeMode.dark : ThemeMode.light,
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Optional Custom Google Key (for Live Voice Mode only)
                        _SectionCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _SectionLabel(label: l10n.apiKeyLabel),
                              const SizedBox(height: 4),
                              Text(
                                settings.customGeminiApiKey.isEmpty
                                    ? l10n.apiKeyDefault
                                    : '••••${settings.customGeminiApiKey.length > 4 ? settings.customGeminiApiKey.substring(settings.customGeminiApiKey.length - 4) : settings.customGeminiApiKey}',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () async {
                                        final key = await SmartInputHelper.show(
                                          context,
                                          hint: l10n.apiKeyLabel,
                                          initialText:
                                              settings.customGeminiApiKey,
                                          isWatch: layout.isWatch,
                                        );
                                        if (key == null || !context.mounted) {
                                          return;
                                        }
                                        await settings
                                            .setCustomGeminiApiKey(key);
                                        if (!context.mounted) return;
                                        Provider.of<GeminiService>(
                                          context,
                                          listen: false,
                                        ).updateCustomApiKey(key);
                                      },
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 6,
                                        ),
                                        side: BorderSide(
                                          color: theme.colorScheme.outline,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                      ),
                                      child: Text(
                                        l10n.open,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (settings.customGeminiApiKey.isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    TextButton(
                                      onPressed: () async {
                                        await settings
                                            .setCustomGeminiApiKey('');
                                        if (!context.mounted) return;
                                        Provider.of<GeminiService>(
                                          context,
                                          listen: false,
                                        ).updateCustomApiKey('');
                                      },
                                      child: Text(
                                        l10n.clear,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: theme.colorScheme.error,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),

                        // Default watch assistant
                        if (_isWatchHardware || layout.isWatch) ...[
                          const SizedBox(height: 8),
                          _SectionCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _SectionLabel(label: l10n.setDefaultAssistant),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    onPressed: () async {
                                      final opened = await _assistantBridge
                                          .openAssistantSettings();
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            opened
                                                ? l10n.assistantSettingsOpened
                                                : l10n
                                                    .assistantSettingsUnavailable,
                                          ),
                                        ),
                                      );
                                    },
                                    child: Text(
                                      l10n.open,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Center(
                          child: TextButton.icon(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: Icon(
                              Icons.arrow_back_rounded,
                              size: 14,
                              color: theme.colorScheme.onSurface,
                            ),
                            label: Text(
                              l10n.back,
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: child,
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _SelectRow extends StatelessWidget {
  const _SelectRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 5),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? primary.withValues(alpha: 0.14)
              : theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? primary : theme.colorScheme.outline,
            width: selected ? 1.1 : 0.8,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              size: 15,
              color: selected ? primary : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final onPrimary = theme.colorScheme.onPrimary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? primary : theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? primary : theme.colorScheme.outline,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? onPrimary : theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}
