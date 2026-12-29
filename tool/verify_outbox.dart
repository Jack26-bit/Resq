import '../lib/services/sos_outbox.dart';

void check(bool condition, String label) {
  if (!condition) throw StateError(label);
  print('PASS $label');
}

void main() {
  final t = DateTime.utc(2026, 12, 29);
  final report = {
    'ownerUid': 'synthetic-a',
    'description': 'fixture',
    'location': null,
  };
  final queued = SosOutbox.create('stable-id', report, t);
  final restored = SosOutbox.decode('stable-id', queued.encode(), t);
  check(
    restored.id == queued.id && restored.report['description'] == 'fixture',
    'restart round trip',
  );
  check(restored.eligible('synthetic-a', t), 'owner eligible');
  check(!restored.eligible('synthetic-b', t), 'other owner denied');
  check(!restored.eligible('', t), 'signed-out denied');
  final retry = restored.failed(t);
  final restarted = SosOutbox.decode('stable-id', retry.encode(), t);
  check(!restarted.eligible('synthetic-a', t), 'persisted backoff after loss');
  check(
    restarted.eligible('synthetic-a', t.add(const Duration(seconds: 30))),
    'retry due',
  );
  check(
    !restored.eligible('synthetic-a', t.add(const Duration(hours: 24))),
    'expired not retried',
  );
  final ack = restored.acknowledged(t);
  check(
    ack.state == 'cloud saved' &&
        ack.report.length == 1 &&
        !ack.eligible('synthetic-a', t),
    'cloud ack redacts local details, never retried',
  );
  check(
    SosOutbox.decode('old', '{"description":"legacy"}', t).state ==
        'quarantined',
    'legacy null-owner quarantine',
  );
  check(
    SosOutbox.decode('old', 'corrupt', t).state == 'quarantined',
    'malformed quarantine',
  );
  check(
    approximateFix(12.987, 77.591, 10, t, t)?['latitude'] == 12.99,
    'approximate only',
  );
  check(
    approximateFix(12, 77, 10, t, t.add(const Duration(minutes: 3))) == null,
    'stale GPS rejected',
  );
  check(approximateFix(12, 77, 999, t, t) == null, 'poor GPS rejected');
}
