import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pacekeong/app.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('navigates across all primary tabs and opens Share Studio', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: PaceKeongApp()));
    await tester.pumpAndSettle();

    expect(find.text('No training data yet'), findsOneWidget);

    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    expect(find.text('No training plan generated'), findsOneWidget);

    await tester.tap(find.text('Runs'));
    await tester.pumpAndSettle();
    expect(find.text('No synced runs yet'), findsOneWidget);

    await tester.tap(find.text('Preview Share Studio'));
    await tester.pumpAndSettle();
    expect(find.text('Run Share Studio'), findsWidgets);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('No synced runs yet'), findsOneWidget);

    await tester.tap(find.text('Shoes'));
    await tester.pumpAndSettle();
    expect(find.text('No running shoes added'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Intervals.icu Sync'), findsOneWidget);

    await tester.ensureVisible(find.text('Dark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.themeMode, ThemeMode.dark);
  });

  testWidgets('opens Welcome auth screen and validates form inputs', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: PaceKeongApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in with Email'), findsOneWidget);

    await tester.ensureVisible(find.text('Sign in with Email'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in with Email'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  testWidgets('opens Intervals.icu config form and Onboarding wizard', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: PaceKeongApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Configure Key'));
    await tester.pumpAndSettle();
    expect(find.text('Verify & Save'), findsOneWidget);

    await tester.ensureVisible(find.text('Verify & Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verify & Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter both your Intervals.icu Athlete ID and API Key.'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Edit Wizard'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit Wizard'));
    await tester.pumpAndSettle();
    expect(find.text('Race & Watch Setup'), findsOneWidget);
    expect(find.text('21.1K HM'), findsOneWidget);
  });
}
