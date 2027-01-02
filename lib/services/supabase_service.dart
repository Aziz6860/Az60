import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/app_user.dart';
import '../models/backhaul_trip.dart';
import '../models/driver_trip.dart';
import '../models/shipment.dart';

class SupabaseService {
  // Position par defaut : Kadiolo (axe Kadiolo / Zegoua).
  static const double defaultLat = 10.56;
  static const double defaultLon = -6.76;
  static const Uuid _uuid = Uuid();

  static SupabaseClient get client => Supabase.instance.client;

  static User? get authUser => client.auth.currentUser;

  /// Normalise un numero malien : 8 chiffres -> 223XXXXXXXX.
  static String normalizePhone(String raw) {
    var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('00223')) digits = digits.substring(2);
    if (digits.length == 8) digits = '223$digits';
    return digits;
  }

  /// Email unique derive du numero de telephone du chauffeur.
  /// Exigencemetier : ${phone}@navi-driver.com
  static String driverEmailForPhone(String rawPhone) {
    final phone = normalizePhone(rawPhone);
    return '$phone@navi-driver.com';
  }

  static String merchantEmailForPhone(String rawPhone) {
    final phone = normalizePhone(rawPhone);
    return '$phone@navi-merchant.com';
  }

  static String emailForPhone(String rawPhone, UserRole role) {
    return role == UserRole.driver
        ? driverEmailForPhone(rawPhone)
        : merchantEmailForPhone(rawPhone);
  }

  static String _now() => DateTime.now().toUtc().toIso8601String();

  /// Verifie que le script SQL NAVI (colonnes ajoutees) a bien ete execute.
  static Future<bool> isSchemaReady() async {
    try {
      await client.from('users').select('age').limit(1);
      await client.from('drivers').select('full_name').limit(1);
      await client.from('trips').select('vehicle_type').limit(1);
      await client.from('shipments').select('tracking_code').limit(1);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Verifie que 0001_realtime_push.sql est installe (fonction RPC presente).
  static Future<bool> isPushSchemaReady() async {
    try {
      await client.rpc(
        'realtime_push_snapshot',
        params: {'p_topic': '__navi_check__', 'p_secret': '__navi_check__'},
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<AppUser?> fetchProfile([User? authUser]) async {
    final user = authUser ?? client.auth.currentUser;
    if (user == null) return null;

    final metadata = user.userMetadata ?? const <String, dynamic>{};
    Map<String, dynamic>? row;
    try {
      final rows = await client
          .from('users')
          .select()
          .eq('id', user.id)
          .limit(1);
      if (rows.isNotEmpty) {
        row = Map<String, dynamic>.from(rows.first);
      }
    } catch (error) {
      debugPrint('fetchProfile: $error');
    }

    final ageRaw = row?['age'] ?? metadata['age'];
    return AppUser(
      id: user.id,
      email: (row?['email'] ?? user.email ?? '').toString(),
      fullName: (row?['full_name'] ?? metadata['full_name'] ?? '').toString(),
      phone: (row?['phone'] ?? metadata['phone'] ?? '').toString(),
      role: userRoleFrom(row?['role'] ?? metadata['role']),
      age: ageRaw is num ? ageRaw.toInt() : int.tryParse('$ageRaw'),
    );
  }

  static Future<AppUser> signUp({
    required String fullName,
    required String rawPhone,
    required String password,
    required UserRole role,
    int? age,
    VehicleType? vehicleType,
    String? vehiclePlate,
  }) async {
    final phone = normalizePhone(rawPhone);
    final email = emailForPhone(rawPhone, role);
    final type = vehicleType ?? VehicleType.truck;
    final plate = (vehiclePlate ?? '').trim().toUpperCase();

    final response = await client.auth.signUp(
      email: email,
      password: password,
      data: {
        'full_name': fullName.trim(),
        'phone': phone,
        'age': age,
        'role': role.dbValue,
        if (role == UserRole.driver) 'vehicle_type': type.dbValue,
        if (role == UserRole.driver) 'vehicle_plate': plate,
      },
    );

    final user = response.user;
    if (user == null || response.session == null) {
      throw Exception(
        'Impossible de créer le compte (numéro déjà utilisé ou confirmation requise).',
      );
    }

    final now = _now();
    try {
      await _upsertUserRow(
        id: user.id,
        email: email,
        fullName: fullName.trim(),
        phone: phone,
        role: role,
        age: age,
        now: now,
      );
      if (role == UserRole.driver) {
        await _insertDriverRows(
          userId: user.id,
          fullName: fullName.trim(),
          phone: phone,
          vehicleType: type,
          vehiclePlate: plate,
          now: now,
        );
      }
    } catch (error) {
      try {
        await client.auth.signOut();
      } catch (_) {}
      rethrow;
    }

    return AppUser(
      id: user.id,
      email: email,
      fullName: fullName.trim(),
      phone: phone,
      role: role,
      age: age,
    );
  }

  static Future<void> _upsertUserRow({
    required String id,
    required String email,
    required String fullName,
    required String phone,
    required UserRole role,
    int? age,
    required String now,
  }) async {
    await client
        .from('users')
        .upsert({
          'id': id,
          'email': email,
          'full_name': fullName,
          'phone': phone,
          'role': role.dbValue,
          'age': age,
          'updated_at': now,
        }, onConflict: 'id');
  }

  static Future<void> _insertDriverRows({
    required String userId,
    required String fullName,
    required String phone,
    required VehicleType vehicleType,
    required String vehiclePlate,
    required String now,
  }) async {
    await client.from('drivers').insert({
      'id': _uuid.v4(),
      'user_id': userId,
      'vehicle_type': vehicleType.dbValue,
      'license_plate': vehiclePlate,
      'is_active': true,
      'full_name': fullName,
      'phone_number': phone,
      'vehicle_plate': vehiclePlate,
      'is_online': true,
      'current_lat': defaultLat,
      'current_lon': defaultLon,
      'updated_at': now,
    });

    await client.from('trips').insert({
      'id': _uuid.v4(),
      'driver_id': userId,
      'driver_name': fullName,
      'truck_plate': vehiclePlate,
      'vehicle_type': vehicleType.dbValue,
      'latitude': defaultLat,
      'longitude': defaultLon,
      'destination': 'Disponible',
      'status': 'available',
      'updated_at': now,
    });
  }

  static Future<AppUser> signIn({
    required String rawPhone,
    required String password,
    required UserRole role,
  }) async {
    final email = emailForPhone(rawPhone, role);
    final response = await client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    final user = response.user;
    if (user == null) {
      throw Exception('Échec de la connexion.');
    }
    final profile = await fetchProfile(user);
    if (profile != null) return profile;

    final metadata = user.userMetadata ?? const <String, dynamic>{};
    return AppUser(
      id: user.id,
      email: email,
      fullName: (metadata['full_name'] ?? 'Utilisateur NAVI').toString(),
      phone: normalizePhone(rawPhone),
      role: userRoleFrom(metadata['role'] ?? role.dbValue),
    );
  }

  static Future<void> signOut() async {
    await client.auth.signOut();
  }

  /// Ajout d'un chauffeur depuis l'espace commercant.
  ///
  /// Le compte Auth est cree avec l'email unique derive du telephone, puis
  /// la session du commercant est restauree avec son mot de passe (saisi a
  /// nouveau dans le formulaire, jamais conserve). Aucun service_role requis.
  static Future<void> addDriverByAdmin({
    required String adminEmail,
    required String adminPassword,
    required String fullName,
    required String rawPhone,
    required String initialPassword,
    required VehicleType vehicleType,
    required String vehiclePlate,
    int? age,
  }) async {
    final phone = normalizePhone(rawPhone);
    final email = driverEmailForPhone(rawPhone);
    final plate = vehiclePlate.trim().toUpperCase();

    final response = await client.auth.signUp(
      email: email,
      password: initialPassword,
      data: {
        'full_name': fullName.trim(),
        'phone': phone,
        'age': age,
        'role': 'driver',
        'vehicle_type': vehicleType.dbValue,
        'vehicle_plate': plate,
      },
    );

    final user = response.user;
    if (user == null || response.session == null) {
      throw Exception(
        'Impossible de créer le chauffeur (numéro déjà utilisé).',
      );
    }

    final now = _now();
    Object? insertError;
    try {
      await _upsertUserRow(
        id: user.id,
        email: email,
        fullName: fullName.trim(),
        phone: phone,
        role: UserRole.driver,
        age: age,
        now: now,
      );
      await _insertDriverRows(
        userId: user.id,
        fullName: fullName.trim(),
        phone: phone,
        vehicleType: vehicleType,
        vehiclePlate: plate,
        now: now,
      );
    } catch (error) {
      insertError = error;
    }

    try {
      await client.auth.signOut();
      await client.auth.signInWithPassword(
        email: adminEmail,
        password: adminPassword,
      );
    } catch (_) {
      throw Exception(
        'Chauffeur créé, mais la session administrateur a expiré. Reconnectez-vous.',
      );
    }

    if (insertError != null) throw insertError;
  }

  static Future<DriverProfile?> fetchDriverProfile(String userId) async {
    try {
      final row = await client
          .from('drivers')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
      if (row == null) return null;
      final plate =
          (row['vehicle_plate'] ?? row['license_plate'] ?? '').toString();
      return DriverProfile(
        id: '${row['id']}',
        vehicleType: vehicleTypeFrom(row['vehicle_type'], plate: plate),
        vehiclePlate: plate,
      );
    } catch (error) {
      debugPrint('fetchDriverProfile: $error');
      return null;
    }
  }

  static Future<List<DriverTrip>> fetchTrips() async {
    final rows = await client
        .from('trips')
        .select()
        .order('created_at', ascending: false);
    return rows
        .map((row) => DriverTrip.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  static Stream<List<DriverTrip>> streamTrips() {
    return client
        .from('trips')
        .stream(primaryKey: ['id'])
        .map(
          (rows) => rows
              .map((row) => DriverTrip.fromMap(Map<String, dynamic>.from(row)))
              .toList(),
        );
  }

  /// Trajets proposant de la capacite restante (partage de retour / backhaul).
  static Future<List<BackhaulTrip>> fetchBackhaulTrips() async {
    final rows = await client
        .from('trips')
        .select()
        .gt('available_capacity', 0)
        .order('departure_time', ascending: true);
    return rows
        .map((row) => BackhaulTrip.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  static Stream<List<BackhaulTrip>> streamBackhaulTrips() {
    return client
        .from('trips')
        .stream(primaryKey: ['id'])
        .map(
          (rows) => rows
              .map(
                (row) => BackhaulTrip.fromMap(
                  Map<String, dynamic>.from(row),
                ),
              )
              .toList(),
        );
  }

  /// Reserve du poids sur un trajet. L'operation est atomique cote serveur :
  /// verrouillage de la ligne, verification de la capacite, mise a jour des
  /// champs available_capacity / occupied_capacity / status.
  static Future<void> bookBackhaulCapacity({
    required String tripId,
    required double weightKg,
  }) async {
    await client.rpc(
      'book_backhaul_capacity',
      params: {'p_trip_id': tripId, 'p_weight': weightKg},
    );
  }

  static Future<List<Shipment>> fetchShipments() async {
    final rows = await client
        .from('shipments')
        .select()
        .order('created_at', ascending: false);
    return rows
        .map((row) => Shipment.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  static Stream<List<Shipment>> streamShipments() {
    return client
        .from('shipments')
        .stream(primaryKey: ['id'])
        .map(
          (rows) => rows
              .map((row) => Shipment.fromMap(Map<String, dynamic>.from(row)))
              .toList(),
        );
  }

  static Future<Shipment> createShipment({
    required AppUser shipper,
    required String origin,
    required String destination,
    required String cargoDescription,
    required double weightTons,
    required int amountFcfa,
    required VehicleType requiredVehicle,
  }) async {
    final now = _now();
    final id = _uuid.v4();
    final tracking =
        'NV-${DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase()}';

    final row = await client
        .from('shipments')
        .insert({
          'id': id,
          'tracking_code': tracking,
          'origin': origin.trim(),
          'destination': destination.trim(),
          'cargo_description': cargoDescription.trim(),
          'weight_tons': weightTons,
          'total_cash_amount_fcfa': amountFcfa,
          'price': amountFcfa,
          'required_vehicle_type': requiredVehicle.dbValue,
          'status': 'pending',
          'trader_id': shipper.id,
          'shipper_id': shipper.id,
          'shipper_name': shipper.fullName,
          'shipper_phone': shipper.phone,
          'updated_at': now,
        })
        .select()
        .single();

    return Shipment.fromMap(Map<String, dynamic>.from(row));
  }

  static Future<void> acceptShipment({
    required Shipment shipment,
    required AppUser driver,
    required DriverProfile profile,
  }) async {
    final now = _now();
    await client
        .from('shipments')
        .update({
          'status': 'assigned',
          'driver_id': profile.id,
          'driver_name': driver.fullName,
          'driver_phone': driver.phone,
          'truck_plate': profile.vehiclePlate,
          'accepted_at': now,
          'updated_at': now,
        })
        .eq('id', shipment.id);
  }

  static Future<void> updateShipmentStatus({
    required Shipment shipment,
    required String status,
  }) async {
    final now = _now();
    final normalized = status.trim().toLowerCase();
    final data = <String, dynamic>{'status': normalized, 'updated_at': now};
    if (normalized == 'arrived' || normalized == 'delivered') {
      data['arrived_at'] = shipment.arrivedAt?.toUtc().toIso8601String() ?? now;
    }
    if (normalized == 'delivered') {
      data['delivered_at'] = now;
    }
    await client.from('shipments').update(data).eq('id', shipment.id);
  }

  static Future<void> updateDriverLocation({
    required AppUser driver,
    required double latitude,
    required double longitude,
  }) async {
    final now = _now();
    await client
        .from('drivers')
        .update({
          'current_lat': latitude,
          'current_lon': longitude,
          'updated_at': now,
        })
        .eq('user_id', driver.id);
    await client
        .from('trips')
        .update({
          'latitude': latitude,
          'longitude': longitude,
          'updated_at': now,
        })
        .eq('driver_id', driver.id);
  }

  static String describeError(Object error) {
    if (error is PostgrestException) {
      final message = error.message;
      if (error.code == '42703' ||
          error.code == 'PGRST204' ||
          message.contains('does not exist')) {
        return 'La base de données doit être mise à jour : exécutez supabase/setup_all.sql dans Supabase.';
      }
      if (error.code == '42501' ||
          message.toLowerCase().contains('row-level security')) {
        return 'Accès refusé par la sécurité de la base (RLS). Vérifiez le script SQL.';
      }
      if (error.code == '23505') {
        return 'Cet enregistrement existe déjà.';
      }
      if (error.code == 'PGRST202') {
        return 'Fonction SQL des notifications absente : exécutez le script SQL.';
      }
      return message;
    }
    if (error is AuthException) {
      return error.message;
    }
    final text = error.toString();
    if (text.startsWith('Exception: ')) {
      return text.substring('Exception: '.length);
    }
    return text;
  }
}
