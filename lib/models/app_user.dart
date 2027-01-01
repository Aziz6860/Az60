enum UserRole { shipper, driver }

extension UserRoleX on UserRole {
  /// Valeurs acceptees par la contrainte users_role_check de Supabase.
  String get dbValue => this == UserRole.driver ? 'driver' : 'trader';

  String get labelFr => this == UserRole.driver ? 'Chauffeur' : 'Commerçant';
}

UserRole userRoleFrom(Object? raw) {
  final value = (raw ?? '').toString().trim().toUpperCase();
  if (value == 'DRIVER' || value == 'CHAUFFEUR') return UserRole.driver;
  return UserRole.shipper;
}

class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.phone,
    required this.role,
    this.age,
  });

  final String id;
  final String email;
  final String fullName;
  final String phone;
  final UserRole role;
  final int? age;

  bool get isDriver => role == UserRole.driver;
  bool get isShipper => role == UserRole.shipper;
}
