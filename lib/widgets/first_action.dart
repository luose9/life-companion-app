import 'package:flutter/material.dart';

/// Keep the first useful action reachable on small screens and at large text scales.
class FirstAction extends StatelessWidget {
  const FirstAction(this.icon, this.title, this.hint,
      {this.label, this.onTap, super.key});

  final IconData icon;
  final String title;
  final String hint;
  final String? label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 64),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.secondaryContainer,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(24), topRight: Radius.circular(24),
                  bottomLeft: Radius.circular(24), bottomRight: Radius.circular(8),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Icon(icon, size: 30, color: colors.onSecondaryContainer),
              ),
            ),
            const SizedBox(height: 18),
            Text(title, textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(hint, textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant, height: 1.6)),
            if (onTap != null) ...[
              const SizedBox(height: 18),
              FilledButton.tonalIcon(
                onPressed: onTap, icon: const Icon(Icons.arrow_forward_rounded),
                label: Text(label!),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
