import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:resqnet/main.dart' as resq;
import 'package:resqnet/services/offline_mesh_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('App and local Firebase exchange owner-scoped SOS and media',
      (tester) async {
    expect(resq.ResqApp.localPreview, isTrue,
        reason: 'Use RESQ_LOCAL_PREVIEW=true.');
    await resq.main();

    final guest = find.text('Open as demo guest');
    final openReport = find.text('Open SOS report');
    await waitFor(
        tester,
        find.byWidgetPredicate((widget) =>
            widget is Text &&
            const {'Open as demo guest', 'Open SOS report'}
                .contains(widget.data)));
    expect(Firebase.app().options.projectId, 'demo-resq-local');
    final auth = FirebaseAuth.instance;
    final firestore = FirebaseFirestore.instance;
    final storage = FirebaseStorage.instance;
    final outbox = OfflineMeshService();
    await auth.authStateChanges().first;
    await auth.signOut();
    await tester.pumpAndSettle();
    final run = DateTime.now().microsecondsSinceEpoch;
    const password = 'ResqEmulatorTest-123';
    final ownerEmail = 'integration-$run-owner@example.test';
    final otherEmail = 'integration-$run-other@example.test';
    final description = 'Fictional drill $run';
    const server = GetOptions(source: Source.server);
    final reports = firestore.collection('sos_reports');

    Future<void> enterAccount(String email, String action) async {
      await waitFor(tester, guest);
      final emailField = find.byWidgetPredicate((widget) =>
          widget is TextField && widget.decoration?.labelText == 'Test email');
      final passwordField = find.byWidgetPredicate((widget) =>
          widget is TextField &&
          widget.decoration?.labelText == 'Test password');
      await tester.enterText(emailField, email);
      await tester.enterText(passwordField, password);
      final button = find.text(action);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await waitFor(tester, openReport);
    }

    await enterAccount(ownerEmail, 'Create test account');
    final owner = auth.currentUser!.uid;
    final profile = await firestore.collection('users').doc(owner).get(server);
    expect(profile.data()?['uid'], owner);

    await firestore.disableNetwork();
    try {
      await tester.tap(openReport);
      await tester.pumpAndSettle();
      final descriptionField = find.byType(TextField);
      await tester.ensureVisible(descriptionField);
      await tester.enterText(descriptionField, description);
      final review = find.text('Review SOS report');
      await tester.ensureVisible(review);
      await tester.tap(review);
      await waitFor(tester, find.text('Save locally'));
      await tester.tap(find.text('Save locally'));
      await waitFor(tester, find.text('SOS SAVED'));
      expect(await outbox.pendingReportCount(), 1);
      await tester.tap(find.text('Share nearby alert'));
      await tester.pumpAndSettle();
      expect(find.text('Make this phone visible'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
    } finally {
      await firestore.enableNetwork();
    }

    await outbox.syncOfflineData();
    final ownerQuery = reports.where('ownerUid', isEqualTo: owner);
    final result = await ownerQuery.get(server);
    final saved = result.docs.single;
    expect(saved.data()['description'], description);
    expect(saved.data()['location'], isNull);
    expect((await outbox.ownerReportStates())['cloud saved'], 1);
    await outbox.syncOfflineData();
    expect((await ownerQuery.get(server)).docs.single.id, saved.id);
    final serverSnapshot = await ownerQuery
        .snapshots(includeMetadataChanges: true)
        .firstWhere((snapshot) => !snapshot.metadata.isFromCache)
        .timeout(const Duration(seconds: 20));
    expect(serverSnapshot.docs.single.id, saved.id);

    final mediaId = 'integration-media-$run';
    final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jC9sAAAAASUVORK5CYII=');
    await outbox.queueSosReport(mediaId, {
      'ownerUid': owner,
      'description': 'Fictional attachment $run',
      'status': 'PENDING_RESPONSE',
      'criticality': 'Medical',
      'timestamp': DateTime.now().toUtc().toIso8601String(),
      'location': null,
      'queuedMedia': [
        {
          'name': 'fixture.png',
          'contentType': 'image/png',
          'bytes': base64Encode(png)
        },
      ],
    });
    await outbox.syncOfflineData();
    final withMedia = await reports.doc(mediaId).get(server);
    final attachment =
        (withMedia.data()!['media_attachments'] as List).single as Map;
    final media = storage.ref(attachment['storagePath'] as String);
    expect(await media.getData(1024), orderedEquals(png));
    expect((await outbox.ownerReportStates())['cloud saved'], 2);

    await auth.signOut();
    expect(auth.currentUser, isNull);
    await auth.createUserWithEmailAndPassword(
        email: otherEmail, password: password);
    final other = auth.currentUser!.uid;
    expect(other, isNot(owner));
    expect((await reports.where('ownerUid', isEqualTo: other).get(server)).docs,
        isEmpty);
    expect(await outbox.ownerReportStates(), isEmpty);
    await expectLater(
        reports.doc(saved.id).get(server),
        throwsA(isA<FirebaseException>()
            .having((error) => error.code, 'code', 'permission-denied')));
    await expectLater(
        media.getData(1024),
        throwsA(isA<FirebaseException>()
            .having((error) => error.code, 'code', 'unauthorized')));
    await auth.signOut();
    await auth.signInWithEmailAndPassword(
        email: ownerEmail, password: password);
    expect(auth.currentUser!.uid, owner);
    await auth.signOut();
  });
}

Future<void> waitFor(WidgetTester tester, Finder finder) async {
  final timeout = DateTime.now().add(const Duration(seconds: 30));
  while (finder.evaluate().isEmpty && DateTime.now().isBefore(timeout)) {
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
  }
  expect(finder, findsOneWidget);
}
