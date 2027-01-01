import 'package:material_ui/material_ui.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'models/app_user.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';
import 'services/notification_service.dart';
import 'services/supabase_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load(fileName: '.env');
  } catch (error) {
    debugPrint('dotenv load failed: $error');
  }

  String? initError;
  if (AppConfig.isConfigured) {
    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        publishableKey: AppConfig.supabasePublishableKey,
      );
    } catch (error) {
      initError = SupabaseService.describeError(error);
    }
  }

  runApp(NaviApp(initError: initError));
}

class NaviApp extends StatefulWidget {
  const NaviApp({super.key, this.initError});

  final String? initError;

  @override
  State<NaviApp> createState() => _NaviAppState();
}

class _NaviAppState extends State<NaviApp> {
  AppUser? _user;
  bool _loading = true;
  String? _bootError;

  @override
  void initState() {
    super.initState();
    _bootError = widget.initError;
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    if (_bootError == null && !AppConfig.isConfigured) {
      _bootError = 'Configuration Supabase manquante : vérifiez le fichier .env.';
    }
    if (_bootError == null) {
      try {
        final auth = SupabaseService.authUser;
        if (auth != null) {
          _user = await SupabaseService.fetchProfile(auth);
        }
      } catch (error) {
        debugPrint('restoreSession: $error');
      }
    }
    if (!mounted) return;
    setState(() => _loading = false);
    if (_user != null) {
      NotificationService.startForCurrentUser();
    }
  }

  void _handleSignedIn(AppUser user) {
    setState(() => _user = user);
    NotificationService.startForCurrentUser();
  }

  Future<void> _handleSignedOut() async {
    await NotificationService.stop();
    try {
      await SupabaseService.signOut();
    } catch (error) {
      debugPrint('signOut: $error');
    }
    if (mounted) setState(() => _user = null);
  }

  @override
  Widget build(BuildContext context) {
    Widget home;
    if (_loading) {
      home = const _LoadingScreen();
    } else if (_bootError != null) {
      home = _ConfigErrorScreen(message: _bootError!);
    } else if (_user == null) {
      home = AuthScreen(onSignedIn: _handleSignedIn);
    } else {
      home = HomeShell(user: _user!, onSignedOut: _handleSignedOut);
    }

    return MaterialApp(
      title: 'NAVI',
      debugShowCheckedModeBanner: false,
      theme: buildNaviTheme(),
      home: home,
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/logo.png', height: 110, width: 110),
            const SizedBox(height: 18),
            const Text(
              'NAVI',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: NaviColors.navy,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 18),
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(height: 10),
            const Text(
              'Chargement...',
              style: TextStyle(color: NaviColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfigErrorScreen extends StatelessWidget {
  const _ConfigErrorScreen({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.settings_ethernet, size: 54, color: NaviColors.gold),
              const SizedBox(height: 14),
              const Text(
                'Configuration requise',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: NaviColors.textDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: NaviColors.textMuted, height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
