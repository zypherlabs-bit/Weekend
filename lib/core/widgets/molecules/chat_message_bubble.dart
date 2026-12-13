import 'package:flutter/material.dart';
import 'package:timeago/timeago.dart' as timeago;

import '../../../models/models.dart';
import '../atoms/weekend_avatar.dart';

/// Chat message bubble for incoming and outgoing messages.
class ChatMessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isOutgoing;
  final bool showTimestamp;
  final bool showAvatar;
  final String? senderName;
  final String? senderAvatarUrl;
  final VoidCallback? onLongPress;
  final VoidCallback? onRetry;
  final VoidCallback? onTranslate;

  const ChatMessageBubble({
    super.key,
    required this.message,
    required this.isOutgoing,
    this.showTimestamp = true,
    this.showAvatar = false,
    this.senderName,
    this.senderAvatarUrl,
    this.onLongPress,
    this.onRetry,
    this.onTranslate,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final avatar = (!isOutgoing && showAvatar)
        ? Padding(
            padding: const EdgeInsets.only(right: 8),
            child: WeekendAvatar(
              imageUrl: senderAvatarUrl,
              name: senderName,
              radius: 16,
            ),
          )
        : (isOutgoing && showAvatar)
            ? const SizedBox(width: 40)
            : const SizedBox.shrink();

    final nameWidget = (!isOutgoing && showAvatar && senderName != null)
        ? Padding(
            padding: const EdgeInsets.only(left: 12, bottom: 2),
            child: Text(
              senderName!,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        : const SizedBox.shrink();

    final bubble = Stack(
      children: [
        Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.7,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: isOutgoing
                ? scheme.primary
                : (scheme.brightness == Brightness.dark
                    ? scheme.surfaceContainerHigh
                    : scheme.surfaceContainerHighest),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(20),
              topRight: const Radius.circular(20),
              bottomLeft: Radius.circular(isOutgoing ? 20 : 4),
              bottomRight: Radius.circular(isOutgoing ? 4 : 20),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message.text,
                style: TextStyle(
                  color: isOutgoing ? scheme.onPrimary : scheme.onSurface,
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
              if (message.isTranslated && message.translatedText != null) ...[
                const SizedBox(height: 4),
                Text(
                  message.translatedText!,
                  style: TextStyle(
                    color: isOutgoing
                        ? scheme.onPrimary.withValues(alpha: 0.9)
                        : scheme.primary,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ],
              if (!isOutgoing &&
                  !message.isTranslated &&
                  message.translatedText == null &&
                  onTranslate != null) ...[
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: onTranslate,
                  child: Semantics(
                    button: true,
                    label: 'Translate this message',
                    child: Text(
                      'Translate',
                      style: TextStyle(
                        color: isOutgoing
                            ? scheme.onPrimary.withValues(alpha: 0.9)
                            : scheme.primary,
                        fontSize: 12,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
              ],
              if (message.riskFlags.isNotEmpty) ...[
                const SizedBox(height: 6),
                _buildRiskFlags(theme),
              ],
            ],
          ),
        ),
        if (isOutgoing && message.timestamp > 0)
          Positioned(
            bottom: -2,
            right: -4,
            child: _buildStatusIcon(theme),
          ),
      ],
    );

    final timestampWidget = showTimestamp
        ? Padding(
            padding: const EdgeInsets.only(top: 4, left: 12, right: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isOutgoing && message.timestamp > 0) ...[
                  _buildStatusIcon(theme),
                  const SizedBox(width: 4),
                ],
                Text(
                  _formatTime(message.timestamp),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                  ),
                ),
                if (isOutgoing && onRetry != null) ...[
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: onRetry,
                    child: Icon(
                      Icons.refresh_rounded,
                      size: 12,
                      color: scheme.error,
                    ),
                  ),
                ],
              ],
            ),
          )
        : const SizedBox.shrink();

    final messageColumn = Column(
      crossAxisAlignment: isOutgoing ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        nameWidget,
        bubble,
        timestampWidget,
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        mainAxisAlignment: isOutgoing ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          avatar,
          Flexible(child: messageColumn),
        ],
      ),
    );
  }

  Widget _buildRiskFlags(ThemeData theme) {
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: message.riskFlags.map((flag) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: theme.colorScheme.errorContainer,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            flag.replaceAll('_', ' '),
            style: TextStyle(
              color: theme.colorScheme.onErrorContainer,
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildStatusIcon(ThemeData theme) {
    if (message.timestamp == 0) return const SizedBox.shrink();

    return Icon(
      Icons.check_rounded,
      size: 12,
      color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
    );
  }

  String _formatTime(int timestamp) {
    if (timestamp == 0) return '';
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    return timeago.format(date, locale: 'en_short');
  }
}