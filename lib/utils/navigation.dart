import 'package:flutter/material.dart';

Future<T?> navigateWithTransition<T>(BuildContext context, Widget page) {
  return Navigator.of(context).push<T>(
    PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final tween = Tween(begin: const Offset(0, 0.1), end: Offset.zero);
        final fade = Tween(begin: 0.0, end: 1.0);
        return SlideTransition(
          position: animation.drive(
            tween.chain(CurveTween(curve: Curves.easeOut)),
          ),
          child: FadeTransition(opacity: animation.drive(fade), child: child),
        );
      },
    ),
  );
}
