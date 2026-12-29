import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:resqnet/screens/sos_screen.dart';

void main() {
  testWidgets(
    'SOS shows an unavailable fix and retries with the correct hemispheres',
    (tester) async {
      final initial = Completer<Position?>();
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: SosScreen(
            readLocation: () async {
              if (++calls == 1) return initial.future;
              return Position(
                latitude: -33.8651,
                longitude: 151.2099,
                timestamp: DateTime.now(),
                accuracy: 10,
                altitude: 0,
                altitudeAccuracy: 0,
                heading: 0,
                headingAccuracy: 0,
                speed: 0,
                speedAccuracy: 0,
              );
            },
          ),
        ),
      );

      expect(find.text('Checking location…'), findsOneWidget);
      expect(find.text('34.0522 N, 118.2437 W'), findsNothing);
      initial.complete(null);
      await tester.pump();
      expect(find.text('Location unavailable'), findsOneWidget);
      await tester.ensureVisible(find.text('Retry location / Refresh'));
      await tester.tap(find.text('Retry location / Refresh'));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('Approximate fix available'), findsOneWidget);
      expect(find.text('Retry location / Refresh'), findsOneWidget);
    },
  );
}
