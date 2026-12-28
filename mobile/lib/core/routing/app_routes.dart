/// Route path constants shared across GoRouter and feature navigation.
abstract final class AppRoutes {
  static const String welcome = '/welcome';
  static const String onboarding = '/onboarding';
  static const String dashboard = '/dashboard';
  static const String fitnessLab = '/fitness-lab';
  static const String plan = '/plan';
  static const String workoutDetail = '/plan/workout/:id';
  static const String raceStrategy = '/plan/race-strategy';
  static const String strengthMobility = '/plan/strength';
  static const String activities = '/activities';
  static const String activityDetail = '/activities/:id';
  static const String shoes = '/shoes';
  static const String profile = '/profile';
  static const String shareStudio = '/share-studio';
  static const String aiCoach = '/ai-coach';

  static String workoutDetailPath(String id) => '/plan/workout/$id';

  static String activityDetailPath(String id) => '/activities/$id';

  static String shareStudioPath({String? activityId}) {
    if (activityId == null || activityId.isEmpty) {
      return shareStudio;
    }
    return '$shareStudio?activityId=${Uri.encodeQueryComponent(activityId)}';
  }

  static String aiCoachPath({String? activityId}) {
    if (activityId == null || activityId.isEmpty) {
      return aiCoach;
    }
    return '$aiCoach?activityId=${Uri.encodeQueryComponent(activityId)}';
  }
}
