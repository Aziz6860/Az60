import 'driver_trip.dart';

class BackhaulTrip {
  const BackhaulTrip({
    required this.id,
    required this.driverName,
    required this.truckPlate,
    required this.vehicleType,
    required this.origin,
    required this.destination,
    required this.totalCapacity,
    required this.occupiedCapacity,
    required this.availableCapacity,
    required this.pricePerKg,
    required this.status,
    this.departureTime,
  });

  final String id;
  final String driverName;
  final String truckPlate;
  final VehicleType vehicleType;
  final String origin;
  final String destination;
  final DateTime? departureTime;
  final double totalCapacity;
  final double occupiedCapacity;
  final double availableCapacity;
  final double pricePerKg;
  final String status;

  bool get isAvailable =>
      status.trim().toLowerCase() == 'available' && availableCapacity > 0;

  double get fillRatio {
    if (totalCapacity <= 0) return 0;
    return (occupiedCapacity / totalCapacity).clamp(0.0, 1.0);
  }

  factory BackhaulTrip.fromMap(Map<String, dynamic> map) {
    final plate = (map['truck_plate'] ?? '').toString();
    return BackhaulTrip(
      id: '${map['id']}',
      driverName: (map['driver_name'] ?? 'Chauffeur NAVI').toString(),
      truckPlate: plate,
      vehicleType: vehicleTypeFrom(map['vehicle_type'], plate: plate),
      origin: (map['origin'] ?? '').toString(),
      destination: (map['destination'] ?? '').toString(),
      departureTime: _toDate(map['departure_time']),
      totalCapacity: _toDouble(map['total_capacity']),
      occupiedCapacity: _toDouble(map['occupied_capacity']),
      availableCapacity: _toDouble(map['available_capacity']),
      pricePerKg: _toDouble(map['price_per_kg']),
      status: (map['status'] ?? 'available').toString(),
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

String formatKilograms(num kg) {
  final whole = kg == kg.roundToDouble();
  final text = whole
      ? kg.round().toString()
      : kg.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  final parts = text.split('.');
  final digits = parts[0];
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(digits[i]);
  }
  final fraction = parts.length > 1 ? '.${parts[1]}' : '';
  return '$buffer$fraction kg';
}
