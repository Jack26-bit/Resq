import 'package:flutter/material.dart';

import '../theme/colors.dart';
import '../widgets/ui_kit.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.onOpenSos,
    this.onOpenMesh,
    this.localPreview = false,
  });

  final VoidCallback onOpenSos;
  final VoidCallback? onOpenMesh;
  final bool localPreview;

  static const _previewDescriptions = {
    '/map': 'Watch your saved reports in the local emulator',
    '/mesh': 'Step through a simulated relay',
    '/local': 'View a fictional incident',
    '/disaster': 'View a sample broadcast and route',
    '/war': 'View a fictional alert',
    '/community': 'Try a sample volunteer workflow',
    '/scan': 'View a sample recognition result',
    '/translate': 'View a sample translation',
  };

  static const _tools =
      <
        ({
          String label,
          String description,
          IconData icon,
          Color color,
          String route,
        })
      >[
        (
          label: 'Live map',
          description: 'View your stored reports; map tiles are optional',
          icon: Icons.map_outlined,
          color: C.info,
          route: '/map',
        ),
        (
          label: 'Emergency card & SOS queue',
          description:
              'Save a trusted contact and check reports on this device',
          icon: Icons.contact_emergency_outlined,
          color: C.primary,
          route: '/readiness',
        ),
        (
          label: 'Offline mesh chat',
          description: 'Unavailable pending transport verification',
          icon: Icons.bluetooth_connected,
          color: C.info,
          route: '/mesh',
        ),
        (
          label: 'Local incidents',
          description: 'Unavailable pending source verification',
          icon: Icons.location_on_outlined,
          color: C.green,
          route: '/local',
        ),
        (
          label: 'Disaster mode',
          description: 'Unavailable pending source verification',
          icon: Icons.warning_amber_rounded,
          color: C.amber,
          route: '/disaster',
        ),
        (
          label: 'War mode',
          description: 'Unavailable in this build',
          icon: Icons.shield_outlined,
          color: C.error,
          route: '/war',
        ),
        (
          label: 'Community',
          description: 'Unavailable pending workflow verification',
          icon: Icons.volunteer_activism_outlined,
          color: C.primary,
          route: '/community',
        ),
        (
          label: 'Smart scan',
          description: 'Unavailable pending privacy verification',
          icon: Icons.document_scanner_outlined,
          color: C.primary,
          route: '/scan',
        ),
        (
          label: 'Translate',
          description: 'Open the translation tool',
          icon: Icons.translate,
          color: C.info,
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
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 128),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _EmergencyPanel(onPressed: onOpenSos),
                const SizedBox(height: 28),
                Semantics(
                  header: true,
                  child: Text('Response tools', style: textTheme.titleLarge),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = 12.0;
                    final textScale =
                        MediaQuery.textScalerOf(context).scale(16) / 16;
                    final columns = constraints.maxWidth >= 560 * textScale
                        ? 2
                        : 1;
                    final width =
                        (constraints.maxWidth - gap * (columns - 1)) / columns;

                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final tool in _tools)
                          SizedBox(
                            width: width,
                            child: _ToolTile(
                              label: tool.label,
                              description: localPreview
                                  ? _previewDescriptions[tool.route] ??
                                        tool.description
                                  : tool.description,
                              icon: tool.icon,
                              color: tool.color,
                              onTap: tool.route == '/mesh' && onOpenMesh != null
                                  ? onOpenMesh!
                                  : () => Navigator.of(
                                      context,
                                    ).pushNamed(tool.route),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmergencyPanel extends StatelessWidget {
  const _EmergencyPanel({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [C.errorContainer, C.surfaceLow],
        ),
        border: Border.all(color: C.error.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                color: C.errorContainer,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Icon(Icons.emergency_share, color: C.onErrorContainer),
              ),
            ),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text('Need urgent help?', style: textTheme.titleLarge),
            ),
            const SizedBox(height: 4),
            Text(
              'Review your details before sending. If you can, contact official emergency services directly.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onPressed,
              icon: const Icon(Icons.sos),
              label: const Text('Open SOS report'),
              style: FilledButton.styleFrom(
                backgroundColor: C.error,
                foregroundColor: C.onError,
                minimumSize: const Size(0, 52),
              ),
            ),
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
    required this.color,
    required this.onTap,
  });

  final String label;
  final String description;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: C.surfaceLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: C.outlineVar),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: DecoratedBox(
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Icon(icon, color: color),
          ),
        ),
        title: Text(label, style: textTheme.titleMedium),
        subtitle: Text(description, style: textTheme.bodyMedium),
        trailing: const Icon(Icons.chevron_right, color: C.onSurfaceVar),
      ),
    );
  }
}
