import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/sos_outbox.dart';

Future<void> openIndiaEmergencyDialer(BuildContext context) async {
  try {
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        await const MethodChannel('resq/emergency_dialer')
                .invokeMethod<bool>('openIndia112') ==
            true) {
      return;
    }
  } catch (_) {
    // A device may have no installed dialer.
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Use a phone in India to dial 112.')),
    );
  }
}

class TrustedShareScreen extends StatefulWidget {
  const TrustedShareScreen({super.key});

  @override
  State<TrustedShareScreen> createState() => _TrustedShareScreenState();
}

class _TrustedShareScreenState extends State<TrustedShareScreen> {
  final _message = TextEditingController(
    text: 'I need help. Please contact me when you receive this message.',
  );
  String? _location;
  String? _notice;
  bool _busy = false;

  String get _text => [
        _message.text.trim(),
        if (_location != null) _location!,
      ].where((line) => line.isNotEmpty).join('\n');

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _addLocation() async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Location is disabled');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError('Location permission is unavailable');
      }
      final fix = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      final approx = approximateFix(
        fix.latitude,
        fix.longitude,
        fix.accuracy,
        fix.timestamp,
        DateTime.now(),
      );
      if (approx == null) throw StateError('No usable location');
      if (mounted) {
        setState(() {
          _location =
              'Approximate location: ${approx['latitude']}, ${approx['longitude']}.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _notice =
            'No usable location. You can share the message without it.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(BuildContext buttonContext) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    try {
      final result = await SharePlus.instance.share(ShareParams(
        text: _text,
        sharePositionOrigin:
            box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        downloadFallbackEnabled: false,
      ));
      if (!mounted) return;
      setState(() => _notice = result.status == ShareResultStatus.unavailable
          ? 'Delivery is unconfirmed. Use Copy message if sharing is unavailable.'
          : 'Check the messaging app for delivery.');
    } catch (_) {
      if (mounted)
        setState(() => _notice = 'Sharing unavailable. Use Copy message.');
    }
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: _text));
      if (mounted)
        setState(() => _notice = 'Copied. Paste into a message you choose.');
    } catch (_) {
      if (mounted)
        setState(() => _notice = 'Clipboard unavailable on this device.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Share with trusted contacts')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Review the message, then choose the app and recipient. '
                'ResQ cannot confirm delivery.'),
            const SizedBox(height: 16),
            TextField(
              controller: _message,
              onChanged: (_) => setState(() {}),
              minLines: 2,
              maxLines: 5,
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Message to share'),
            ),
            const Text('Location is optional and only included if you add it.'),
            if (_location != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_location!),
                trailing: IconButton(
                  tooltip: 'Remove location',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    _location = null;
                    _notice = null;
                  }),
                ),
              )
            else
              OutlinedButton(
                onPressed: _busy ? null : _addLocation,
                child: Text(
                    _busy ? 'Checking location…' : 'Add approximate location'),
              ),
            Builder(builder: (buttonContext) {
              return FilledButton.icon(
                onPressed:
                    _busy || _text.isEmpty ? null : () => _share(buttonContext),
                icon: const Icon(Icons.share_outlined),
                label: const Text('Open sharing options'),
              );
            }),
            TextButton(
              onPressed: _busy || _text.isEmpty ? null : _copy,
              child: const Text('Copy message'),
            ),
            if (_notice != null)
              Semantics(liveRegion: true, child: Text(_notice!)),
          ],
        ),
      ),
    );
  }
}

class PreparednessScreen extends StatelessWidget {
  const PreparednessScreen({super.key});

  static final _source = Uri.https('www.dgfscdhg.gov.in', '/earthquakes');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Emergency preparedness')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Make a household plan', style: theme.titleLarge),
            const Text('Agree on a meeting place and a trusted contact. '
                'Keep a basic emergency kit where household members can reach it.'),
            const SizedBox(height: 20),
            Text('During earthquake shaking indoors', style: theme.titleLarge),
            const Text(
                'Drop, cover and hold on. Take cover under a sturdy desk '
                'or table if one is nearby.'),
            const SizedBox(height: 20),
            const Text(
                'This reference is available offline. Local expert review '
                'is pending. Follow instructions from local authorities.'),
            TextButton(
              onPressed: () async {
                bool opened = false;
                try {
                  opened = await launchUrl(_source,
                      mode: LaunchMode.externalApplication);
                } catch (_) {
                  // The bundled instructions remain available.
                }
                if (!opened && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content:
                            Text('Source link unavailable on this device.')),
                  );
                }
              },
              child: const Text(
                  'Source: Directorate General Fire Services, Civil Defence & Home Guards (India)'),
            ),
          ],
        ),
      ),
    );
  }
}
