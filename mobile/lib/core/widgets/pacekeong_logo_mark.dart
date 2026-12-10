import 'package:flutter/material.dart';

/// Official PaceKeong Logo 2 (Forward Speedster) rounded squircle emblem.
class PaceKeongLogoMark extends StatelessWidget {
  const PaceKeongLogoMark({super.key, this.size = 36, this.radius = 10});

  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final border = Theme.of(context).colorScheme.outline;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/branding/pacekeong_logo.png',
        fit: BoxFit.cover,
        semanticLabel: 'PaceKeong logo',
      ),
    );
  }
}
