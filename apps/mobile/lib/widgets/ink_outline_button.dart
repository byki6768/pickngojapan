import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Thick-ink bordered action button (aiAssistant login style).
class InkOutlineButton extends StatelessWidget {
  const InkOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.backgroundColor = Colors.white,
    this.foregroundColor = AppTokens.ink,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget? icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final disabled = !enabled || onPressed == null;
    return SizedBox(
      width: double.infinity,
      height: AppTokens.buttonMinHeight,
      child: Material(
        color: disabled ? backgroundColor.withValues(alpha: 0.55) : backgroundColor,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        child: InkWell(
          onTap: disabled ? null : onPressed,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              border: Border.all(color: AppTokens.ink, width: AppTokens.inkBorder),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  IconTheme(
                    data: IconThemeData(color: foregroundColor, size: 22),
                    child: icon!,
                  ),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: foregroundColor,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
