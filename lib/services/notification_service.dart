import 'package:material_ui/material_ui.dart';
import 'package:supabase_realtime_push/supabase_realtime_push.dart';

import '../config.dart';
import '../theme.dart';
import 'supabase_service.dart';

/// Notifications push sans Firebase, via Supabase Realtime
/// (paquet supabase_realtime_push + fonction SQL realtime_push_*).
class NotificationService {
  static final ValueNotifier<String> status = ValueNotifier<String>(
    'Notifications non activées',
  );
  static final ValueNotifier<bool> active = ValueNotifier<bool>(false);

  static Future<void> startForCurrentUser() async {
    if (!SupabaseRealtimePush.isSupported) {
      status.value = 'Non pris en charge sur cet appareil';
      return;
    }
    if (SupabaseService.authUser == null) return;
    if (!AppConfig.isConfigured) {
      status.value = 'Configuration Supabase manquante';
      return;
    }

    try {
      final pushReady = await SupabaseService.isPushSchemaReady();
      if (!pushReady) {
        status.value = 'SQL des notifications non installé';
        active.value = false;
        return;
      }

      final granted = await SupabaseRealtimePush.requestNotificationPermission();
      if (!granted) {
        status.value = 'Permission de notification refusée';
        active.value = false;
        return;
      }

      final current = await SupabaseRealtimePush.status();
      if (current == PushStatus.unregistered ||
          current == PushStatus.rejected) {
        final device = await SupabaseRealtimePush.device();
        await SupabaseService.client.rpc(
          'realtime_push_register',
          params: device.registerParams,
        );
      }

      if (current != PushStatus.running) {
        await SupabaseRealtimePush.start(
          supabaseUrl: Uri.parse(AppConfig.supabaseUrl),
          publishableKey: AppConfig.supabasePublishableKey,
          channelName: 'Notifications NAVI',
          color: NaviColors.navy,
          foregroundService: true,
          keepAliveWhileCharging: true,
        );
      }

      active.value = true;
      status.value = 'Notifications actives';
    } catch (error) {
      active.value = false;
      status.value = 'Erreur notifications : ${SupabaseService.describeError(error)}';
    }
  }

  static Future<void> stop() async {
    if (!SupabaseRealtimePush.isSupported) return;
    try {
      final device = await SupabaseRealtimePush.device();
      try {
        await SupabaseService.client.rpc(
          'realtime_push_unregister',
          params: device.unregisterParams,
        );
      } catch (_) {}
    } catch (_) {}
    try {
      await SupabaseRealtimePush.stop(forgetDevice: true);
    } catch (_) {}
    active.value = false;
    status.value = 'Notifications désactivées';
  }

  static Future<void> requestBatteryExemption() async {
    if (!SupabaseRealtimePush.isSupported) return;
    try {
      if (!await SupabaseRealtimePush.isIgnoringBatteryOptimizations()) {
        await SupabaseRealtimePush.requestIgnoreBatteryOptimizations();
      }
    } catch (_) {}
  }

  static Future<void> sendTestNotification() async {
    await SupabaseService.client.rpc(
      'realtime_push_send_test',
      params: {
        'p_title': 'Test NAVI',
        'p_body': 'Les notifications NAVI fonctionnent correctement.',
      },
    );
  }

  static Future<void> markAllRead() async {
    try {
      await SupabaseService.client.rpc('realtime_push_mark_all_read');
    } catch (_) {}
  }

  static Future<PushError?> lastError() async {
    if (!SupabaseRealtimePush.isSupported) return null;
    try {
      return await SupabaseRealtimePush.lastError();
    } catch (_) {
      return null;
    }
  }
}
