import 'package:flutter/material.dart';

import 'brand_mark.dart';

/// Top-left brand mark that returns to the post-login lobby.
class LobbyHomeButton extends StatelessWidget {
  const LobbyHomeButton({
    super.key,
    required this.onPressed,
    this.tooltip,
    this.size = 28,
  });

  final VoidCallback onPressed;
  final String? tooltip;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: BoxConstraints.tightFor(width: size + 12, height: size + 12),
      onPressed: onPressed,
      icon: BrandMark(size: size, showWordmark: false),
    );
  }
}

/// Root callback for nested screens (route planner, my page, …).
class LobbyNavigationScope extends InheritedWidget {
  const LobbyNavigationScope({
    super.key,
    required this.goToLobby,
    required super.child,
  });

  final VoidCallback goToLobby;

  static LobbyNavigationScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<LobbyNavigationScope>();
  }

  static void goHome(BuildContext context) {
    final scope = maybeOf(context);
    if (scope != null) {
      scope.goToLobby();
      return;
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  bool updateShouldNotify(LobbyNavigationScope oldWidget) =>
      goToLobby != oldWidget.goToLobby;
}
