import 'dart:convert';
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

class NearbyMessage {
  const NearbyMessage._(this.id, this.text, this.alert, this.remainingHops);

  static const maxHops = 3;
  static const maxTextBytes = 1024;
  static const _maxFrameBytes = 8192;
  static final _uuid = RegExp(
    r'^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$',
  );

  final String id;
  final String text;
  final bool alert;
  final int remainingHops;

  static bool validText(String text) =>
      text.trim().isNotEmpty && utf8.encode(text).length <= maxTextBytes;

  factory NearbyMessage.create(String text, {required bool alert}) {
    if (!validText(text)) throw ArgumentError('Invalid nearby message text');
    return NearbyMessage._(const Uuid().v4(), text.trim(), alert, maxHops);
  }

  NearbyMessage? forward() => remainingHops <= 1
      ? null
      : NearbyMessage._(id, text, alert, remainingHops - 1);

  Uint8List encode() => Uint8List.fromList(utf8.encode(jsonEncode({
        'id': id,
        'text': text,
        'alert': alert,
        'hops': remainingHops,
      })));

  static NearbyMessage? decode(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > _maxFrameBytes) return null;
    try {
      final data = jsonDecode(utf8.decode(bytes));
      if (data is! Map<String, dynamic>) return null;
      final id = data['id'];
      final text = data['text'];
      final alert = data['alert'];
      final hops = data['hops'];
      if (id is! String ||
          !_uuid.hasMatch(id) ||
          text is! String ||
          !validText(text) ||
          alert is! bool ||
          hops is! int ||
          hops < 1 ||
          hops > maxHops) {
        return null;
      }
      return NearbyMessage._(id, text, alert, hops);
    } on FormatException {
      return null;
    }
  }
}

/// Remember recently displayed IDs so cycles do not repeat or amplify a report.
class NearbyMessageWindow {
  final _seen = <String>{};

  bool remember(String id) {
    if (!_seen.add(id)) return false;
    if (_seen.length > 512) _seen.remove(_seen.first);
    return true;
  }

  void clear() => _seen.clear();
}
