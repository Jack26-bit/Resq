import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

import '../theme/colors.dart';
import '../core/build_mode.dart';
import '../widgets/ui_kit.dart';
import 'emergency_tools.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen(
      {super.key,
      required this.onOpenSos,
      this.onOpenMesh,
      this.localPreview = false,
      this.pilot = false});

  final VoidCallback onOpenSos;
  final VoidCallback? onOpenMesh;
  final bool localPreview;
  final bool pilot;

  static const _previewDescriptions = {
    '/map': 'Find your saved reports and their locations',
    '/mesh': 'Step through a simulated relay',
    '/disaster': 'Read neighborhood safety updates and open SOS',
    '/war': 'View a fictional alert',
    '/scan': 'View a sample recognition result',
    '/translate': 'View a sample translation',
  };

  static const _tools = <({
    String label,
    String description,
    IconData icon,
    String route,
  })>[
    (
      label: 'My reports and map',
      description: 'View your reports and open a saved location in Maps',
      icon: Icons.map_outlined,
      route: '/map',
    ),
    (
      label: 'Emergency card & SOS queue',
      description: 'Save a trusted contact and check reports on this device',
      icon: Icons.contact_emergency_outlined,
      route: '/readiness',
    ),
    (
      label: 'Nearby chat',
      description: 'Unavailable pending transport verification',
      icon: Icons.bluetooth_connected,
      route: '/mesh',
    ),
    (
      label: 'Local incidents',
      description: 'Unavailable pending source verification',
      icon: Icons.location_on_outlined,
      route: '/local',
    ),
    (
      label: 'Disaster mode',
      description: 'Unavailable pending source verification',
      icon: Icons.warning_amber_rounded,
      route: '/disaster',
    ),
    (
      label: 'War mode',
      description: 'Unavailable in this build',
      icon: Icons.shield_outlined,
      route: '/war',
    ),
    (
      label: 'Community',
      description: 'Unavailable pending workflow verification',
      icon: Icons.volunteer_activism_outlined,
      route: '/community',
    ),
    (
      label: 'Smart scan',
      description: 'Unavailable pending privacy verification',
      icon: Icons.document_scanner_outlined,
      route: '/scan',
    ),
    (
      label: 'Translate',
      description: 'Open the translation tool',
      icon: Icons.translate,
      route: '/translate',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ResqBackground(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          ResqPage(
            maxWidth: 640,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _EmergencyPanel(
                    onPressed: onOpenSos,
                    localPreview: localPreview,
                    pilot: pilot),
                const SizedBox(height: 16),
                if (localPreview || pilot) ...[
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Your neighborhood',
                              style: textTheme.titleLarge),
                          const SizedBox(height: 4),
                          const Text(
                              'Share local updates, volunteer, and find places nearby.'),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () =>
                                Navigator.of(context).pushNamed('/community'),
                            icon: const Icon(Icons.groups_outlined),
                            label: const Text('Open community'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () =>
                                Navigator.of(context).pushNamed('/nearby'),
                            icon: const Icon(Icons.map_outlined),
                            label: const Text('Nearby places'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Semantics(
                  header: true,
                  child: Text('Response tools', style: textTheme.titleLarge),
                ),
                const SizedBox(height: 12),
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (final tool in _tools)
                        if ((!(localPreview || pilot) ||
                                (tool.route != '/community' &&
                                    tool.route != '/local')) &&
                            (!pilot || tool.route != '/war')) ...[
                          if (tool != _tools.first)
                            const Divider(height: 1, indent: 14, endIndent: 14),
                          _ToolTile(
                            label: tool.label,
                            description: switch (tool.route) {
                              '/mesh'
                                  when (localPreview || pilot) &&
                                      androidDevice =>
                                'Pair nearby phones for offline text and SOS alerts',
                              '/scan'
                                  when (localPreview || pilot) &&
                                      androidDevice =>
                                'Identify general objects in a photo on this device',
                              '/disaster' when pilot =>
                                'Read community safety updates and open SOS',
                              _ => localPreview
                                  ? _previewDescriptions[tool.route] ??
                                      tool.description
                                  : tool.description,
                            },
                            icon: tool.icon,
                            onTap: tool.route == '/mesh' && onOpenMesh != null
                                ? onOpenMesh!
                                : () =>
                                    Navigator.of(context).pushNamed(tool.route),
                          ),
                        ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmergencyPanel extends StatefulWidget {
  const _EmergencyPanel(
      {required this.onPressed,
      required this.localPreview,
      required this.pilot});

  final VoidCallback onPressed;
  final bool localPreview;
  final bool pilot;

  @override
  State<_EmergencyPanel> createState() => _EmergencyPanelState();
}

class _EmergencyPanelState extends State<_EmergencyPanel> {
  Stream<List<ConnectivityResult>>? _networks;

  @override
  void initState() {
    super.initState();
    if (widget.localPreview || widget.pilot) _networks = _watchNetwork();
  }

  Stream<List<ConnectivityResult>> _watchNetwork() async* {
    final connectivity = Connectivity();
    try {
      yield await connectivity.checkConnectivity();
    } catch (_) {
      yield const [];
    }
    yield* connectivity.onConnectivityChanged;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('Emergency help', style: textTheme.titleLarge),
            ),
            const SizedBox(height: 4),
            Text(
              'Use official emergency services first. The dialer opens and you press Call.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: () => openIndiaEmergencyDialer(context),
              icon: const Icon(Icons.call_outlined),
              label: const Text('Dial 112 (India)'),
              style: FilledButton.styleFrom(
                backgroundColor: C.error,
                foregroundColor: C.onError,
                minimumSize: const Size(0, 52),
              ),
            ),
            OutlinedButton.icon(
              onPressed: widget.onPressed,
              icon: const Icon(Icons.sos),
              label: const Text('Open SOS report'),
            ),
            if (widget.localPreview || widget.pilot) ...[
              Text(widget.pilot
                  ? 'Pilot reports go to the configured review inbox. Call emergency services for urgent help.'
                  : 'SOS uses a test service. No staffed response team is configured.'),
              const Divider(),
              OutlinedButton.icon(
                onPressed: () =>
                    Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const TrustedShareScreen(),
                )),
                icon: const Icon(Icons.share_outlined),
                label: const Text('Share with trusted contacts'),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const PreparednessScreen(),
                )),
                icon: const Icon(Icons.menu_book_outlined),
                label: const Text('Emergency preparedness'),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pushNamed('/training'),
                icon: const Icon(Icons.school_outlined),
                label: const Text('Start practice'),
              ),
              const SizedBox(height: 8),
              StreamBuilder<List<ConnectivityResult>>(
                stream: _networks,
                builder: (context, snapshot) {
                  final links = snapshot.data;
                  final status = snapshot.hasError ||
                          links == null ||
                          links.isEmpty
                      ? 'Network status unknown.'
                      : links.every((link) => link == ConnectivityResult.none)
                          ? 'No device network connection detected.'
                          : 'Device network connected. Service availability unverified.';
                  return Text(status);
                },
              ),
              const Text(
                  'Location checked when requested. SOS reports use the cloud when connected.'),
            ],
          ],
        ),
      ),
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({
    required this.label,
    required this.description,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String description;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      minLeadingWidth: 22,
      leading: Icon(icon, color: C.primary, size: 21),
      title: Text(label, style: textTheme.titleMedium),
      subtitle: Text(description, style: textTheme.bodyMedium),
      trailing:
          const Icon(Icons.chevron_right, color: C.onSurfaceVar, size: 18),
    );
  }
}
