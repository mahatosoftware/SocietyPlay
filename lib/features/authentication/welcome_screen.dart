import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/core/errors/app_exception.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/data/repositories/providers.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  bool _googleLoading = false;

  Future<void> _handleGoogleSignIn() async {
    setState(() => _googleLoading = true);
    try {
      final cred = await ref.read(authRepositoryProvider).signInWithGoogle();
      final uid = cred.user?.uid;
      if (uid == null || !mounted) return;
      final profile = await ref.read(userRepositoryProvider).getProfile(uid);
      if (!mounted) return;
      if (profile == null) {
        context.go('/complete-profile');
      } else {
        context.go('/');
      }
    } on AppException catch (e) {
      if (e.code != 'cancelled' && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _googleLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              palette.bluePastel.withValues(alpha: 0.7),
              theme.scaffoldBackgroundColor,
              theme.scaffoldBackgroundColor,
            ],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 40).clamp(0, double.infinity),
                ),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                const Spacer(),
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: palette.blue.withValues(alpha: 0.2),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Image.asset(
                      'assets/images/app_icon.jpg',
                      width: 108,
                      height: 108,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  AppConstants.appName,
                  style: theme.textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppConstants.tagline,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: palette.blueText,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                Text(
                  'Organize society matches, play groups, shared equipment, and group purchases in one place.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    StatusChip(
                      label: 'Matches',
                      icon: Icons.sports_cricket_rounded,
                      color: palette.green,
                      backgroundColor: palette.greenPastel,
                      textColor: palette.greenText,
                    ),
                    StatusChip(
                      label: 'Play Groups',
                      icon: Icons.groups_2_rounded,
                      color: palette.purple,
                      backgroundColor: palette.purplePastel,
                      textColor: palette.purpleText,
                    ),
                    StatusChip(
                      label: 'Group Buy',
                      icon: Icons.savings_rounded,
                      color: palette.orange,
                      backgroundColor: palette.orangePastel,
                      textColor: palette.orangeText,
                    ),
                  ],
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _googleLoading ? null : _handleGoogleSignIn,
                  icon: _googleLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.g_mobiledata_rounded, size: 28),
                  label: const Text('Continue with Google'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => context.push('/login/email'),
                  icon: const Icon(Icons.email_outlined),
                  label: const Text('Continue with Email'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => context.push('/login/username'),
                  icon: const Icon(Icons.alternate_email),
                  label: const Text('Login with Username'),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => context.push('/register'),
                  child: const Text('New to SocietyPlay? Create Account'),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 16,
                  children: [
                    TextButton(
                      onPressed: () => _showLegalDialog(
                        context,
                        'Terms of Service',
                        'SocietyPlay helps residential communities organize sports, activities, and track shared group purchases. SocietyPlay does not hold user funds or act as a wallet.',
                      ),
                      child: const Text('Terms of Service'),
                    ),
                    TextButton(
                      onPressed: () => _showLegalDialog(
                        context,
                        'Privacy Policy',
                        'Your email and authentication details are kept private and never exposed in society searches or member directories.',
                      ),
                      child: const Text('Privacy Policy'),
                    ),
                  ],
                ),
              ],
            ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showLegalDialog(BuildContext context, String title, String body) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
