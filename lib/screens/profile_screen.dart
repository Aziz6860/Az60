import 'package:material_ui/material_ui.dart';

import '../config.dart';
import '../models/app_user.dart';
import '../models/driver_trip.dart';
import '../services/notification_service.dart';
import '../services/supabase_service.dart';
import '../theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.user,
    required this.onSignedOut,
  });

  final AppUser user;
  final Future<void> Function() onSignedOut;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<DriverProfile?>? _driverFuture;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.user.isDriver) {
      _driverFuture = SupabaseService.fetchDriverProfile(widget.user.id);
    }
  }

  String _formatPhone(String phone) {
    final normalized = SupabaseService.normalizePhone(phone);
    if (normalized.length == 11 && normalized.startsWith('223')) {
      return '+223 ${normalized.substring(3, 5)} ${normalized.substring(5, 7)} ${normalized.substring(7, 9)} ${normalized.substring(9, 11)}';
    }
    return phone.isEmpty ? '—' : phone;
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _refreshNotifications() async {
    setState(() => _busy = true);
    await NotificationService.startForCurrentUser();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _sendTest() async {
    try {
      await NotificationService.sendTestNotification();
      _snack('Notification de test envoyée.');
    } catch (error) {
      _snack(SupabaseService.describeError(error));
    }
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    await widget.onSignedOut();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final host = AppConfig.supabaseUrl.isNotEmpty
        ? Uri.tryParse(AppConfig.supabaseUrl)?.host ?? AppConfig.supabaseUrl
        : 'Non configuré';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: const BoxDecoration(
                      color: NaviColors.navy,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.person, color: Colors.white, size: 32),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.fullName.isEmpty ? 'Utilisateur NAVI' : user.fullName,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: NaviColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: (user.isDriver ? NaviColors.green : NaviColors.navy)
                                .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Text(
                            user.role.labelFr,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: user.isDriver ? NaviColors.green : NaviColors.navy,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: NaviColors.border),
              const SizedBox(height: 12),
              _InfoRow(
                icon: Icons.phone_android,
                label: 'Téléphone',
                value: _formatPhone(user.phone),
              ),
              _InfoRow(
                icon: Icons.alternate_email,
                label: 'Email du compte',
                value: user.email.isEmpty ? '—' : user.email,
              ),
              if (user.age != null)
                _InfoRow(
                  icon: Icons.cake_outlined,
                  label: 'Âge',
                  value: '${user.age} ans',
                ),
              if (user.isDriver && _driverFuture != null)
                FutureBuilder<DriverProfile?>(
                  future: _driverFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      );
                    }
                    final profile = snapshot.data;
                    if (profile == null) return const SizedBox.shrink();
                    return _InfoRow(
                      icon: profile.vehicleType.icon,
                      label: 'Véhicule',
                      value:
                          '${profile.vehicleType.labelFr} • ${profile.vehiclePlate.isEmpty ? 'Plaque non renseignée' : profile.vehiclePlate}',
                    );
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Icon(Icons.notifications_active_outlined, color: NaviColors.navy),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Notifications push',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: NaviColors.textDark,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Sans Firebase : Supabase Realtime + supabase_realtime_push. Vous serez averti quand un chauffeur accepte, quand il arrive et à chaque changement de statut.',
                style: TextStyle(fontSize: 12, color: NaviColors.textMuted, height: 1.4),
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder<String>(
                valueListenable: NotificationService.status,
                builder: (context, status, _) {
                  final isActive = NotificationService.active.value;
                  final color = isActive
                      ? NaviColors.green
                      : (status.contains('non installé') || status.contains('Erreur'))
                            ? const Color(0xFFD97706)
                            : NaviColors.textMuted;
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: color.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isActive ? Icons.check_circle : Icons.info_outline,
                          color: color,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            status,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: color,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _busy ? null : _refreshNotifications,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.notifications_active_outlined),
                label: const Text('Activer / vérifier les notifications'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: NotificationService.requestBatteryExemption,
                icon: const Icon(Icons.battery_charging_full),
                label: const Text('Améliorer la réception (batterie)'),
              ),
              const SizedBox(height: 8),
              ValueListenableBuilder<bool>(
                valueListenable: NotificationService.active,
                builder: (context, isActive, _) => OutlinedButton.icon(
                  onPressed: isActive ? _sendTest : null,
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Envoyer une notification de test'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.cloud_done_outlined, color: NaviColors.navy),
                  SizedBox(width: 8),
                  Text(
                    'Connexion Supabase',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: NaviColors.textDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _InfoRow(icon: Icons.dns_outlined, label: 'Projet', value: host),
              const _InfoRow(
                icon: Icons.key_outlined,
                label: 'Sécurité',
                value: 'Clé publishable uniquement (aucune clé secrète dans l\'application)',
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _signOut,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFDC2626),
              side: const BorderSide(color: Color(0xFFDC2626)),
            ),
            icon: const Icon(Icons.logout),
            label: const Text('Se déconnecter'),
          ),
        ),
      ],
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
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
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: NaviColors.textMuted),
          const SizedBox(width: 8),
          SizedBox(
            width: 86,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: NaviColors.textMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: NaviColors.textDark,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
