import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../core/platform/bluetooth_mesh_support.dart';
import 'sos_outbox.dart';
import 'platform_sos_queue.dart'
    if (dart.library.js_interop) 'platform_sos_queue_web.dart';

class OfflineMeshService {
  static final OfflineMeshService _instance = OfflineMeshService._internal();
  factory OfflineMeshService() => _instance;
  OfflineMeshService._internal();

  final _platformQueue = PlatformSosQueue();
  Future<Database>? _database;
  Future<void>? _sync;
  Timer? _retryTimer;
  final _activeReport = ValueNotifier<String?>(null);
  ValueListenable<String?> get activeReport => _activeReport;

  Future<Database> _openDatabase() async {
    final directory = await getDatabasesPath();
    return openDatabase(
      join(directory, 'resq_offline.db'),
      onCreate: (db, _) => db.execute(
        'CREATE TABLE sos_queue(id TEXT PRIMARY KEY, payload TEXT)',
      ),
      version: 1,
    );
  }

  Future<Database> get _db => _database ??= _openDatabase();

  void start() {
    if (_retryTimer != null) return;
    final auth = FirebaseAuth.instance;
    final connectivity = Connectivity();
    FirebaseStorage.instance.setMaxUploadRetryTime(const Duration(seconds: 30));
    auth.authStateChanges().listen((_) => unawaited(syncOfflineData()));
    connectivity.onConnectivityChanged.listen(
      (_) => unawaited(syncOfflineData()),
    );
    _retryTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(syncOfflineData()),
    );
  }

  Future<bool> isOffline() async => (await Connectivity().checkConnectivity())
      .contains(ConnectivityResult.none);

  Future<void> queueSosReport(String id, Map<String, dynamic> data) async {
    final payload = SosOutbox.create(id, data, DateTime.now().toUtc()).encode();
    if (supportsBluetoothMesh) {
      await (await _db).insert('sos_queue', {'id': id, 'payload': payload});
      return;
    }
    await _platformQueue.save(id, payload);
  }

  Future<Map<String, String>> _readAll() async {
    if (supportsBluetoothMesh) {
      return {
        for (final row in await (await _db).query('sos_queue'))
          row['id'] as String: row['payload'] as String,
      };
    }
    return _platformQueue.readAll();
  }

  Future<void> _persist(SosOutbox item) async {
    if (supportsBluetoothMesh) {
      await (await _db).update(
        'sos_queue',
        {'payload': item.encode()},
        where: 'id = ?',
        whereArgs: [item.id],
      );
    } else {
      await _platformQueue.save(item.id, item.encode());
    }
  }

  Future<Map<String, int>> ownerReportStates({String? ownerUid}) async {
    final uid = ownerUid ?? FirebaseAuth.instance.currentUser?.uid;
    final now = DateTime.now().toUtc();
    final counts = <String, int>{};
    for (final entry in (await _readAll()).entries) {
      final item = SosOutbox.decode(entry.key, entry.value, now);
      final state = item.state == 'quarantined'
          ? 'quarantined legacy (never sent)'
          : uid != null && item.ownedBy(uid)
              ? item.visibleState(now)
              : null;
      if (state != null) counts[state] = (counts[state] ?? 0) + 1;
    }
    return counts;
  }

  Future<int> pendingReportCount({String? ownerUid}) async {
    final states = await ownerReportStates(ownerUid: ownerUid);
    return states['queued'] ?? 0;
  }

  Future<List<SosOutbox>> ownerReports(String uid) async {
    final now = DateTime.now().toUtc();
    return (await _readAll())
        .entries
        .map((entry) => SosOutbox.decode(entry.key, entry.value, now))
        .where((item) => item.ownedBy(uid) && item.state != 'quarantined')
        .toList();
  }

  @Deprecated("Nearby sharing disabled pending verified Phase 2 transport")
  Future<void> broadcastSos(Map<String, dynamic> data) async {
    throw UnsupportedError("Nearby sharing is not available");
  }

  Future<void> syncOfflineData() async {
    final activeSync = _sync;
    if (activeSync != null) return activeSync;
    final sync = _syncQueuedReports();
    _sync = sync;
    try {
      await sync;
    } finally {
      _sync = null;
    }
  }

  Future<void> _syncQueuedReports() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || await isOffline()) return;

      for (final entry in (await _readAll()).entries) {
        final now = DateTime.now().toUtc();
        final item = SosOutbox.decode(entry.key, entry.value, now);
        if (!item.eligible(user.uid, now)) {
          // Quarantine legacy or malformed rows in place; never reassign them.
          if (item.state == 'quarantined') await _persist(item);
          continue;
        }
        if (FirebaseAuth.instance.currentUser?.uid != user.uid) break;
        // Persist retry scheduling before network work; a crash cannot create
        // an immediate retry loop. Stable report ID makes cloud write idempotent.
        final attempted = item.failed(now);
        await _persist(attempted);
        _activeReport.value = item.id;
        try {
          final published = await _tryPublish(
            item.id,
            jsonEncode(item.report),
            user.uid,
          );
          if (published && FirebaseAuth.instance.currentUser?.uid == user.uid) {
            await _persist(attempted.acknowledged(DateTime.now().toUtc()));
          }
        } finally {
          _activeReport.value = null;
        }
      }
    } catch (error) {
      debugPrint('SOS queue sync failed: ${error.runtimeType}');
    }
  }

  Future<bool> _tryPublish(String id, String payload, String uid) async {
    try {
      final data = jsonDecode(payload) as Map<String, dynamic>;
      if (data['ownerUid'] != uid ||
          FirebaseAuth.instance.currentUser?.uid != uid) return false;
      final files = data.remove('queuedMedia') as List<dynamic>? ?? [];
      data['expectedAttachments'] = files.length;
      data['timestamp'] = Timestamp.fromDate(
        DateTime.parse(data['timestamp'] as String),
      );
      final firestore = FirebaseFirestore.instance;
      final report = firestore.collection('sos_reports').doc(id);
      try {
        await report.set(data).timeout(const Duration(seconds: 30));
      } on FirebaseException catch (error) {
        if (error.code != 'permission-denied') rethrow;
        final existing = await report
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 30));
        if (existing.data()?['ownerUid'] != uid) rethrow;
      }

      final attachments = <Map<String, String>>[];
      for (final (index, file) in files.indexed) {
        if (FirebaseAuth.instance.currentUser?.uid != uid) return false;
        final ref = FirebaseStorage.instance.ref('sos_media/$uid/$id/$index');
        final contentType = file['contentType'] as String;
        final upload = ref.putData(
          base64Decode(file['bytes'] as String),
          SettableMetadata(contentType: contentType),
        );
        try {
          await upload.timeout(const Duration(seconds: 45));
        } on TimeoutException {
          unawaited(upload.cancel());
          rethrow;
        }
        attachments.add({
          'name': file['name'] as String,
          'storagePath': ref.fullPath,
          'contentType': contentType,
        });
      }
      if (FirebaseAuth.instance.currentUser?.uid != uid) return false;
      if (attachments.isNotEmpty) {
        await report.update({'media_attachments': attachments}).timeout(
            const Duration(seconds: 30));
      }
      return true;
    } catch (error) {
      debugPrint('SOS sync failed: ${error.runtimeType}');
      return false;
    }
  }
}
