class Shipment {
  const Shipment({
    required this.id,
    required this.status,
    required this.origin,
    required this.destination,
    required this.trackingCode,
    required this.cargoDescription,
    required this.weightTons,
    required this.totalCashAmountFcfa,
    required this.requiredVehicleType,
    this.createdAt,
    this.shipperId,
    this.shipperName,
    this.shipperPhone,
    this.driverId,
    this.driverName,
    this.driverPhone,
    this.truckPlate,
    this.acceptedAt,
    this.arrivedAt,
    this.deliveredAt,
  });

  final String id;
  final DateTime? createdAt;
  final String status;
  final String origin;
  final String destination;
  final String trackingCode;
  final String cargoDescription;
  final double weightTons;
  final int totalCashAmountFcfa;
  final String requiredVehicleType;
  final String? shipperId;
  final String? shipperName;
  final String? shipperPhone;
  final String? driverId;
  final String? driverName;
  final String? driverPhone;
  final String? truckPlate;
  final DateTime? acceptedAt;
  final DateTime? arrivedAt;
  final DateTime? deliveredAt;

  String get normalizedStatus => status.trim().toLowerCase();

  bool get isAvailable =>
      normalizedStatus == 'pending' || normalizedStatus == 'available';

  bool get isDelivered => normalizedStatus == 'delivered';

  String get statusLabelFr {
    switch (normalizedStatus) {
      case 'pending':
      case 'available':
        return 'Disponible';
      case 'assigned':
      case 'accepted':
        return 'Acceptée';
      case 'in_transit':
        return 'En route';
      case 'arrived':
        return 'Arrivée sur place';
      case 'delivered':
        return 'Livrée';
      case 'cancelled':
        return 'Annulée';
      default:
        return status;
    }
  }

  String get requiredVehicleLabelFr =>
      requiredVehicleType.trim().toLowerCase().contains('tricyc')
      ? 'Tricycle'
      : 'Camion';

  factory Shipment.fromMap(Map<String, dynamic> map) {
    return Shipment(
      id: '${map['id']}',
      createdAt: _toDate(map['created_at']),
      status: (map['status'] ?? 'pending').toString(),
      origin: (map['origin'] ?? '').toString(),
      destination: (map['destination'] ?? '').toString(),
      trackingCode: (map['tracking_code'] ?? '').toString(),
      cargoDescription: (map['cargo_description'] ?? '').toString(),
      weightTons: _toDouble(map['weight_tons']),
      totalCashAmountFcfa: _toInt(map['total_cash_amount_fcfa']),
      requiredVehicleType: (map['required_vehicle_type'] ?? 'truck').toString(),
      shipperId: map['shipper_id']?.toString(),
      shipperName: map['shipper_name']?.toString(),
      shipperPhone: map['shipper_phone']?.toString(),
      driverId: map['driver_id']?.toString(),
      driverName: map['driver_name']?.toString(),
      driverPhone: map['driver_phone']?.toString(),
      truckPlate: map['truck_plate']?.toString(),
      acceptedAt: _toDate(map['accepted_at']),
      arrivedAt: _toDate(map['arrived_at']),
      deliveredAt: _toDate(map['delivered_at']),
    );
  }
}

double _toDouble(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse('$value') ?? 0;
}

int _toInt(Object? value) {
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? 0;
}

DateTime? _toDate(Object? value) {
  if (value == null) return null;
  return DateTime.tryParse('$value');
}

String formatFcfa(int amount) {
  final digits = amount.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write(' ');
    }
    buffer.write(digits[i]);
  }
  return '${amount < 0 ? '-' : ''}$buffer FCFA';
}
