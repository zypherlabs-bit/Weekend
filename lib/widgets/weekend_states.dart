import 'package:flutter/material.dart';
import 'weekend_design_system.dart';

/// Centred loading indicator with an optional visible label, shared by
/// every screen that loads asynchronously (F-004/F-008). Replaces the bare
/// `Center(child: CircularProgressIndicator())` that was copy-pasted with
/// inconsistent semantics across screens.
class WeekendLoadingState extends StatelessWidget {
  final String? message;

  const WeekendLoadingState({super.key, this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(WeekendTokens.spacingXxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(semanticsLabel: message ?? 'Loading'),
            if (message != null) ...[
              const SizedBox(height: WeekendTokens.spacingMd),
              Text(
                message!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Inline error banner with retry, shared by Discover/Matches/Plans/Chat.
class WeekendErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const WeekendErrorState({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(WeekendTokens.spacingXxl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 40,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: WeekendTokens.spacingMd),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: WeekendTokens.spacingLg),
            OutlinedButton(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.primary,
                side: BorderSide(color: theme.colorScheme.primary),
              ),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
