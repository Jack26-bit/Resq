import 'dart:convert';

/// Durable local envelope. Expiry stops automatic retry, not local retention.
class SosOutbox {
  static const ttl = Duration(hours: 24);
  static const maxAttempts = 8;
  final String id;
  final Map<String, dynamic> report;
  final String state;
  final int attempts;
  final DateTime nextAttempt;
  final DateTime expires;
  SosOutbox(
    this.id,
    this.report,
    this.state,
    this.attempts,
    this.nextAttempt,
    this.expires,
  );

  factory SosOutbox.create(
    String id,
    Map<String, dynamic> report,
    DateTime now,
  ) {
    final owner = report['ownerUid'];
    if (owner is! String || owner.isEmpty) {
      throw ArgumentError('A profile owner is required');
    }
    return SosOutbox(id, Map.of(report), 'queued', 0, now, now.add(ttl));
  }

  factory SosOutbox.decode(String id, String payload, DateTime now) {
    try {
      final data = jsonDecode(payload) as Map<String, dynamic>;
      if (data['outboxVersion'] == 1) {
        if (data['id'] != id ||
            !['queued', 'quarantined', 'cloud saved'].contains(data['state']) ||
            data['attempts'] is! int ||
            (data['attempts'] as int) < 0) {
          throw const FormatException('Invalid envelope');
        }
        return SosOutbox(
          id,
          Map<String, dynamic>.from(data['report'] as Map),
          data['state'] as String,
          data['attempts'] as int,
          DateTime.parse(data['nextAttempt'] as String),
          DateTime.parse(data['expires'] as String),
        );
      }
      // Legacy ownership is never inferred; legacy exact GPS is never exported.
      final owner = data['ownerUid'];
      final report = {...data, 'location': null};
      final created =
          DateTime.tryParse(data['timestamp']?.toString() ?? '') ?? now;
      return SosOutbox(
        id,
        report,
        owner is String && owner.isNotEmpty ? 'queued' : 'quarantined',
        0,
        now,
        created.add(ttl),
      );
    } catch (_) {
      return SosOutbox(id, {'rawLegacy': payload}, 'quarantined', 0, now, now);
    }
  }

  String encode() => jsonEncode({
        'outboxVersion': 1,
        'id': id,
        'report': report,
        'state': state,
        'attempts': attempts,
        'nextAttempt': nextAttempt.toUtc().toIso8601String(),
        'expires': expires.toUtc().toIso8601String(),
      });

  bool ownedBy(String uid) => uid.isNotEmpty && report['ownerUid'] == uid;
  bool eligible(String uid, DateTime now) =>
      ownedBy(uid) &&
      state == 'queued' &&
      attempts < maxAttempts &&
      now.isBefore(expires) &&
      !now.isBefore(nextAttempt);
  String visibleState(DateTime now) =>
      state == 'queued' && !now.isBefore(expires)
          ? 'expired'
          : state == 'queued' && attempts >= maxAttempts
              ? 'retry limit'
              : state;

  String deviceStatus(DateTime now, {required bool uploading}) {
    if (uploading) return 'Uploading to the configured service';
    return switch (visibleState(now)) {
      'cloud saved' => 'Stored by the service. Human receipt unconfirmed here.',
      'expired' => 'Needs attention. Automatic retry window expired.',
      'retry limit' => 'Needs attention. Send attempts exhausted.',
      'queued' when attempts > 0 =>
        'Last attempt unconfirmed. Waiting to retry.',
      _ => 'Saved on this device. Waiting to send.',
    };
  }

  SosOutbox failed(DateTime now) => SosOutbox(
        id,
        report,
        'queued',
        attempts + 1,
        now.add(Duration(seconds: 30 * (1 << attempts.clamp(0, 6).toInt()))),
        expires,
      );
  SosOutbox acknowledged(DateTime now) => SosOutbox(
        id,
        {'ownerUid': report['ownerUid']},
        'cloud saved',
        attempts,
        now,
        expires,
      );
}

Map<String, double>? approximateFix(
  double latitude,
  double longitude,
  double accuracy,
  DateTime captured,
  DateTime now,
) {
  final age = now.difference(captured);
  if (!latitude.isFinite ||
      !longitude.isFinite ||
      !accuracy.isFinite ||
      latitude.abs() > 90 ||
      longitude.abs() > 180 ||
      accuracy <= 0 ||
      accuracy > 250 ||
      age.isNegative ||
      age > const Duration(minutes: 2)) return null;
  return {
    'latitude': (latitude * 100).round() / 100,
    'longitude': (longitude * 100).round() / 100,
  };
}
