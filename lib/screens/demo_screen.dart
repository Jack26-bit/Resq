import 'package:flutter/material.dart';
import '../theme/appearance.dart';

/// Entirely local portfolio demo. No Firebase, radios, GPS, maps, contacts,
/// provider API, permissions, personal input or emergency delivery.
class DemoScreen extends StatefulWidget {
  const DemoScreen({super.key, this.onOpenExperimental, this.opening = false});

  final VoidCallback? onOpenExperimental;
  final bool opening;

  @override
  State<DemoScreen> createState() => _DemoScreenState();
}

class _DemoScreenState extends State<DemoScreen> {
  int _step = 0;
  static const _events = <String>[
    'No training report yet',
    'Fictional report reviewed',
    'Simulated local queue acknowledged',
    'Simulated retry after network loss',
    'Simulated cloud storage acknowledged',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('ResQ · Portfolio demo'),
        actions: const [AppearanceButton()],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'SIMULATION',
                    style: theme.textTheme.headlineMedium,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'No emergency service. This fictional exercise runs entirely on this screen. Nothing is sent, stored externally or dispatched.',
                ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Training scenario',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Sample report DEMO-001: fictional supply request. No coordinates, identity, photo or contact details.',
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Every receipt below is simulated, not proof of real delivery.',
                        ),
                        const SizedBox(height: 16),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _events[_step],
                            key: const Key('simulation-state'),
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_step == 0)
                          FilledButton(
                            onPressed: () => setState(() => _step = 1),
                            child: const Text('Review fictional report'),
                          ),
                        if (_step == 1)
                          FilledButton(
                            onPressed: () => setState(() => _step = 2),
                            child: const Text('Simulate local save'),
                          ),
                        if (_step == 2)
                          FilledButton(
                            onPressed: () => setState(() => _step = 3),
                            child: const Text('Simulate network loss'),
                          ),
                        if (_step == 3)
                          FilledButton(
                            onPressed: () => setState(() => _step = 4),
                            child: const Text('Simulate cloud retry'),
                          ),
                        if (_step == 4)
                          Semantics(
                            liveRegion: true,
                            child: const Text(
                                'Practice complete. Real service storage alone cannot confirm human receipt.'),
                          ),
                        if (_step > 0)
                          TextButton(
                            onPressed: () => setState(() => _step = 0),
                            child: Text(
                              _step == 1 ? 'Cancel review' : 'Reset simulation',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text('Training event log', style: theme.textTheme.titleLarge),
                for (var index = 1; index <= _step; index++)
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: Text(_events[index]),
                  ),
                if (_step == 0) const Text('No events yet.'),
                const SizedBox(height: 20),
                if (Navigator.of(context).canPop())
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Leave practice'),
                  ),
                const Text(
                  'The demo uses no live map, AI, account, Bluetooth, location or payment provider. Real distribution and delivery are not verified.',
                ),
                if (widget.onOpenExperimental != null) ...[
                  const SizedBox(height: 24),
                  OutlinedButton(
                    onPressed:
                        widget.opening ? null : widget.onOpenExperimental,
                    child: Text(
                      widget.opening
                          ? 'Opening experimental mode…'
                          : 'Open configured experimental mode',
                    ),
                  ),
                  const Text(
                    'Optional development build only. This mode may use the configured Firebase project and requires explicit consent.',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
