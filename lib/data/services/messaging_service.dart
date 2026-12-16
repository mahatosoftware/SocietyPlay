import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:societyplay/data/models/app_notification.dart';

/// Top-level background FCM handler required by `firebase_messaging`.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Background payloads are handled by the system notification tray and routed
  // when tapped via `onMessageOpenedApp` / `getInitialMessage`.
}

class MessagingService {
  MessagingService({
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
  })  : _messaging = messaging ?? FirebaseMessaging.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _firestore;

  bool _initialized = false;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedAppSub;
  StreamSubscription<String>? _onTokenRefreshSub;

  /// Initializes foreground, background-tap, and terminated-launch FCM handlers.
  Future<void> initialize({
    required void Function(RemoteMessage message) onForegroundMessage,
    required void Function(String route) onNotificationTap,
  }) async {
    if (_initialized) return;
    _initialized = true;

    await _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    _onMessageSub = FirebaseMessaging.onMessage.listen(onForegroundMessage);

    _onOpenedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final route = AppNotification.resolveRouteFromData(message.data);
      onNotificationTap(route);
    });

    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      final route = AppNotification.resolveRouteFromData(initialMessage.data);
      onNotificationTap(route);
    }
  }

  Future<void> registerDeviceToken(String userId) async {
    await _messaging.requestPermission();
    final token = await _messaging.getToken();
    if (token != null) {
      await _firestore.collection('users').doc(userId).update({
        'fcmTokens': FieldValue.arrayUnion([token]),
      });
    }
    _onTokenRefreshSub?.cancel();
    _onTokenRefreshSub = _messaging.onTokenRefresh.listen((newToken) async {
      await _firestore.collection('users').doc(userId).update({
        'fcmTokens': FieldValue.arrayUnion([newToken]),
      });
    });
  }

  Future<void> dispose() async {
    await _onMessageSub?.cancel();
    await _onOpenedAppSub?.cancel();
    await _onTokenRefreshSub?.cancel();
    _initialized = false;
  }
}
