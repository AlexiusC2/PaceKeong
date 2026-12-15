import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_provider.dart';
import '../domain/running_activity.dart';

/// Filter options for the Runs Feed (`B3`) separating running from cross-training.
enum ActivityFeedFilter {
  allRuns('All Runs'),
  outdoor('Outdoor'),
  indoor('Indoor'),
  crossTraining('Walks & Strength');

  const ActivityFeedFilter(this.label);

  final String label;
}

/// Persists activity queries, per-run shoe swaps, and post-run check-ins.
class ActivitiesRepository {
  const ActivitiesRepository(this._client);

  final SupabaseClient? _client;

  static const _selectColumns =
      'id, shoe_id, title, started_at, distance_km, duration_sec, '
      'avg_pace_sec_km, avg_hr, max_hr, avg_cadence, elevation_gain_m, '
      'cardiac_drift_pct, training_load, gct_ms, vertical_osc_cm, '
      'balance_left_pct, route_polyline, hr_zones_json, splits_json, '
      'anomalies_json, rpe, notes, activity_type, is_indoor, '
      'location_label, feel_tags';

  SupabaseClient _requireClient() {
    final client = _client;
    if (client == null) {
      throw const ActivitiesRepositoryException(
        'Supabase is not configured. Launch with --dart-define-from-file=../.env.',
      );
    }
    if (client.auth.currentUser == null) {
      throw const ActivitiesRepositoryException(
        'Please sign in before editing activities.',
      );
    }
    return client;
  }

  Future<List<RunningActivity>> fetchActivities({int limit = 60}) async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return const [];
    }

    final rows = await client
        .from('activities')
        .select(_selectColumns)
        .eq('user_id', user.id)
        .order('started_at', ascending: false)
        .limit(limit);

    return rows
        .map<RunningActivity>((row) => RunningActivity.fromMap(row))
        .toList(growable: false);
  }

  /// Updates `shoe_id` for a single run; Postgres triggers recalculate both shoes.
  Future<void> updateActivityShoe({
    required String activityId,
    required String? shoeId,
  }) async {
    final client = _requireClient();
    final userId = client.auth.currentUser!.id;
    await client
        .from('activities')
        .update({'shoe_id': shoeId})
        .eq('id', activityId)
        .eq('user_id', userId);
  }

  /// Saves Huawei gap-fill post-run metadata (`M3`).
  Future<void> savePostRunCheckIn({
    required String activityId,
    required String title,
    String? locationLabel,
    int? rpe,
    required List<String> feelTags,
    String? notes,
  }) async {
    final client = _requireClient();
    final userId = client.auth.currentUser!.id;
    final cleanLocation = locationLabel?.trim();
    final cleanNotes = notes?.trim();

    await client
        .from('activities')
        .update({
          'title': title.trim().isEmpty ? 'Run' : title.trim(),
          'location_label': (cleanLocation == null || cleanLocation.isEmpty)
              ? null
              : cleanLocation,
          'rpe': rpe,
          'feel_tags': feelTags,
          'notes': (cleanNotes == null || cleanNotes.isEmpty)
              ? null
              : cleanNotes,
        })
        .eq('id', activityId)
        .eq('user_id', userId);
  }

  /// Persists optional Huawei Watch IMU 6-axis running form metrics (`M4`).
  Future<void> saveRunningFormMetrics({
    required String activityId,
    int? gctMs,
    double? verticalOscCm,
    double? balanceLeftPct,
  }) async {
    final client = _requireClient();
    final userId = client.auth.currentUser!.id;
    await client
        .from('activities')
        .update({
          'gct_ms': gctMs,
          'vertical_osc_cm': verticalOscCm,
          'balance_left_pct': balanceLeftPct,
        })
        .eq('id', activityId)
        .eq('user_id', userId);
  }
}

class ActivitiesRepositoryException implements Exception {
  const ActivitiesRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ActivityFeedFilterNotifier extends Notifier<ActivityFeedFilter> {
  @override
  ActivityFeedFilter build() => ActivityFeedFilter.allRuns;

  void select(ActivityFeedFilter filter) {
    state = filter;
  }
}

final activitiesRepositoryProvider = Provider<ActivitiesRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return ActivitiesRepository(client);
});

final activitiesListProvider = FutureProvider<List<RunningActivity>>((
  ref,
) async {
  ref.watch(currentUserProvider);
  return ref.watch(activitiesRepositoryProvider).fetchActivities();
});

final activityFeedFilterProvider =
    NotifierProvider<ActivityFeedFilterNotifier, ActivityFeedFilter>(
      ActivityFeedFilterNotifier.new,
    );
