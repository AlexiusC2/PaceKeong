import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_provider.dart';

/// Non-secret Intervals.icu connection state stored in `public.intervals_connections`.
class IntervalsConnectionStatus {
  const IntervalsConnectionStatus({
    required this.athleteId,
    required this.watchModel,
    required this.isConnected,
    this.lastSyncedAt,
  });

  final String athleteId;
  final String watchModel;
  final bool isConnected;
  final DateTime? lastSyncedAt;

  factory IntervalsConnectionStatus.fromMap(Map<String, dynamic> map) {
    final syncedRaw = map['last_synced_at'] as String?;
    return IntervalsConnectionStatus(
      athleteId: (map['athlete_id'] as String?) ?? '',
      watchModel: (map['watch_model'] as String?) ?? 'Huawei Watch Fit 5',
      isConnected: (map['is_connected'] as bool?) ?? false,
      lastSyncedAt: syncedRaw != null ? DateTime.tryParse(syncedRaw) : null,
    );
  }
}

/// Summary returned by the `intervals-sync` Supabase Edge Function.
class IntervalsSyncSummary {
  const IntervalsSyncSummary({
    required this.syncedActivities,
    required this.syncedWellnessDays,
    this.latestRunTitle,
    this.latestRunDistanceKm,
  });

  final int syncedActivities;
  final int syncedWellnessDays;
  final String? latestRunTitle;
  final double? latestRunDistanceKm;

  factory IntervalsSyncSummary.fromMap(Map<String, dynamic> map) {
    final latest = map['latest_run'] as Map<String, dynamic>?;
    return IntervalsSyncSummary(
      syncedActivities: (map['synced_activities'] as num?)?.toInt() ?? 0,
      syncedWellnessDays: (map['synced_wellness_days'] as num?)?.toInt() ?? 0,
      latestRunTitle: latest?['title'] as String?,
      latestRunDistanceKm: (latest?['distance_km'] as num?)?.toDouble(),
    );
  }
}

/// Extracts a readable message from a Supabase [FunctionException].
String extractEdgeFunctionError(FunctionException error, String fallback) {
  final details = error.details;
  if (details is Map) {
    final msg = details['error'] ?? details['message'];
    if (msg is String && msg.trim().isNotEmpty) {
      return msg.trim();
    }
  } else if (details is String && details.trim().isNotEmpty) {
    return details.trim();
  }
  final reason = error.reasonPhrase;
  if (reason != null && reason.trim().isNotEmpty) {
    return '$fallback (HTTP ${error.status}: $reason)';
  }
  return '$fallback (HTTP ${error.status})';
}

/// Coordinates Watch Sync Edge Functions and race/profile setup persistence.
class IntervalsSyncRepository {
  const IntervalsSyncRepository(this._client);

  final SupabaseClient? _client;

  SupabaseClient _requireClient() {
    final client = _client;
    if (client == null) {
      throw const SyncException(
        'Supabase is not configured. Launch with --dart-define-from-file=../.env.',
      );
    }
    if (client.auth.currentUser == null) {
      throw const SyncException('Please sign in before syncing your watch.');
    }
    return client;
  }

  Future<IntervalsConnectionStatus?> fetchConnectionStatus() async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return null;
    }

    final row = await client
        .from('intervals_connections')
        .select('athlete_id, watch_model, is_connected, last_synced_at')
        .eq('user_id', user.id)
        .maybeSingle();

    if (row == null) {
      return null;
    }
    return IntervalsConnectionStatus.fromMap(row);
  }

  Future<String?> connect({
    required String athleteId,
    required String apiKey,
    required String watchModel,
  }) async {
    final client = _requireClient();
    try {
      final response = await client.functions.invoke(
        'intervals-connect',
        body: {
          'athlete_id': athleteId.trim(),
          'api_key': apiKey.trim(),
          'watch_model': watchModel.trim(),
        },
      );

      final data = response.data;
      if (response.status >= 400) {
        final err = data is Map<String, dynamic>
            ? data['error'] as String?
            : null;
        throw SyncException(err ?? 'Failed to connect Intervals.icu.');
      }

      if (data is Map<String, dynamic>) {
        return data['athlete_name'] as String?;
      }
      return null;
    } on FunctionException catch (err) {
      throw SyncException(
        extractEdgeFunctionError(err, 'Failed to connect Intervals.icu'),
      );
    }
  }

  Future<IntervalsSyncSummary> syncNow({int days = 30}) async {
    final client = _requireClient();
    try {
      final response = await client.functions.invoke(
        'intervals-sync',
        body: {'days': days},
      );

      final data = response.data;
      if (response.status >= 400) {
        final err = data is Map<String, dynamic>
            ? data['error'] as String?
            : null;
        throw SyncException(err ?? 'Watch sync failed.');
      }

      if (data is Map<String, dynamic>) {
        return IntervalsSyncSummary.fromMap(data);
      }
      return const IntervalsSyncSummary(
        syncedActivities: 0,
        syncedWellnessDays: 0,
      );
    } on FunctionException catch (err) {
      throw SyncException(extractEdgeFunctionError(err, 'Watch sync failed'));
    }
  }

  Future<void> saveRaceGoalAndHr({
    required String raceName,
    required DateTime raceDate,
    required double distanceKm,
    required int targetTimeSec,
    required int restingHr,
    required int maxHr,
    String focusType = 'race',
  }) async {
    final client = _requireClient();
    final userId = client.auth.currentUser!.id;

    try {
      await client
          .from('profiles')
          .update({'resting_hr': restingHr, 'max_hr': maxHr})
          .eq('id', userId);

      // Deactivate previous active goals so retries never accumulate duplicates.
      await client
          .from('race_goals')
          .update({'is_active': false})
          .eq('user_id', userId)
          .eq('is_active', true);

      await client.from('race_goals').insert({
        'user_id': userId,
        'race_name': raceName.trim(),
        'race_date': raceDate.toIso8601String().substring(0, 10),
        'target_distance_km': distanceKm,
        'target_time_sec': targetTimeSec,
        'focus_type': focusType == 'daily' ? 'daily' : 'race',
        'is_active': true,
      });
    } on PostgrestException catch (err) {
      throw SyncException(err.message);
    }
  }
}

class SyncException implements Exception {
  const SyncException(this.message);

  final String message;

  @override
  String toString() => message;
}

final intervalsSyncRepositoryProvider = Provider<IntervalsSyncRepository>((
  ref,
) {
  final client = ref.watch(supabaseClientProvider);
  return IntervalsSyncRepository(client);
});

final intervalsConnectionProvider = FutureProvider<IntervalsConnectionStatus?>((
  ref,
) async {
  ref.watch(currentUserProvider);
  return ref.watch(intervalsSyncRepositoryProvider).fetchConnectionStatus();
});
