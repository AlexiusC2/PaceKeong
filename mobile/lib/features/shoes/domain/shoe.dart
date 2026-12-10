/// Training role classification stored in `public.shoes.role`.
enum ShoeRole {
  easy('easy', 'Easy'),
  tempo('tempo', 'Tempo'),
  longRun('long_run', 'Long Run'),
  race('race', 'Race'),
  recovery('recovery', 'Recovery'),
  allRounder('all_rounder', 'All-Rounder');

  const ShoeRole(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static ShoeRole fromDb(String? value) {
    for (final role in values) {
      if (role.dbValue == value) {
        return role;
      }
    }
    return ShoeRole.easy;
  }
}

/// Running shoe entry tracked in `public.shoes` with Huawei-first default rotation.
class Shoe {
  const Shoe({
    required this.id,
    required this.brand,
    required this.model,
    required this.role,
    required this.initialKm,
    required this.currentKm,
    required this.maxKm,
    required this.isActive,
    required this.isDefault,
    this.defaultForTypes = const [],
  });

  final String id;
  final String brand;
  final String model;
  final ShoeRole role;
  final double initialKm;
  final double currentKm;
  final double maxKm;
  final bool isActive;
  final bool isDefault;
  final List<String> defaultForTypes;

  String get fullName => '$brand $model'.trim();

  double get wearFraction =>
      maxKm <= 0 ? 0 : (currentKm / maxKm).clamp(0.0, 1.0);

  int get wearPercent => (wearFraction * 100).round();

  double get remainingKm => (maxKm - currentKm).clamp(0.0, double.infinity);

  bool get isNearRetirement => wearFraction >= 0.8;

  bool get isOverMax => currentKm >= maxKm && maxKm > 0;

  factory Shoe.fromMap(Map<String, dynamic> map) {
    final rawTypes = map['default_for_types'];
    final types = rawTypes is List
        ? rawTypes.map((e) => e.toString()).toList(growable: false)
        : const <String>[];

    return Shoe(
      id: map['id'] as String,
      brand: (map['brand'] as String?) ?? '',
      model: (map['model'] as String?) ?? '',
      role: ShoeRole.fromDb(map['role'] as String?),
      initialKm: (map['initial_km'] as num?)?.toDouble() ?? 0,
      currentKm: (map['current_km'] as num?)?.toDouble() ?? 0,
      maxKm: (map['max_km'] as num?)?.toDouble() ?? 600,
      isActive: (map['is_active'] as bool?) ?? true,
      isDefault: (map['is_default'] as bool?) ?? false,
      defaultForTypes: types,
    );
  }

  Shoe copyWith({
    String? brand,
    String? model,
    ShoeRole? role,
    double? initialKm,
    double? currentKm,
    double? maxKm,
    bool? isActive,
    bool? isDefault,
    List<String>? defaultForTypes,
  }) {
    return Shoe(
      id: id,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      role: role ?? this.role,
      initialKm: initialKm ?? this.initialKm,
      currentKm: currentKm ?? this.currentKm,
      maxKm: maxKm ?? this.maxKm,
      isActive: isActive ?? this.isActive,
      isDefault: isDefault ?? this.isDefault,
      defaultForTypes: defaultForTypes ?? this.defaultForTypes,
    );
  }
}
