import "dart:async";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:app_links/app_links.dart";
import "package:go_router/go_router.dart";

import "core/push/push_service.dart";
import "core/routing/app_router.dart";
import "core/state/app_session.dart";

class KoinoApp extends ConsumerStatefulWidget {
  const KoinoApp({super.key});

  @override
  ConsumerState<KoinoApp> createState() => _KoinoAppState();
}

class _KoinoAppState extends ConsumerState<KoinoApp> {
  late final AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSub;
  String? _pendingRoute;

  @override
  void initState() {
    super.initState();
    _appLinks = AppLinks();
    _initDeepLinks();
    Future.microtask(() => ref.read(pushServiceProvider).ensureInitialized());
  }

  Future<void> _initDeepLinks() async {
    final initial = await _appLinks.getInitialLink();
    _handleDeepLink(initial);
    _linkSub = _appLinks.uriLinkStream.listen(_handleDeepLink, onError: (_) {});
  }

  String? _routeFromUri(Uri uri) {
    if (uri.scheme == 'koino') {
      final host = uri.host;
      final id = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
      if (id == null || id.isEmpty) return null;
      if (host == 'post') return '/post/$id';
      if (host == 'user') return '/user/$id';
      if (host == 'group') return '/group/$id';
    }
    if (uri.pathSegments.length >= 2) {
      final kind = uri.pathSegments[0];
      final id = uri.pathSegments[1];
      if (kind == 'post' || kind == 'user' || kind == 'group') return '/$kind/$id';
    }
    return null;
  }

  void _handleDeepLink(Uri? uri) {
    if (uri == null) return;
    final route = _routeFromUri(uri);
    if (route == null) return;
    _navigateDeepLink(route);
  }

  void _navigateDeepLink(String route) {
    final session = ref.read(appSessionProvider);
    if (session.isBootstrapping || session.authState != AuthState.authenticated) {
      _pendingRoute = route;
      return;
    }
    Future.microtask(() {
      final ctx = rootNavigatorKey.currentContext;
      if (ctx != null) ctx.go(route);
    });
  }

  void _flushPendingDeepLink() {
    final pending = _pendingRoute;
    if (pending == null) return;
    final session = ref.read(appSessionProvider);
    if (session.isBootstrapping || session.authState != AuthState.authenticated) return;
    _pendingRoute = null;
    Future.microtask(() {
      final ctx = rootNavigatorKey.currentContext;
      if (ctx != null) ctx.go(pending);
    });
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bootstrap = ref.watch(sessionBootstrapProvider);
    final router = ref.watch(appRouterProvider);

    ref.listen<AppSession>(appSessionProvider, (prev, next) {
      if (next.authState == AuthState.authenticated &&
          prev?.authState != AuthState.authenticated) {
        ref.read(pushServiceProvider).registerIfAuthenticated();
      }
      _flushPendingDeepLink();
    });
    ref.listen(sessionBootstrapProvider, (_, next) {
      next.whenData((_) {
        ref.read(pushServiceProvider).registerIfAuthenticated();
        _flushPendingDeepLink();
      });
    });
    ref.listen<String?>(pendingPushRouteProvider, (_, route) {
      if (route == null) return;
      ref.read(pendingPushRouteProvider.notifier).state = null;
      _navigateDeepLink(route);
    });

    return bootstrap.when(
      data: (_) => MaterialApp.router(
        title: "KoinoApp",
        debugShowCheckedModeBanner: false,
        theme: _buildKoinoTheme(),
        routerConfig: router,
      ),
      loading: () => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _buildKoinoTheme(),
        home: const _BootstrapScreen(),
      ),
      error: (err, stack) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _buildKoinoTheme(),
        home: Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 48, color: Colors.red),
                    const SizedBox(height: 16),
                    const Text(
                      "Failed to start",
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "There was a problem restoring your session.\n$err",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () {
                        // Simple retry: invalidate so it re-runs
                        ref.invalidate(sessionBootstrapProvider);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF006D5B),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                      child: const Text("Try again"),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

ThemeData _buildKoinoTheme() {
  const seed = Color(0xFF006D5B);
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
      // Elegant surface for social cards
      surface: const Color(0xFFFAFAFA),
      surfaceContainer: Colors.white,
    ),
    useMaterial3: true,
    scaffoldBackgroundColor: Colors.white,
    // Sophisticated typography - clean, professional, readable (social app feel)
    textTheme: const TextTheme(
      displayLarge: TextStyle(fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: -1.2, height: 1.1),
      displayMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -1.0, height: 1.15),
      headlineMedium: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.6, height: 1.2),
      titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: -0.3, height: 1.3),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.35),
      bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, height: 1.5),
      bodyMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, height: 1.45, color: Color(0xFF444444)),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.2),
    ),
    // Elegant cards like Instagram/LinkedIn posts
    cardTheme: CardThemeData(
      elevation: 1.5,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      margin: const EdgeInsets.symmetric(vertical: 8),
      color: Colors.white,
    ),
    // Modern input for any future forms / search
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF7F7F7),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: seed, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
    ),
    // Premium pill buttons
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
        textStyle: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, letterSpacing: 0.3),
      ),
    ),
    // Subtle outlined for secondary actions
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        padding: const EdgeInsets.symmetric(vertical: 14),
      ),
    ),
  );
}

class _BootstrapScreen extends StatelessWidget {
  const _BootstrapScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.09),
                      blurRadius: 22,
                      offset: const Offset(0, 9),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: Image.asset(
                    'assets/images/koino_logo.jpg',
                    width: 92,
                    height: 92,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                "KoinoApp",
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1.2,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Faith • Community • Growth",
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.grey[600],
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 48),
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.8,
                  color: Color(0xFF006D5B),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
