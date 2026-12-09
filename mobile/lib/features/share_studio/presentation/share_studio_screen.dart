import 'package:flutter/material.dart';

import '../../../core/widgets/empty_state_view.dart';

/// Customizable photo and GPS route card editor for sharing runs.
class ShareStudioScreen extends StatelessWidget {
  const ShareStudioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Run Share Studio')),
      body: const EmptyStateView(
        icon: Icons.layers_outlined,
        title: 'Run Share Studio',
        description:
            'Custom templates, GPS route overlays, and transparent PNG '
            'stickers will be built on top of this screen.',
      ),
    );
  }
}
