import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_provider.dart';
import '../../activities/data/activities_repository.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../../shoes/data/shoes_repository.dart';
import 'intervals_sync_repository.dart';

/// Status of the background Huawei -> Intervals.icu watch sync pipeline.
enum AutoSyncStatus { idle, syncing, synced, error }

class AutoSyncState {
  const AutoSyncState({
    this.status = AutoSyncStatus.idle,
    this.message,
    this.lastAttemptAt,
  });

  final AutoSyncStatus status;
  final String? message;
  final DateTime? lastAttemptAt;

  bool get isSyncing => status == AutoSyncStatus.syncing;
}

/// Evaluates whether a connected watch should auto-sync when the app opens.
bool shouldTriggerAutoSync({
  required IntervalsConnectionStatus? connection,
  required DateTime now,
  Duration staleThreshold = const Duration(minutes: 30),
}) {
  if (connection == null || !connection.isConnected) {
    return false;
  }
  final lastSynced = connection.lastSyncedAt;
  if (lastSynced == null) {
    return true;
  }
  return now.difference(lastSynced) >= staleThreshold;
}

/// Coordinates throttled auto-sync on app open and manual pull-to-refresh sync.
class AutoSyncController extends Notifier<AutoSyncState> {
  bool _hasCheckedAppOpen = false;

  @override
  AutoSyncState build() => const AutoSyncState();

  /// Runs at most once per app launch when authenticated and last sync is stale.
  Future<void> maybeSyncOnAppOpen() async {
    if (_hasCheckedAppOpen || state.isSyncing) {
      return;
    }
    _hasCheckedAppOpen = true;

    final user = ref.read(currentUserProvider);
    if (user == null) {
      return;
    }

    try {
      final connection = await ref
          .read(intervalsSyncRepositoryProvider)
          .fetchConnectionStatus();
      if (!shouldTriggerAutoSync(
        connection: connection,
        now: DateTime.now().toUtc(),
      )) {
        return;
      }
      await syncNow();
    } catch (_) {
      // Silent failure on opportunistic app-open sync; manual sync surfaces errors.
    }
  }

  /// Explicitly invokes `intervals-sync` and refreshes all dependent providers.
  Future<IntervalsSyncSummary?> syncNow({int days = 30}) async {
    if (state.isSyncing) {
      return null;
    }
    state = AutoSyncState(
      status: AutoSyncStatus.syncing,
      lastAttemptAt: DateTime.now(),
    );

    try {
      final summary = await ref
          .read(intervalsSyncRepositoryProvider)
          .syncNow(days: days);
      ref.invalidate(activitiesListProvider);
      ref.invalidate(shoesListProvider);
      ref.invalidate(wellnessLogsProvider);
      ref.invalidate(intervalsConnectionProvider);

      state = AutoSyncState(
        status: AutoSyncStatus.synced,
        message:
            'Synced ${summary.syncedActivities} activities & '
            '${summary.syncedWellnessDays} wellness days',
        lastAttemptAt: DateTime.now(),
      );
      return summary;
    } catch (error) {
      state = AutoSyncState(
        status: AutoSyncStatus.error,
        message: error.toString(),
        lastAttemptAt: DateTime.now(),
      );
      return null;
    }
  }
}

final autoSyncControllerProvider =
    NotifierProvider<AutoSyncController, AutoSyncState>(AutoSyncController.new);
