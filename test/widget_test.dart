import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nectar_virtual_meter/src/app.dart';

void main() {
  testWidgets('app boots and shows the navigation bar', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MeterApp()),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Nectar Virtual Meter'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Apply'), findsOneWidget);
    expect(find.text('Setup'), findsOneWidget);
  });
}