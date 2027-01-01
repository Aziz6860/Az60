import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/app_user.dart';
import '../models/driver_trip.dart';
import '../services/supabase_service.dart';
import '../theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.onSignedIn});

  final ValueChanged<AppUser> onSignedIn;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _ageController = TextEditingController();
  final _plateController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLogin = false;
  bool _loading = false;
  bool _obscure = true;
  String? _error;
  bool? _schemaReady;
  bool _schemaChecking = true;
  UserRole _role = UserRole.shipper;
  VehicleType _vehicleType = VehicleType.truck;

  @override
  void initState() {
    super.initState();
    _checkSchema(initial: true);
  }

  Future<void> _checkSchema({bool initial = false}) async {
    if (!initial && mounted) {
      setState(() => _schemaChecking = true);
    }
    final ready = await SupabaseService.isSchemaReady();
    if (!mounted) return;
    final becameReady = _schemaReady == false && ready;
    setState(() {
      _schemaReady = ready;
      _schemaChecking = false;
    });
    if (becameReady) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Base de données prête ! Vous pouvez créer votre compte.',
            ),
          ),
        );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _ageController.dispose();
    _plateController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validatePhone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 'Numéro de téléphone requis';
    final normalized = SupabaseService.normalizePhone(digits);
    if (!RegExp(r'^223[0-9]{8}$').hasMatch(normalized)) {
      return 'Entrez 8 chiffres (ex. 76 54 32 10)';
    }
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_isLogin && _schemaReady == false) {
      setState(() {
        _error =
            'La base de données n\'est pas encore à jour. Exécutez supabase/setup_all.sql dans Supabase.';
      });
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final AppUser user;
      if (_isLogin) {
        user = await SupabaseService.signIn(
          rawPhone: _phoneController.text,
          password: _passwordController.text,
          role: _role,
        );
      } else {
        user = await SupabaseService.signUp(
          fullName: _nameController.text.trim(),
          rawPhone: _phoneController.text,
          password: _passwordController.text,
          role: _role,
          age: int.tryParse(_ageController.text.trim()),
          vehicleType: _role == UserRole.driver ? _vehicleType : null,
          vehiclePlate: _role == UserRole.driver
              ? _plateController.text.trim()
              : null,
        );
      }
      if (!mounted) return;
      widget.onSignedIn(user);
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
    final isRegister = !_isLogin;
    final canRegister = _schemaReady != false;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 36),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Image.asset(
                        'assets/logo.png',
                        height: 108,
                        width: 108,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Bienvenue sur NAVI',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: NaviColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isLogin
                          ? 'Connectez-vous pour gérer vos expéditions au Mali'
                          : 'Créez votre profil pour expédier ou transporter au Mali',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        color: NaviColors.textMuted,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (_schemaReady == false) ...[
                      _SchemaWarning(
                        onRetry: _schemaChecking
                            ? null
                            : () => _checkSchema(),
                      ),
                      const SizedBox(height: 14),
                    ],
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: NaviColors.navy.withValues(alpha: 0.08),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (isRegister) ...[
                            TextFormField(
                              controller: _nameController,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Nom complet',
                                hintText: 'Ex. : Moussa Coulibaly',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: (value) {
                                if ((value ?? '').trim().length < 2) {
                                  return 'Veuillez saisir votre nom complet';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                          ],
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(11),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Téléphone (Mali)',
                              hintText: '76 54 32 10',
                              prefixIcon: Icon(Icons.phone_android),
                              prefixText: '🇲🇱 +223 ',
                              prefixStyle: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: NaviColors.textDark,
                              ),
                            ),
                            validator: _validatePhone,
                          ),
                          if (isRegister) ...[
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _ageController,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(2),
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Âge (en années)',
                                hintText: 'Ex. : 32',
                                prefixIcon: Icon(Icons.cake_outlined),
                              ),
                              validator: (value) {
                                final text = (value ?? '').trim();
                                if (text.isEmpty) return null;
                                final age = int.tryParse(text);
                                if (age == null || age < 16 || age > 99) {
                                  return 'Âge invalide (16 à 99 ans)';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 18),
                            const Text(
                              'Choisissez votre profil',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: NaviColors.textDark,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ] else ...[
                            const SizedBox(height: 18),
                            const Text(
                              'Votre profil',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: NaviColors.textDark,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: _RoleCard(
                                  selected: _role == UserRole.driver,
                                  icon: Icons.local_shipping,
                                  iconColor: NaviColors.green,
                                  title: 'Je suis un Chauffeur',
                                  subtitle: 'Camion ou Tricycle',
                                  onTap: _loading
                                      ? null
                                      : () => setState(() {
                                          _role = UserRole.driver;
                                          _error = null;
                                        }),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _RoleCard(
                                  selected: _role == UserRole.shipper,
                                  icon: Icons.storefront,
                                  iconColor: NaviColors.navy,
                                  title: 'Je suis un Commerçant',
                                  subtitle: 'Expédier et suivre',
                                  onTap: _loading
                                      ? null
                                      : () => setState(() {
                                          _role = UserRole.shipper;
                                          _error = null;
                                        }),
                                ),
                              ),
                            ],
                          ),
                          if (isRegister && _role == UserRole.driver) ...[
                            const SizedBox(height: 16),
                            const Text(
                              'Type de véhicule',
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
                                  : (selected) => setState(
                                      () => _vehicleType = selected.first,
                                    ),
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
                              validator: (value) {
                                if ((value ?? '').trim().isEmpty) {
                                  return 'Plaque du véhicule requise';
                                }
                                return null;
                              },
                            ),
                          ],
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscure,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Mot de passe',
                              hintText: '6 caractères minimum',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                tooltip: _obscure ? 'Afficher' : 'Masquer',
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (value) {
                              if ((value ?? '').isEmpty) {
                                return 'Mot de passe requis';
                              }
                              if ((value ?? '').length < 6) {
                                return 'Au moins 6 caractères';
                              }
                              return null;
                            },
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFFCA5A5),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.error_outline,
                                    color: Color(0xFFDC2626),
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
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
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _loading || (isRegister && !canRegister)
                                  ? null
                                  : _submit,
                              child: _loading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      _isLogin ? 'Se connecter' : 'Continuer',
                                    ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _isLogin
                                    ? 'Pas encore de compte ?'
                                    : 'Déjà un compte ?',
                                style: const TextStyle(
                                  color: NaviColors.textMuted,
                                  fontSize: 13,
                                ),
                              ),
                              TextButton(
                                onPressed: _loading
                                    ? null
                                    : () => setState(() {
                                        _isLogin = !_isLogin;
                                        _error = null;
                                      }),
                                child: Text(
                                  _isLogin ? 'Créer un profil' : 'Se connecter',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Connexion sécurisée par Supabase • Aucune clé secrète dans l\'application',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: NaviColors.textMuted, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SchemaWarning extends StatelessWidget {
  const _SchemaWarning({required this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFCD34D)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, color: Color(0xFFB45309)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Base de données à mettre à jour : exécutez le fichier supabase/setup_all.sql dans Supabase SQL Editor.',
                  style: TextStyle(
                    color: Color(0xFF92400E),
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: onRetry,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF92400E),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.refresh, size: 17),
                  label: Text(
                    onRetry == null
                        ? 'Vérification en cours...'
                        : 'J\'ai exécuté le script — vérifier à nouveau',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.selected,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? NaviColors.navy.withValues(alpha: 0.06)
              : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? NaviColors.navy : NaviColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: iconColor, size: 20),
                ),
                const Spacer(),
                Icon(
                  selected
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: selected ? NaviColors.navy : NaviColors.textMuted,
                  size: 20,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: NaviColors.textDark,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11,
                color: NaviColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
