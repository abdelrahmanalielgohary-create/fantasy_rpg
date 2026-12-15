import 'package:flutter/material.dart';

/// Fade route used for every Flutter screen change in the app.
///
/// Flame's `RouterComponent` does not expose a `transitionBuilder` in 1.38
/// (routes animate themselves with effects), so the app keeps its whole UI in
/// Flutter screens and mirrors the same fade curve here. One curve, one
/// duration constant, consistent feel everywhere.
Route<T> fadeRoute<T>(WidgetBuilder builder) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.985, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}
