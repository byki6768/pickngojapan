import 'package:flutter/material.dart';

import '../layout/responsive_page.dart';
import '../theme/app_tokens.dart';
import '../widgets/brand_mark.dart';
import '../widgets/ink_outline_button.dart';

/// Stub for the AI Pick-N-Go Tokyo path (screen planned later).
class AiPickPlaceholderScreen extends StatelessWidget {
  const AiPickPlaceholderScreen({
    super.key,
    required this.t,
    required this.onBackToLobby,
  });

  final String Function(String key) t;
  final VoidCallback onBackToLobby;

  @override
  Widget build(BuildContext context) {
    return ResponsivePage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: BrandMark(compact: true)),
          const SizedBox(height: AppTokens.spaceXl),
          Text(
            t('lobbyAiPickNGo'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: AppTokens.spaceMd),
          Text(
            t('aiPickComingSoon'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: AppTokens.muted,
                ),
          ),
          const SizedBox(height: AppTokens.spaceXl),
          InkOutlineButton(
            label: t('backToLobby'),
            backgroundColor: AppTokens.emailButton,
            icon: const Icon(Icons.arrow_back),
            onPressed: onBackToLobby,
          ),
        ],
      ),
    );
  }
}
