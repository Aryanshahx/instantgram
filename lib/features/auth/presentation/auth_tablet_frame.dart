import 'package:flutter/material.dart';

/// Keeps real authentication forms readable on tablets without changing phone
/// layouts or inventing a separate login flow. Scrollable forms still resize
/// when the keyboard appears.
class AuthTabletFrame extends StatelessWidget {
  const AuthTabletFrame({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (size.shortestSide < 600) return child;
    return Center(child: SizedBox(
      key: const ValueKey('auth-tablet-frame'),
      width: 560,
      height: double.infinity,
      child: child,
    ));
  }
}
