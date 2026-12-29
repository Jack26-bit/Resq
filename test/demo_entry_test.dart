import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resqnet/main.dart';

void main() {
  testWidgets('Default app runs fictional simulation without Firebase setup', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const ResqApp());
    expect(find.text('SIMULATION'), findsOneWidget);
    expect(find.text('Open configured experimental mode'), findsNothing);
    Future<void> tap(String label) async {
      final button = find.widgetWithText(FilledButton, label);
      await tester.scrollUntilVisible(button, 100);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await tap('Review fictional report');
    expect(find.text('Fictional report reviewed'), findsWidgets);
    final cancel = find.widgetWithText(TextButton, 'Cancel review');
    await tester.scrollUntilVisible(cancel, 100);
    await tester.ensureVisible(cancel);
    await tester.pumpAndSettle();
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(find.text('No training report yet'), findsOneWidget);
    await tap('Review fictional report');
    await tap('Simulate local save');
    await tap('Simulate network loss');
    await tap('Simulate cloud retry');
    expect(find.text('Simulated cloud storage acknowledged'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Default demo cannot navigate to provider routes', (
    tester,
  ) async {
    await tester.pumpWidget(const ResqApp());
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushNamed('/sos');
    await tester.pumpAndSettle();
    expect(find.text('SIMULATION'), findsOneWidget);
    expect(find.text('Open configured experimental mode'), findsNothing);
    navigator.pushNamed('/voice_agent');
    await tester.pumpAndSettle();
    expect(find.text('SIMULATION'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
