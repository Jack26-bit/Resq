import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart';

class PlatformSosQueue {
  static const _store = 'reports';
  Future<IDBDatabase>? _opening;

  Future<IDBDatabase> _open() async {
    final request = window.indexedDB.open('resq_sos_queue', 1);
    final result = Completer<IDBDatabase>();
    request.onupgradeneeded = ((Event _) {
      (request.result as IDBDatabase).createObjectStore(_store);
    }).toJS;
    request.onsuccess = ((Event _) {
      final database = request.result as IDBDatabase;
      if (result.isCompleted) {
        database.close();
        return;
      }
      database.onversionchange = ((Event _) {
        database.close();
        _opening = null;
      }).toJS;
      result.complete(database);
    }).toJS;
    request.onerror = ((Event _) {
      if (!result.isCompleted)
        result.completeError(
          StateError('Could not open the browser SOS queue.'),
        );
    }).toJS;
    request.onblocked = ((Event _) {
      if (!result.isCompleted)
        result.completeError(
          StateError('Browser queue is blocked by another tab.'),
        );
    }).toJS;
    return result.future;
  }

  Future<void> save(String id, String payload) async {
    await _transaction('readwrite', (store) {
      store.put(jsonEncode([id, payload]).toJS, id.toJS);
      return () {};
    });
  }

  Future<Map<String, String>> readAll() async {
    return _transaction('readonly', (store) {
      final keys = store.getAllKeys();
      final rows = store.getAll();
      return () {
        final ids = (keys.result as JSArray<JSAny?>).toDart;
        final values = (rows.result as JSArray<JSAny?>).toDart;
        final reports = <String, String>{};
        for (var index = 0; index < ids.length; index++) {
          final key = ids[index];
          if (!key.typeofEquals('string')) continue;
          final id = (key as JSString).toDart;
          final value = values[index];
          try {
            final wrapper = jsonDecode((value as JSString).toDart);
            if (wrapper is! List || wrapper.length != 2 || wrapper[0] != id) {
              throw const FormatException('Mismatched browser queue key');
            }
            reports[id] = wrapper[1] as String;
          } catch (_) {
            // Return an invalid envelope so the outbox quarantines this row.
            reports[id] = '';
          }
        }
        return reports;
      };
    });
  }

  Future<void> remove(String id) async {
    await _transaction('readwrite', (store) {
      store.delete(id.toJS);
      return () {};
    });
  }

  Future<T> _transaction<T>(
    String mode,
    T Function() Function(IDBObjectStore) run,
  ) async {
    final opening = _opening ??= _open();
    late final IDBDatabase database;
    try {
      database = await opening;
    } catch (_) {
      if (identical(_opening, opening)) _opening = null;
      rethrow;
    }
    final transaction = database.transaction(_store.toJS, mode);
    final done = Completer<T>();
    final readResult = run(transaction.objectStore(_store));
    transaction.oncomplete = ((Event _) {
      try {
        done.complete(readResult());
      } catch (error, stackTrace) {
        done.completeError(error, stackTrace);
      }
    }).toJS;
    transaction.onabort = ((Event _) {
      done.completeError(
        StateError('The browser could not save or read the SOS queue.'),
      );
    }).toJS;
    return done.future;
  }
}
