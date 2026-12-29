import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'firebase_options.dart';
import 'core/build_mode.dart';
import 'screens/nearby_chat_screen.dart';
import 'screens/emergency_tools.dart';

import 'package:firebase_auth/firebase_auth.dart';

import 'screens/demo_screen.dart';
import 'screens/local_preview_screen.dart';
import 'theme/colors.dart';
import 'theme/appearance.dart';
import 'screens/signup_screen.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/readiness_screen.dart';
import 'screens/privacy_screen.dart';
import 'screens/responder_inbox_screen.dart';
import 'screens/sos_screen.dart';
import 'screens/live_map_screen.dart';
import 'screens/translate_screen.dart';
import 'widgets/shared.dart';
import 'widgets/app_drawer.dart';
import 'services/offline_mesh_service.dart';
import 'screens/local_image_scan_screen.dart';

final GlobalKey<NavigatorState> globalNavigatorKey =
    GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ResqApp());
}

class ResqApp extends StatefulWidget {
  const ResqApp({super.key});

  // Default false: portfolio/demo builds cannot enable external providers,
  // including via an initial route or deep link.
  static const experimentalEnabled = bool.fromEnvironment('RESQ_EXPERIMENTAL');
  static const localPreview = bool.fromEnvironment('RESQ_LOCAL_PREVIEW');

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ResQ',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        darkTheme: buildTheme(),
        themeMode: ThemeMode.dark,
        home: localPreview ? const _LocalPreviewEntry() : const _DemoEntry(),
        onUnknownRoute: (_) => MaterialPageRoute<void>(
            builder: (_) =>
                localPreview ? const _LocalPreviewEntry() : const _DemoEntry()),
      );
}

class _LocalPreviewEntry extends StatefulWidget {
  const _LocalPreviewEntry();

  @override
  State<_LocalPreviewEntry> createState() => _LocalPreviewEntryState();
}

class _LocalPreviewEntryState extends State<_LocalPreviewEntry> {
  late final _ready = _connect();

  Future<void> _connect() async {
    // Android reaches these loopback ports via adb reverse. The debug build
    // has a separate application ID and does not include hosted config.
    const host = '127.0.0.1';
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    await Firebase.initializeApp(
        options: FirebaseOptions(
      apiKey: 'demo-resq-local-key',
      appId: android
          ? '1:123456789:android:123456789abcdef'
          : '1:123456789:web:123456789abcdef',
      messagingSenderId: '123456789',
      projectId: 'demo-resq-local',
      storageBucket: 'demo-resq-local.appspot.com',
    ));
    await FirebaseAuth.instance
        .useAuthEmulator(host, 19099, automaticHostMapping: false);
    FirebaseFirestore.instance
        .useFirestoreEmulator(host, 18080, automaticHostMapping: false);
    await FirebaseStorage.instance
        .useStorageEmulator(host, 19199, automaticHostMapping: false);
    OfflineMeshService().start();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: _ready,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done ||
              snapshot.hasError) {
            return Scaffold(
              body: Center(
                child: snapshot.hasError
                    ? const Text(
                        'Local Firebase preview could not initialize. Reload to retry.')
                    : const CircularProgressIndicator(),
              ),
            );
          }
          return const _ExperimentalApp(localPreview: true);
        },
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
  const _ExperimentalApp({this.localPreview = false});

  final bool localPreview;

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
          '/': (_) => localPreview
              ? const LocalPreviewAccount(child: AppShell(localPreview: true))
              : const SignupScreen(),
          '/login': (_) => const LoginScreen(),
          '/home': (_) => _signedIn(AppShell(localPreview: localPreview)),
          '/readiness': (_) => _signedIn(const ReadinessScreen()),
          '/map': (_) => _signedIn(LiveMapScreen(localPreview: localPreview)),
          '/sos': (_) =>
              _signedIn(AppShell(initialIndex: 1, localPreview: localPreview)),
          '/ai_help': (_) => _tool(PreviewTool.ai),
          '/community': (_) => _tool(PreviewTool.community),
          '/local': (_) => _tool(PreviewTool.incidents),
          '/disaster': (_) => _tool(PreviewTool.disaster),
          '/war': (_) => _tool(PreviewTool.conflict),
          '/translate': (_) => localPreview
              ? _tool(PreviewTool.translate)
              : _signedIn(const TranslateScreen()),
          '/voice_agent': (_) => _tool(PreviewTool.voice),
          '/scan': (_) => _tool(PreviewTool.scan),
          '/mesh': (_) => _tool(PreviewTool.mesh),
          if (localPreview) '/training': (_) => const DemoScreen(),
        },
      );

  Widget _tool(PreviewTool tool) => localPreview
      ? _signedIn(LocalPreviewTool(tool))
      : _PendingTool(tool.unavailableName);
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
  final bool localPreview;

  const AppShell({super.key, this.initialIndex = 0, this.localPreview = false});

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
                localPreview: widget.localPreview,
              )
            : const SizedBox.shrink(),
        _visited.contains(1) ? const SosScreen() : const SizedBox.shrink(),
        _visited.contains(2)
            ? widget.localPreview
                ? const LocalPreviewTool(PreviewTool.mesh, inShell: true)
                : const _PendingTool('Nearby transport')
            : const SizedBox.shrink(),
        _visited.contains(3)
            ? widget.localPreview
                ? const LocalPreviewTool(PreviewTool.ai, inShell: true)
                : const _PendingTool('AI provider')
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
      drawer: AppDrawer(localPreview: widget.localPreview),
      body: Column(
        children: [
          const ResqShellHeader(),
          if (widget.localPreview)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Text(
                  'LOCAL DEMO · For training only. No emergency dispatch.'),
            ),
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
