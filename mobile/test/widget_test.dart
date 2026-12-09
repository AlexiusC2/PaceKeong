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
    expect(find.text('Appearance'), findsOneWidget);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.themeMode, ThemeMode.dark);
  });
}
