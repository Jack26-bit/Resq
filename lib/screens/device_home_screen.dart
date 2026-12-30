import 'package:flutter/material.dart';

import '../theme/appearance.dart';
import 'demo_screen.dart';
import 'emergency_tools.dart';
import 'local_image_scan_screen.dart';
import 'nearby_chat_screen.dart';
import 'readiness_screen.dart';

/// Launch screen for the locally installable Android package. The tools above
/// the workspace link do not initialize Firebase or require an account.
class DeviceHomeScreen extends StatelessWidget {
  const DeviceHomeScreen({super.key, required this.workspace});

  final WidgetBuilder workspace;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    void open(WidgetBuilder builder) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: builder));

    return Scaffold(
      appBar: AppBar(
        title: const Text('ResQ'),
        actions: const [AppearanceButton()],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text('Emergency help', style: theme.textTheme.headlineSmall),
                const SizedBox(height: 8),
                const Text('The dialer opens and you press Call.'),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => openIndiaEmergencyDialer(context),
                  icon: const Icon(Icons.call_outlined),
                  label: const Text('Dial 112 (India)'),
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.error,
                    foregroundColor: theme.colorScheme.onError,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => open((_) => const TrustedShareScreen()),
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('Share with trusted contacts'),
                ),
                const SizedBox(height: 20),
                Text('On this phone', style: theme.textTheme.titleLarge),
                ListTile(
                  leading: const Icon(Icons.contact_emergency_outlined),
                  title: const Text('Trusted contact card'),
                  onTap: () =>
                      open((_) => const ReadinessScreen(cardOnly: true)),
                ),
                ListTile(
                  leading: const Icon(Icons.menu_book_outlined),
                  title: const Text('Emergency preparedness'),
                  onTap: () => open((_) => const PreparednessScreen()),
                ),
                ListTile(
                  leading: const Icon(Icons.school_outlined),
                  title: const Text('Start practice'),
                  onTap: () => open((_) => const DemoScreen()),
                ),
                ListTile(
                  leading: const Icon(Icons.bluetooth_connected),
                  title: const Text('Nearby chat'),
                  subtitle: const Text(
                      'Experimental. Pair compatible Android devices.'),
                  onTap: () => open((_) => const NearbyChatScreen()),
                ),
                ListTile(
                  leading: const Icon(Icons.document_scanner_outlined),
                  title: const Text('Smart Scan'),
                  subtitle: const Text('Suggest general labels from a photo.'),
                  onTap: () => open((_) => const LocalImageScanScreen()),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.computer_outlined),
                  title: const Text('Connect to local workspace'),
                  subtitle: const Text(
                      'Test SOS reports, community and Echo through the computer running ResQ.'),
                  onTap: () => open(workspace),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
