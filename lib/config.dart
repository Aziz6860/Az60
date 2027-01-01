import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Configuration Supabase lue depuis le fichier `.env` (valeurs publiques :
/// URL du projet + cle publishable/anon). Aucune cle secrete n'est utilisee.
class AppConfig {
  static String get supabaseUrl {
    final raw = (dotenv.env['SUPABASE_URL'] ?? '').trim();
    return raw.replaceFirst(RegExp(r'/+$'), '');
  }

  static String get supabasePublishableKey {
    final raw =
        dotenv.env['SUPABASE_PUBLISHABLE_KEY'] ??
        dotenv.env['SUPABASE_ANON_KEY'] ??
        '';
    return raw.trim();
  }

  static bool get isConfigured =>
      supabaseUrl.startsWith('https://') && supabasePublishableKey.isNotEmpty;
}
