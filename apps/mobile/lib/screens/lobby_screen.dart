import 'package:flutter/material.dart';

import '../layout/breakpoints.dart';
import '../layout/responsive_page.dart';
import '../theme/app_tokens.dart';
import '../widgets/brand_mark.dart';
import '../widgets/ink_outline_button.dart';

/// Post-login lobby: AI path (planned) and manual My Pick-N-Go path.
class LobbyScreen extends StatelessWidget {
  const LobbyScreen({
    super.key,
    required this.t,
    required this.onAiPickNGo,
    required this.onMyPickNGo,
  });

  final String Function(String key) t;
  final VoidCallback onAiPickNGo;
  final VoidCallback onMyPickNGo;

  @override
  Widget build(BuildContext context) {
    final kind = AppBreakpoints.ofContext(context);
    final aiCard = _LobbyCard(
      title: t('lobbyAiPickNGo'),
      subtitle: t('lobbyAiPickNGoHint'),
      icon: Icons.auto_awesome,
      backgroundColor: AppTokens.emailButton,
      onPressed: onAiPickNGo,
    );
    final myCard = _LobbyCard(
      title: t('lobbyMyPickNGo'),
      subtitle: t('lobbyMyPickNGoHint'),
      icon: Icons.explore_outlined,
      backgroundColor: AppTokens.phoneButton,
      onPressed: onMyPickNGo,
      emphasized: true,
    );

    return ResponsivePage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: BrandMark(compact: true)),
          const SizedBox(height: AppTokens.spaceLg),
          Text(
            t('lobbySubtitle'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppTokens.ink,
                ),
          ),
          SizedBox(
            height: kind == AppLayoutKind.mobilePortrait
                ? AppTokens.spaceXl
                : AppTokens.spaceLg,
          ),
          // Top: AI · Bottom: My (stacked vertically on all layouts).
          aiCard,
          const SizedBox(height: AppTokens.spaceMd),
          myCard,
        ],
      ),
    );
  }
}

class _LobbyCard extends StatelessWidget {
  const _LobbyCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.backgroundColor,
    required this.onPressed,
    this.emphasized = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color backgroundColor;
  final VoidCallback onPressed;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        child: Container(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusLg),
            border: Border.all(
              color: AppTokens.ink,
              width: emphasized ? AppTokens.inkBorder + 0.5 : AppTokens.inkBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: backgroundColor,
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      border: Border.all(color: AppTokens.ink, width: 1.5),
                    ),
                    child: Icon(icon, color: AppTokens.ink),
                  ),
                  const SizedBox(width: AppTokens.spaceMd),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.spaceSm),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppTokens.muted,
                    ),
              ),
              const SizedBox(height: AppTokens.spaceMd),
              InkOutlineButton(
                label: title,
                backgroundColor: backgroundColor,
                icon: Icon(icon),
                onPressed: onPressed,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
