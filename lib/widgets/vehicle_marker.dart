import 'package:material_ui/material_ui.dart';

import '../models/driver_trip.dart';
import '../theme.dart';

/// Point vert : position du commercant.
class MerchantMapMarker extends StatelessWidget {
  const MerchantMapMarker({super.key, this.label = 'Marchand'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: NaviColors.green, width: 3),
            boxShadow: [
              BoxShadow(
                color: NaviColors.green.withValues(alpha: 0.35),
                blurRadius: 12,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Center(
            child: Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(
                color: NaviColors.green,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.storefront, color: Colors.white, size: 14),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: NaviColors.green,
            ),
          ),
        ),
      ],
    );
  }
}

/// Chauffeur : camion avec couronne doree, tricycle avec couronne bleue.
class DriverMapMarker extends StatelessWidget {
  const DriverMapMarker({
    super.key,
    required this.trip,
    this.highlighted = false,
  });

  final DriverTrip trip;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final crownColor = trip.vehicleType == VehicleType.truck
        ? const Color(0xFFFFB300)
        : const Color(0xFF1E88E5);
    final size = highlighted ? 46.0 : 40.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: trip.isAvailable
                    ? crownColor
                    : const Color(0xFFCBD5E1),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white,
                  width: highlighted ? 4 : 3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: crownColor.withValues(
                      alpha: highlighted ? 0.55 : 0.28,
                    ),
                    blurRadius: highlighted ? 14 : 7,
                    spreadRadius: highlighted ? 2 : 0,
                  ),
                ],
              ),
              child: Icon(
                trip.vehicleType.icon,
                color: trip.isAvailable ? Colors.white : NaviColors.textMuted,
                size: highlighted ? 25 : 21,
              ),
            ),
            Positioned(
              top: -6,
              right: -6,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: crownColor, width: 1.5),
                ),
                child: Icon(
                  Icons.workspace_premium,
                  color: crownColor,
                  size: 11,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Container(
          constraints: const BoxConstraints(maxWidth: 82),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: crownColor.withValues(alpha: 0.55)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 5,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            trip.truckPlate.isEmpty ? trip.driverName : trip.truckPlate,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 8,
              fontWeight: FontWeight.w800,
              color: NaviColors.textDark,
            ),
          ),
        ),
      ],
    );
  }
}

/// Petite camionnette qui se deplace le long du trajet (A -> B).
class MovingTruckMarker extends StatelessWidget {
  const MovingTruckMarker({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: const Color(0xFFFFB300),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFB300).withValues(alpha: 0.55),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: const Icon(
        Icons.local_shipping,
        color: Colors.white,
        size: 22,
      ),
    );
  }
}
