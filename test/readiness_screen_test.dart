import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resqnet/screens/readiness_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Trusted contact saves offline, reloads, and can be removed', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    Future<void> open() async {
      await tester.pumpWidget(
        MaterialApp(home: ReadinessScreen(pendingCount: () async => 1)),
      );
      await tester.pumpAndSettle();
    }

    await open();
    await tester.enterText(find.byType(TextFormField).at(0), 'Test contact');
    await tester.enterText(find.byType(TextFormField).at(1), 'not a number');
    await tester.ensureVisible(find.text('Save contact'));
    await tester.tap(find.text('Save contact'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid phone number'), findsOneWidget);
    await tester.ensureVisible(find.byType(TextFormField).at(1));
    await tester.enterText(find.byType(TextFormField).at(1), '+12025550100');
    await tester.ensureVisible(find.text('Save contact'));
    await tester.tap(find.text('Save contact'));
    await tester.pumpAndSettle();
    expect(find.text('Open saved contact in dialer'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await open();
    expect(find.text('Test contact'), findsOneWidget);
    expect(find.text('+12025550100'), findsOneWidget);
    await tester.ensureVisible(find.text('Remove saved contact'));
    await tester.tap(find.text('Remove saved contact'));
    await tester.pumpAndSettle();
    expect(find.text('Open saved contact in dialer'), findsNothing);
    expect(
      (await SharedPreferences.getInstance()).getString(
        'resq.emergency_card.v1',
      ),
      isNull,
    );
  });

  testWidgets('Queue retry only reports local state, never dispatch', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    var count = 2;
    await tester.pumpWidget(
      MaterialApp(
        home: ReadinessScreen(
          pendingCount: () async => count,
          retrySync: () async {
            count = 0;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Retry sync and check queue'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text('2 report(s) awaiting sync or attachment upload.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Retry sync and check queue'));
    await tester.pumpAndSettle();
    expect(find.text('No reports in the local queue.'), findsOneWidget);
    expect(find.textContaining('does not confirm a responder'), findsOneWidget);
  });
}
