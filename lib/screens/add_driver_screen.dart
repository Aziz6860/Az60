import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/app_user.dart';
import '../models/driver_trip.dart';
import '../services/supabase_service.dart';
import '../theme.dart';

class AddDriverScreen extends StatefulWidget {
  const AddDriverScreen({super.key, required this.admin});

  final AppUser admin;

  @override
  State<AddDriverScreen> createState() => _AddDriverScreenState();
}

class _AddDriverScreenState extends State<AddDriverScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _plateController = TextEditingController();
  final _driverPasswordController = TextEditingController();
  final _adminPasswordController = TextEditingController();

  VehicleType _vehicleType = VehicleType.truck;
  bool _loading = false;
  bool _obscureDriver = true;
  bool _obscureAdmin = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _phoneController.addListener(_onPhoneChanged);
  }

  void _onPhoneChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _phoneController.removeListener(_onPhoneChanged);
    _nameController.dispose();
    _phoneController.dispose();
    _plateController.dispose();
    _driverPasswordController.dispose();
    _adminPasswordController.dispose();
    super.dispose();
  }

  String get _emailPreview {
    final digits = _phoneController.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '223XXXXXXXX@navi-driver.com';
    return SupabaseService.driverEmailForPhone(_phoneController.text);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final adminEmail = SupabaseService.authUser?.email;
    if (adminEmail == null) {
      setState(() => _error = 'Session administrateur introuvable. Reconnectez-vous.');
      return;
    }

    final driverName = _nameController.text.trim();
    final driverPhone = _phoneController.text.trim();
    final email = SupabaseService.driverEmailForPhone(driverPhone);
    final initialPassword = _driverPasswordController.text;
    final adminPassword = _adminPasswordController.text;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await SupabaseService.addDriverByAdmin(
        adminEmail: adminEmail,
        adminPassword: adminPassword,
        fullName: driverName,
        rawPhone: driverPhone,
        initialPassword: initialPassword,
        vehicleType: _vehicleType,
        vehiclePlate: _plateController.text,
      );
      if (!mounted) return;
      _nameController.clear();
      _phoneController.clear();
      _plateController.clear();
      _driverPasswordController.clear();
      _adminPasswordController.clear();
      await _showSuccessDialog(email, initialPassword);
    } catch (error) {
      if (mounted) {
        setState(() => _error = SupabaseService.describeError(error));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showSuccessDialog(String email, String initialPassword) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: NaviColors.green),
            SizedBox(width: 8),
            Expanded(child: Text('Chauffeur ajouté')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Le compte du chauffeur a été créé et sa position est visible sur la carte.',
                style: TextStyle(fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 12),
              const Text('Email du compte', style: TextStyle(fontSize: 11, color: NaviColors.textMuted)),
              SelectableText(
                email,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              const Text('Mot de passe initial', style: TextStyle(fontSize: 11, color: NaviColors.textMuted)),
              SelectableText(
                initialPassword,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              const Text(
                'Communiquez ces identifiants au chauffeur. Il pourra se connecter avec son numéro de téléphone et ce mot de passe.',
                style: TextStyle(fontSize: 12, color: NaviColors.textMuted, height: 1.4),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      child: Form(
        key: _formKey,
        child: Container(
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
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: NaviColors.navy.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.person_add_alt_1, color: NaviColors.navy),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ajouter un chauffeur',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: NaviColors.textDark,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Créez son compte avec un email unique dérivé de son numéro de téléphone.',
                          style: TextStyle(fontSize: 12, color: NaviColors.textMuted, height: 1.35),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.alternate_email, size: 16, color: NaviColors.navy),
                        SizedBox(width: 6),
                        Text(
                          'Email généré automatiquement',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: NaviColors.navy),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SelectableText(
                      _emailPreview,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: NaviColors.navyDark,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Nom complet du chauffeur',
                  hintText: 'Ex. : Amadou Traoré',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (value) => (value ?? '').trim().length < 2
                    ? 'Nom du chauffeur requis'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(11),
                ],
                decoration: const InputDecoration(
                  labelText: 'Téléphone du chauffeur',
                  hintText: '76 54 32 10',
                  prefixIcon: Icon(Icons.phone_android),
                  prefixText: '🇲🇱 +223 ',
                  prefixStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: NaviColors.textDark,
                  ),
                ),
                validator: (value) {
                  final normalized = SupabaseService.normalizePhone(value ?? '');
                  if (!RegExp(r'^223[0-9]{8}$').hasMatch(normalized)) {
                    return 'Entrez 8 chiffres (ex. 76 54 32 10)';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              const Text(
                'Type de véhicule',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: NaviColors.textDark),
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
                    : (selected) => setState(() => _vehicleType = selected.first),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _plateController,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Plaque d\'immatriculation',
                  hintText: 'Ex. : ML-9482-B2 ou ML-TRI-042',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'Plaque du véhicule requise'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _driverPasswordController,
                obscureText: _obscureDriver,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Mot de passe initial du chauffeur',
                  hintText: '6 caractères minimum',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: _obscureDriver ? 'Afficher' : 'Masquer',
                    onPressed: () => setState(() => _obscureDriver = !_obscureDriver),
                    icon: Icon(_obscureDriver ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  ),
                ),
                validator: (value) => (value ?? '').length < 6
                    ? 'Au moins 6 caractères'
                    : null,
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFCD34D)),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.admin_panel_settings_outlined, size: 18, color: Color(0xFFB45309)),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Votre mot de passe administrateur est demandé uniquement pour restaurer votre session après la création du compte. Il n\'est jamais enregistré.',
                        style: TextStyle(fontSize: 12, color: Color(0xFF92400E), height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _adminPasswordController,
                obscureText: _obscureAdmin,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Votre mot de passe administrateur',
                  prefixIcon: const Icon(Icons.lock_reset_outlined),
                  suffixIcon: IconButton(
                    tooltip: _obscureAdmin ? 'Afficher' : 'Masquer',
                    onPressed: () => setState(() => _obscureAdmin = !_obscureAdmin),
                    icon: Icon(_obscureAdmin ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  ),
                ),
                validator: (value) => (value ?? '').isEmpty
                    ? 'Mot de passe administrateur requis'
                    : null,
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
                    style: const TextStyle(color: Color(0xFF991B1B), fontSize: 13, height: 1.35),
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
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                        )
                      : const Icon(Icons.person_add_alt_1),
                  label: Text(_loading ? 'Création du chauffeur...' : 'Ajouter le chauffeur'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
