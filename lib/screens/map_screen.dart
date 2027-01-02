import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/app_user.dart';
import '../models/driver_trip.dart';
import '../services/supabase_service.dart';
import '../theme.dart';
import '../widgets/vehicle_marker.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.user, this.fullscreen = false});

  final AppUser user;
  final bool fullscreen;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen>
    with SingleTickerProviderStateMixin {
  static const LatLng _regionCenter = LatLng(10.5350, -6.6950);
  static const LatLng _defaultMerchantPoint = LatLng(10.5600, -6.7600);

  final MapController _mapController = MapController();
  late final AnimationController _truckController;
  List<DriverTrip> _trips = [];
  bool _loadingTrips = true;
  String? _tripsError;
  StreamSubscription<List<DriverTrip>>? _tripsSub;
  Timer? _refreshTimer;
  LatLng _merchantPos = _defaultMerchantPoint;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _truckController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
    _loadTrips();
    _subscribeTrips();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _loadTrips(silent: true),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _tripsSub?.cancel();
    _truckController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  LatLng get _merchantPosition => widget.user.isShipper
      ? _merchantPos
      : _defaultMerchantPoint;

  void _subscribeTrips() {
    try {
      _tripsSub = SupabaseService.streamTrips().listen(
        (rows) {
          if (!mounted) return;
          setState(() {
            _trips = rows;
            _loadingTrips = false;
            _tripsError = null;
          });
        },
        onError: (Object error) {
          debugPrint('trips stream: $error');
        },
      );
    } catch (error) {
      debugPrint('trips subscribe: $error');
    }
  }

  Future<void> _loadTrips({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() => _loadingTrips = true);
    }
    try {
      final rows = await SupabaseService.fetchTrips();
      if (!mounted) return;
      setState(() {
        _trips = rows;
        _loadingTrips = false;
        _tripsError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingTrips = false;
        if (_trips.isEmpty) {
          _tripsError = SupabaseService.describeError(error);
        }
      });
    }
  }

  Future<void> _locate() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showMessage('La localisation est désactivée. Activez le GPS.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showMessage('Permission de localisation refusée.');
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);

      if (widget.user.isShipper) {
        setState(() => _merchantPos = point);
      } else {
        await SupabaseService.updateDriverLocation(
          driver: widget.user,
          latitude: point.latitude,
          longitude: point.longitude,
        );
        if (mounted) setState(() => _merchantPos = point);
      }
      if (mounted) {
        try {
          _mapController.move(point, 13);
        } catch (_) {}
      }
      _showMessage(
        widget.user.isShipper
            ? 'Position du marchand mise à jour.'
            : 'Votre position a été mise à jour.',
      );
    } catch (error) {
      _showMessage('Localisation indisponible : ${SupabaseService.describeError(error)}');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  double _distanceMeters(DriverTrip trip) {
    return const Distance().as(
      LengthUnit.Meter,
      _merchantPosition,
      LatLng(trip.latitude, trip.longitude),
    );
  }

  LatLng _interpolate(LatLng a, LatLng b, double t) {
    return LatLng(
      a.latitude + (b.latitude - a.latitude) * t,
      a.longitude + (b.longitude - a.longitude) * t,
    );
  }

  void _openFullscreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MapScreen(user: widget.user, fullscreen: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final merchant = _merchantPosition;
    final available = _trips.where((trip) {
      if (!trip.isAvailable) return false;
      if (widget.user.isDriver && trip.driverId == widget.user.id) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => _distanceMeters(a).compareTo(_distanceMeters(b)));
    final nearest = available.isEmpty ? null : available.first;
    final nearestDistance = nearest == null ? null : _distanceMeters(nearest);

    final markers = <Marker>[
      Marker(
        point: merchant,
        width: 94,
        height: 86,
        child: MerchantMapMarker(
          label: widget.user.isShipper ? 'Ma position' : 'Marchand',
        ),
      ),
      for (final trip in _trips)
        if (trip.latitude != 0 || trip.longitude != 0)
          Marker(
            point: LatLng(trip.latitude, trip.longitude),
            width: trip.id == nearest?.id ? 100 : 90,
            height: trip.id == nearest?.id ? 96 : 88,
            child: DriverMapMarker(
              trip: trip,
              highlighted: trip.id == nearest?.id,
            ),
          ),
    ];

    final topInset = widget.fullscreen
        ? MediaQuery.of(context).padding.top
        : 0.0;
    final mapContent = Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _regionCenter,
            initialZoom: 12.0,
            minZoom: 3,
            maxZoom: 19,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'ml.navi.navi_app',
              maxZoom: 19,
            ),
            if (nearest != null)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: [
                      merchant,
                      LatLng(nearest.latitude, nearest.longitude),
                    ],
                    strokeWidth: 4,
                    color: NaviColors.navy,
                  ),
                ],
            ),
            MarkerLayer(markers: markers),
            AnimatedBuilder(
              animation: _truckController,
              builder: (context, _) {
                if (nearest == null) return const SizedBox.shrink();
                final point = _interpolate(
                  merchant,
                  LatLng(nearest.latitude, nearest.longitude),
                  _truckController.value,
                );
                return MarkerLayer(
                  markers: [
                    Marker(
                      point: point,
                      width: 50,
                      height: 50,
                      child: const MovingTruckMarker(),
                    ),
                  ],
                );
              },
            ),
            SafeArea(
              child: ExpandableAttributionLayer(
                alignment: Alignment.bottomLeft,
                expandedBuilder: (context) => const Text(
                  '© OpenStreetMap contributors',
                  style: TextStyle(fontSize: 11, color: Colors.black87),
                ),
              ),
            ),
          ],
        ),
        Positioned(
          top: topInset + (widget.fullscreen ? 64 : 12),
          left: 12,
          right: 12,
          child: _NearestDriverCard(
            driver: nearest,
            distanceMeters: nearestDistance,
            loading: _loadingTrips,
            error: _tripsError,
            onRefresh: () => _loadTrips(),
            onFullscreen: widget.fullscreen ? null : _openFullscreen,
          ),
        ),
        Positioned(
          right: 12,
          bottom: 28 +
              (widget.fullscreen ? MediaQuery.of(context).padding.bottom : 0),
          child: FloatingActionButton.extended(
            heroTag: widget.fullscreen
                ? 'navi_locate_fullscreen'
                : 'navi_locate_map',
            onPressed: _locating ? null : _locate,
            backgroundColor: NaviColors.navy,
            foregroundColor: Colors.white,
            icon: _locating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.my_location),
            label: Text(
              widget.user.isShipper ? 'Ma position' : 'Mettre à jour ma position',
            ),
          ),
        ),
      ],
    );

    if (!widget.fullscreen) return mapContent;

    return Scaffold(
      backgroundColor: NaviColors.background,
      body: Stack(
        children: [
          Positioned.fill(child: mapContent),
          Positioned(
            top: topInset + 12,
            left: 12,
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(),
              elevation: 4,
              child: IconButton(
                tooltip: 'Retour',
                icon: const Icon(Icons.arrow_back, color: NaviColors.navy),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NearestDriverCard extends StatelessWidget {
  const _NearestDriverCard({
    required this.driver,
    required this.distanceMeters,
    required this.loading,
    required this.error,
    required this.onRefresh,
    this.onFullscreen,
  });

  final DriverTrip? driver;
  final double? distanceMeters;
  final bool loading;
  final String? error;
  final VoidCallback onRefresh;
  final VoidCallback? onFullscreen;

  String _distanceLabel() {
    final meters = distanceMeters ?? 0;
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  @override
  Widget build(BuildContext context) {
    final nearest = driver;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: NaviColors.navy.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.route, color: NaviColors.navy),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: nearest == null
                    ? Row(
                        children: [
                          if (loading)
                            const Padding(
                              padding: EdgeInsets.only(right: 8),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                          Expanded(
                            child: Text(
                              loading
                                  ? 'Recherche de chauffeurs...'
                                  : 'Aucun chauffeur disponible pour le moment',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: NaviColors.textDark,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Chauffeur le plus proche',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: NaviColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${nearest.driverName} • ${nearest.vehicleType.labelFr}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: NaviColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${nearest.truckPlate} • ${_distanceLabel()} • ${nearest.destination}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: NaviColors.textMuted,
                            ),
                          ),
                        ],
                      ),
              ),
              IconButton(
                onPressed: onRefresh,
                tooltip: 'Actualiser',
                icon: const Icon(Icons.refresh, color: NaviColors.navy),
              ),
              if (onFullscreen != null)
                IconButton(
                  onPressed: onFullscreen,
                  tooltip: 'Plein écran',
                  icon: const Icon(Icons.fullscreen, color: NaviColors.navy),
                ),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(
              error!,
              style: const TextStyle(color: Color(0xFFB45309), fontSize: 11),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: const [
              _LegendDot(color: NaviColors.green, label: 'Marchand'),
              _LegendDot(color: Color(0xFFFFB300), label: 'Camion'),
              _LegendDot(color: Color(0xFF1E88E5), label: 'Tricycle'),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: NaviColors.textMuted,
          ),
        ),
      ],
    );
  }
}
