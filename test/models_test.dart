import 'package:flutter_test/flutter_test.dart';
import 'package:navi_app/models/app_user.dart';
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
}
