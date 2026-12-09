import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/widgets/empty_state_view.dart';

/// Landing tab showing race countdown, weekly load, and latest synced run.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('PaceKeong')),
      body: EmptyStateView(
        icon: Icons.flag_outlined,
        title: 'No training data yet',
        description:
            'Connect your Intervals.icu account in Profile to sync runs from '
            'your watch and build your race countdown.',
        actionLabel: 'Open Profile Setup',
        onAction: () => context.go(AppRoutes.profile),
      ),
    );
  }
}
