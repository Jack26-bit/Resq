import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../theme/appearance.dart';
import 'demo_screen.dart';
import 'emergency_tools.dart';
import 'nearby_chat_screen.dart';

class LocalPreviewAccount extends StatefulWidget {
  const LocalPreviewAccount(
      {super.key, required this.child, this.pilot = false});

  final Widget child;
  final bool pilot;

  @override
  State<LocalPreviewAccount> createState() => _LocalPreviewAccountState();
}

enum _AccountAction { guest, signIn, create }

class _LocalPreviewAccountState extends State<LocalPreviewAccount> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _auth = FirebaseAuth.instance;
  late final _session = _auth.idTokenChanges().asyncMap((user) async {
    if (!widget.pilot || user == null) return (user: user, allowed: true);
    final token = await user.getIdTokenResult();
    return (user: user, allowed: token.claims?['pilot'] == true);
  });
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
        (password.length < 6 ||
            (widget.pilot
                ? !email.contains('@')
                : !email.toLowerCase().endsWith('@example.test')))) {
      setState(() => _error = widget.pilot
          ? 'Enter your invited email and password.'
          : 'Use an @example.test email and a test password of at least six characters.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final credential = await (switch (action) {
        _AccountAction.guest => _auth.signInAnonymously(),
        _AccountAction.signIn =>
          _auth.signInWithEmailAndPassword(email: email, password: password),
        _AccountAction.create => _auth.createUserWithEmailAndPassword(
            email: email, password: password),
      })
          .timeout(const Duration(seconds: 10));
      final user = credential.user!;
      if (!widget.pilot) unawaited(_saveProfile(user, email));
    } on FirebaseAuthException catch (error) {
      _error = widget.pilot
          ? 'Unable to sign in with those credentials.'
          : 'Local sign-in failed (${error.code}).';
    } on TimeoutException {
      _error =
          'Sign-in took too long. Check your connection or open offline practice.';
    } catch (_) {
      _error = 'Sign-in is unavailable. Try again or open offline practice.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveProfile(User user, String email) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'name': user.isAnonymous ? 'Demo guest' : email.split('@').first,
        'lastSeen': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 8));
    } catch (_) {
      // Auth is sufficient for the shell and per-feature Firebase rules.
    }
  }

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<({User? user, bool allowed})>(
        stream: _session,
        builder: (context, session) {
          final data = session.data;
          if (!_busy &&
              !session.hasError &&
              data?.allowed == true &&
              data?.user != null &&
              data?.user?.uid == _auth.currentUser?.uid) {
            return KeyedSubtree(
                key: ValueKey(data!.user!.uid), child: widget.child);
          }
          final denied =
              widget.pilot && (session.hasError || data?.allowed == false);
          final textTheme = Theme.of(context).textTheme;
          return Scaffold(
            appBar: AppBar(
                title: const Text('ResQ'), actions: const [AppearanceButton()]),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(24),
                  children: [
                    Text(widget.pilot ? 'ResQ pilot' : 'Local preview',
                        style: textTheme.displayMedium),
                    const SizedBox(height: 8),
                    Text(widget.pilot
                        ? 'Sign in with an account provided by your pilot organizer.'
                        : 'Use fictional data. Reports stay on this computer and do not reach responders.'),
                    const SizedBox(height: 20),
                    if (widget.pilot)
                      OutlinedButton.icon(
                        onPressed: () => openIndiaEmergencyDialer(context),
                        icon: const Icon(Icons.call_outlined),
                        label: const Text('Dial 112 (India)'),
                      ),
                    if (widget.pilot)
                      OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const NearbyChatScreen(),
                          ),
                        ),
                        icon: const Icon(Icons.bluetooth_connected),
                        label: const Text('Open offline nearby chat'),
                      ),
                    if (!widget.pilot)
                      FilledButton.icon(
                        onPressed:
                            _busy ? null : () => _submit(_AccountAction.guest),
                        icon: const Icon(Icons.arrow_forward),
                        label: const Text('Open as demo guest'),
                      ),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const DemoScreen()),
                      ),
                      child: const Text('Open offline practice'),
                    ),
                    if (denied) ...[
                      const Text(
                          'This account could not be verified for pilot access.'),
                      TextButton(
                          onPressed: _auth.signOut,
                          child: const Text('Sign out')),
                    ],
                    if (!denied) ...[
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 12),
                      Text(widget.pilot ? 'Pilot account' : 'Test account',
                          style: textTheme.titleMedium),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _email,
                        enabled: !_busy,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                            labelText: widget.pilot ? 'Email' : 'Test email',
                            hintText:
                                widget.pilot ? null : 'demo@example.test'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _password,
                        enabled: !_busy,
                        obscureText: true,
                        decoration: InputDecoration(
                            labelText:
                                widget.pilot ? 'Password' : 'Test password'),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        children: [
                          if (!widget.pilot)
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
                    ],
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
        if (tool == PreviewTool.mesh) ...[
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => setState(() => _acted = !_acted),
            child: Text(_acted ? 'Reset simulation' : 'Simulate SOS relay'),
          ),
          if (_acted)
            Semantics(
              liveRegion: true,
              child: const Text(
                  'Simulation: training report received by Peer B and relayed to Peer C.'),
            ),
        ],
      ],
    );
    return widget.inShell
        ? body
        : Scaffold(appBar: AppBar(title: Text(tool.title)), body: body);
  }
}
