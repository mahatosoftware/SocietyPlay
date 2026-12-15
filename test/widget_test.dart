import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:societyplay/core/constants/app_constants.dart';
import 'package:societyplay/core/theme/app_theme.dart';
import 'package:societyplay/core/widgets/app_widgets.dart';
import 'package:societyplay/features/authentication/welcome_screen.dart';

void main() {
  testWidgets('WelcomeScreen renders SocietyPlay branding and auth buttons',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const WelcomeScreen(),
        ),
      ),
    );

    expect(find.text(AppConstants.appName), findsOneWidget);
    expect(find.text(AppConstants.tagline), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue with Email'), findsOneWidget);
    expect(find.text('Login with Username'), findsOneWidget);
  });

  testWidgets('EmptyStateWidget renders title, subtitle, and action button',
      (WidgetTester tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: EmptyStateWidget(
            icon: Icons.sports_cricket,
            title: 'No Matches',
            subtitle: 'Create one now',
            actionLabel: 'Schedule',
            onAction: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('No Matches'), findsOneWidget);
    await tester.tap(find.text('Schedule'));
    expect(tapped, isTrue);
  });

  testWidgets('AppTheme light and dark expose AppPalette tokens and widgets',
      (WidgetTester tester) async {
    final lightTheme = AppTheme.light();
    final darkTheme = AppTheme.dark();

    expect(lightTheme.scaffoldBackgroundColor, AppTheme.lightBackground);
    expect(lightTheme.colorScheme.primary, AppTheme.primaryBlue);
    expect(lightTheme.colorScheme.secondary, AppTheme.secondaryGreen);
    expect(lightTheme.extension<AppPalette>(), isNotNull);
    expect(darkTheme.extension<AppPalette>(), isNotNull);

    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: Scaffold(
          body: ListView(
            children: const [
              GradientBannerCard(
                colors: [AppTheme.primaryBlue, AppTheme.accentTeal],
                child: Text('Banner'),
              ),
              SectionHeader(title: 'Matches', icon: Icons.sports_cricket),
              SoftCard(
                child: TintedIconBadge(
                  icon: Icons.groups_2_rounded,
                  color: AppTheme.accentPurple,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Banner'), findsOneWidget);
    expect(find.text('Matches'), findsOneWidget);
  });

  test('AppConstants inviteUrl and isInviteUri use societyplay.mahato.in', () {
    final url = AppConstants.inviteUrl(
      communityId: 'comm_123',
      invitationId: 'inv_456',
    );
    expect(url, 'https://societyplay.mahato.in/invite?c=comm_123&i=inv_456');
    expect(AppConstants.isInviteUri(Uri.parse(url)), isTrue);
    expect(
      AppConstants.isInviteUri(
        Uri.parse('societyplay://invite?c=comm_123&i=inv_456'),
      ),
      isTrue,
    );
    expect(
      AppConstants.isInviteUri(
        Uri.parse('https://example.com/invite?c=comm_123&i=inv_456'),
      ),
      isFalse,
    );
  });
}
