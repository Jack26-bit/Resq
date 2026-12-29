import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key, this.localPreview = true});

  final bool localPreview;

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  bool _busy = false;
  String? _notice;

  Future<void> _requestDeletion() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Request account deletion?'),
        content:
            const Text('ResQ records this request for the project operator. '
                'It requires separate operator follow-up.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Record request'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      setState(() => _notice = 'Sign in to make a request.');
      return;
    }
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final firestore = FirebaseFirestore.instance;
      final request =
          firestore.collection('account_deletion_requests').doc(uid);
      final created = await firestore.runTransaction((transaction) async {
        if ((await transaction.get(request)).exists) return false;
        transaction.set(request, {
          'requestedAt': FieldValue.serverTimestamp(),
          'status': 'requested',
        });
        return true;
      }, timeout: const Duration(seconds: 15));
      if (mounted) {
        setState(() => _notice = created
            ? 'Request recorded. Data deletion is pending operator action.'
            : 'A request has already been recorded.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _notice =
            'Request could not be confirmed. Check your connection and retry.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Privacy and account data')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(widget.localPreview
                  ? 'Use fictional data in this local preview.'
                  : 'Use fictional data during pilot drills.'),
              const SizedBox(height: 12),
              const Text(
                  'Reports start on this device and may sync to Firebase. '
                  'Description, category, time, and any selected location or attachments '
                  'are available to your account and authorized responders. Camera and '
                  'microphone access apply to capture actions, such as recording video.'),
              const SizedBox(height: 12),
              const Text(
                  'The emergency card stays on this device. Remove it in Emergency readiness. '
                  'The sharing screen passes reviewed text to the app you select.'),
              const SizedBox(height: 12),
              const Text(
                  'Signed-in community users can read neighborhood posts. Nearby '
                  'search can send a search area to a maps provider. Echo sends prompts '
                  'to the configured AI backend and may send them to OpenAI when configured.'),
              const SizedBox(height: 12),
              const Text(
                  'A retention schedule, deletion process, and public privacy policy '
                  'must be set by the project operator before release.'),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: _busy ? null : _requestDeletion,
                child: Text(
                    _busy ? 'Recording request…' : 'Request account deletion'),
              ),
              if (_notice != null)
                Semantics(liveRegion: true, child: Text(_notice!)),
            ],
          ),
        ),
      );
}
