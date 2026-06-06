import "dart:io";

import "package:firebase_core/firebase_core.dart";
import "package:firebase_messaging/firebase_messaging.dart";
import "package:flutter/foundation.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../features/feed/notifications_controller.dart";
import "../../firebase_options.dart";
import "../state/app_session.dart";
import "push_api.dart";

/// Pending route from a notification tap (consumed by [KoinoApp]).
final pendingPushRouteProvider = StateProvider<String?>((ref) => null);

@pragma("vm:entry-point")
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (!DefaultFirebaseOptions.isConfigured) return;
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

class PushService {
  PushService(this._ref);

  final Ref _ref;
  bool _initialized = false;

  Future<void> ensureInitialized() async {
    if (_initialized || kIsWeb) return;
    if (!DefaultFirebaseOptions.isConfigured) return;

    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);

      FirebaseMessaging.onMessage.listen((_) {
        try {
          _ref.read(notificationsControllerProvider.notifier).refresh(incremental: true);
        } catch (_) {}
      });

      FirebaseMessaging.onMessageOpenedApp.listen(_handleRemoteMessage);
      final initial = await messaging.getInitialMessage();
      if (initial != null) _handleRemoteMessage(initial);

      messaging.onTokenRefresh.listen((token) {
        _registerToken(token);
      });

      _initialized = true;
    } catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print("[PushService] init skipped: $e");
      }
    }
  }

  Future<void> registerIfAuthenticated() async {
    if (!_initialized) await ensureInitialized();
    if (!_initialized) return;

    final session = _ref.read(appSessionProvider);
    if (session.authState != AuthState.authenticated) return;

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _registerToken(token);
    } catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print("[PushService] token registration failed: $e");
      }
    }
  }

  void _handleRemoteMessage(RemoteMessage message) {
    final route = message.data["route"] as String?;
    if (route == null || route.isEmpty) return;
    _ref.read(pendingPushRouteProvider.notifier).state = route;
  }

  Future<void> _registerToken(String token) async {
    final session = _ref.read(appSessionProvider);
    if (session.authState != AuthState.authenticated) return;

    final platform = Platform.isIOS
        ? "ios"
        : Platform.isAndroid
            ? "android"
            : "web";

    try {
      await _ref.read(pushApiProvider).registerToken(token: token, platform: platform);
    } catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print("[PushService] backend register failed: $e");
      }
    }
  }
}

final pushServiceProvider = Provider<PushService>((ref) => PushService(ref));
