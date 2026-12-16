import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/core/routing/app_router.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/data/models/app_notification.dart';
import 'package:societyplay/data/repositories/providers.dart';
import 'package:societyplay/data/services/messaging_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  await FirebaseAppCheck.instance.activate(
    providerAndroid: kDebugMode
        ? const AndroidDebugProvider()
        : const AndroidPlayIntegrityProvider(),
    providerApple: kDebugMode
        ? const AppleDebugProvider()
        : const AppleAppAttestProvider(),
  );

  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  // Initialize Analytics instance
  FirebaseAnalytics.instance;

  runApp(const ProviderScope(child: SocietyPlayApp()));
}

class SocietyPlayApp extends ConsumerStatefulWidget {
  const SocietyPlayApp({super.key});

  @override
  ConsumerState<SocietyPlayApp> createState() => _SocietyPlayAppState();
}

class _SocietyPlayAppState extends ConsumerState<SocietyPlayApp> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initMessaging());
  }

  Future<void> _initMessaging() async {
    try {
      await ref.read(messagingServiceProvider).initialize(
        onForegroundMessage: (message) {
          final title =
              message.notification?.title ?? (message.data['title'] as String?) ?? 'SocietyPlay';
          final body =
              message.notification?.body ?? (message.data['body'] as String?) ?? '';
          final route = AppNotification.resolveRouteFromData(message.data);

          final uid = ref.read(authStateProvider).valueOrNull?.uid;
          if (uid != null && (message.data['inboxSaved'] != 'true')) {
            ref
                .read(notificationRepositoryProvider)
                .saveNotification(
                  userId: uid,
                  notificationId: message.messageId,
                  title: title,
                  body: body,
                  type: (message.data['type'] as String?) ?? 'general',
                  data: message.data,
                )
                .catchError((_) {});
          }

          final text = body.isNotEmpty ? '$title: $body' : title;
          _messengerKey.currentState?.showSnackBar(
            SnackBar(
              content: Text(text),
              action: SnackBarAction(
                label: 'View',
                onPressed: () => ref.read(routerProvider).push(route),
              ),
            ),
          );
        },
        onNotificationTap: (route) {
          ref.read(routerProvider).push(route);
        },
      );
    } catch (_) {
      // Ignore messaging initialization errors on unsupported platforms/tests.
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      scaffoldMessengerKey: _messengerKey,
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      routerConfig: router,
    );
  }
}
