import 'package:flutter/material.dart';

class LanguageMenu extends StatelessWidget {
  const LanguageMenu({
    super.key,
    required this.localeCode,
    required this.tooltip,
    required this.onSelected,
  });

  final String localeCode;
  final String tooltip;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: tooltip,
      initialValue: localeCode,
      onSelected: onSelected,
      itemBuilder: (context) => const [
        PopupMenuItem(value: 'ja', child: Text('日本語')),
        PopupMenuItem(value: 'en', child: Text('English')),
        PopupMenuItem(value: 'ko', child: Text('한국어')),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Center(child: Text(localeCode.toUpperCase())),
      ),
    );
  }
}
