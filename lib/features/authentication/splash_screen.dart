import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/repositories/providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _verifyingProfile = false;
  bool _navigated = false;

  @override
  Widget build(BuildContext context) {
    final authAsync = ref.watch(authStateProvider);
    final profileAsync = ref.watch(userProfileProvider);
    final membershipsAsync = ref.watch(userMembershipsProvider);

    ref.listen(authStateProvider, (_, next) => _redirectIfReady(context, ref));
    ref.listen(userProfileProvider, (_, next) => _redirectIfReady(context, ref));
    ref.listen(userMembershipsProvider, (_, next) => _redirectIfReady(context, ref));

    // Also trigger on first build if already resolved
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && authAsync.hasValue) {
        _redirectIfReady(context, ref);
      }
    });

    final theme = Theme.of(context);
    final palette = context.palette;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              palette.bluePastel,
              theme.scaffoldBackgroundColor,
              palette.greenPastel,
            ],
          ),
        ),
        child: Center(
          child: AnimatedFadeSlide(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: palette.blue.withValues(alpha: 0.22),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Image.asset(
                      'assets/images/app_icon.jpg',
                      width: 104,
                      height: 104,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  AppConstants.appName,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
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
                if (authAsync.hasError ||
                    profileAsync.hasError ||
                    membershipsAsync.hasError) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      'Unable to load your profile. '
                      '${profileAsync.error ?? authAsync.error ?? membershipsAsync.error}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FilledButton.icon(
                        onPressed: () {
                          ref.invalidate(authStateProvider);
                          ref.invalidate(userProfileProvider);
                          ref.invalidate(userMembershipsProvider);
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton(
                        onPressed: () =>
                            ref.read(authRepositoryProvider).signOut(),
                        child: const Text('Sign Out'),
                      ),
                    ],
                  ),
                ] else if (authAsync.isLoading ||
                    (authAsync.valueOrNull != null &&
                        (profileAsync.isLoading || membershipsAsync.isLoading)))
                  const CircularProgressIndicator(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _redirectIfReady(BuildContext context, WidgetRef ref) async {
    if (!context.mounted || _navigated || _verifyingProfile) return;
    final auth = ref.read(authStateProvider);
    if (auth.isLoading || auth.hasError) return;

    final user = auth.valueOrNull;
    if (user == null) {
      _navigated = true;
      context.go('/welcome');
      return;
    }

    if (!user.emailVerified &&
        user.providerData.any((p) => p.providerId == 'password')) {
      _navigated = true;
      context.go('/verify-email');
      return;
    }

    final profileState = ref.read(userProfileProvider);
    if (profileState.isLoading || profileState.hasError) return;
    var profile = profileState.valueOrNull;
    if (profile == null || profile.userId != user.uid) {
      // Confirm directly with Firestore before treating the profile as missing,
      // avoiding stale signed-out provider state on fresh login.
      _verifyingProfile = true;
      try {
        profile = await ref.read(userRepositoryProvider).getProfile(user.uid);
      } catch (_) {
        _verifyingProfile = false;
        return;
      }
      _verifyingProfile = false;
      if (!context.mounted || _navigated) return;
      if (profile == null) {
        _navigated = true;
        context.go('/complete-profile');
        return;
      }
      ref.invalidate(userProfileProvider);
    }

    final membershipsState = ref.read(userMembershipsProvider);
    if (membershipsState.isLoading || membershipsState.hasError) return;

    // Register FCM token silently
    ref.read(messagingServiceProvider).registerDeviceToken(user.uid).catchError((_) {});

    final pendingInvite = ref.read(pendingInviteProvider);
    if (pendingInvite != null) {
      ref.read(pendingInviteProvider.notifier).state = null;
      _navigated = true;
      context.go(
        '/invite?c=${Uri.encodeComponent(pendingInvite.communityId)}&i=${Uri.encodeComponent(pendingInvite.invitationId)}',
      );
      return;
    }

    _navigated = true;
    final activeId = ref.read(activeCommunityIdProvider);
    if (activeId != null) {
      context.go('/home');
    } else {
      context.go('/discover');
    }
  }
}
