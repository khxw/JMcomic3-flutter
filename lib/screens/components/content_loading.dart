import 'package:flutter/material.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

class ContentLoading extends StatelessWidget {
  final String? label;

  const ContentLoading({Key? key, this.label}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.hourglass_bottom_rounded,
                size: 22,
                color: theme.colorScheme.secondary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              label ?? context.l10n.loading,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
