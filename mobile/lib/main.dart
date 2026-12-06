import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'core/secure_storage.dart';
import 'core/theme.dart';
import 'features/auth/login_screen.dart';
import 'features/requester/requester_shell.dart';
import 'features/technician/technician_shell.dart';
import 'providers/auth_provider.dart';
import 'providers/notifications_provider.dart';
import 'providers/requests_provider.dart';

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
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 14),
              Text(
                'CampusFix',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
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

    // Maintenance Administrators manage the system via the Django Web Portal
    return Scaffold(
      appBar: AppBar(title: const Text('Administrator Account')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.desktop_windows_outlined,
                    size: 52,
                    color: Color(0xFF1D4ED8),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Signed in as ${user.fullName}',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Maintenance Administrators manage queues, assignments, and reports through the Django Administrative Web Portal.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF475569)),
                  ),
                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    onPressed: () => auth.logout(),
                    icon: const Icon(Icons.logout),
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
