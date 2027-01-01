import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/app_user.dart';
import '../models/driver_trip.dart';
import '../services/supabase_service.dart';
import '../theme.dart';

class CreateShipmentScreen extends StatefulWidget {
  const CreateShipmentScreen({super.key, required this.user});

  final AppUser user;

  @override
  State<CreateShipmentScreen> createState() => _CreateShipmentScreenState();
}

class _CreateShipmentScreenState extends State<CreateShipmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _originController = TextEditingController(text: 'Bamako');
  final _destinationController = TextEditingController();
  final _cargoController = TextEditingController();
  final _weightController = TextEditingController();
  final _amountController = TextEditingController();

  VehicleType _vehicleType = VehicleType.truck;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _originController.dispose();
    _destinationController.dispose();
    _cargoController.dispose();
    _weightController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final weight = double.parse(
      _weightController.text.trim().replaceAll(',', '.'),
    );
    final amount = int.parse(_amountController.text.trim());

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await SupabaseService.createShipment(
        shipper: widget.user,
        origin: _originController.text,
        destination: _destinationController.text,
        cargoDescription: _cargoController.text,
        weightTons: weight,
        amountFcfa: amount,
        requiredVehicle: _vehicleType,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _error = SupabaseService.describeError(error));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Nouvelle expédition',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: NaviColors.navy.withValues(alpha: 0.06),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Détails de la marchandise',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: NaviColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Les chauffeurs disponibles verront votre demande sur leur écran.',
                    style: TextStyle(fontSize: 12, color: NaviColors.textMuted),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _originController,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Ville de départ',
                      hintText: 'Ex. : Bamako',
                      prefixIcon: Icon(Icons.trip_origin, color: NaviColors.green),
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? 'Ville de départ requise'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _destinationController,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Ville de destination',
                      hintText: 'Ex. : Ségou',
                      prefixIcon: Icon(Icons.location_on_outlined, color: NaviColors.navy),
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? 'Ville de destination requise'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _cargoController,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Description de la marchandise',
                      hintText: 'Ex. : 20 sacs de ciment',
                      prefixIcon: Icon(Icons.inventory_2_outlined),
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? 'Description requise'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _weightController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Poids (tonnes)',
                            hintText: 'Ex. : 2.5',
                          ),
                          validator: (value) {
                            final parsed = double.tryParse(
                              (value ?? '').trim().replaceAll(',', '.'),
                            );
                            if (parsed == null || parsed <= 0) {
                              return 'Poids invalide';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _amountController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.done,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(12),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Montant (FCFA)',
                            hintText: 'Ex. : 75000',
                          ),
                          validator: (value) {
                            final parsed = int.tryParse((value ?? '').trim());
                            if (parsed == null || parsed <= 0) {
                              return 'Montant invalide';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Véhicule requis',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: NaviColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<VehicleType>(
                    segments: const [
                      ButtonSegment(
                        value: VehicleType.truck,
                        label: Text('Camion'),
                        icon: Icon(Icons.local_shipping),
                      ),
                      ButtonSegment(
                        value: VehicleType.tricycle,
                        label: Text('Tricycle'),
                        icon: Icon(Icons.electric_rickshaw),
                      ),
                    ],
                    selected: {_vehicleType},
                    onSelectionChanged: _loading
                        ? null
                        : (selected) =>
                              setState(() => _vehicleType = selected.first),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: Color(0xFF991B1B),
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _loading ? null : _submit,
                      icon: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.local_shipping_outlined),
                      label: Text(
                        _loading ? 'Publication...' : 'Publier l\'expédition',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
