import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_provider.dart';
import '../../sync/data/intervals_sync_repository.dart';
import '../domain/ai_coach_models.dart';

/// User-facing error raised by BYOK AI Coach operations.
class AiCoachException implements Exception {
  const AiCoachException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Coordinates per-user BYOK Gemini API key setup and grounded AI Coach chat.
class AiCoachRepository {
  const AiCoachRepository(this._client);

  final SupabaseClient? _client;

  SupabaseClient _requireClient() {
    final client = _client;
    if (client == null) {
      throw const AiCoachException(
        'Supabase is not configured. Launch with --dart-define-from-file=../.env.',
      );
    }
    if (client.auth.currentUser == null) {
      throw const AiCoachException(
        'Please sign in before configuring or chatting with AI Coach.',
      );
    }
    return client;
  }

  Future<AiCoachSettings> fetchSettings() async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return const AiCoachSettings();
    }

    final row = await client
        .from('ai_coach_settings')
        .select('model_id, is_connected, preferred_language, last_used_at')
        .eq('user_id', user.id)
        .maybeSingle();

    if (row == null) {
      return const AiCoachSettings();
    }
    return AiCoachSettings.fromMap(row);
  }

  Future<List<AiCoachMessage>> fetchMessages({int limit = 50}) async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return const [];
    }

    final rows = await client
        .from('ai_coach_messages')
        .select('id, activity_id, role, content, model_id, created_at')
        .eq('user_id', user.id)
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(limit);

    return rows.reversed
        .map<AiCoachMessage>((row) => AiCoachMessage.fromMap(row))
        .toList(growable: false);
  }

  Future<AiCoachSettings> connectKey({
    required String apiKey,
    required AiCoachModel model,
    String preferredLanguage = 'id',
  }) async {
    final client = _requireClient();
    final trimmed = apiKey.trim();
    if (trimmed.length < 20) {
      throw const AiCoachException(
        'Enter a valid personal Gemini API Key from Google AI Studio.',
      );
    }

    try {
      final response = await client.functions.invoke(
        'ai-coach-connect',
        body: {
          'action': 'connect',
          'api_key': trimmed,
          'model_id': model.id,
          'preferred_language': preferredLanguage,
        },
      );

      final data = response.data;
      if (response.status >= 400 || data is! Map<String, dynamic>) {
        final message = data is Map
            ? (data['error'] as String?)
            : 'Unable to verify your Gemini API Key.';
        throw AiCoachException(
          message ?? 'Unable to verify your Gemini API Key.',
        );
      }

      return AiCoachSettings(
        model: AiCoachModel.fromId(data['model_id'] as String?),
        isConnected: (data['connected'] as bool?) ?? true,
        preferredLanguage: (data['preferred_language'] as String?) ?? 'id',
      );
    } on AiCoachException {
      rethrow;
    } on FunctionException catch (error) {
      throw AiCoachException(
        extractEdgeFunctionError(
          error,
          'Failed to verify your Gemini API Key.',
        ),
      );
    }
  }

  Future<AiCoachSettings> updateModel(AiCoachModel model) async {
    final client = _requireClient();
    try {
      final response = await client.functions.invoke(
        'ai-coach-connect',
        body: {'action': 'update_model', 'model_id': model.id},
      );

      final data = response.data;
      if (response.status >= 400 || data is! Map<String, dynamic>) {
        final message = data is Map
            ? (data['error'] as String?)
            : 'Failed to switch AI Coach model.';
        throw AiCoachException(message ?? 'Failed to switch AI Coach model.');
      }

      return AiCoachSettings(
        model: AiCoachModel.fromId(data['model_id'] as String?),
        isConnected: (data['connected'] as bool?) ?? false,
        preferredLanguage: (data['preferred_language'] as String?) ?? 'id',
      );
    } on AiCoachException {
      rethrow;
    } on FunctionException catch (error) {
      throw AiCoachException(
        extractEdgeFunctionError(error, 'Failed to switch AI Coach model.'),
      );
    }
  }

  Future<void> disconnectKey() async {
    final client = _requireClient();
    try {
      final response = await client.functions.invoke(
        'ai-coach-connect',
        body: {'action': 'disconnect'},
      );
      if (response.status >= 400) {
        final data = response.data;
        final message = data is Map
            ? (data['error'] as String?)
            : 'Failed to remove saved Gemini API Key.';
        throw AiCoachException(
          message ?? 'Failed to remove saved Gemini API Key.',
        );
      }
    } on AiCoachException {
      rethrow;
    } on FunctionException catch (error) {
      throw AiCoachException(
        extractEdgeFunctionError(
          error,
          'Failed to remove saved Gemini API Key.',
        ),
      );
    }
  }

  Future<List<AiCoachMessage>> sendMessage({
    required String message,
    String? activityId,
  }) async {
    final client = _requireClient();
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      throw const AiCoachException('Enter a question for your AI Coach.');
    }

    try {
      final response = await client.functions.invoke(
        'ai-coach-chat',
        body: {
          'message': trimmed,
          if (activityId != null && activityId.isNotEmpty)
            'activity_id': activityId,
        },
      );

      final data = response.data;
      if (response.status >= 400 || data is! Map<String, dynamic>) {
        final errMsg = data is Map
            ? (data['error'] as String?)
            : 'AI Coach could not generate a reply right now.';
        throw AiCoachException(
          errMsg ?? 'AI Coach could not generate a reply right now.',
        );
      }

      final rawMessages = data['messages'];
      if (rawMessages is List && rawMessages.isNotEmpty) {
        return rawMessages
            .whereType<Map<String, dynamic>>()
            .map(AiCoachMessage.fromMap)
            .toList(growable: false);
      }

      final replyText = (data['reply'] as String?) ?? '';
      final modelId =
          (data['model_id'] as String?) ?? AiCoachModel.gemini4Hydrogen.id;
      final now = DateTime.now();
      return [
        AiCoachMessage(
          id: 'local-user-${now.millisecondsSinceEpoch}',
          activityId: activityId,
          role: 'user',
          content: trimmed,
          modelId: modelId,
          createdAt: now,
        ),
        AiCoachMessage(
          id: 'local-assistant-${now.millisecondsSinceEpoch}',
          activityId: activityId,
          role: 'assistant',
          content: replyText,
          modelId: modelId,
          createdAt: now,
        ),
      ];
    } on AiCoachException {
      rethrow;
    } on FunctionException catch (error) {
      throw AiCoachException(
        extractEdgeFunctionError(
          error,
          'AI Coach could not generate a reply right now.',
        ),
      );
    }
  }

  Future<void> clearHistory() async {
    final client = _requireClient();
    final userId = client.auth.currentUser!.id;
    try {
      await client.from('ai_coach_messages').delete().eq('user_id', userId);
    } on PostgrestException catch (error) {
      throw AiCoachException(
        error.message.isNotEmpty
            ? error.message
            : 'Failed to clear chat history.',
      );
    }
  }
}

final aiCoachRepositoryProvider = Provider<AiCoachRepository>((ref) {
  return AiCoachRepository(ref.watch(supabaseClientProvider));
});

final aiCoachSettingsProvider = FutureProvider<AiCoachSettings>((ref) async {
  ref.watch(currentUserProvider);
  return ref.watch(aiCoachRepositoryProvider).fetchSettings();
});

final aiCoachMessagesProvider = FutureProvider<List<AiCoachMessage>>((
  ref,
) async {
  ref.watch(currentUserProvider);
  return ref.watch(aiCoachRepositoryProvider).fetchMessages();
});
