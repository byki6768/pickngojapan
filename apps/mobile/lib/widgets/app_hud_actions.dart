import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'language_menu.dart';

/// Post-login AppBar trailing cluster:
/// [Ja↔En↔Ko cycle] [My page pill] [logout icon]
class AppHudActions extends StatelessWidget {
  const AppHudActions({
    super.key,
    required this.localeCode,
    required this.onLocaleSelected,
    required this.myPageLabel,
    required this.signOutTooltip,
    required this.onMyPage,
    required this.onSignOut,
    this.leading,
  });

  final String localeCode;
  final ValueChanged<String> onLocaleSelected;
  final String myPageLabel;
  final String signOutTooltip;
  final VoidCallback onMyPage;
  final VoidCallback onSignOut;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (leading != null) ...[
          leading!,
          const SizedBox(width: 4),
        ],
        LanguageMenu(
          localeCode: localeCode,
          onSelected: onLocaleSelected,
        ),
        const SizedBox(width: 4),
        _HudPillButton(
          label: myPageLabel,
          onPressed: onMyPage,
        ),
        IconButton(
          tooltip: signOutTooltip,
          onPressed: onSignOut,
          icon: const Icon(Icons.logout, size: 18),
          color: Colors.white,
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.all(6),
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

class _HudPillButton extends StatelessWidget {
  const _HudPillButton({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(AppTokens.radiusXl),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusXl),
            border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 1.2),
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1.1,
            ),
          ),
        ),
      ),
    );
  }
}
