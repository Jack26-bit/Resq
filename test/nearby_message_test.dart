import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:resqnet/services/nearby_message.dart';

void main() {
  test('nearby alert traverses a chain once and stops at the hop limit', () {
    final sent = NearbyMessage.create('Fictional drill', alert: true);
    final sender = NearbyMessageWindow();
    final relay = NearbyMessageWindow();
    final receiver = NearbyMessageWindow();

    expect(sender.remember(sent.id), isTrue);
    final received = NearbyMessage.decode(sent.encode())!;
    expect(relay.remember(received.id), isTrue);
    final relayed = NearbyMessage.decode(received.forward()!.encode())!;
    expect(receiver.remember(relayed.id), isTrue);
    expect(relayed.id, sent.id);
    expect(relayed.text, sent.text);
    expect(relayed.alert, isTrue);
    expect(receiver.remember(sent.id), isFalse);
    expect(sender.remember(relayed.id), isFalse);
    expect(relayed.forward()!.remainingHops, 1);
    expect(relayed.forward()!.forward(), isNull);
  });

  test('invalid frames and oversized messages are rejected', () {
    final valid = NearbyMessage.create('Nearby chat', alert: false);
    expect(NearbyMessage.decode(Uint8List.fromList([255])), isNull);
    expect(NearbyMessage.decode(Uint8List(9000)), isNull);
    final data =
        jsonDecode(utf8.decode(valid.encode())) as Map<String, dynamic>;
    for (final invalid in [
      {'hops': 4},
      {'hops': 0},
      {'alert': 'true'},
      {'id': 'invalid'},
      {'text': 'x' * 1025},
    ]) {
      final frame =
          Uint8List.fromList(utf8.encode(jsonEncode({...data, ...invalid})));
      expect(NearbyMessage.decode(frame), isNull);
    }
  });
}
