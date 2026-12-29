import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';

import 'package:firebase_auth/firebase_auth.dart';

import 'screens/demo_screen.dart';
import 'theme/colors.dart';
import 'screens/signup_screen.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/readiness_screen.dart';
import 'screens/sos_screen.dart';
import 'screens/live_map_screen.dart';
import 'screens/translate_screen.dart';
import 'widgets/shared.dart';
import 'widgets/app_drawer.dart';
import 'services/offline_mesh_service.dart';

final GlobalKey<NavigatorState> globalNavigatorKey =
    GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: C.bg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const ResqApp());
}

class ResqApp extends StatelessWidget {
  const ResqApp({super.key});

  // Default false: portfolio/demo builds cannot enable external providers,
  // including via an initial route or deep link.
  static const experimentalEnabled = bool.fromEnvironment('RESQ_EXPERIMENTAL');

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ResQ',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    darkTheme: buildTheme(),
    themeMode: ThemeMode.dark,
    home: const _DemoEntry(),
    onUnknownRoute: (_) =>
        MaterialPageRoute<void>(builder: (_) => const _DemoEntry()),
  );
}

class _DemoEntry extends StatefulWidget {
  const _DemoEntry();
  @override
  State<_DemoEntry> createState() => _DemoEntryState();
}

class _DemoEntryState extends State<_DemoEntry> {
  bool _opening = false;
  Future<void> _open() async {
    if (_opening || !ResqApp.experimentalEnabled) return;
    final allowed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enable experimental services?'),
        content: const Text(
          'The configured Firebase project may be contacted. Anonymous authentication and report synchronization are experimental. No emergency response or delivery is guaranteed. Use only an authorized test project and fictional reports.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (allowed != true || !mounted) return;
    setState(() => _opening = true);
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      OfflineMeshService().start();
      if (!mounted) return;
      // Separate Navigator: public demo routes can never reach the service UI.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const _ExperimentalApp()),
      );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Experimental setup unavailable. The offline simulation remains available.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => DemoScreen(
    onOpenExperimental: ResqApp.experimentalEnabled ? _open : null,
    opening: _opening,
  );
}

class _ExperimentalApp extends StatelessWidget {
  const _ExperimentalApp();

  Widget _signedIn(Widget child) =>
      FirebaseAuth.instance.currentUser == null ? const SignupScreen() : child;

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: globalNavigatorKey,
    title: 'ResQ experimental',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    darkTheme: buildTheme(),
    themeMode: ThemeMode.dark,
    initialRoute: '/',
    routes: {
      '/': (_) => const SignupScreen(),
      '/login': (_) => const LoginScreen(),
      '/home': (_) => _signedIn(const AppShell(initialIndex: 0)),
      '/readiness': (_) => _signedIn(const ReadinessScreen()),
      '/map': (_) => _signedIn(const LiveMapScreen()),
      '/sos': (_) => _signedIn(const AppShell(initialIndex: 1)),
      '/ai_help': (_) => const _PendingTool('AI provider'),
      '/community': (_) => const _PendingTool('Community workflow'),
      '/local': (_) => const _PendingTool('Local incidents'),
      '/disaster': (_) => const _PendingTool('Disaster conditions'),
      '/war': (_) => const _PendingTool('Conflict mode'),
      '/translate': (_) => _signedIn(const TranslateScreen()),
      '/voice_agent': (_) => const _PendingTool('Voice provider'),
      '/scan': (_) => const _PendingTool('Smart scan provider'),
      '/mesh': (_) => const _PendingTool('Nearby transport'),
    },
  );
}

class _PendingTool extends StatelessWidget {
  const _PendingTool(this.name);
  final String name;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(name)),
    body: const Padding(
      padding: EdgeInsets.all(24),
      child: Text(
        'Unavailable in this build pending provider, privacy and delivery validation.',
      ),
    ),
  );
}

// ─── Persistent Shell with IndexedStack ──────────────────────────────────────
class AppShell extends StatefulWidget {
  final int initialIndex;

  const AppShell({super.key, this.initialIndex = 0});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late int _navIndex;
  final Set<int> _visited = {};

  // Lazily mount tools: startup must not request SOS location or start
  // Bluetooth discovery before the user opens those screens.
  List<Widget> get _pages => [
    _visited.contains(0)
        ? HomeScreen(
            onOpenSos: () => _selectTab(1),
            onOpenMesh: () => _selectTab(2),
          )
        : const SizedBox.shrink(),
    _visited.contains(1) ? const SosScreen() : const SizedBox.shrink(),
    _visited.contains(2)
        ? const _PendingTool('Nearby transport')
        : const SizedBox.shrink(),
    _visited.contains(3)
        ? const _PendingTool('AI provider')
        : const SizedBox.shrink(),
  ];

  void _selectTab(int index) {
    setState(() {
      _navIndex = index;
      _visited.add(index);
    });
  }

  @override
  void initState() {
    super.initState();
    _navIndex = widget.initialIndex;
    _visited.add(_navIndex);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      drawer: const AppDrawer(),
      body: Column(
        children: [
          const ResqShellHeader(),
          Expanded(
            child: IndexedStack(index: _navIndex, children: _pages),
          ),
        ],
      ),
      bottomNavigationBar: ResQBottomNav(
        activeIndex: _navIndex,
        onTap: _selectTab,
      ),
    );
  }
}
