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
}
