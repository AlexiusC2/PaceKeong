import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_provider.dart';
import '../domain/shoe.dart';

/// Persists running shoe rotation and default-shoe switching via Supabase.
class ShoesRepository {
  const ShoesRepository(this._client);

  final SupabaseClient? _client;

  static const _selectColumns =
      'id, brand, model, role, initial_km, current_km, max_km, '
      'is_active, is_default, default_for_types';

  SupabaseClient _requireClient() {
    final client = _client;
    if (client == null) {
      throw const ShoesRepositoryException(
        'Supabase is not configured. Launch with --dart-define-from-file=../.env.',
      );
    }
    if (client.auth.currentUser == null) {
      throw const ShoesRepositoryException(
        'Please sign in before managing your Shoe Closet.',
      );
    }
    return client;
  }

  Future<List<Shoe>> fetchShoes() async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return const [];
    }

    final rows = await client
        .from('shoes')
        .select(_selectColumns)
        .eq('user_id', user.id)
        .order('is_active', ascending: false)
        .order('is_default', ascending: false)
        .order('created_at', ascending: true);

    return rows.map<Shoe>((row) => Shoe.fromMap(row)).toList(growable: false);
  }

  Future<Shoe> createShoe({
    required String brand,
    required String model,
    required ShoeRole role,
    required double initialKm,
    required double maxKm,
    required bool setAsDefault,
  }) async {
    final client = _requireClient();
    final userId = client.auth.currentUser!.id;

    final inserted = await client
        .from('shoes')
        .insert({
          'user_id': userId,
          'brand': brand.trim(),
          'model': model.trim(),
          'role': role.dbValue,
          'initial_km': initialKm,
          'max_km': maxKm,
          'is_active': true,
          'is_default': false,
        })
        .select(_selectColumns)
        .single();

    final created = Shoe.fromMap(inserted);
    if (setAsDefault) {
      await setDefaultShoe(created.id);
      return created.copyWith(isDefault: true);
    }
    return created;
  }

  Future<Shoe> updateShoe({
    required String shoeId,
    required String brand,
    required String model,
    required ShoeRole role,
    required double initialKm,
    required double maxKm,
    required bool isActive,
    required bool setAsDefault,
  }) async {
    final client = _requireClient();
    final userId = client.auth.currentUser!.id;

    final updates = <String, dynamic>{
      'brand': brand.trim(),
      'model': model.trim(),
      'role': role.dbValue,
      'initial_km': initialKm,
      'max_km': maxKm,
      'is_active': isActive,
    };
    if (!isActive) {
      updates['is_default'] = false;
    }

    final updated = await client
        .from('shoes')
        .update(updates)
        .eq('id', shoeId)
        .eq('user_id', userId)
        .select(_selectColumns)
        .single();

    final shoe = Shoe.fromMap(updated);
    if (isActive && setAsDefault && !shoe.isDefault) {
      await setDefaultShoe(shoe.id);
      return shoe.copyWith(isDefault: true);
    }
    return shoe;
  }

  /// Atomically promotes [shoeId] to the user's single default running shoe.
  Future<void> setDefaultShoe(String shoeId) async {
    final client = _requireClient();
    await client.rpc<void>('set_default_shoe', params: {'p_shoe_id': shoeId});
  }

  Future<void> setShoeActive({
    required String shoeId,
    required bool isActive,
  }) async {
    final client = _requireClient();
    final userId = client.auth.currentUser!.id;
    await client
        .from('shoes')
        .update({'is_active': isActive, if (!isActive) 'is_default': false})
        .eq('id', shoeId)
        .eq('user_id', userId);
  }
}

class ShoesRepositoryException implements Exception {
  const ShoesRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

final shoesRepositoryProvider = Provider<ShoesRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return ShoesRepository(client);
});

final shoesListProvider = FutureProvider<List<Shoe>>((ref) async {
  ref.watch(currentUserProvider);
  return ref.watch(shoesRepositoryProvider).fetchShoes();
});

final defaultShoeProvider = Provider<Shoe?>((ref) {
  final shoes = ref.watch(shoesListProvider).asData?.value;
  if (shoes == null || shoes.isEmpty) {
    return null;
  }
  for (final shoe in shoes) {
    if (shoe.isActive && shoe.isDefault) {
      return shoe;
    }
  }
  return null;
});
