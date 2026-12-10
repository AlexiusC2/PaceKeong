import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_env.dart';

/// Exposes the initialized [SupabaseClient], or `null` in offline/test builds
/// where `--dart-define` credentials were not supplied.
final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  if (!AppEnv.isSupabaseConfigured) {
    return null;
  }
  return Supabase.instance.client;
});

/// Streams live Supabase authentication events for the active session.
final authStateProvider = StreamProvider<AuthState?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) {
    return Stream<AuthState?>.value(null);
  }
  return client.auth.onAuthStateChange;
});

/// Returns the currently authenticated [User], reacting to sign-in/sign-out events.
final currentUserProvider = Provider<User?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) {
    return null;
  }
  final authState = ref.watch(authStateProvider).asData?.value;
  return authState?.session?.user ?? client.auth.currentUser;
});
