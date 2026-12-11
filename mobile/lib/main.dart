import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'core/secure_storage.dart';
import 'core/theme.dart';
import 'features/auth/auth_widgets.dart';
import 'features/auth/login_screen.dart';
import 'features/requester/requester_shell.dart';
import 'features/technician/technician_shell.dart';
import 'providers/auth_provider.dart';
import 'providers/notifications_provider.dart';
import 'providers/requests_provider.dart';
import 'widgets/campusfix_logo.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = SecureStorageService();
  final apiClient = ApiClient(storage: storage);

  runApp(
    CampusMaintenanceApp(
      storage: storage,
      apiClient: apiClient,
    ),
  );
}

class CampusMaintenanceApp extends StatelessWidget {
  final SecureStorageService storage;
  final ApiClient apiClient;

  const CampusMaintenanceApp({
    super.key,
    required this.storage,
    required this.apiClient,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: apiClient),
        ChangeNotifierProvider(
          create: (_) => AuthProvider(
            storage: storage,
            apiClient: apiClient,
          )..restoreSession(),
        ),
        ChangeNotifierProvider(
          create: (_) => RequestsProvider(apiClient: apiClient),
        ),
        ChangeNotifierProvider(
          create: (_) => NotificationsProvider(apiClient: apiClient),
        ),
      ],
      child: MaterialApp(
        title: 'CampusFix',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const AuthRouter(),
      ),
    );
  }
}

class AuthRouter extends StatelessWidget {
  const AuthRouter({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.status == AuthStatus.initializing) {
      return const Scaffold(
        backgroundColor: AppTheme.surface,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CampusFixLogo(size: 32),
              SizedBox(height: 20),
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              ),
            ],
          ),
        ),
      );
    }

    if (!auth.isAuthenticated || auth.user == null) {
      return const LoginScreen();
    }

    final user = auth.user!;
    if (user.isRequester) {
      return const RequesterShell();
    }
    if (user.isTechnician) {
      return const TechnicianShell();
    }

    // Maintenance Administrators manage the system via the Web Portal
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: AuthCardFrame(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Administrator Account',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Signed in as ${user.fullName}. Maintenance Administrators manage queues, technician assignments, and reports through the CampusFix Web Portal.',
                    style: const TextStyle(
                      color: AppTheme.inkSecondary,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: () => auth.logout(),
                    icon: const Icon(Icons.logout, size: 18),
                    label: const Text('Sign Out'),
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
