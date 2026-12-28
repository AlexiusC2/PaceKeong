/// Supported Gemini models for BYOK AI Coach (`public.ai_coach_settings.model_id`).
enum AiCoachModel {
  gemini4Hydrogen(
    id: 'gemini-4-hydrogen',
    label: 'Gemini 4 Hydrogen',
    shortLabel: 'Gemini 4 Hydrogen',
    tagline: 'Recommended · Best running telemetry & coaching analysis',
  ),
  gemini35FlashLite(
    id: 'gemini-3.5-flash-lite',
    label: 'Gemini 3.5 Flash-Lite',
    shortLabel: 'Gemini 3.5 Flash-Lite',
    tagline: 'Fast & lightweight · Ideal for quick daily Q&A',
  );

  const AiCoachModel({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.tagline,
  });

  final String id;
  final String label;
  final String shortLabel;
  final String tagline;

  static AiCoachModel fromId(String? value) {
    for (final model in AiCoachModel.values) {
      if (model.id == value) {
        return model;
      }
    }
    return AiCoachModel.gemini4Hydrogen;
  }
}

/// Per-user non-secret AI Coach preferences stored in `public.ai_coach_settings`.
class AiCoachSettings {
  const AiCoachSettings({
    this.model = AiCoachModel.gemini4Hydrogen,
    this.isConnected = false,
    this.preferredLanguage = 'id',
    this.lastUsedAt,
  });

  final AiCoachModel model;
  final bool isConnected;
  final String preferredLanguage;
  final DateTime? lastUsedAt;

  factory AiCoachSettings.fromMap(Map<String, dynamic> map) {
    final lastUsedRaw = map['last_used_at'] as String?;
    return AiCoachSettings(
      model: AiCoachModel.fromId(map['model_id'] as String?),
      isConnected: (map['is_connected'] as bool?) ?? false,
      preferredLanguage: (map['preferred_language'] as String?) ?? 'id',
      lastUsedAt: lastUsedRaw != null ? DateTime.tryParse(lastUsedRaw) : null,
    );
  }
}

/// Single chat turn persisted in `public.ai_coach_messages`.
class AiCoachMessage {
  const AiCoachMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.modelId,
    required this.createdAt,
    this.activityId,
  });

  final String id;
  final String? activityId;
  final String role;
  final String content;
  final String modelId;
  final DateTime createdAt;

  bool get isUser => role == 'user';
  bool get isAssistant => role == 'assistant';

  AiCoachModel get model => AiCoachModel.fromId(modelId);

  factory AiCoachMessage.fromMap(Map<String, dynamic> map) {
    final createdRaw = map['created_at'] as String?;
    return AiCoachMessage(
      id: (map['id'] as String?) ?? '',
      activityId: map['activity_id'] as String?,
      role: (map['role'] as String?) ?? 'assistant',
      content: (map['content'] as String?) ?? '',
      modelId: (map['model_id'] as String?) ?? AiCoachModel.gemini4Hydrogen.id,
      createdAt:
          (createdRaw != null ? DateTime.tryParse(createdRaw) : null) ??
          DateTime.now(),
    );
  }
}
