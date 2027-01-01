import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/app_user.dart';
import '../models/driver_trip.dart';
import '../models/shipment.dart';
import '../services/supabase_service.dart';
import '../theme.dart';
import 'create_shipment_screen.dart';

class ShipmentsScreen extends StatefulWidget {
  const ShipmentsScreen({super.key, required this.user});

  final AppUser user;

  @override
  State<ShipmentsScreen> createState() => _ShipmentsScreenState();
}

class _ShipmentsScreenState extends State<ShipmentsScreen> {
  List<Shipment> _shipments = [];
  bool _loading = true;
  bool _actionLoading = false;
  String? _error;
  StreamSubscription<List<Shipment>>? _shipmentsSub;
  Timer? _refreshTimer;
  DriverProfile? _driverProfile;

  @override
  void initState() {
    super.initState();
    _load();
    _subscribe();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 25),
      (_) => _load(silent: true),
    );
    if (widget.user.isDriver) {
      _loadDriverProfile();
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _shipmentsSub?.cancel();
    super.dispose();
  }

  Future<void> _loadDriverProfile() async {
    final profile = await SupabaseService.fetchDriverProfile(widget.user.id);
    if (mounted) setState(() => _driverProfile = profile);
  }

  void _subscribe() {
    try {
      _shipmentsSub = SupabaseService.streamShipments().listen(
        (rows) {
          if (!mounted) return;
          setState(() {
            _shipments = rows;
            _loading = false;
            _error = null;
          });
        },
        onError: (Object error) {
          debugPrint('shipments stream: $error');
        },
      );
    } catch (error) {
      debugPrint('shipments subscribe: $error');
    }
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() => _loading = true);
    }
    try {
      final rows = await SupabaseService.fetchShipments();
      if (!mounted) return;
      setState(() {
        _shipments = rows;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_shipments.isEmpty) {
          _error = SupabaseService.describeError(error);
        }
      });
    }
  }

  List<Shipment> get _visibleShipments {
    if (widget.user.isShipper) {
      return _shipments
          .where((shipment) => shipment.shipperId == widget.user.id)
          .toList();
    }
    final driverRecordId = _driverProfile?.id;
    final mine = _shipments
        .where(
          (shipment) =>
              driverRecordId != null && shipment.driverId == driverRecordId,
        )
        .toList();
    final available = _shipments
        .where(
          (shipment) => shipment.isAvailable && shipment.driverId == null,
        )
        .toList();
    return [...mine, ...available];
  }

  Future<void> _openCreate() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreateShipmentScreen(user: widget.user),
      ),
    );
    if (created == true) {
      await _load(silent: true);
      if (mounted) {
        _snack('Expédition publiée. Les chauffeurs peuvent la voir.');
      }
    }
  }

  Future<void> _accept(Shipment shipment) async {
    if (_actionLoading) return;
    setState(() => _actionLoading = true);
    try {
      final profile = _driverProfile ??=
          await SupabaseService.fetchDriverProfile(widget.user.id);
      if (profile == null) {
        _snack(
          'Profil chauffeur introuvable. Reconnectez-vous ou contactez le commerçant.',
        );
        return;
      }
      await SupabaseService.acceptShipment(
        shipment: shipment,
        driver: widget.user,
        profile: profile,
      );
      if (!mounted) return;
      _snack('Expédition acceptée. Le commerçant a été notifié.');
      await _load(silent: true);
    } catch (error) {
      _snack(SupabaseService.describeError(error));
    } finally {
      if (mounted) setState(() => _actionLoading = false);
    }
  }

  Future<void> _advance(Shipment shipment, String status) async {
    if (_actionLoading) return;
    setState(() => _actionLoading = true);
    try {
      await SupabaseService.updateShipmentStatus(
        shipment: shipment,
        status: status,
      );
      if (!mounted) return;
      final message = switch (status) {
        'in_transit' => 'Trajet démarré. Le commerçant a été notifié.',
        'arrived' => 'Arrivée signalée. Le commerçant a été notifié.',
        'delivered' => 'Livraison confirmée. Le commerçant a été notifié.',
        _ => 'Statut mis à jour.',
      };
      _snack(message);
      await _load(silent: true);
    } catch (error) {
      _snack(SupabaseService.describeError(error));
    } finally {
      if (mounted) setState(() => _actionLoading = false);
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
    final items = _visibleShipments;

    if (_loading && _shipments.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _shipments.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          _Header(user: widget.user, count: 0, onCreate: _openCreate),
          const SizedBox(height: 24),
          _ErrorState(message: _error!, onRetry: _load),
        ],
      );
    }

    if (items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        children: [
          _Header(user: widget.user, count: 0, onCreate: _openCreate),
          const SizedBox(height: 24),
          _EmptyState(isDriver: widget.user.isDriver),
        ],
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      itemCount: items.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _Header(
              user: widget.user,
              count: items.length,
              onCreate: _openCreate,
            ),
          );
        }
        final shipment = items[index - 1];
        return _ShipmentCard(
          shipment: shipment,
          user: widget.user,
          driverRecordId: _driverProfile?.id,
          actionLoading: _actionLoading,
          onAccept: () => _accept(shipment),
          onAdvance: (status) => _advance(shipment, status),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.user, required this.count, required this.onCreate});

  final AppUser user;
  final int count;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    if (user.isShipper) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_circle_outline),
              label: const Text('Nouvelle expédition'),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            count == 0
                ? 'Mes expéditions'
                : 'Mes expéditions ($count)',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: NaviColors.textDark,
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: Text(
            'Demandes et courses ($count)',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: NaviColors.textDark,
            ),
          ),
        ),
        const Icon(Icons.swipe_down_alt, color: NaviColors.textMuted, size: 20),
      ],
    );
  }
}

class _ShipmentCard extends StatelessWidget {
  const _ShipmentCard({
    required this.shipment,
    required this.user,
    required this.driverRecordId,
    required this.actionLoading,
    required this.onAccept,
    required this.onAdvance,
  });

  final Shipment shipment;
  final AppUser user;
  final String? driverRecordId;
  final bool actionLoading;
  final VoidCallback onAccept;
  final ValueChanged<String> onAdvance;

  String _weightLabel() {
    if (shipment.weightTons == shipment.weightTons.roundToDouble()) {
      return '${shipment.weightTons.toInt()} t';
    }
    return '${shipment.weightTons.toStringAsFixed(1)} t';
  }

  @override
  Widget build(BuildContext context) {
    final s = shipment;
    final isMyDelivery =
        driverRecordId != null && s.driverId == driverRecordId;
    final canAccept = user.isDriver && s.isAvailable && s.driverId == null;
    final status = s.normalizedStatus;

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
              _StatusChip(status: s.status, label: s.statusLabelFr),
              const Spacer(),
              Text(
                s.trackingCode.isNotEmpty ? s.trackingCode : '#${s.id}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: NaviColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(Icons.trip_origin, color: NaviColors.green, size: 16),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s.origin.isEmpty ? '—' : s.origin,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: NaviColors.textDark,
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: Icon(Icons.arrow_forward, color: NaviColors.textMuted, size: 16),
              ),
              const Icon(Icons.location_on, color: NaviColors.navy, size: 16),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  s.destination.isEmpty ? '—' : s.destination,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: NaviColors.textDark,
                  ),
                ),
              ),
            ],
          ),
          if (s.cargoDescription.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              s.cargoDescription,
              style: const TextStyle(
                fontSize: 13,
                color: NaviColors.textDark,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _Meta(
                icon: Icons.scale_outlined,
                label: _weightLabel(),
              ),
              _Meta(
                icon: Icons.payments_outlined,
                label: formatFcfa(s.totalCashAmountFcfa),
              ),
              _Meta(
                icon: s.requiredVehicleLabelFr == 'Tricycle'
                    ? Icons.electric_rickshaw
                    : Icons.local_shipping,
                label: s.requiredVehicleLabelFr,
              ),
            ],
          ),
          if ((s.driverName ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.person_outline, size: 18, color: NaviColors.navy),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Chauffeur : ${s.driverName}${(s.truckPlate ?? '').isNotEmpty ? ' • ${s.truckPlate}' : ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: NaviColors.textDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (s.createdAt != null) ...[
            const SizedBox(height: 10),
            Text(
              DateFormat('dd/MM/yyyy HH:mm').format(s.createdAt!.toLocal()),
              style: const TextStyle(fontSize: 11, color: NaviColors.textMuted),
            ),
          ],
          if (canAccept) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: actionLoading ? null : onAccept,
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Accepter cette expédition'),
              ),
            ),
          ],
          if (isMyDelivery) ...[
            const SizedBox(height: 14),
            if (status == 'assigned')
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: actionLoading ? null : () => onAdvance('in_transit'),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Démarrer le trajet'),
                ),
              )
            else if (status == 'in_transit')
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: actionLoading ? null : () => onAdvance('arrived'),
                  icon: const Icon(Icons.location_on_outlined),
                  label: const Text('Marquer l\'arrivée'),
                ),
              )
            else if (status == 'arrived')
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: actionLoading ? null : () => onAdvance('delivered'),
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('Confirmer la livraison'),
                ),
              )
            else if (status == 'delivered')
              const Row(
                children: [
                  Icon(Icons.check_circle, color: NaviColors.green, size: 20),
                  SizedBox(width: 6),
                  Text(
                    'Livraison terminée',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: NaviColors.green,
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status, required this.label});

  final String status;
  final String label;

  Color get _color {
    switch (status.trim().toLowerCase()) {
      case 'pending':
      case 'available':
        return NaviColors.green;
      case 'assigned':
      case 'accepted':
        return const Color(0xFFD97706);
      case 'in_transit':
        return NaviColors.sky;
      case 'arrived':
        return const Color(0xFF7C3AED);
      case 'delivered':
        return const Color(0xFF0D9488);
      case 'cancelled':
        return const Color(0xFFDC2626);
      default:
        return NaviColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: NaviColors.textMuted),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: NaviColors.textMuted,
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.isDriver});

  final bool isDriver;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: NaviColors.border),
      ),
      child: Column(
        children: [
          Icon(
            isDriver ? Icons.local_shipping_outlined : Icons.inventory_2_outlined,
            size: 46,
            color: NaviColors.navy.withValues(alpha: 0.45),
          ),
          const SizedBox(height: 12),
          Text(
            isDriver
                ? 'Aucune course disponible'
                : 'Aucune expédition pour le moment',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: NaviColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isDriver
                ? 'Les nouvelles demandes des commerçants apparaîtront ici automatiquement.'
                : 'Appuyez sur « Nouvelle expédition » pour publier votre première demande.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: NaviColors.textMuted,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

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
            'Impossible de charger les expéditions',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: Color(0xFF991B1B),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF991B1B),
              height: 1.4,
            ),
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
