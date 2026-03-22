import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_iq/main.dart';

void main() {
  testWidgets('shows onboarding on first launch', (tester) async {
    await tester.pumpWidget(const IQGameApp());

    expect(find.text('Train Smarter'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('can navigate onboarding to home', (tester) async {
    await tester.pumpWidget(const IQGameApp());

    final cta = find.byKey(const ValueKey('onboarding-cta'));

    await tester.tap(cta);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.tap(cta);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.tap(cta);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('IQ Trainer'), findsWidgets);
    expect(find.text('Choose Category & Subtype'), findsOneWidget);
    expect(find.text('Mathematical Reasoning'), findsOneWidget);
    expect(find.text('Verbal Intelligence'), findsOneWidget);
  });
}
