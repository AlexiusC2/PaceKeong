import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/widgets/empty_state_view.dart';

/// List of synced running activities with quick access to Run Share Studio.
class ActivitiesScreen extends StatelessWidget {
  const ActivitiesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Runs'),
        actions: [
          IconButton(
            tooltip: 'Open Run Share Studio',
            onPressed: () => context.push(AppRoutes.shareStudio),
            icon: const Icon(Icons.photo_camera_outlined),
          ),
        ],
      ),
      body: EmptyStateView(
        icon: Icons.directions_run_outlined,
        title: 'No synced runs yet',
        description:
            'Runs synced from Intervals.icu will appear here with per-km '
            'splits, heart rate drift, and shareable photo cards.',
        actionLabel: 'Preview Share Studio',
        onAction: () => context.push(AppRoutes.shareStudio),
      ),
    );
  }
}
