import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resqnet/screens/device_home_screen.dart';
import 'package:resqnet/theme/appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Android home and contact card work without Firebase',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
      home: DeviceHomeScreen(workspace: (_) => const Text('Workspace loaded')),
    ));
    expect(find.text('Dial 112 (India)'), findsOneWidget);
    expect(find.text('Workspace loaded'), findsNothing);
    await tester.tap(find.text('Trusted contact card'));
    await tester.pumpAndSettle();
    expect(find.text('Save contact'), findsOneWidget);
    expect(find.text('SOS device queue'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Appearance can switch while staying on the same screen',
      (tester) async {
    final appearance = Appearance();
    addTearDown(appearance.dispose);
    await tester.pumpWidget(AppearanceScope(
      appearance: appearance,
      child: MaterialApp(
        home:
            DeviceHomeScreen(workspace: (_) => const Text('Workspace loaded')),
      ),
    ));
    await tester.tap(find.byTooltip('Use light mode'));
    await tester.pump();
    expect(appearance.value, ThemeMode.light);
    expect(find.text('Dial 112 (India)'), findsOneWidget);
    expect(find.byTooltip('Use dark mode'), findsOneWidget);
  });
}
