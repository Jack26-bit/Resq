// Run with Flutter's Chrome test runner against firebase.phase1-test.json.
@TestOn('browser')
library;

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resqnet/services/offline_mesh_service.dart';
import 'package:resqnet/services/platform_sos_queue_web.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('FlutterFire syncs a browser outbox record and attachment', () async {
    const host = '127.0.0.1';
    const server = GetOptions(source: Source.server);
    await Firebase.initializeApp(
        options: const FirebaseOptions(
      apiKey: 'demo-resq-local-key',
      appId: '1:123456789:web:123456789abcdef',
      messagingSenderId: '123456789',
      projectId: 'demo-resq-local',
      storageBucket: 'demo-resq-local.appspot.com',
    ));
    final auth = FirebaseAuth.instance;
    await auth.useAuthEmulator(host, 29099, automaticHostMapping: false);
    final firestore = FirebaseFirestore.instance;
    firestore.useFirestoreEmulator(host, 28080, automaticHostMapping: false);
    final storage = FirebaseStorage.instance;
    await storage.useStorageEmulator(host, 29199, automaticHostMapping: false);

    final id = 'web-fixture-${DateTime.now().microsecondsSinceEpoch}';
    const password = 'resq-emulator-only';
    final created = await auth.createUserWithEmailAndPassword(
        email: '$id@example.test', password: password);
    final uid = created.user!.uid;
    final reports = firestore.collection('sos_reports');
    final ownerQuery = reports.where('ownerUid', isEqualTo: uid);
    final outbox = OfflineMeshService();
    final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jC9sAAAAASUVORK5CYII=');
    expect((await ownerQuery.get(server)).docs, isEmpty);

    await firestore.disableNetwork();
    try {
      await outbox.queueSosReport(id, {
        'ownerUid': uid,
        'description': 'Fictional browser report',
        'timestamp': DateTime.now().toUtc().toIso8601String(),
        'criticality': 'Medical',
        'status': 'PENDING_RESPONSE',
        'location': null,
        'queuedMedia': [
          {
            'name': 'fixture.png',
            'contentType': 'image/png',
            'bytes': base64Encode(png)
          },
        ],
      });
      expect(await outbox.pendingReportCount(), 1);
      expect(await PlatformSosQueue().readAll(), contains(id));
    } finally {
      await firestore.enableNetwork();
    }

    await outbox.syncOfflineData();
    expect((await outbox.ownerReportStates())['cloud saved'], 1);
    final saved = (await ownerQuery.get(server)).docs.single;
    expect(saved.id, id);
    final attachment =
        (saved.data()['media_attachments'] as List).single as Map;
    final ref = storage.ref(attachment['storagePath'] as String);
    expect(await ref.getData(1024), orderedEquals(png));
    await outbox.syncOfflineData();
    expect((await ownerQuery.get(server)).docs.single.id, id);

    await auth.signOut();
    await auth.createUserWithEmailAndPassword(
        email: '$id-other@example.test', password: password);
    expect(await outbox.ownerReportStates(), isEmpty);
    await expectLater(
        reports.doc(id).get(server),
        throwsA(isA<FirebaseException>()
            .having((error) => error.code, 'code', 'permission-denied')));
    await expectLater(
        ref.getData(1024),
        throwsA(isA<FirebaseException>()
            .having((error) => error.code, 'code', 'unauthorized')));
    await auth.signOut();
  },
      skip: !const bool.fromEnvironment('RESQ_FIREBASE_TESTS'),
      timeout: const Timeout(Duration(minutes: 2)));
}
