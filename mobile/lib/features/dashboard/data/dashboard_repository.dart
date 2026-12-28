import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_provider.dart';
import '../domain/race_goal.dart';
import '../domain/wellness_log.dart';

/// Fetches active race goal and daily Huawei TruSense wellness logs from Supabase.
class DashboardRepository {
  const DashboardRepository(this._client);

  final SupabaseClient? _client;

  Future<RaceGoal?> fetchActiveRaceGoal() async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return null;
    }

    final row = await client
        .from('race_goals')
        .select(
          'id, race_name, race_date, target_distance_km, target_time_sec, '
          'cut_off_time_sec, weekly_run_days, focus_type, is_active',
        )
        .eq('user_id', user.id)
        .eq('is_active', true)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();

    if (row == null) {
      return null;
    }
    return RaceGoal.fromMap(row);
  }

  Future<List<WellnessLog>> fetchWellnessLogs({int limit = 28}) async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return const [];
    }

    final rows = await client
        .from('wellness_logs')
        .select(
          'id, log_date, resting_hr, hrv_ms, sleep_hours, sleep_score, '
          'vo2max, steps, ctl_fitness, atl_fatigue, tsb_form',
        )
        .eq('user_id', user.id)
        .order('log_date', ascending: false)
        .limit(limit);

    return rows
        .map<WellnessLog>((row) => WellnessLog.fromMap(row))
        .toList(growable: false);
  }
}

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return DashboardRepository(client);
});

final activeRaceGoalProvider = FutureProvider<RaceGoal?>((ref) async {
  ref.watch(currentUserProvider);
  return ref.watch(dashboardRepositoryProvider).fetchActiveRaceGoal();
});

final wellnessLogsProvider = FutureProvider<List<WellnessLog>>((ref) async {
  ref.watch(currentUserProvider);
  return ref.watch(dashboardRepositoryProvider).fetchWellnessLogs();
});

final latestWellnessProvider = Provider<WellnessLog?>((ref) {
  final logs = ref.watch(wellnessLogsProvider).asData?.value;
  if (logs == null || logs.isEmpty) {
    return null;
  }
  return logs.first;
});
