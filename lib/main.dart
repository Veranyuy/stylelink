import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models/profile.dart';
import 'providers/language_provider.dart';
import 'providers/theme_provider.dart';
import 'services/mock_data.dart';
import 'services/notification_service.dart';
import 'services/supabase_service.dart';
import 'views/auth/auth_screen.dart';
import 'views/auth/onboarding_screen.dart';
import 'views/client/client_shell.dart';
import 'views/provider/provider_onboarding.dart';
import 'views/provider/provider_shell.dart';
import 'views/widgets/splash_screen.dart';

/// StyleLink project credentials. The anon key doubles as the publishable
/// key in the current Supabase API — safe for client builds because
/// row-level security in the database guards all data access.
const String supabaseUrl = 'https://mzmumrggvwzwrootgcie.supabase.co';
const String supabasePublishableKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im16bXVtcmdndnd6d3Jvb3RnY2llIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODY4NzEwMDAsImV4cCI6MjEwMjQ0NzAwMH0.b73QSTnUALpw6Ffa-o-B86kSGcM2D5hWX2GCV6izJog';

/// Sentry DSN — leave empty to disable crash reporting (e.g. during local dev).
/// Set via `--dart-define=SENTRY_DSN=https://...` at build time, or hardcode
/// for the production build.
const String sentryDsn = String.fromEnvironment(
  'SENTRY_DSN',
  defaultValue: '',
);

/// Current deployment environment for Sentry release tracking.
const String sentryEnvironment = String.fromEnvironment(
  'SENTRY_ENVIRONMENT',
  defaultValue: kDebugMode ? 'development' : 'production',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // A release that requests demo fixtures must repeat that intent with
  // ALLOW_DEMO_RELEASE; otherwise it refuses to run instead of serving mock
  // data as if it were the live app.
  if (MockData.misconfigured) {
    runApp(const DemoBuildRefusedApp());
    return;
  }

  // Capture Flutter framework errors (render, layout, paint).
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    if (sentryDsn.isNotEmpty) {
      Sentry.captureException(
        details.exception,
        stackTrace: details.stack,
      );
    }
  };

  // Capture errors from the Dart async zone (uncaught Futures).
  PlatformDispatcher.instance.onError = (error, stackTrace) {
    if (sentryDsn.isNotEmpty) {
      Sentry.captureException(
        error,
        stackTrace: stackTrace,
      );
    }
    return true;
  };

  // Initialize Firebase (required for FCM).
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    // Firebase config may be missing on web — app still works without FCM.
    debugPrint('Firebase init skipped: $e');
  }

  // Single point of initialization — required before any Supabase call.
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );

  // Initialize local push notifications.
  await NotificationService.instance.init();

  // Wrap the entire app in Sentry so unhandled exceptions are captured.
  if (sentryDsn.isNotEmpty) {
    await SentryFlutter.init(
      (options) {
        options.dsn = sentryDsn;
        options.environment = sentryEnvironment;
        options.tracesSampleRate = 0.2; // 20% of transactions
        options.attachScreenshot = true;
        options.sendDefaultPii = false; // respect user privacy
        options.reportPackages = true;
      },
      appRunner: () => runApp(const StyleLinkApp()),
    );
  } else {
    debugPrint('Sentry disabled — no DSN configured.');
    runApp(const StyleLinkApp());
  }
}

/// StyleLink visual identity: warm off-white surfaces, official coral seed
/// color (#FA5252) with purple accents (#9333EA).
class StyleLinkApp extends StatefulWidget {
  const StyleLinkApp({super.key});

  @override
  State<StyleLinkApp> createState() => _StyleLinkAppState();
}

class _StyleLinkAppState extends State<StyleLinkApp> {
  final _themeProvider = ThemeProvider();
  final _languageProvider = LanguageProvider();

  @override
  void initState() {
    super.initState();
    _themeProvider.load();
    _languageProvider.load();
  }

  @override
  void dispose() {
    _themeProvider.dispose();
    _languageProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Official brand palette — keep in sync with theme_provider.dart tokens.
    const coral = Color(0xFFFA5252);
    const purple = Color(0xFF9333EA);
    return LanguageScope(
      provider: _languageProvider,
      child: ThemeScope(
        provider: _themeProvider,
        child: ListenableBuilder(
          listenable: Listenable.merge([_themeProvider, _languageProvider]),
          builder: (context, _) {
            return MaterialApp(
              title: MockData.enabled ? 'StyleLink (demo)' : 'StyleLink',
              debugShowCheckedModeBanner: false,
              locale: _languageProvider.locale,
              supportedLocales: const [Locale('en'), Locale('fr')],
              localeResolutionCallback: (locale, supported) {
                return _languageProvider.locale;
              },
              themeMode: _themeProvider.mode,
              theme: ThemeData(
                useMaterial3: true,
                brightness: Brightness.light,
                colorScheme: ColorScheme.fromSeed(
                  seedColor: coral,
                  secondary: purple,
                  surface: const Color(0xFFFDFBF7),
                ),
                scaffoldBackgroundColor: const Color(0xFFFDFBF7),
                fontFamilyFallback: const ['sans-serif'],
              ),
              darkTheme: ThemeData(
                useMaterial3: true,
                brightness: Brightness.dark,
                colorScheme: ColorScheme.fromSeed(
                  seedColor: coral,
                  secondary: purple,
                  brightness: Brightness.dark,
                  surface: const Color(0xFF1A1720),
                ),
                scaffoldBackgroundColor: const Color(0xFF1A1720),
                fontFamilyFallback: const ['sans-serif'],
              ),
              // Demo build: skip sign-in and render the app from fixtures.
              // See `lib/services/mock_data.dart` for the data and the
              // `--dart-define=MOCK_DATA=true` flag.
              home: MockData.enabled
                  ? const _DemoWorkspace()
                  : const AuthGate(),
            );
          },
        ),
      ),
    );
  }
}

/// Demo build entry point: mounts the shells directly and keeps their
/// Client/Provider toggle live (the real one lives in [AuthGate]'s role state).
class _DemoWorkspace extends StatefulWidget {
  const _DemoWorkspace();

  @override
  State<_DemoWorkspace> createState() => _DemoWorkspaceState();
}

class _DemoWorkspaceState extends State<_DemoWorkspace> {
  late bool _provider = MockData.providerMode;

  @override
  Widget build(BuildContext context) {
    if (!_provider) {
      return ClientShell(
        onSwitchToProvider: () => setState(() => _provider = true),
      );
    }
    return ProviderShell(
      onSwitchToClient: () => setState(() => _provider = false),
    );
  }
}

/// Shown instead of the app when a release build asks for mock fixtures
/// without `--dart-define=ALLOW_DEMO_RELEASE=true`.
class DemoBuildRefusedApp extends StatelessWidget {
  const DemoBuildRefusedApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'StyleLink — demo build refused',
      home: Scaffold(
        backgroundColor: const Color(0xFFFDFBF7),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.block, size: 46, color: Color(0xFFB3261E)),
                  const SizedBox(height: 16),
                  const Text(
                    'Demo data refused in this build',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'This release was compiled with MOCK_DATA=true but without '
                    'the release opt-in.\n\n'
                    'Rebuild with both flags:\n'
                    '--dart-define=MOCK_DATA=true\n'
                    '--dart-define=ALLOW_DEMO_RELEASE=true\n\n'
                    'or drop MOCK_DATA to run against Supabase.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF6E6A76),
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Single entry point for the authenticated app.
///
/// All users (client and provider) land here after sign-in. The gate resolves
/// the profile role and mounts the appropriate shell:
///  * Providers without a business row are routed straight into the guided
///    [ProviderOnboarding] wizard (they cannot reach the client home screen
///    with an unconfigured, hidden shop).
///  * Everyone else gets the ClientShell; providers created via the in-app
///    "Become a Provider" flow switch to ProviderShell with the workspace
///    toggle.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _authSub;

  /// When true, the provider-mode shell is shown instead of the client shell.
  bool _showProviderMode = false;

  /// Monotonically increasing key that forces the FutureBuilder to re-resolve
  /// the role after a provider upgrade.  Incremented by ClientShell's
  /// upgrade callback.
  int _roleKey = 0;

  /// Bumped whenever the guided provider setup wizard completes, so the
  /// provider shells (dashboards) re-resolve their business/services state.
  int _setupEpoch = 0;

  @override
  void initState() {
    super.initState();
    _authSub = SupabaseService.instance.onAuthStateChange.listen((authState) {
      if (mounted) setState(() {});
      // Start or stop notification listeners based on auth state.
      final session = authState.session;
      if (session != null) {
        // Safety net: ensure a profile row exists.  The DB trigger
        // handle_new_user() normally creates it, but when it fails
        // (RLS, race conditions, OAuth quirks) this fills the gap.
        SupabaseService.instance.ensureProfileExists();
        NotificationService.instance.startListening();
        NotificationService.instance.requestPermission();
      } else {
        NotificationService.instance.stopListening();
      }
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    NotificationService.instance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: SupabaseService.instance.onAuthStateChange,
      builder: (context, snapshot) {
        final session = snapshot.data?.session;
        if (session == null) {
          _showProviderMode = false;
          return const _OnboardingOrAuthGate();
        }
        return FutureBuilder<UserRole?>(
          // Changing [future] forces the FutureBuilder to re-evaluate.
          key: ValueKey('role-$_roleKey-${session.user.id}'),
          future: SupabaseService.instance.currentRole(),
          builder: (context, roleSnapshot) {
            if (roleSnapshot.connectionState != ConnectionState.done) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            final error = roleSnapshot.error;
            if (error != null) {
              return _ErrorScreen(error: error);
            }
            final role = roleSnapshot.data;
            final isProvider = role == UserRole.provider;

            // Guided onboarding gate: a provider account without a business
            // row cannot use the app — they would get lost on the client
            // home screen with a hidden, unbookable shop. Route straight
            // into the setup wizard instead. Not dismissible: the only way
            // forward is completing setup (or signing out from step 1).
            if (isProvider) {
              return FutureBuilder<dynamic>(
                key: ValueKey('setup-$_setupEpoch-${session.user.id}'),
                future: SupabaseService.instance
                    .fetchProviderByUserId(session.user.id),
                builder: (context, setupSnapshot) {
                  if (setupSnapshot.connectionState != ConnectionState.done) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (setupSnapshot.data == null) {
                    return ProviderOnboarding(
                      dismissible: false,
                      onComplete: () => setState(() {
                        // Land the provider straight in their dashboard.
                        _showProviderMode = true;
                        _setupEpoch++;
                      }),
                    );
                  }
                  // Setup complete → normal workspace toggle behavior.
                  if (_showProviderMode) {
                    return _providerWorkspace();
                  }
                  return ClientShell(
                    onSwitchToProvider: () =>
                        setState(() => _showProviderMode = true),
                    onRoleChanged: () {
                      // Force the FutureBuilder to re-resolve the role.
                      setState(() => _roleKey++);
                    },
                  );
                },
              );
            }
            return ClientShell(
              onSwitchToProvider: null,
              onRoleChanged: () {
                // Force the FutureBuilder to re-resolve the role.
                setState(() => _roleKey++);
              },
            );
          },
        );
      },
    );
  }

  /// Provider workspace shell with the client-mode toggle. Kept as a helper
  /// so both the onboarding-complete path and the direct provider path
  /// mount it with the same setup epoch.
  Widget _providerWorkspace() {
    return ProviderShell(
      key: ValueKey('provider-shell-$_setupEpoch'),
      onSwitchToClient: () => setState(() => _showProviderMode = false),
    );
  }
}

/// Shown when the profile query fails (e.g. schema not deployed).
class _ErrorScreen extends StatelessWidget {
  const _ErrorScreen({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline,
                    color: Color(0xFFFA5252), size: 44),
                const SizedBox(height: 16),
                const Text(
                  'No profile found',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  'We could not read your profile.\n'
                  'Apply the latest database migration, then sign out and '
                  'back in.\n'
                  'Votre profil est introuvable.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF6E6A76),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '$error',
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(fontSize: 11, color: Color(0xFFB3261E)),
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: () => SupabaseService.instance.signOut(),
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Decides whether to show onboarding or the auth screen on first launch.
///
/// Uses a [StatefulWidget] instead of a [FutureBuilder] so the onboarding→
/// auth transition can happen via a simple [setState] callback rather than
/// Navigator navigation (which would destroy the [AuthGate] widget tree).
class _OnboardingOrAuthGate extends StatefulWidget {
  const _OnboardingOrAuthGate();

  @override
  State<_OnboardingOrAuthGate> createState() => _OnboardingOrAuthGateState();
}

class _OnboardingOrAuthGateState extends State<_OnboardingOrAuthGate> {
  bool? _showOnboarding;
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    _checkOnboarding();
  }

  Future<void> _checkOnboarding() async {
    final shouldShow = await OnboardingScreen.shouldShow();
    if (mounted) setState(() => _showOnboarding = shouldShow);
  }

  @override
  Widget build(BuildContext context) {
    // Show branded splash screen while loading.
    if (!_splashDone) {
      return SplashScreen(
        onReady: () {
          if (mounted) setState(() => _splashDone = true);
        },
      );
    }
    if (_showOnboarding == null) {
      return const Scaffold(
        backgroundColor: Color(0xFFFDFBF7),
        body: Center(
          child: CircularProgressIndicator(
            color: Color(0xFFFA5252),
          ),
        ),
      );
    }
    if (_showOnboarding!) {
      return OnboardingScreen(
        onComplete: () {
          if (mounted) setState(() => _showOnboarding = false);
        },
      );
    }
    return const AuthScreen();
  }
}

// =============================================================================
// ThemeScope — lightweight InheritedWidget for theme access
// =============================================================================

/// Provides [ThemeProvider] to the entire widget tree without the `provider`
/// package. Access via `ThemeScope.of(context)` or the extension below.
class ThemeScope extends InheritedWidget {
  const ThemeScope({
    super.key,
    required this.provider,
    required super.child,
  });

  final ThemeProvider provider;

  static ThemeProvider of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ThemeScope>();
    assert(scope != null, 'No ThemeScope found in context');
    return scope!.provider;
  }

  @override
  bool updateShouldNotify(ThemeScope oldWidget) =>
      provider != oldWidget.provider;
}

/// Convenience extension on BuildContext.
extension ThemeScopeExtension on BuildContext {
  ThemeProvider get theme => ThemeScope.of(this);
}
