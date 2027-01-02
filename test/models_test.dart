import 'package:flutter_test/flutter_test.dart';
import 'package:navi_app/models/app_user.dart';
import 'package:navi_app/models/backhaul_trip.dart';
import 'package:navi_app/models/driver_trip.dart';
import 'package:navi_app/models/shipment.dart';
import 'package:navi_app/services/supabase_service.dart';

void main() {
  test('email chauffeur derive du telephone (\${phone}@navi-driver.com)', () {
    expect(
      SupabaseService.driverEmailForPhone('76 54 32 10'),
      '22376543210@navi-driver.com',
    );
    expect(
      SupabaseService.driverEmailForPhone('+223 76 54 32 10'),
      '22376543210@navi-driver.com',
    );
    expect(
      SupabaseService.driverEmailForPhone('99990001'),
      '22399990001@navi-driver.com',
    );
  });

  test('email commercant derive du telephone', () {
    expect(
      SupabaseService.merchantEmailForPhone('76543210'),
      '22376543210@navi-merchant.com',
    );
  });

  test('type de vehicule deduit de la plaque si la colonne est absente', () {
    expect(vehicleTypeFrom(null, plate: 'ML-TRI-042'), VehicleType.tricycle);
    expect(vehicleTypeFrom('truck', plate: 'ML-9482-B2'), VehicleType.truck);
    expect(vehicleTypeFrom('tricycle', plate: ''), VehicleType.tricycle);
  });

  test('formatage FCFA', () {
    expect(formatFcfa(75000), '75 000 FCFA');
    expect(formatFcfa(1234567), '1 234 567 FCFA');
  });

  test('lecture d une expedition', () {
    final shipment = Shipment.fromMap({
      'id': 'abc',
      'status': 'pending',
      'origin': 'Bamako',
      'destination': 'Ségou',
      'tracking_code': 'NV-1',
      'cargo_description': 'Ciment',
      'weight_tons': 2.5,
      'total_cash_amount_fcfa': 75000,
      'required_vehicle_type': 'truck',
    });
    expect(shipment.isAvailable, isTrue);
    expect(shipment.statusLabelFr, 'Disponible');
    expect(shipment.weightTons, 2.5);
    expect(shipment.requiredVehicleLabelFr, 'Camion');
  });

  test('statuts Supabase (assigned, in_transit, arrived, delivered)', () {
    Shipment withStatus(String status) => Shipment.fromMap({
      'id': 'x',
      'status': status,
      'origin': 'Bamako',
      'destination': 'Ségou',
    });
    expect(withStatus('assigned').statusLabelFr, 'Acceptée');
    expect(withStatus('in_transit').statusLabelFr, 'En route');
    expect(withStatus('arrived').statusLabelFr, 'Arrivée sur place');
    expect(withStatus('delivered').statusLabelFr, 'Livrée');
    expect(withStatus('delivered').isDelivered, isTrue);
  });

  test('rôles base de données trader/driver', () {
    expect(UserRole.shipper.dbValue, 'trader');
    expect(UserRole.driver.dbValue, 'driver');
  });

  test('lecture d un trajet backhaul et capacites', () {
    final trip = BackhaulTrip.fromMap({
      'id': 'b1',
      'driver_name': 'Moussa Sanogo',
      'truck_plate': 'NAVI-BH-01',
      'vehicle_type': 'truck',
      'origin': 'Kadiolo',
      'destination': 'Sikasso',
      'departure_time': '2027-01-03T08:00:00+00:00',
      'total_capacity': 10000,
      'occupied_capacity': 4000,
      'available_capacity': 6000,
      'price_per_kg': 250,
      'status': 'available',
    });
    expect(trip.isAvailable, isTrue);
    expect(trip.vehicleType, VehicleType.truck);
    expect(trip.availableCapacity, 6000);
    expect(trip.pricePerKg, 250);
    expect(trip.fillRatio, closeTo(0.4, 0.0001));
    expect(trip.departureTime, isNotNull);
  });

  test('trajet plein ou sans capacite indisponible', () {
    final full = BackhaulTrip.fromMap({
      'id': 'b2',
      'total_capacity': 10000,
      'occupied_capacity': 10000,
      'available_capacity': 0,
      'price_per_kg': 250,
      'status': 'full',
    });
    expect(full.isAvailable, isFalse);
    expect(full.fillRatio, closeTo(1.0, 0.0001));
  });

  test('formatage des kilogrammes', () {
    expect(formatKilograms(6000), '6 000 kg');
    expect(formatKilograms(10000), '10 000 kg');
    expect(formatKilograms(2.5), '2.5 kg');
    expect(formatKilograms(0), '0 kg');
  });
}
