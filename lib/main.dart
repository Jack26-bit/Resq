import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'core/platform/webview_registration.dart'
    if (dart.library.js_interop) 'core/platform/webview_registration_web.dart';
import 'firebase_options.dart';
import 'theme/colors.dart';
import 'screens/signup_screen.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/readiness_screen.dart';
import 'screens/sos_screen.dart';
import 'screens/live_map_screen.dart';
import 'screens/community_screen.dart';
import 'screens/ai_help_screen.dart';
import 'screens/smart_scan_screen.dart';
import 'screens/translate_screen.dart';
import 'screens/voice_agent_screen.dart';
import 'screens/mesh_chat_screen.dart';
import 'screens/war_screen.dart';
import 'widgets/shared.dart';
import 'widgets/app_drawer.dart';
import 'services/offline_mesh_service.dart';
import 'widgets/global_ai_fab.dart';
import 'screens/local_incidents_screen.dart';
import 'screens/disaster_screen.dart';
import 'core/crypto/identity_manager.dart';

final GlobalKey<NavigatorState> globalNavigatorKey =
    GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerWebView();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await IdentityManager().initialize();
  OfflineMeshService().start();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: C.bg,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const ResqApp());
}

class ResqApp extends StatelessWidget {
  const ResqApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: globalNavigatorKey,
      title: 'ResQ',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      darkTheme: buildTheme(),
      themeMode: ThemeMode.dark,
      builder: (context, child) {
        if (kIsWeb) {
          return child ?? const SizedBox.shrink();
        }

        return Stack(
          children: [
            Positioned.fill(child: child ?? const SizedBox.shrink()),
            Positioned(
              right: 16,
              bottom: 16,
              child: SafeArea(
                child: GlobalAiFabs(navigatorKey: globalNavigatorKey),
              ),
            ),
          ],
        );
      },
      initialRoute: '/',
      routes: {
        '/': (_) => const SignupScreen(),
        '/login': (_) => const LoginScreen(),
        '/home': (_) => const AppShell(initialIndex: 0),
        '/readiness': (_) => const ReadinessScreen(),
        '/map': (_) => const LiveMapScreen(),
        '/sos': (_) => const AppShell(initialIndex: 1),
        '/ai_help': (_) => const AppShell(initialIndex: 3),
        '/community': (_) => const CommunityScreen(),
        '/local': (_) => const LocalIncidentsScreen(),
        '/disaster': (_) => const DisasterScreen(),
        '/war': (_) => const WarScreen(),
        '/translate': (_) => const TranslateScreen(),
        '/voice_agent': (_) => const VoiceAgentScreen(),
        '/scan': (_) => const SmartScanScreen(),
        '/mesh': (_) => const AppShell(initialIndex: 2),
      },
    );
  }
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
        _visited.contains(2) ? const MeshChatScreen() : const SizedBox.shrink(),
        _visited.contains(3) ? const AiHelpScreen() : const SizedBox.shrink(),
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
            child: IndexedStack(
              index: _navIndex,
              children: _pages,
            ),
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
