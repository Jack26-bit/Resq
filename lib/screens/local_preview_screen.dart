import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class LocalPreviewAccount extends StatefulWidget {
  const LocalPreviewAccount({super.key, required this.child});

  final Widget child;

  @override
  State<LocalPreviewAccount> createState() => _LocalPreviewAccountState();
}

enum _AccountAction { guest, signIn, create }

class _LocalPreviewAccountState extends State<LocalPreviewAccount> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _auth = FirebaseAuth.instance;
  late final _session = _auth.authStateChanges();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit(_AccountAction action) async {
    if (_busy) return;
    final email = _email.text.trim();
    final password = _password.text;
    if (action != _AccountAction.guest &&
        (!email.toLowerCase().endsWith('@example.test') ||
            password.length < 6)) {
      setState(() => _error =
          'Use an @example.test email and a test password of at least six characters.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final credential = await switch (action) {
        _AccountAction.guest => _auth.signInAnonymously(),
        _AccountAction.signIn =>
          _auth.signInWithEmailAndPassword(email: email, password: password),
        _AccountAction.create => _auth.createUserWithEmailAndPassword(
            email: email, password: password),
      };
      final user = credential.user!;
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'name': user.isAnonymous ? 'Demo guest' : email.split('@').first,
        'lastSeen': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseAuthException catch (error) {
      _error = 'Local sign-in failed (${error.code}).';
    } catch (_) {
      await _auth.signOut();
      _error =
          'Could not save the demo profile. Check the local emulators and try again.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: _session,
        builder: (context, session) {
          if (!_busy && session.data != null) return widget.child;
          return Scaffold(
            appBar: AppBar(title: const Text('ResQ · Local preview')),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(24),
                  children: [
                    Text('Open the ResQ dashboard',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    const Text(
                        'Portfolio prototype. Use fictional data. Reports stay in the local Firebase emulators and do not reach responders.'),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed:
                          _busy ? null : () => _submit(_AccountAction.guest),
                      icon: const Icon(Icons.dashboard_outlined),
                      label: const Text('Open as demo guest'),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _email,
                      enabled: !_busy,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                          labelText: 'Test email',
                          hintText: 'demo@example.test'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      enabled: !_busy,
                      obscureText: true,
                      decoration:
                          const InputDecoration(labelText: 'Test password'),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      children: [
                        OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () => _submit(_AccountAction.create),
                            child: const Text('Create test account')),
                        TextButton(
                            onPressed: _busy
                                ? null
                                : () => _submit(_AccountAction.signIn),
                            child: const Text('Sign in')),
                      ],
                    ),
                    if (_busy) const LinearProgressIndicator(),
                    if (_error case final error?)
                      Text(error,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                  ],
                ),
              ),
            ),
          );
        },
      );
}

enum PreviewTool {
  mesh('Offline mesh', 'Nearby transport', Icons.bluetooth_connected,
      'Simulate how a fictional SOS could move between nearby devices. No Bluetooth transmission occurs.'),
  ai('AI assistance', 'AI provider', Icons.support_agent,
      'Sample question: How can I prepare for a drill? Sample response: Write down a meeting point and review it with your household.'),
  community(
      'Community',
      'Community workflow',
      Icons.volunteer_activism_outlined,
      'Training request: Help organize supplies at the fictional West Hall drill.'),
  incidents('Local incidents', 'Local incidents', Icons.location_on_outlined,
      'Fictional incident: A water outage at West Hall was reported during the exercise.'),
  disaster('Disaster mode', 'Disaster conditions', Icons.warning_amber_rounded,
      'Fictional broadcast: Heavy rain is expected in the exercise area. Risk is marked high. Route B is the sample evacuation route.'),
  conflict('War mode', 'Conflict mode', Icons.shield_outlined,
      'Fictional alert: The exercise area is closed. The training check-in point is West Hall.'),
  translate('Translate', 'Translation', Icons.translate,
      'Sample translation: “Where is the meeting point?” → “¿Dónde está el punto de encuentro?”'),
  voice('Voice assistance', 'Voice provider', Icons.mic_none,
      'Sample voice prompt: “Which part of the training exercise would you like to review?”'),
  scan('Smart scan', 'Smart scan provider', Icons.document_scanner_outlined,
      'Sample recognition result: First-aid kit. Camera and image recognition are inactive in this web preview.');

  const PreviewTool(this.title, this.unavailableName, this.icon, this.sample);

  final String title;
  final String unavailableName;
  final IconData icon;
  final String sample;
}

class LocalPreviewTool extends StatefulWidget {
  const LocalPreviewTool(this.tool, {super.key, this.inShell = false});

  final PreviewTool tool;
  final bool inShell;

  @override
  State<LocalPreviewTool> createState() => _LocalPreviewToolState();
}

class _LocalPreviewToolState extends State<LocalPreviewTool> {
  bool _acted = false;

  @override
  Widget build(BuildContext context) {
    final tool = widget.tool;
    final body = ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (widget.inShell)
          Text(tool.title, style: Theme.of(context).textTheme.headlineSmall),
        Card(
          child: ListTile(
            leading: Icon(tool.icon),
            title: const Text('Fictional training scenario'),
            subtitle: Text(tool.sample),
          ),
        ),
        if (tool == PreviewTool.mesh || tool == PreviewTool.community) ...[
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => setState(() => _acted = !_acted),
            child: Text(switch (tool) {
              PreviewTool.mesh =>
                _acted ? 'Reset simulation' : 'Simulate SOS relay',
              _ => _acted ? 'Withdraw demo offer' : 'I can help',
            }),
          ),
          if (_acted)
            Semantics(
              liveRegion: true,
              child: Text(tool == PreviewTool.mesh
                  ? 'Simulation: training report received by Peer B and relayed to Peer C.'
                  : 'Demo offer recorded for this screen. No message was sent.'),
            ),
        ],
        if (tool == PreviewTool.ai)
          TextButton.icon(
            onPressed: () => Navigator.of(context).pushNamed('/voice_agent'),
            icon: const Icon(Icons.mic_none),
            label: const Text('Open voice assistance preview'),
          ),
      ],
    );
    return widget.inShell
        ? body
        : Scaffold(appBar: AppBar(title: Text(tool.title)), body: body);
  }
}
