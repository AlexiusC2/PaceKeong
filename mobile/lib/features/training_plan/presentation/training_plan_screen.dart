import 'package:flutter/material.dart';

import '../../../core/widgets/empty_state_view.dart';

/// Weekly training schedule and multi-phase race preparation view.
class TrainingPlanScreen extends StatelessWidget {
  const TrainingPlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Training Plan')),
      body: const EmptyStateView(
        icon: Icons.calendar_month_outlined,
        title: 'No training plan generated',
        description:
            'Your phase-based weekly running schedule will appear here once '
            'you set a target race date and distance.',
      ),
    );
  }
}
