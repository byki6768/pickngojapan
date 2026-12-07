import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

enum LocaleToggleStyle { full, compact }

/// Language control.
/// - [LocaleToggleStyle.full]: three pills (login / settings).
/// - [LocaleToggleStyle.compact]: single cycling pill Ja → En → Ko (HUD).
class LocaleToggle extends StatelessWidget {
  const LocaleToggle({
    super.key,
    required this.localeCode,
    required this.onSelected,
    this.style = LocaleToggleStyle.full,
    this.onPrimary = false,
  });

  final String localeCode;
  final ValueChanged<String> onSelected;
  final LocaleToggleStyle style;
  final bool onPrimary;

  static const _order = <String>['ja', 'en', 'ko'];
  static const _items = <(String code, String full, String compact)>[
    ('ja', '日本語', 'Ja'),
    ('en', 'English', 'En'),
    ('ko', '한국어', 'Ko'),
  ];

  String get _normalized =>
      _order.contains(localeCode) ? localeCode : 'ja';

  String get _nextCode {
    final index = _order.indexOf(_normalized);
    return _order[(index + 1) % _order.length];
  }

  /// HUD label is always the *destination* locale:
  /// Japanese UI → En, English UI → Ko, Korean UI → Ja.
  String get _nextCompactLabel {
    switch (_normalized) {
      case 'ja':
        return 'En';
      case 'en':
        return 'Ko';
      case 'ko':
        return 'Ja';
      default:
        return 'En';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (style == LocaleToggleStyle.compact) {
      return _CyclePill(
        label: _nextCompactLabel,
        onPrimary: onPrimary,
        onTap: () => onSelected(_nextCode),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final item in _items)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: _SelectPill(
              label: item.$2,
              selected: localeCode == item.$1,
              onPrimary: onPrimary,
              onTap: () => onSelected(item.$1),
            ),
          ),
      ],
    );
  }
}

class _CyclePill extends StatelessWidget {
  const _CyclePill({
    required this.label,
    required this.onTap,
    required this.onPrimary,
  });

  final String label;
  final VoidCallback onTap;
  final bool onPrimary;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTokens.langSelected,
      borderRadius: BorderRadius.circular(AppTokens.radiusXl),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusXl),
            border: Border.all(color: AppTokens.ink, width: 1.4),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              height: 1.1,
              color: onPrimary ? AppTokens.ink : AppTokens.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectPill extends StatelessWidget {
  const _SelectPill({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.onPrimary,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool onPrimary;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? AppTokens.langSelected
        : (onPrimary ? Colors.white.withValues(alpha: 0.12) : Colors.white);
    final fg = onPrimary && !selected ? Colors.white : AppTokens.ink;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AppTokens.radiusXl),
      child: InkWell(
        onTap: selected ? null : onTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusXl),
            border: Border.all(
              color: onPrimary && !selected
                  ? Colors.white.withValues(alpha: 0.55)
                  : AppTokens.ink,
              width: selected ? 1.6 : 1.2,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.1,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}
