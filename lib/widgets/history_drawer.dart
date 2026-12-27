import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_localizer.dart';
import '../services/chat_history_service.dart';
import '../services/settings_service.dart';
import '../utils/device_layout.dart';
import 'app_icons.dart';
import 'rotary_scroll_wrapper.dart';
import 'smart_input_sheet.dart';

class HistoryDrawer extends StatefulWidget {
  const HistoryDrawer({
    super.key,
    required this.onSelectSession,
    required this.onNewChat,
    required this.onOpenSettings,
    required this.isRotaryActive,
    this.isRoundWatch = false,
  });

  final ValueChanged<ChatSession> onSelectSession;
  final VoidCallback onNewChat;
  final VoidCallback onOpenSettings;
  final bool isRotaryActive;
  final bool isRoundWatch;

  @override
  State<HistoryDrawer> createState() => _HistoryDrawerState();
}

class _HistoryDrawerState extends State<HistoryDrawer> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openWatchSearch(String hint) async {
    final res = await SmartInputHelper.show(
      context,
      hint: hint,
      initialText: _query,
      isWatch: true,
    );
    if (!mounted || res == null) return;
    setState(() {
      _query = res;
      _searchController.text = res;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final layout = DeviceLayout.of(context, isRoundWatch: widget.isRoundWatch);
    final onSurface = theme.colorScheme.onSurface;
    final primary = theme.colorScheme.primary;
    final onPrimary = theme.colorScheme.onPrimary;
    final drawerWidth = layout.isPhone
        ? 304.0
        : math.min(layout.width * 0.88, 280.0);

    return Drawer(
      width: drawerWidth,
      backgroundColor: theme.brightness == Brightness.dark
          ? const Color(0xFF080808)
          : theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(left: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Consumer2<ChatHistoryService, SettingsService>(
          builder: (context, history, settings, _) {
            final l10n = AppLocalizer.fromCode(settings.language);
            final sessions = history.filterSessions(_query);

            return Padding(
              padding: EdgeInsets.fromLTRB(
                layout.isWatch ? layout.width * 0.07 : 14,
                layout.isRound ? layout.height * 0.11 : 12,
                layout.isWatch ? layout.width * 0.07 : 14,
                layout.isRound ? layout.height * 0.10 : 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  if (layout.isRound) ...[
                    Center(
                      child: Text(
                        l10n.chats,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: InkWell(
                        onTap: widget.onNewChat,
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: primary,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppIcon(
                                AppIconType.newChat,
                                size: 11,
                                color: onPrimary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                l10n.newChat,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: onPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ] else
                    Row(
                      children: [
                        AppIcon(
                          AppIconType.historyPanel,
                          size: 16,
                          color: onSurface,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.chats,
                            style: TextStyle(
                              fontSize: layout.isWatch ? 13 : 16,
                              fontWeight: FontWeight.w700,
                              color: onSurface,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: widget.onNewChat,
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: primary,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppIcon(
                                  AppIconType.newChat,
                                  size: 11,
                                  color: onPrimary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  l10n.newChat,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: onPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  // Search bar
                  if (layout.isWatch)
                    InkWell(
                      onTap: () => _openWatchSearch(l10n.searchHistory),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: theme.colorScheme.outline),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.search_rounded,
                              size: 13,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                _query.isEmpty ? l10n.searchHistory : _query,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: _query.isEmpty
                                      ? theme.colorScheme.onSurfaceVariant
                                      : onSurface,
                                ),
                              ),
                            ),
                            if (_query.isNotEmpty)
                              GestureDetector(
                                onTap: () => setState(() => _query = ''),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 13,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                    )
                  else
                    TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _query = v),
                      style: const TextStyle(fontSize: 13),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: l10n.searchHistory,
                        prefixIcon: const Icon(Icons.search_rounded, size: 18),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 16),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  // Chat list
                  Expanded(
                    child: sessions.isEmpty
                        ? Center(
                            child: Text(
                              l10n.noHistory,
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        : RotaryScrollWrapper(
                            controller: _scrollController,
                            enabled: widget.isRotaryActive,
                            child: ListView.builder(
                              controller: _scrollController,
                              padding: EdgeInsets.zero,
                              itemCount: sessions.length,
                              itemBuilder: (context, index) {
                                final session = sessions[index];
                                final isActive =
                                    session.id == history.currentSessionId;
                                final lastMsg = session.messages.isNotEmpty
                                    ? (session.messages.last['content'] ?? '')
                                    : '';

                                return Dismissible(
                                  key: ValueKey('drawer_chat_${session.id}'),
                                  direction: DismissDirection.endToStart,
                                  onDismissed: (_) =>
                                      history.deleteSession(session.id),
                                  background: Container(
                                    margin: const EdgeInsets.only(bottom: 6),
                                    alignment: Alignment.centerRight,
                                    padding: const EdgeInsets.only(right: 12),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.error.withValues(
                                        alpha: 0.28,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(
                                      Icons.delete_outline_rounded,
                                      size: 16,
                                      color: theme.colorScheme.error,
                                    ),
                                  ),
                                  child: InkWell(
                                    onTap: () =>
                                        widget.onSelectSession(session),
                                    borderRadius: BorderRadius.circular(14),
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 5),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isActive
                                            ? primary.withValues(alpha: 0.14)
                                            : theme
                                                .colorScheme
                                                .surfaceContainer,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: isActive
                                              ? primary.withValues(alpha: 0.72)
                                              : theme.colorScheme.outline,
                                          width: isActive ? 1.1 : 0.8,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 3,
                                            height: 22,
                                            decoration: BoxDecoration(
                                              color: isActive
                                                  ? primary
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(3),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  session.title,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: layout.isWatch
                                                        ? 10.5
                                                        : 13,
                                                    fontWeight: isActive
                                                        ? FontWeight.w700
                                                        : FontWeight.w500,
                                                    color: onSurface,
                                                  ),
                                                ),
                                                if (lastMsg.isNotEmpty) ...[
                                                  const SizedBox(height: 1),
                                                  Text(
                                                    lastMsg.replaceAll(
                                                      '\n',
                                                      ' ',
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 9.5,
                                                      color: theme
                                                          .colorScheme
                                                          .onSurfaceVariant,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(
                                              minWidth: 24,
                                              minHeight: 24,
                                            ),
                                            onPressed: () => history
                                                .deleteSession(session.id),
                                            icon: Icon(
                                              Icons.delete_outline_rounded,
                                              size: 14,
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                  ),
                  const SizedBox(height: 6),
                  // Footer: centered Settings button
                  Center(
                    child: OutlinedButton.icon(
                      onPressed: widget.onOpenSettings,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        side: BorderSide(color: theme.colorScheme.outline),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                      icon: AppIcon(
                        AppIconType.settings,
                        size: 13,
                        color: onSurface,
                      ),
                      label: Text(
                        l10n.settings,
                        style: TextStyle(fontSize: 10.5, color: onSurface),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
