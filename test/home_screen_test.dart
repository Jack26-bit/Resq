import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resqnet/screens/home_screen.dart';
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
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: Scaffold(body: HomeScreen(onOpenSos: () => openedSos = true)),
        routes: {'/map': (_) => const Scaffold(body: Text('Map destination'))},
      ),
    );

    expect(tester.takeException(), isNull);

    final sos = find.text('Open SOS report');
    expect(sos.hitTestable(), findsOneWidget);
    await tester.tap(sos);
    expect(openedSos, isTrue);

    final map = find.text('Live map');
    await tester.scrollUntilVisible(map.hitTestable(), 120);
    await tester.pumpAndSettle();
    await tester.tap(map);
    await tester.pumpAndSettle();
    expect(find.text('Map destination'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
