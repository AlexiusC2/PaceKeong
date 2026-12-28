import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/activities/presentation/activities_screen.dart';
import '../../features/activities/presentation/run_detail_screen.dart';
import '../../features/ai_coach/presentation/ai_coach_chat_screen.dart';
import '../../features/auth/presentation/welcome_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/dashboard/presentation/fitness_lab_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/share_studio/presentation/share_studio_screen.dart';
import '../../features/shoes/presentation/shoes_screen.dart';
import '../../features/training_plan/presentation/race_strategy_screen.dart';
import '../../features/training_plan/presentation/strength_mobility_screen.dart';
import '../../features/training_plan/presentation/training_plan_screen.dart';
import '../../features/training_plan/presentation/workout_detail_screen.dart';
import '../config/app_env.dart';
import '../supabase/supabase_provider.dart';
import '../widgets/app_shell.dart';
import 'app_routes.dart';

/// Application router with auth flows, 5-tab persistent shell, and studio routes.
final appRouterProvider = Provider<GoRouter>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final shouldStartAtWelcome =
      AppEnv.isSupabaseConfigured && client?.auth.currentUser == null;

  return GoRouter(
    initialLocation: shouldStartAtWelcome
        ? AppRoutes.welcome
        : AppRoutes.dashboard,
    routes: [
      GoRoute(
        path: AppRoutes.welcome,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.dashboard,
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.plan,
                builder: (context, state) => const TrainingPlanScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.activities,
                builder: (context, state) => const ActivitiesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.shoes,
                builder: (context, state) => const ShoesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.fitnessLab,
        builder: (context, state) => const FitnessLabScreen(),
      ),
      GoRoute(
        path: AppRoutes.workoutDetail,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return WorkoutDetailScreen(sessionId: id);
        },
      ),
      GoRoute(
        path: AppRoutes.raceStrategy,
        builder: (context, state) => const RaceStrategyScreen(),
      ),
      GoRoute(
        path: AppRoutes.strengthMobility,
        builder: (context, state) => const StrengthMobilityScreen(),
      ),
      GoRoute(
        path: AppRoutes.activityDetail,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return RunDetailScreen(activityId: id);
        },
      ),
      GoRoute(
        path: AppRoutes.shareStudio,
        builder: (context, state) {
          final activityId = state.uri.queryParameters['activityId'];
          return ShareStudioScreen(initialActivityId: activityId);
        },
      ),
      GoRoute(
        path: AppRoutes.aiCoach,
        builder: (context, state) {
          final activityId = state.uri.queryParameters['activityId'];
          return AiCoachChatScreen(initialActivityId: activityId);
        },
      ),
    ],
  );
});
