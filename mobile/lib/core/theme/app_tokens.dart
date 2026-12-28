import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Shared spacing scale on a 4px base grid.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

/// Consistent corner radii used across cards, inputs, and sheets.
abstract final class AppRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
}

/// Returns the bottom inset occupied by system chrome (gesture pill or Android
/// 3-button virtual navigation bar), ignoring the soft keyboard.
double systemBottomNavInset(BuildContext context) {
  final mq = MediaQuery.of(context);
  return math.max(mq.padding.bottom, mq.viewPadding.bottom);
}

/// Computes bottom padding that clears BOTH the on-screen keyboard and Android
/// 15+ Edge-to-Edge 3-button virtual navigation bars, even inside modal bottom
/// sheets where [MediaQueryData.padding] may be zeroed out by route wrappers.
double bottomSafeAreaPadding(
  BuildContext context, {
  double extra = AppSpacing.md,
}) {
  final mq = MediaQuery.of(context);
  final systemBottom = math.max(
    mq.viewInsets.bottom,
    math.max(mq.padding.bottom, mq.viewPadding.bottom),
  );
  return systemBottom + extra;
}
