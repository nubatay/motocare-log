import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/auth/presentation/auth_gate.dart';
import 'features/motorcycles/data/motorcycle_repository.dart';
import 'features/motorcycles/providers/motorcycle_provider.dart';
import 'features/odometer/data/odometer_repository.dart';
import 'features/odometer/providers/odometer_provider.dart';
import 'features/services/data/service_repository.dart';
import 'features/services/providers/service_provider.dart';
import 'features/renewals/data/renewal_repository.dart';
import 'features/renewals/providers/renewal_provider.dart';
import 'features/suggestions/data/notification_service.dart';
import 'features/suggestions/providers/alerts_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  if (supabaseUrl.isEmpty || supabasePublishableKey.isEmpty) {
    throw StateError(
      'Missing Supabase configuration. Provide SUPABASE_URL and '
      'SUPABASE_PUBLISHABLE_KEY using --dart-define.',
    );
  }

  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );
  runApp(const MotoCareApp());
}

final supabase = Supabase.instance.client;

class MotoCareApp extends StatelessWidget {
  const MotoCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      // Things that belong to the DEVICE, or that hold no rider data.
      // They live as long as the app and survive logout.
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        Provider<AuthRepository>(create: (_) => AuthRepository(supabase)),
        ChangeNotifierProvider<AuthProvider>(
          create: (context) => AuthProvider(context.read<AuthRepository>()),
        ),
        Provider<MotorcycleRepository>(
          create: (_) => MotorcycleRepository(supabase),
        ),
        Provider<OdometerRepository>(
          create: (_) => OdometerRepository(supabase),
        ),
        Provider<ServiceRepository>(
          create: (_) => ServiceRepository(supabase),
        ),
        Provider<RenewalRepository>(
          create: (_) => RenewalRepository(supabase),
        ),
      ],
      child: const _UserScope(),
    );
  }
}

/// Everything that holds a RIDER's data lives inside this widget.
///
/// It listens to Supabase's sign-in state. Whenever the signed-in rider
/// changes (login, logout, expired or revoked session), the key changes,
/// and Flutter throws away the old subtree: the old providers, their
/// data, and the whole navigation stack. A fresh, empty set is built.
class _UserScope extends StatefulWidget {
  const _UserScope();

  @override
  State<_UserScope> createState() => _UserScopeState();
}

class _UserScopeState extends State<_UserScope> {
  late String? _userId = supabase.auth.currentUser?.id;
  StreamSubscription<AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    _authSub = supabase.auth.onAuthStateChange.listen((state) {
      final newId = state.session?.user.id;
      // Token refreshes and similar events keep the same rider id,
      // so they do not reset anything.
      if (newId != _userId && mounted) {
        setState(() => _userId = newId);
      }
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: ValueKey(_userId ?? 'signed-out'),
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider<MotorcycleProvider>(
            create: (context) =>
                MotorcycleProvider(context.read<MotorcycleRepository>()),
          ),
          ChangeNotifierProvider<OdometerProvider>(
            create: (context) =>
                OdometerProvider(context.read<OdometerRepository>()),
          ),
          ChangeNotifierProvider<ServiceProvider>(
            create: (context) =>
                ServiceProvider(context.read<ServiceRepository>()),
          ),
          ChangeNotifierProvider<RenewalProvider>(
            create: (context) =>
                RenewalProvider(context.read<RenewalRepository>()),
          ),
          ChangeNotifierProvider<AlertsProvider>(
            create: (_) => AlertsProvider(
              notifications: NotificationService(),
              userId: _userId,
            ),
          ),
        ],
        child: Consumer<ThemeProvider>(
          builder: (context, themeProvider, child) {
            return MaterialApp(
              title: 'MotoCare Log',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: themeProvider.themeMode,
              home: const AuthGate(),
            );
          },
        ),
      ),
    );
  }
}
