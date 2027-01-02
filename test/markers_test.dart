import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:navi_app/models/driver_trip.dart';
import 'package:navi_app/theme.dart';
import 'package:navi_app/widgets/vehicle_marker.dart';

DriverTrip _trip(VehicleType type) {
  return DriverTrip(
    id: '1',
    driverName: 'Amadou Traoré',
    truckPlate: type == VehicleType.truck ? 'ML-9482-B2' : 'ML-TRI-042',
    vehicleType: type,
    latitude: 12.6392,
    longitude: -8.0029,
    destination: 'Ségou',
    status: 'available',
  );
}

Finder _coloredBox(Color color) {
  return find.byWidgetPredicate((widget) {
    if (widget is! Container) return false;
    final decoration = widget.decoration;
    return decoration is BoxDecoration && decoration.color == color;
  });
}

void main() {
  testWidgets('camion : icône camion + couronne dorée + plaque', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DriverMapMarker(
            trip: _trip(VehicleType.truck),
            highlighted: true,
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.local_shipping), findsOneWidget);
    expect(find.byIcon(Icons.workspace_premium), findsOneWidget);
    expect(_coloredBox(const Color(0xFFFFB300)), findsWidgets);
    expect(find.text('ML-9482-B2'), findsOneWidget);
  });

  testWidgets('tricycle : icône tricycle + couronne bleue', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DriverMapMarker(trip: _trip(VehicleType.tricycle)),
        ),
      ),
    );
    expect(find.byIcon(Icons.electric_rickshaw), findsOneWidget);
    expect(find.byIcon(Icons.workspace_premium), findsOneWidget);
    expect(_coloredBox(const Color(0xFF1E88E5)), findsWidgets);
    expect(find.text('ML-TRI-042'), findsOneWidget);
  });

  testWidgets('commerçant : point vert', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: MerchantMapMarker(label: 'Ma position')),
      ),
    );
    expect(find.byIcon(Icons.storefront), findsOneWidget);
    expect(_coloredBox(NaviColors.green), findsWidgets);
    expect(find.text('Ma position'), findsOneWidget);
  });

  testWidgets('camion en mouvement sur le trajet (A -> B)', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: MovingTruckMarker())),
      ),
    );
    expect(find.byIcon(Icons.local_shipping), findsOneWidget);
    expect(_coloredBox(const Color(0xFFFFB300)), findsWidgets);
  });
}
