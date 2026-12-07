import 'package:flutter/material.dart';

import 'locale_toggle.dart';

/// Back-compat wrapper: compact Ja/En/Ko HUD toggle.
class LanguageMenu extends StatelessWidget {
  const LanguageMenu({
    super.key,
    required this.localeCode,
    required this.onSelected,
    this.onPrimary = true,
  });

  final String localeCode;
  final ValueChanged<String> onSelected;
  final bool onPrimary;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: LocaleToggle(
        localeCode: localeCode,
        onSelected: onSelected,
        style: LocaleToggleStyle.compact,
        onPrimary: onPrimary,
      ),
    );
  }
}
