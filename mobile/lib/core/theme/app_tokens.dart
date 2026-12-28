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

/// Computes bottom padding for **modal bottom sheets** (`showModalBottomSheet`)
/// where a parent `Scaffold` does NOT resize the sheet for the keyboard and
/// `MediaQueryData.padding.bottom` may be zeroed out by route wrappers.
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

/// Computes bottom padding for content **inside a resizing `Scaffold` body**
/// (e.g., scrollable screens or chat composers).
///
/// Because `Scaffold` (`resizeToAvoidBottomInset: true`) already shrinks its
/// body by `viewInsets.bottom`, this helper subtracts `viewInsets.bottom` from
/// the 3-button virtual nav bar inset so we never double-pad the keyboard while
/// still clearing the virtual nav bar when the keyboard is closed.
double screenBottomSafeAreaPadding(
  BuildContext context, {
  double extra = AppSpacing.md,
}) {
  final mq = MediaQuery.of(context);
  final uncoveredNavBar = math.max(
    0.0,
    systemBottomNavInset(context) - mq.viewInsets.bottom,
  );
  return uncoveredNavBar + extra;
}
