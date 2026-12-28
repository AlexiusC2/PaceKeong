import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_provider.dart';
import '../../activities/data/activities_repository.dart';
import '../../activities/domain/running_activity.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../../dashboard/domain/race_goal.dart';
import '../../sync/data/intervals_sync_repository.dart';
import '../domain/plan_generator.dart';
import '../domain/training_session.dart';

/// Result returned after pushing a structured run to Intervals.icu -> Huawei Watch.
class WorkoutPushResult {
  const WorkoutPushResult({required this.pushedAt, required this.huaweiHint});

  final DateTime pushedAt;
  final String huaweiHint;
}

/// Manages `public.training_sessions` CRUD and 2-way Watch Workout push.
class TrainingPlanRepository {
  const TrainingPlanRepository(this._client);

  final SupabaseClient? _client;

  static const _selectColumns =
      'id, goal_id, recommended_shoe_id, scheduled_date, phase, session_type, '
      'title, target_distance_km, target_hr_min, target_hr_max, '
      'structured_steps_json, pushed_to_watch_at, status';

  SupabaseClient _requireClient() {
    final client = _client;
    if (client == null) {
      throw const TrainingPlanException(
        'Supabase is not configured. Launch with --dart-define-from-file=../.env.',
      );
    }
    if (client.auth.currentUser == null) {
      throw const TrainingPlanException(
        'Please sign in before managing your training plan.',
      );
    }
    return client;
  }

  Future<List<TrainingSession>> fetchSessions() async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return const [];
    }

    final rows = await client
        .from('training_sessions')
        .select(_selectColumns)
        .eq('user_id', user.id)
        .order('scheduled_date', ascending: true);

    return rows
        .map<TrainingSession>((row) => TrainingSession.fromMap(row))
        .toList(growable: false);
  }

  Future<List<TrainingSession>> generateAndSavePlan({
    required RaceGoal goal,
    required AdaptiveStatus status,
    String? defaultShoeId,
  }) async {
    final client = _requireClient();
    final userId = client.auth.currentUser!.id;
    final todayIso = DateTime.now().toIso8601String().substring(0, 10);
    final isPreviewGoal = goal.id == 'daily-fitness-preview';

    // Replace only future upcoming sessions so completed logs stay intact.
    var deleteQuery = client
        .from('training_sessions')
        .delete()
        .eq('user_id', userId)
        .eq('status', SessionStatus.upcoming.dbValue)
        .gte('scheduled_date', todayIso);
    if (!isPreviewGoal) {
      deleteQuery = deleteQuery.eq('goal_id', goal.id);
    }
    await deleteQuery;

    final drafts = generateRollingTrainingBlock(goal: goal, status: status);
    if (drafts.isEmpty) {
      return const [];
    }

    final payload = drafts
        .map(
          (d) => d.toInsertMap(
            userId: userId,
            goalId: isPreviewGoal ? null : goal.id,
            recommendedShoeId: defaultShoeId,
          ),
        )
        .toList(growable: false);

    final inserted = await client
        .from('training_sessions')
        .insert(payload)
        .select(_selectColumns)
        .order('scheduled_date', ascending: true);

    return inserted
        .map<TrainingSession>((row) => TrainingSession.fromMap(row))
        .toList(growable: false);
  }

  Future<void> updateSessionStatus({
    required String sessionId,
    required SessionStatus status,
  }) async {
    final client = _requireClient();
    final userId = client.auth.currentUser!.id;
    await client
        .from('training_sessions')
        .update({'status': status.dbValue})
        .eq('id', sessionId)
        .eq('user_id', userId);
  }

  Future<WorkoutPushResult> pushWorkoutToWatch(String sessionId) async {
    final client = _requireClient();
    try {
      final response = await client.functions.invoke(
        'intervals-push-workout',
        body: {'session_id': sessionId},
      );

      final data = response.data;
      if (response.status >= 400) {
        final err = data is Map<String, dynamic>
            ? data['error'] as String?
            : null;
        throw TrainingPlanException(
          err ?? 'Failed to push structured workout to watch.',
        );
      }

      final pushedRaw = data is Map<String, dynamic>
          ? data['pushed_to_watch_at'] as String?
          : null;
      final hint =
          (data is Map<String, dynamic>
              ? data['huawei_hint'] as String?
              : null) ??
          'Open Huawei Health → Exercise → Courses to start on Huawei Watch Fit 5.';

      return WorkoutPushResult(
        pushedAt:
            (pushedRaw != null ? DateTime.tryParse(pushedRaw) : null) ??
            DateTime.now(),
        huaweiHint: hint,
      );
    } on FunctionException catch (err) {
      throw TrainingPlanException(
        extractEdgeFunctionError(
          err,
          'Failed to push structured workout to watch',
        ),
      );
    }
  }
}

class TrainingPlanException implements Exception {
  const TrainingPlanException(this.message);

  final String message;

  @override
  String toString() => message;
}

final trainingPlanRepositoryProvider = Provider<TrainingPlanRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return TrainingPlanRepository(client);
});

final trainingSessionsProvider = FutureProvider<List<TrainingSession>>((
  ref,
) async {
  ref.watch(currentUserProvider);
  return ref.watch(trainingPlanRepositoryProvider).fetchSessions();
});

final adaptiveStatusProvider = Provider<AdaptiveStatus>((ref) {
  final latestWellness = ref.watch(latestWellnessProvider);
  final activities =
      ref.watch(activitiesListProvider).asData?.value ??
      const <RunningActivity>[];
  return computeAdaptiveStatus(
    latestWellness: latestWellness,
    recentRuns: activities,
  );
});
