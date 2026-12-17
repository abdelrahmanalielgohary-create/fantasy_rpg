import 'package:flutter/material.dart';

/// A simple fade route that performs a cross-fade transition between two screens.
/// This is the route used by the game page to navigate to sub‑screens (skill tree, pets, etc.).
class FadeRoute<T> extends PageRoute<T> {
  FadeRoute({
    required this.builder,
    this.barrierDismissible = false,
    this.maintainState = true,
    this.fullscreenDialog = false,
  }) : super(
    barrierDismissible: barrierDismissible,
    maintainState: maintainState,
    fullscreenDialog: fullscreenDialog,
  );

  final WidgetBuilder builder;
  final bool barrierDismissible;
  final bool maintainState;
  final bool fullscreenDialog;

  @override
  Color? get barrierColor => const Color(0x80000000);

  @override
  String? get debugLabel => 'FadeRoute';

  @override
  bool get isDefaultAnimation => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 500);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation) {
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1.0, 0.0),
          end: Offset.zero,
        ).animate(secondaryAnimation),
        child: builder(context),
      ),
    );
  }
}
