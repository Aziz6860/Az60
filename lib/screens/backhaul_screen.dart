import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/app_user.dart';
import '../models/backhaul_trip.dart';
import '../models/driver_trip.dart';
import '../models/shipment.dart';
import '../services/supabase_service.dart';
import '../theme.dart';

class BackhaulScreen extends StatefulWidget {
  const BackhaulScreen({super.key, required this.user});

  final AppUser user;

  @override
  State<BackhaulScreen> createState() => _BackhaulScreenState();
}

class _BackhaulScreenState extends State<BackhaulScreen> {
  final _originController = TextEditingController(text: 'Kadiolo');
  final _destinationController = TextEditingController(text: 'Sikasso');

  List<BackhaulTrip> _trips = [];
  bool _loading = true;
  String? _error;
  StreamSubscription<List<BackhaulTrip>>? _tripsSub;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _subscribe();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _tripsSub?.cancel();
    _originController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  void _subscribe() {
    try {
      _tripsSub = SupabaseService.streamBackhaulTrips().listen(
        (rows) {
          if (!mounted) return;
          setState(() {
            _trips = rows.where((trip) => trip.availableCapacity > 0).toList();
            _loading = false;
            _error = null;
          });
        },
        onError: (Object error) {
          debugPrint('backhaul stream: $error');
        },
      );
    } catch (error) {
      debugPrint('backhaul subscribe: $error');
    }
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() => _loading = true);
    }
    try {
      final rows = await SupabaseService.fetchBackhaulTrips();
      if (!mounted) return;
      setState(() {
        _trips = rows;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_trips.isEmpty) {
          _error = SupabaseService.describeError(error);
        }
      });
    }
  }

  Future<void> _search() async {
    FocusScope.of(context).unfocus();
    await _load();
  }

  bool _matchesRoute(BackhaulTrip trip) {
    final origin = _originController.text.trim().toLowerCase();
    final destination = _destinationController.text.trim().toLowerCase();
    if (origin.isNotEmpty && !trip.origin.toLowerCase().contains(origin)) {
      return false;
    }
    if (destination.isNotEmpty &&
        !trip.destination.toLowerCase().contains(destination)) {
      return false;
    }
    return true;
  }

  List<BackhaulTrip> get _filteredTrips {
    final items = _trips
        .where((trip) => trip.isAvailable && _matchesRoute(trip))
        .toList();
    items.sort((a, b) {
      final da = a.departureTime;
      final db = b.departureTime;
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return da.compareTo(db);
    });
    return items;
  }

  Future<bool> _book(BackhaulTrip trip, double weightKg) async {
    try {
      await SupabaseService.bookBackhaulCapacity(
        tripId: trip.id,
        weightKg: weightKg,
      );
      _snack(
        'Réservation confirmée : ${formatKilograms(weightKg)} sur ${trip.origin} → ${trip.destination}.',
      );
      await _load(silent: true);
      return true;
    } catch (error) {
      _snack(SupabaseService.describeError(error));
      await _load(silent: true);
      return false;
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    final items = _filteredTrips;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        _SearchCard(
          originController: _originController,
          destinationController: _destinationController,
          onSearch: _search,
        ),
        if (!widget.user.isShipper) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 18, color: NaviColors.navy),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'La réservation de capacité est réservée aux commerçants.',
                    style: TextStyle(fontSize: 12, color: NaviColors.navyDark, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            const Icon(Icons.handshake_outlined, color: NaviColors.navy, size: 20),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Trajets disponibles (${items.length})',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: NaviColors.textDark,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_loading && _trips.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null && _trips.isEmpty)
          _ErrorCard(message: _error!, onRetry: _load)
        else if (items.isEmpty)
          const _EmptyBackhaul()
        else
          for (final trip in items)
            _BackhaulCard(
              key: ValueKey(trip.id),
              trip: trip,
              canBook: widget.user.isShipper,
              onBook: _book,
            ),
      ],
    );
  }
}

class _SearchCard extends StatelessWidget {
  const _SearchCard({
    required this.originController,
    required this.destinationController,
    required this.onSearch,
  });

  final TextEditingController originController;
  final TextEditingController destinationController;
  final Future<void> Function() onSearch;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: NaviColors.border),
        boxShadow: [
          BoxShadow(
            color: NaviColors.navy.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.handshake, color: NaviColors.navy),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Partage de retour (Backhaul)',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: NaviColors.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Réservez l\'espace libre d\'un camion ou d\'un tricycle sur votre itinéraire.',
            style: TextStyle(fontSize: 12, color: NaviColors.textMuted, height: 1.35),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: originController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Départ',
                    hintText: 'Ex. : Kadiolo',
                    prefixIcon: Icon(Icons.trip_origin, color: NaviColors.green),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: destinationController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => onSearch(),
                  decoration: const InputDecoration(
                    labelText: 'Destination',
                    hintText: 'Ex. : Sikasso',
                    prefixIcon: Icon(Icons.location_on_outlined, color: NaviColors.navy),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onSearch,
            icon: const Icon(Icons.search),
            label: const Text('Rechercher les trajets'),
          ),
        ],
      ),
    );
  }
}

class _BackhaulCard extends StatefulWidget {
  const _BackhaulCard({
    super.key,
    required this.trip,
    required this.canBook,
    required this.onBook,
  });

  final BackhaulTrip trip;
  final bool canBook;
  final Future<bool> Function(BackhaulTrip trip, double weightKg) onBook;

  @override
  State<_BackhaulCard> createState() => _BackhaulCardState();
}

class _BackhaulCardState extends State<_BackhaulCard> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  bool _booking = false;

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final weight = double.parse(
      _weightController.text.trim().replaceAll(',', '.'),
    );
    setState(() => _booking = true);
    final ok = await widget.onBook(widget.trip, weight);
    if (!mounted) return;
    setState(() => _booking = false);
    if (ok) _weightController.clear();
  }

  String _departureLabel() {
    final date = widget.trip.departureTime;
    if (date == null) return 'Départ à confirmer';
    return 'Départ : ${DateFormat('dd/MM/yyyy HH:mm').format(date.toLocal())}';
  }

  String _priceLabel() {
    final price = widget.trip.pricePerKg;
    if (price == price.roundToDouble()) {
      return '${formatFcfa(price.round())} / kg';
    }
    return '${price.toStringAsFixed(2).replaceAll('.', ',')} FCFA / kg';
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    final vehicleColor = trip.vehicleType == VehicleType.truck
        ? const Color(0xFFFFB300)
        : const Color(0xFF1E88E5);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: NaviColors.border),
        boxShadow: [
          BoxShadow(
            color: NaviColors.navy.withValues(alpha: 0.05),
            blurRadius: 14,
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
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: vehicleColor.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(trip.vehicleType.icon, color: NaviColors.navy, size: 24),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trip.driverName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: NaviColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${trip.truckPlate.isEmpty ? 'Plaque non renseignée' : trip.truckPlate} • ${trip.vehicleType.labelFr}',
                      style: const TextStyle(fontSize: 12, color: NaviColors.textMuted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: NaviColors.navy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _priceLabel(),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: NaviColors.navy,
                      ),
                    ),
                    const Text(
                      'prix par kg',
                      style: TextStyle(fontSize: 9, color: NaviColors.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.trip_origin, color: NaviColors.green, size: 15),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  trip.origin.isEmpty ? '—' : trip.origin,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: NaviColors.textDark,
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.arrow_forward, size: 15, color: NaviColors.textMuted),
              ),
              const Icon(Icons.location_on, color: NaviColors.navy, size: 15),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  trip.destination.isEmpty ? '—' : trip.destination,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: NaviColors.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.schedule, size: 14, color: NaviColors.textMuted),
              const SizedBox(width: 5),
              Text(
                _departureLabel(),
                style: const TextStyle(fontSize: 12, color: NaviColors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Capacité',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: NaviColors.textDark,
                ),
              ),
              Text(
                '${formatKilograms(trip.occupiedCapacity)} occupés / ${formatKilograms(trip.totalCapacity)}',
                style: const TextStyle(fontSize: 11, color: NaviColors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: trip.fillRatio,
              minHeight: 8,
              backgroundColor: const Color(0xFFE2E8F0),
              color: trip.fillRatio >= 0.9 ? const Color(0xFFD97706) : NaviColors.navy,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: NaviColors.green.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Espace restant',
                        style: TextStyle(fontSize: 10, color: NaviColors.textMuted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatKilograms(trip.availableCapacity),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: NaviColors.green,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Occupé',
                        style: TextStyle(fontSize: 10, color: NaviColors.textMuted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatKilograms(trip.occupiedCapacity),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: NaviColors.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (widget.canBook) ...[
            const SizedBox(height: 14),
            Form(
              key: _formKey,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _weightController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Poids à réserver (kg)',
                        hintText: 'Ex. : 500',
                        isDense: true,
                      ),
                      validator: (value) {
                        final weight = double.tryParse(
                          (value ?? '').trim().replaceAll(',', '.'),
                        );
                        if (weight == null || weight <= 0) return 'Poids invalide';
                        if (weight > trip.availableCapacity) {
                          return 'Max ${formatKilograms(trip.availableCapacity)}';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: _booking ? null : _submit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(106, 52),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      child: _booking
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2.3, color: Colors.white),
                            )
                          : const Text('Réserver'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyBackhaul extends StatelessWidget {
  const _EmptyBackhaul();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: NaviColors.border),
      ),
      child: const Column(
        children: [
          Icon(Icons.local_shipping_outlined, size: 46, color: NaviColors.textMuted),
          SizedBox(height: 12),
          Text(
            'Aucun trajet disponible sur cet itinéraire',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: NaviColors.textDark,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Modifiez le départ ou la destination, ou réessayez plus tard.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: NaviColors.textMuted, height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function({bool silent}) onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off, color: Color(0xFFDC2626), size: 36),
          const SizedBox(height: 10),
          const Text(
            'Impossible de charger les trajets',
            style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF991B1B)),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Color(0xFF991B1B), height: 1.4),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => onRetry(silent: false),
            icon: const Icon(Icons.refresh),
            label: const Text('Réessayer'),
          ),
        ],
      ),
    );
  }
}
