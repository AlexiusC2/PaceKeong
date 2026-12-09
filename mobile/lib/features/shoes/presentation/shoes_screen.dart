import 'package:flutter/material.dart';

import '../../../core/widgets/empty_state_view.dart';

/// Shoe rotation manager tracking cumulative mileage per pair.
class ShoesScreen extends StatelessWidget {
  const ShoesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Shoe Closet')),
      body: const EmptyStateView(
        icon: Icons.hiking_outlined,
        title: 'No running shoes added',
        description:
            'Add your rotation pairs here to track foam mileage across easy, '
            'tempo, and long runs.',
      ),
    );
  }
}
