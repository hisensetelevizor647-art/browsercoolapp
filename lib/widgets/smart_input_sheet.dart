import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_localizer.dart';
import '../services/settings_service.dart';
import '../services/watch_assistant_service.dart';
import '../utils/device_layout.dart';
import 'app_icons.dart';

class SmartInputHelper {
  /// Opens Wear OS native RemoteInput when on a watch (if supported),
  /// otherwise opens a top-anchored modal input screen where the text field
  /// always remains visible above the keyboard.
  static Future<String?> show(
    BuildContext context, {
    required String hint,
    String initialText = '',
    bool isWatch = false,
  }) async {
    if (isWatch) {
      final remoteResult = await WatchAssistantService().openRemoteInput(
        hint: hint,
      );
      if (remoteResult != null) {
        if (remoteResult == '__CANCELLED__') return null;
        final trimmed = remoteResult.trim();
        return trimmed.isEmpty ? null : trimmed;
      }
    }

    if (!context.mounted) return null;
    return Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _TopAnchoredInputPage(
          hint: hint,
          initialText: initialText,
        ),
      ),
    );
  }
}

class _TopAnchoredInputPage extends StatefulWidget {
  const _TopAnchoredInputPage({
    required this.hint,
    required this.initialText,
  });

  final String hint;
  final String initialText;

  @override
  State<_TopAnchoredInputPage> createState() => _TopAnchoredInputPageState();
}

class _TopAnchoredInputPageState extends State<_TopAnchoredInputPage> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    Navigator.of(context).pop(text.isEmpty ? null : text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final layout = DeviceLayout.of(context);
    final settings = Provider.of<SettingsService>(context, listen: false);
    final l10n = AppLocalizer.fromCode(settings.language);
    final accent = theme.colorScheme.primary;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            layout.isWatch ? 16 : 16,
            layout.isWatch ? 12 : 14,
            layout.isWatch ? 16 : 16,
            10,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(null),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainer,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: theme.colorScheme.outline,
                        ),
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.85,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _submit,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppIcon(
                            AppIconType.send,
                            size: 14,
                            color: theme.colorScheme.onPrimary,
                          ),
                          if (!layout.isWatch) ...[
                            const SizedBox(width: 6),
                            Text(
                              l10n.send,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onPrimary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Always anchored at top, guaranteed visible above keyboard
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    maxLines: layout.isWatch ? 3 : 6,
                    minLines: 1,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _submit(),
                    style: TextStyle(
                      fontSize: layout.isWatch ? 13 : 15,
                      color: theme.colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      hintText: widget.hint,
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainer,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: accent),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
