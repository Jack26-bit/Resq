import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/offline_mesh_service.dart';
import '../services/sos_outbox.dart';

/// A deliberately local emergency contact card, with no automatic messaging.
class ReadinessScreen extends StatefulWidget {
  const ReadinessScreen({
    super.key,
    this.pendingCount,
    this.retrySync,
    this.cardOnly = false,
  });

  final Future<int> Function()? pendingCount;
  final Future<void> Function()? retrySync;
  final bool cardOnly;

  @override
  State<ReadinessScreen> createState() => _ReadinessScreenState();
}

class _ReadinessScreenState extends State<ReadinessScreen> {
  static const _storageKey = 'resq.emergency_card.v1';
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _loading = true;
  bool _busy = false;
  bool _queueBusy = true;
  int? _pending;
  Map<String, int>? _states;
  List<SosOutbox> _reports = [];
  String? _queueOwner;
  String? _savedPhone;
  String? _cardError;
  String? _queueError;

  @override
  void initState() {
    super.initState();
    _load();
    if (!widget.cardOnly) {
      if (widget.pendingCount == null) {
        OfflineMeshService().activeReport.addListener(_onUploadChanged);
      }
      _refresh();
    }
  }

  @override
  void dispose() {
    if (!widget.cardOnly && widget.pendingCount == null) {
      OfflineMeshService().activeReport.removeListener(_onUploadChanged);
    }
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _onUploadChanged() {
    if (OfflineMeshService().activeReport.value == null && !_queueBusy) {
      _refresh();
    }
  }

  Future<void> _load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(
        _storageKey,
      );
      if (!mounted) return;
      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        _name.text = data['name'] as String;
        _phone.text = data['phone'] as String;
        _savedPhone = _phone.text;
      }
    } catch (_) {
      if (mounted) _cardError = 'Could not load the saved card.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save({bool clear = false}) async {
    if (_loading || _busy) return;
    if (!clear && !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _cardError = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = _name.text.trim();
      final phone = _phone.text.trim().replaceAll(RegExp(r'[ ()-]'), '');
      final success = clear
          ? await prefs.remove(_storageKey)
          : await prefs.setString(
              _storageKey,
              jsonEncode({'name': name, 'phone': phone}),
            );
      if (!success) throw StateError('Storage rejected the change');
      if (!mounted) return;
      setState(() {
        _savedPhone = clear ? null : phone;
        if (clear) {
          _name.clear();
          _phone.clear();
        } else {
          _name.text = name;
          _phone.text = phone;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(clear ? 'Card removed' : 'Card saved on this device'),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _cardError = 'Could not update the card. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh({bool retry = false}) async {
    setState(() {
      _queueBusy = true;
      _queueError = null;
    });
    try {
      final uid = widget.pendingCount == null
          ? FirebaseAuth.instance.currentUser?.uid
          : null;
      if (retry) {
        await (widget.retrySync ?? OfflineMeshService().syncOfflineData)();
      }
      final states = widget.pendingCount == null
          ? await OfflineMeshService().ownerReportStates()
          : null;
      final count = states == null
          ? await widget.pendingCount!()
          : (states['queued'] ?? 0);
      final reports = uid == null
          ? <SosOutbox>[]
          : await OfflineMeshService().ownerReports(uid);
      if (mounted)
        setState(() {
          _pending = count;
          _states = states;
          _reports = reports;
          _queueOwner = uid;
        });
    } catch (_) {
      if (mounted) {
        setState(() {
          _pending = null;
          _states = null;
          _reports = [];
          _queueError = 'Queue status unavailable. Try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _queueBusy = false);
    }
  }

  Future<void> _openDialer() async {
    final phone = _savedPhone;
    if (phone == null) return;
    try {
      if (!await launchUrl(
        Uri(scheme: 'tel', path: phone),
        mode: LaunchMode.externalApplication,
      )) {
        throw StateError('No dialer');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not open a phone app. Dial the number manually.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Emergency readiness')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            Text('Trusted contact', style: theme.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Save one contact who agrees to be listed. This card is stored on this device, not sent with your SOS, and is not encrypted by ResQ. Avoid entering medical or other sensitive details.',
            ),
            const SizedBox(height: 16),
            if (_loading)
              const LinearProgressIndicator()
            else
              Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _name,
                      enabled: !_busy,
                      maxLength: 80,
                      decoration: const InputDecoration(
                        labelText: 'Contact name',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                              ? 'Enter a name'
                              : null,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _phone,
                      enabled: !_busy,
                      keyboardType: TextInputType.phone,
                      maxLength: 30,
                      decoration: const InputDecoration(
                        labelText:
                            'Phone number (with country code if applicable)',
                      ),
                      validator: (value) {
                        final normalized = (value ?? '').trim().replaceAll(
                              RegExp(r'[ ()-]'),
                              '',
                            );
                        return RegExp(r'^\+?[0-9]{3,15}$').hasMatch(normalized)
                            ? null
                            : 'Enter a valid phone number';
                      },
                    ),
                    if (_cardError != null)
                      Text(
                        _cardError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: _busy ? null : () => _save(),
                      child: const Text('Save contact'),
                    ),
                    if (_savedPhone != null) ...[
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _openDialer,
                        icon: const Icon(Icons.call_outlined),
                        label: const Text('Open saved contact in dialer'),
                      ),
                      TextButton(
                        onPressed: _busy ? null : () => _save(clear: true),
                        child: const Text('Remove saved contact'),
                      ),
                    ],
                  ],
                ),
              ),
            if (!widget.cardOnly) ...[
              const SizedBox(height: 32),
              Text('SOS device queue', style: theme.titleLarge),
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  _queueBusy
                      ? 'Checking device queue…'
                      : _queueError ??
                          (_pending == 0
                              ? 'No reports in the local queue.'
                              : '$_pending report(s) awaiting sync or attachment upload.'),
                ),
              ),
              if (_states != null)
                for (final entry in _states!.entries)
                  Text('${entry.key}: ${entry.value}'),
              const Text(
                'Nearby receipt: not available. Cloud saved means storage only; not responder receipt.',
              ),
              const SizedBox(height: 8),
              const Text(
                'A report leaving the queue does not confirm a responder received it or that help is coming. Retry happens while the app is open. Call official emergency services directly whenever possible.',
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _queueBusy ? null : () => _refresh(),
                child: const Text('Refresh queue'),
              ),
              OutlinedButton(
                onPressed: _queueBusy ? null : () => _refresh(retry: true),
                child: const Text('Retry sync and check queue'),
              ),
              if (widget.pendingCount == null)
                StreamBuilder<User?>(
                  stream: FirebaseAuth.instance.authStateChanges(),
                  builder: (context, auth) {
                    if (_queueOwner == null || auth.data?.uid != _queueOwner) {
                      return const SizedBox.shrink();
                    }
                    return ValueListenableBuilder<String?>(
                      valueListenable: OfflineMeshService().activeReport,
                      builder: (context, active, _) {
                        return Column(children: [
                          for (final report in _reports)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(report.deviceStatus(
                                DateTime.now().toUtc(),
                                uploading: active == report.id,
                              )),
                              subtitle: Text('Report ID: ${report.id}'),
                            ),
                        ]);
                      },
                    );
                  },
                ),
            ],
          ],
        ),
      ),
    );
  }
}
