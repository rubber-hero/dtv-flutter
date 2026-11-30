import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models/dtv_models.dart';
import 'screens/home_screen.dart';
import 'screens/platform_screen.dart';
import 'screens/player_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/sync_screen.dart';
import 'state/dtv_controller.dart';
import 'theme/dtv_theme.dart';
import 'widgets/floating_dock.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
  runApp(const DtvApp());
}

class DtvApp extends StatefulWidget {
  const DtvApp({super.key});

  @override
  State<DtvApp> createState() => _DtvAppState();
}

class _DtvAppState extends State<DtvApp> {
  final DtvController _controller = DtvController();

  @override
  void initState() {
    super.initState();
    _controller.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'DTV',
          theme: DtvTheme.light(_controller.seedColor),
          darkTheme: DtvTheme.dark(_controller.seedColor),
          themeMode: _controller.themeMode.toFlutterThemeMode(),
          home: DtvRootShell(controller: _controller),
        );
      },
    );
  }
}

class DtvRootShell extends StatefulWidget {
  const DtvRootShell({super.key, required this.controller});
  final DtvController controller;

  @override
  State<DtvRootShell> createState() => _DtvRootShellState();
}

class _DtvRootShellState extends State<DtvRootShell> {
  int _tabIndex = 0;
  final Set<int> _visitedTabs = {0};

  PlatformType get _activePlatform {
    if (_tabIndex == 0) return PlatformType.douyu;
    return PlatformType.values[_tabIndex - 1];
  }

  void _openPlayer(Streamer streamer) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, __, ___) => PlayerScreen(
          controller: widget.controller,
          streamer: streamer,
        ),
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  void _openSearch([PlatformType? platform]) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SearchScreen(
          controller: widget.controller,
          initialPlatform: platform ?? _activePlatform,
          onOpenPlayer: _openPlayer,
        ),
      ),
    );
  }

  void _openSync() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SyncScreen(controller: widget.controller),
      ),
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          controller: widget.controller,
          onOpenSync: _openSync,
        ),
      ),
    );
  }

  void _jumpToPlatform(PlatformType platform) {
    final target = PlatformType.values.indexOf(platform) + 1;
    setState(() {
      _tabIndex = target;
      _visitedTabs.add(target);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      ),
    );

    final pages = <Widget>[
      HomeScreen(
        controller: widget.controller,
        onOpenPlayer: _openPlayer,
        onOpenSearch: () => _openSearch(PlatformType.douyu),
        onOpenSync: _openSync,
        onOpenSettings: _openSettings,
        onJumpToPlatform: _jumpToPlatform,
      ),
      ...List.generate(PlatformType.values.length, (i) {
        final tabIdx = i + 1;
        if (!_visitedTabs.contains(tabIdx)) {
          return const SizedBox.shrink();
        }
        final platform = PlatformType.values[i];
        return PlatformScreen(
          platform: platform,
          controller: widget.controller,
          onOpenPlayer: _openPlayer,
          onOpenSearch: () => _openSearch(platform),
        );
      }),
    ];

    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _tabIndex, children: pages),
      bottomNavigationBar: FloatingNavDock(
        selectedIndex: _tabIndex,
        onSelected: (index) => setState(() {
          _tabIndex = index;
          _visitedTabs.add(index);
        }),
      ),
    );
  }
}
