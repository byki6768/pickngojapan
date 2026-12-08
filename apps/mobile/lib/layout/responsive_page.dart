import 'package:flutter/gestures.dart';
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

    if (!scrollable) {
      // Explicit width/height from the viewport so nested Expanded (maps)
      // never collapse to a few pixels under Align/loose constraints.
      return LayoutBuilder(
        builder: (context, constraints) {
          final pad = resolvedPadding.resolve(Directionality.of(context));
          final width = maxWidth.isFinite
              ? maxWidth.clamp(0.0, constraints.maxWidth)
              : constraints.maxWidth;
          final height =
              (constraints.maxHeight - pad.vertical).clamp(0.0, double.infinity);
          return Padding(
            padding: pad,
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: width,
                height: height,
                child: child,
              ),
            ),
          );
        },
      );
    }

    // Do not wrap scroll children in Expand-seeking Align — on unbounded
    // height that breaks scroll extent on Flutter web.
    return ScrollConfiguration(
      behavior: const _AppScrollBehavior(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Scrollbar(
            thumbVisibility: true,
            child: SingleChildScrollView(
              // Avoid primary:true — nested FlutterMap broke PrimaryScrollController
              // metrics and left a huge blank gap above itinerary content on mobile web.
              primary: false,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: resolvedPadding,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      maxWidth.isFinite ? maxWidth : constraints.maxWidth,
                  minWidth: 0,
                ),
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Mouse / trackpad wheel scrolling for Flutter web & desktop.
class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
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
