import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_provider.dart';
import '../domain/share_card_config.dart';

/// Captures a [RepaintBoundary] to high-resolution PNG (with full alpha support)
/// and triggers the native OS share sheet for IG Stories, WhatsApp, or Gallery.
class ShareStudioExportService {
  const ShareStudioExportService();

  Future<Uint8List> capturePngBytes(
    GlobalKey boundaryKey, {
    double pixelRatio = 3.0,
  }) async {
    final boundary =
        boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) {
      throw const ShareStudioException(
        'Canvas is not ready to render yet. Please try again.',
      );
    }

    final image = await boundary.toImage(pixelRatio: pixelRatio);
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw const ShareStudioException('Failed to encode PNG bytes.');
      }
      return byteData.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<void> sharePngBytes(
    Uint8List bytes, {
    required String fileName,
    String? caption,
  }) async {
    final dir = await getTemporaryDirectory();
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final file = File('${dir.path}${Platform.pathSeparator}$safeName');
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png', name: safeName)],
        text: caption,
      ),
    );
  }
}

/// Persists reusable Share Studio presets in `public.share_presets`.
class SharePresetsRepository {
  const SharePresetsRepository(this._client);

  final SupabaseClient? _client;

  Future<List<SavedSharePreset>> fetchPresets() async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return const [];
    }

    final rows = await client
        .from('share_presets')
        .select('id, preset_name, layout_config_json, is_default')
        .eq('user_id', user.id)
        .order('created_at', ascending: false);

    return rows
        .map<SavedSharePreset>((row) => SavedSharePreset.fromMap(row))
        .toList(growable: false);
  }

  Future<SavedSharePreset> savePreset({
    required String presetName,
    required ShareCardConfig config,
  }) async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      throw const ShareStudioException(
        'Sign in with Supabase configured to sync custom presets across devices.',
      );
    }

    final inserted = await client
        .from('share_presets')
        .insert({
          'user_id': user.id,
          'preset_name': presetName.trim().isEmpty
              ? 'My Run Template'
              : presetName.trim(),
          'layout_config_json': config.toJson(),
          'is_default': false,
        })
        .select('id, preset_name, layout_config_json, is_default')
        .single();

    return SavedSharePreset.fromMap(inserted);
  }
}

class ShareStudioException implements Exception {
  const ShareStudioException(this.message);

  final String message;

  @override
  String toString() => message;
}

final shareStudioExportServiceProvider = Provider<ShareStudioExportService>((
  ref,
) {
  return const ShareStudioExportService();
});

final sharePresetsRepositoryProvider = Provider<SharePresetsRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return SharePresetsRepository(client);
});

final sharePresetsProvider = FutureProvider<List<SavedSharePreset>>((
  ref,
) async {
  ref.watch(currentUserProvider);
  return ref.watch(sharePresetsRepositoryProvider).fetchPresets();
});
