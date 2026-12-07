import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import 'breakpoints.dart';

/// Centers content with layout-specific max width and padding.
class ResponsivePage extends StatelessWidget {
  const ResponsivePage({
    super.key,
    required this.child,
    this.scrollable = true,
    this.padding,
  });

  final Widget child;
  final bool scrollable;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final kind = AppBreakpoints.ofContext(context);
    final maxWidth = switch (kind) {
      AppLayoutKind.desktop => AppTokens.maxContentWidthDesktop,
      AppLayoutKind.mobileLandscape => AppTokens.maxContentWidthTablet,
      AppLayoutKind.mobilePortrait => double.infinity,
    };
    final resolvedPadding = padding ??
        switch (kind) {
          AppLayoutKind.desktop => const EdgeInsets.symmetric(
              horizontal: AppTokens.spaceXl,
              vertical: AppTokens.spaceLg,
            ),
          AppLayoutKind.mobileLandscape => const EdgeInsets.symmetric(
              horizontal: AppTokens.spaceLg,
              vertical: AppTokens.spaceMd,
            ),
          AppLayoutKind.mobilePortrait => const EdgeInsets.all(AppTokens.spaceMd),
        };

    final content = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: resolvedPadding, child: child),
      ),
    );

    if (!scrollable) return content;
    return SingleChildScrollView(child: content);
  }
}

/// Two-column body for desktop / landscape; stacked for portrait.
class ResponsiveSplit extends StatelessWidget {
  const ResponsiveSplit({
    super.key,
    required this.primary,
    required this.secondary,
    this.primaryFlex = 3,
    this.secondaryFlex = 2,
  });

  final Widget primary;
  final Widget secondary;
  final int primaryFlex;
  final int secondaryFlex;

  @override
  Widget build(BuildContext context) {
    final kind = AppBreakpoints.ofContext(context);
    if (kind == AppLayoutKind.mobilePortrait) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          primary,
          const SizedBox(height: AppTokens.spaceLg),
          secondary,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: primaryFlex, child: primary),
        const SizedBox(width: AppTokens.spaceLg),
        Expanded(flex: secondaryFlex, child: secondary),
      ],
    );
  }
}
