import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resqnet/main.dart';
import 'package:resqnet/screens/home_screen.dart';
import 'package:resqnet/screens/sos_screen.dart';
import 'package:resqnet/screens/nearby_chat_screen.dart';
import 'package:resqnet/theme/colors.dart';

void main() {
  testWidgets('Dashboard routes to SOS and map on a narrow display', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var openedSos = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: Scaffold(body: HomeScreen(onOpenSos: () => openedSos = true)),
        routes: {
          '/map': (_) =>
              Scaffold(appBar: AppBar(), body: const Text('Map destination')),
          '/readiness': (_) =>
              const Scaffold(body: Text('Readiness destination')),
        },
      ),
    );

    expect(tester.takeException(), isNull);

    final sos = find.text('Open SOS report');
    expect(sos.hitTestable(), findsOneWidget);
    await tester.tap(sos);
    expect(openedSos, isTrue);

    final map = find.text('My reports and map');
    await tester.scrollUntilVisible(map.hitTestable(), 120);
    await tester.pumpAndSettle();
    await tester.tap(map);
    await tester.pumpAndSettle();
    expect(find.text('Map destination'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    final readiness = find.text('Emergency card & SOS queue');
    await tester.scrollUntilVisible(readiness.hitTestable(), 120);
    await tester.tap(readiness);
    await tester.pumpAndSettle();
    expect(find.text('Readiness destination'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home does not start unopened location or mesh tools', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: buildTheme(), home: const AppShell()),
    );
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(SosScreen, skipOffstage: false), findsNothing);
    expect(find.byType(NearbyChatScreen, skipOffstage: false), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Drawer on a small screen does not advertise fake connection status',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester
        .pumpWidget(MaterialApp(theme: buildTheme(), home: const AppShell()));
    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    expect(find.text('Check the live fix on the SOS screen'), findsOneWidget);
    expect(find.text('Nearby delivery unavailable'), findsOneWidget);
    expect(find.text('40.7128° N, 74.0060° W'), findsNothing);
    expect(find.byType(SwitchListTile), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
