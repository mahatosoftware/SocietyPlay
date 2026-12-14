import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/data/repositories/providers.dart';

class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authAsync = ref.watch(authStateProvider);
    final profileAsync = ref.watch(userProfileProvider);
    final membershipsAsync = ref.watch(userMembershipsProvider);

    ref.listen(authStateProvider, (_, next) => _redirectIfReady(context, ref));
    ref.listen(userProfileProvider, (_, next) => _redirectIfReady(context, ref));
    ref.listen(userMembershipsProvider, (_, next) => _redirectIfReady(context, ref));

    // Also trigger on first build if already resolved
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (authAsync.hasValue) {
        _redirectIfReady(context, ref);
      }
    });

    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset(
                'assets/images/app_icon.jpg',
                width: 96,
                height: 96,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              AppConstants.appName,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              AppConstants.tagline,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 32),
            if (authAsync.isLoading ||
                (authAsync.valueOrNull != null &&
                    (profileAsync.isLoading || membershipsAsync.isLoading)))
              const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }

  void _redirectIfReady(BuildContext context, WidgetRef ref) {
    if (!context.mounted) return;
    final auth = ref.read(authStateProvider);
    if (auth.isLoading) return;

    final user = auth.valueOrNull;
    if (user == null) {
      context.go('/welcome');
      return;
    }

    if (!user.emailVerified &&
        user.providerData.any((p) => p.providerId == 'password')) {
      context.go('/verify-email');
      return;
    }

    final profileState = ref.read(userProfileProvider);
    if (profileState.isLoading) return;
    final profile = profileState.valueOrNull;
    if (profile == null) {
      context.go('/complete-profile');
      return;
    }

    final membershipsState = ref.read(userMembershipsProvider);
    if (membershipsState.isLoading) return;

    // Register FCM token silently
    ref.read(messagingServiceProvider).registerDeviceToken(user.uid).catchError((_) {});

    final activeId = ref.read(activeCommunityIdProvider);
    if (activeId != null) {
      context.go('/home');
    } else {
      context.go('/discover');
    }
  }
}
