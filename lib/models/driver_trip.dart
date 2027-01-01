import 'package:material_ui/material_ui.dart';

enum VehicleType { truck, tricycle }

extension VehicleTypeX on VehicleType {
  String get dbValue => name;

  String get labelFr => this == VehicleType.truck ? 'Camion' : 'Tricycle';

  IconData get icon =>
      this == VehicleType.truck ? Icons.local_shipping : Icons.electric_rickshaw;
}

VehicleType vehicleTypeFrom(Object? raw, {String? plate}) {
  final value = (raw ?? '').toString().trim().toLowerCase();
  if (value.contains('tricyc')) return VehicleType.tricycle;
  if (value == 'truck' || value == 'camion') return VehicleType.truck;
  if (plate != null && plate.toUpperCase().contains('TRI')) {
    return VehicleType.tricycle;
  }
  return VehicleType.truck;
}

class DriverProfile {
  const DriverProfile({
    required this.id,
    required this.vehicleType,
    required this.vehiclePlate,
  });

  /// Identifiant de la ligne public.drivers (utilise par shipments.driver_id).
  final String id;
  final VehicleType vehicleType;
  final String vehiclePlate;
}

class DriverTrip {
  const DriverTrip({
    required this.id,
    required this.driverName,
    required this.truckPlate,
    required this.vehicleType,
    required this.latitude,
    required this.longitude,
    required this.destination,
    required this.status,
    this.createdAt,
    this.driverId,
  });

  final String id;
  final String? driverId;
  final String driverName;
  final String truckPlate;
  final VehicleType vehicleType;
  final double latitude;
  final double longitude;
  final String destination;
  final String status;
  final DateTime? createdAt;

  bool get isAvailable {
    final value = status.trim().toLowerCase();
    return value == 'available' || value == 'disponible';
  }

  factory DriverTrip.fromMap(Map<String, dynamic> map) {
    final plate = (map['truck_plate'] ?? '').toString();
    return DriverTrip(
      id: '${map['id']}',
      driverId: map['driver_id']?.toString(),
      driverName: (map['driver_name'] ?? 'Chauffeur NAVI').toString(),
      truckPlate: plate,
      vehicleType: vehicleTypeFrom(map['vehicle_type'], plate: plate),
      latitude: _toDouble(map['latitude']),
      longitude: _toDouble(map['longitude']),
      destination: (map['destination'] ?? '').toString(),
      status: (map['status'] ?? '').toString(),
      createdAt: _toDate(map['created_at']),
    );
  }
}

double _toDouble(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse('$value') ?? 0;
}

DateTime? _toDate(Object? value) {
  if (value == null) return null;
  return DateTime.tryParse('$value');
}
