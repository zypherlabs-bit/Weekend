import 'package:flutter/material.dart';

import '../../../core/theme/app_radii.dart';

/// Keyboard-aware chat composer with text input, send button, and attachment options.
class ChatComposer extends StatefulWidget {
  final TextEditingController? controller;
  final VoidCallback? onSend;
  final VoidCallback? onAttach;
  final VoidCallback? onVoice;
  final bool sending;
  final bool enabled;
  final String? hintText;
  final int maxLength;
  final FocusNode? focusNode;

  const ChatComposer({
    super.key,
    this.controller,
    this.onSend,
    this.onAttach,
    this.onVoice,
    this.sending = false,
    this.enabled = true,
    this.hintText = 'Message',
    this.maxLength = 2000,
    this.focusNode,
  });

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? TextEditingController();
    _focusNode = widget.focusNode ?? FocusNode();
    _hasText = _controller.text.isNotEmpty;
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    if (widget.controller == null) {
      _controller.dispose();
    }
    if (widget.focusNode == null) {
      _focusNode.dispose();
    }
    super.dispose();
  }

  void _onTextChanged() {
    final hasText = _controller.text.trim().isNotEmpty;
    if (hasText != _hasText) {
      setState(() => _hasText = hasText);
    }
  }

  void _handleSend() {
    if (!widget.enabled) return;
    final text = _controller.text.trim();
    if (text.isEmpty || widget.sending) return;
    widget.onSend?.call();
    _controller.clear();
    setState(() => _hasText = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.3),
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // Attach button
            if (widget.onAttach != null)
              IconButton(
                icon: Icon(Icons.add_rounded, color: scheme.onSurfaceVariant),
                onPressed: widget.sending ? null : widget.onAttach,
                tooltip: 'Attach',
                splashRadius: 24,
              ),

            // Text field
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 150),
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  enabled: widget.enabled,
                  maxLines: null,
                  maxLength: widget.maxLength,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.newline,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurface,
                  ),
                  decoration: InputDecoration(
                    hintText: widget.hintText,
                    hintStyle: TextStyle(
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    counterText: '',
                    filled: true,
                    fillColor: scheme.surfaceContainerHighest.withValues(
                      alpha: 0.5,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: WeekendRadius.mdRadius,
                      borderSide: BorderSide(color: scheme.primary, width: 1.5),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: WeekendRadius.mdRadius,
                      borderSide: BorderSide(
                        color: scheme.outlineVariant.withValues(alpha: 0.3),
                      ),
                    ),
                  ),
                  onSubmitted: (_) => _handleSend(),
                ),
              ),
            ),

            const SizedBox(width: 8),

            // Send / Voice button
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: _hasText && !widget.sending
                  ? _SendButton(
                      key: const ValueKey('send'),
                      onPressed: _handleSend,
                      color: scheme.primary,
                    )
                  : widget.onVoice != null
                  ? _VoiceButton(
                      key: const ValueKey('voice'),
                      onPressed: widget.sending ? null : widget.onVoice,
                      color: scheme.onSurfaceVariant,
                    )
                  : _SendButton(
                      key: const ValueKey('send_disabled'),
                      onPressed: null,
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Color color;

  const _SendButton({super.key, required this.onPressed, required this.color});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onPressed,
        child: Ink(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: onPressed != null ? color : color.withValues(alpha: 0.3),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.send_rounded,
            color: onPressed != null
                ? Colors.white
                : Colors.white.withValues(alpha: 0.6),
            size: 22,
          ),
        ),
      ),
    );
  }
}

class _VoiceButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Color color;

  const _VoiceButton({super.key, required this.onPressed, required this.color});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onPressed,
        child: Ink(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            shape: BoxShape.circle,
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Icon(
            Icons.mic_rounded,
            color: onPressed != null ? color : color.withValues(alpha: 0.4),
            size: 22,
          ),
        ),
      ),
    );
  }
}
