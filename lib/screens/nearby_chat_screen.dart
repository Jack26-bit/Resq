import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nearby_connections/nearby_connections.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/nearby_message.dart';

class NearbyChatScreen extends StatefulWidget {
  const NearbyChatScreen({super.key, this.inShell = false, this.alertDraft});

  final bool inShell;
  final String? alertDraft;

  @override
  State<NearbyChatScreen> createState() => _NearbyChatScreenState();
}

enum _Mode { visible, searching }

class _NearbyChatScreenState extends State<NearbyChatScreen>
    with WidgetsBindingObserver {
  static const _serviceId = 'org.resqnet.nearby.mesh.v1';
  static const _strategy = Strategy.P2P_CLUSTER;
  static Future<void> _cleanup = Future.value();
  static _NearbyChatScreenState? _active;
  final _name = 'ResQ ${1000 + Random.secure().nextInt(9000)}';
  final _nearby = Nearby();
  final _input = TextEditingController();
  final _devices = <String, String>{};
  static const _maxPeers = 4;
  final _peers = <String>{};
  final _window = NearbyMessageWindow();
  final _messages = <({bool outgoing, NearbyMessage message})>[];
  int _relayInFlight = 0;
  bool _relay = false;
  late bool _alert;
  final _scroll = ScrollController();
  Future<void>? _starting;
  Timer? _pairingTimeout;
  _Mode? _mode;
  String? _target;
  String? _code;
  String? _notice;
  bool _accepted = false;
  bool _sending = false;
  int _session = 0;

  @override
  void initState() {
    super.initState();
    _alert = widget.alertDraft != null;
    _input.text = widget.alertDraft ?? '';
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_mode != null &&
        _starting == null &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden)) {
      _end('Nearby session ended when the app left the foreground.');
    }
  }

  bool _current(int session) => mounted && _session == session;

  void _start(_Mode mode) {
    if (_starting != null || _mode != null) return;
    if (_active != null) {
      setState(() => _notice = 'End the other nearby session first.');
      return;
    }
    _active = this;
    final session = ++_session;
    setState(() {
      _mode = mode;
      _notice = null;
    });
    _starting = _open(mode, session).whenComplete(() {
      _starting = null;
      if (mounted) setState(() {});
    });
  }

  Future<void> _open(_Mode mode, int session) async {
    try {
      await _cleanup;
      if (!_current(session)) return;
      final sdk = await const MethodChannel('resq/nearby')
          .invokeMethod<int>('androidSdk');
      if (sdk == null || !_current(session)) return;
      final permissions = [
        if (sdk < 33) Permission.locationWhenInUse,
        if (sdk >= 31) ...[
          Permission.bluetoothScan,
          Permission.bluetoothConnect,
          Permission.bluetoothAdvertise,
        ],
        if (sdk >= 33) Permission.nearbyWifiDevices,
      ];
      final grants = await permissions.request();
      if (!_current(session)) return;
      if (grants.values.any((status) => !status.isGranted)) {
        _end(
            'Allow Nearby devices and any requested location access in Android settings.');
        return;
      }
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        _end('Return to ResQ to start a nearby session.');
        return;
      }
      final started = mode == _Mode.visible
          ? await _nearby.startAdvertising(
              _name,
              _strategy,
              serviceId: _serviceId,
              onConnectionInitiated: (id, info) => _pair(session, id, info),
              onConnectionResult: (id, status) =>
                  _connection(session, id, status),
              onDisconnected: (id) => _disconnected(session, id),
            )
          : await _nearby.startDiscovery(
              _name,
              _strategy,
              serviceId: _serviceId,
              onEndpointFound: (id, name, service) {
                if (_current(session) &&
                    service == _serviceId &&
                    _devices.length < 24) {
                  setState(
                      () => _devices[id] = name.characters.take(32).toString());
                }
              },
              onEndpointLost: (id) {
                if (_current(session)) setState(() => _devices.remove(id));
              },
            );
      if (!started && _current(session))
        _end('Nearby could not start. Check Wi-Fi and Bluetooth.');
    } catch (_) {
      if (_current(session))
        _end('Nearby could not start. Check permissions, Wi-Fi and Bluetooth.');
    }
  }

  Future<void> _connect(String id) async {
    if (_target != null || _peers.length >= _maxPeers || _peers.contains(id))
      return;
    final session = _session;
    setState(() => _target = id);
    _schedulePairingTimeout(session);
    try {
      final started = await _nearby.requestConnection(
        _name,
        id,
        onConnectionInitiated: (id, info) => _pair(session, id, info),
        onConnectionResult: (id, status) => _connection(session, id, status),
        onDisconnected: (id) => _disconnected(session, id),
      );
      if (!started && _current(session) && _target == id) {
        _clearPairing('Connection request failed.');
      }
    } catch (_) {
      if (_current(session) && _target == id) {
        _clearPairing('Connection request failed.');
      }
    }
  }

  void _schedulePairingTimeout(int session) {
    _pairingTimeout?.cancel();
    _pairingTimeout = Timer(const Duration(seconds: 45), () {
      if (_current(session)) _decline('Pairing timed out.');
    });
  }

  void _pair(int session, String id, ConnectionInfo info) {
    if (!_current(session)) return;
    if ((_target != null && _target != id) ||
        _peers.contains(id) ||
        _peers.length >= _maxPeers ||
        !RegExp(r'^[A-Za-z0-9]{4,16}$').hasMatch(info.authenticationToken)) {
      unawaited(_ignore(() => _nearby.rejectConnection(id)));
      return;
    }
    _schedulePairingTimeout(session);
    setState(() {
      _target = id;
      _code = info.authenticationToken;
    });
  }

  Future<void> _confirm() async {
    final id = _target;
    if (id == null || _code == null || _accepted) return;
    final session = _session;
    setState(() => _accepted = true);
    try {
      final accepted = await _nearby.acceptConnection(
        id,
        onPayLoadRecieved: (sender, payload) =>
            _receive(session, sender, payload),
        onPayloadTransferUpdate: (_, __) {},
      );
      if (!accepted && _current(session) && _target == id) {
        _decline('Pairing failed.');
      }
    } catch (_) {
      if (_current(session) && _target == id) _decline('Pairing failed.');
    }
  }

  void _clearPairing(String? notice) {
    _pairingTimeout?.cancel();
    setState(() {
      _target = null;
      _code = null;
      _accepted = false;
      _notice = notice;
    });
  }

  void _decline(String notice) {
    final id = _target;
    if (id == null) return;
    final accepted = _accepted;
    _devices.remove(id);
    _clearPairing(notice);
    unawaited(accepted
        ? _ignore(() => _nearby.disconnectFromEndpoint(id))
        : _ignore(() => _nearby.rejectConnection(id)));
  }

  void _connection(int session, String id, Status status) {
    if (!_current(session)) return;
    if (_target != id) {
      if (status == Status.CONNECTED && !_peers.contains(id)) {
        unawaited(_ignore(() => _nearby.disconnectFromEndpoint(id)));
      }
      return;
    }
    if (status == Status.CONNECTED && _accepted) {
      _peers.add(id);
      _clearPairing(null);
    } else {
      if (status == Status.CONNECTED) {
        unawaited(_ignore(() => _nearby.disconnectFromEndpoint(id)));
      }
      _clearPairing('Pairing was declined or failed.');
    }
  }

  void _disconnected(int session, String id) {
    if (!_current(session)) return;
    if (_target == id) {
      _clearPairing('Pairing ended.');
    } else if (_peers.remove(id)) {
      setState(() => _notice = 'A nearby phone disconnected.');
    }
  }

  void _receive(int session, String sender, Payload payload) {
    final bytes = payload.bytes;
    if (!_current(session) ||
        !_peers.contains(sender) ||
        payload.type != PayloadType.BYTES ||
        bytes == null) return;
    final message = NearbyMessage.decode(bytes);
    if (message == null || !_window.remember(message.id)) return;
    _addMessage(message, outgoing: false);

    final next = message.forward();
    if (!_relay || next == null || _relayInFlight >= 4) return;
    final peers = _peers.where((peer) => peer != sender).toList();
    if (peers.isEmpty) return;
    _relayInFlight++;
    unawaited(_publish(next, peers).whenComplete(() {
      if (_current(session)) _relayInFlight--;
    }));
  }

  Future<int> _publish(NearbyMessage message, List<String> peers) async {
    final bytes = message.encode();
    final results = await Future.wait(peers.map((peer) async {
      try {
        await _nearby
            .sendBytesPayload(peer, bytes)
            .timeout(const Duration(seconds: 5));
        return true;
      } catch (_) {
        return false;
      }
    }));
    return results.where((sent) => sent).length;
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (_peers.isEmpty || _sending || text.isEmpty) return;
    if (!NearbyMessage.validText(text)) {
      setState(() => _notice = 'Shorten your message and try again.');
      return;
    }
    final session = _session;
    final alert = _alert;
    if (alert) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Share nearby SOS alert?'),
          content: Text('$text\n\nPaired phones can forward this alert. '
              'Receipt is unconfirmed. Call local emergency services for urgent help.'),
          scrollable: true,
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Share alert')),
          ],
        ),
      );
      if (confirmed != true || !_current(session) || _peers.isEmpty) return;
    }
    final peers = _peers.toList();
    final message = NearbyMessage.create(text, alert: alert);
    _window.remember(message.id);
    setState(() {
      _sending = true;
      _notice = null;
    });
    final submitted = await _publish(message, peers);
    if (!_current(session)) return;
    setState(() {
      _sending = false;
      _notice = submitted == 0
          ? 'Could not submit this message. Try again.'
          : 'Submitted to $submitted of ${peers.length} paired phones. Receipt unconfirmed.';
    });
    if (submitted > 0) {
      _input.clear();
      _addMessage(message, outgoing: true);
    }
  }

  void _addMessage(NearbyMessage message, {required bool outgoing}) {
    setState(() {
      if (_messages.length == 50) _messages.removeAt(0);
      _messages.add((outgoing: outgoing, message: message));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  static Future<void> _ignore(Future<Object?> Function() operation) async {
    try {
      await operation();
    } catch (_) {
      // Attempt each cleanup operation even if the radio is already down.
    }
  }

  void _stop() {
    ++_session;
    if (identical(_active, this)) _active = null;
    _pairingTimeout?.cancel();
    final starting = _starting;
    final previous = _cleanup;
    _cleanup = () async {
      await previous;
      await starting;
      await _ignore(_nearby.stopAdvertising);
      await _ignore(_nearby.stopDiscovery);
      await _ignore(_nearby.stopAllEndpoints);
    }();
  }

  void _end(String? notice) {
    _stop();
    setState(() {
      _mode = null;
      _target = null;
      _peers.clear();
      _window.clear();
      _relayInFlight = 0;
      _relay = false;
      _code = null;
      _accepted = false;
      _sending = false;
      _devices.clear();
      _messages.clear();
      _input.clear();
      _notice = notice;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_mode != null) _stop();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final body = SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(20),
              children: [
                if (widget.inShell)
                  Text('Nearby chat',
                      style: Theme.of(context).textTheme.headlineSmall),
                const Text(
                    'Pair nearby Android phones to exchange text. Paired phones can forward messages if they enable relay. Keep this screen open. Messages clear when the session ends.'),
                const SizedBox(height: 12),
                if (_mode == null) ...[
                  FilledButton(
                    onPressed:
                        _starting == null ? () => _start(_Mode.visible) : null,
                    child: const Text('Make this phone visible'),
                  ),
                  OutlinedButton(
                    onPressed: _starting == null
                        ? () => _start(_Mode.searching)
                        : null,
                    child: const Text('Find a nearby phone'),
                  ),
                ] else ...[
                  TextButton(
                      onPressed: () => _end(null),
                      child: const Text('End session')),
                  Text('${_peers.length} paired phones'),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Relay messages between paired phones'),
                    subtitle: const Text(
                        'Includes nearby SOS alerts. Forwarding stops after three links.'),
                    value: _relay,
                    onChanged: (value) => setState(() => _relay = value),
                  ),
                  if (_code case final code?) ...[
                    Text('Compare this code on both phones: $code'),
                    FilledButton(
                      onPressed: _accepted ? null : _confirm,
                      child: Text(_accepted
                          ? 'Waiting for the other phone'
                          : 'Codes match'),
                    ),
                    TextButton(
                        onPressed: () => _decline('Pairing declined.'),
                        child: const Text('Decline')),
                  ] else if (_target != null)
                    const Text('Waiting for the pairing code?')
                  else if (_starting != null)
                    const LinearProgressIndicator()
                  else if (_peers.length >= _maxPeers)
                    const Text('Pairing limit reached for this session.')
                  else if (_mode == _Mode.visible)
                    Text(
                        'Visible as $_name. Choose Find a nearby phone on another device.')
                  else ...[
                    if (_devices.keys.every(_peers.contains))
                      const Text('Searching for visible phones?'),
                    for (final device in _devices.entries)
                      if (!_peers.contains(device.key))
                        ListTile(
                          title: Text(device.value),
                          onTap: () => _connect(device.key),
                        ),
                  ],
                ],
                if (_notice case final notice?)
                  Semantics(liveRegion: true, child: Text(notice)),
                for (final message in _messages)
                  ListTile(
                    leading:
                        message.message.alert ? const Icon(Icons.sos) : null,
                    title: Text(message.message.text),
                    subtitle: Text([
                      if (message.message.alert) 'Nearby SOS',
                      message.outgoing
                          ? 'You ? submitted'
                          : 'Received from nearby',
                    ].join(' ? ')),
                  ),
              ],
            ),
          ),
          if (_peers.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text('Send as nearby SOS alert'),
                value: _alert,
                onChanged:
                    _sending ? null : (value) => setState(() => _alert = value),
              ),
            ),
          if (_peers.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  Expanded(
                      child: TextField(
                    controller: _input,
                    maxLength: 256,
                    enabled: !_sending,
                    decoration: const InputDecoration(labelText: 'Message'),
                    onSubmitted: (_) => _send(),
                  )),
                  IconButton(
                      onPressed: _sending ? null : _send,
                      tooltip: 'Send',
                      icon: const Icon(Icons.send)),
                ],
              ),
            ),
        ],
      ),
    );
    return widget.inShell
        ? body
        : Scaffold(
            appBar: AppBar(title: const Text('Nearby chat')), body: body);
  }
}
