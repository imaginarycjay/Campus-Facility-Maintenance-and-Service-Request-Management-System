import 'package:campus_maintenance/core/api_client.dart';
import 'package:campus_maintenance/core/secure_storage.dart';
import 'package:campus_maintenance/core/theme.dart';
import 'package:campus_maintenance/features/auth/login_screen.dart';
import 'package:campus_maintenance/features/auth/profile_tab.dart';
import 'package:campus_maintenance/features/auth/register_screen.dart';
import 'package:campus_maintenance/features/notifications/notifications_screen.dart';
import 'package:campus_maintenance/features/requester/my_requests_screen.dart';
import 'package:campus_maintenance/features/technician/assigned_jobs_screen.dart';
import 'package:campus_maintenance/features/technician/complete_job_screen.dart';
import 'package:campus_maintenance/models/app_notification.dart';
import 'package:campus_maintenance/models/service_request.dart';
import 'package:campus_maintenance/models/user.dart';
import 'package:campus_maintenance/providers/auth_provider.dart';
import 'package:campus_maintenance/providers/notifications_provider.dart';
import 'package:campus_maintenance/providers/requests_provider.dart';
import 'package:campus_maintenance/widgets/diortho_logo.dart';
import 'package:campus_maintenance/widgets/status_badge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeAuthProvider extends AuthProvider {
  final AppUser? _fakeUser;

  _FakeAuthProvider({
    required super.storage,
    required super.apiClient,
    AppUser? user,
  }) : _fakeUser = user;

  @override
  AppUser? get user => _fakeUser;

  @override
  AuthStatus get status =>
      _fakeUser != null ? AuthStatus.authenticated : AuthStatus.unauthenticated;
}

class _FakeRequestsProvider extends RequestsProvider {
  List<ServiceRequest> _fakeRequests = [];
  bool _fakeLoading = false;
  String? _fakeError;
  bool _fakeOffline = false;

  _FakeRequestsProvider({required super.apiClient});

  void setStateForTest({
    List<ServiceRequest>? requests,
    bool loading = false,
    String? error,
    bool offline = false,
  }) {
    _fakeRequests = requests ?? [];
    _fakeLoading = loading;
    _fakeError = error;
    _fakeOffline = offline;
    notifyListeners();
  }

  @override
  List<ServiceRequest> get requests => _fakeRequests;

  @override
  bool get isLoading => _fakeLoading;

  @override
  String? get errorMessage => _fakeError;

  @override
  bool get isOffline => _fakeOffline;

  @override
  Future<void> loadRequests() async {}
}

class _FakeNotificationsProvider extends NotificationsProvider {
  List<AppNotification> _fakeItems = [];

  _FakeNotificationsProvider({required super.apiClient});

  void setNotificationsForTest(List<AppNotification> items) {
    _fakeItems = items;
    notifyListeners();
  }

  @override
  List<AppNotification> get notifications => _fakeItems;

  @override
  int get unreadCount => _fakeItems.where((n) => !n.isRead).length;

  @override
  bool get isLoading => false;

  @override
  Future<void> loadNotifications() async {}

  @override
  Future<void> markAllRead() async {
    _fakeItems = _fakeItems.map((n) => n.copyWith(isRead: true)).toList();
    notifyListeners();
  }
}

void main() {
  late SecureStorageService storage;
  late ApiClient apiClient;

  setUp(() {
    storage = SecureStorageService();
    apiClient = ApiClient(storage: storage);
  });

  testWidgets('LoginScreen renders Diortho branding, validates empty fields, and hides dev UI',
      (tester) async {
    final auth = AuthProvider(storage: storage, apiClient: apiClient);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
      ),
    );

    // Diortho brand mark & wordmark rendered without legacy CampusFix or dev server UI
    expect(find.byType(DiorthoLogo), findsOneWidget);
    expect(find.text('Diortho'), findsOneWidget);
    expect(find.textContaining('di·or·thō·sis'), findsOneWidget);
    expect(find.textContaining('CampusFix'), findsNothing);
    expect(find.byTooltip('Server URL Settings'), findsNothing);
    expect(find.textContaining('127.0.0.1'), findsNothing);
    expect(find.text('API Server URL'), findsNothing);

    // Tap Sign In without entering credentials
    await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.pump();

    expect(find.text('Enter your username'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
  });

  testWidgets('RegisterScreen validates required fields and password length', (tester) async {
    final auth = AuthProvider(storage: storage, apiClient: apiClient);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(theme: AppTheme.light(), home: const RegisterScreen()),
      ),
    );

    expect(find.text('Requester Registration'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Register & Sign In'));
    await tester.tap(find.widgetWithText(FilledButton, 'Register & Sign In'));
    await tester.pump();

    expect(find.text('Username is required'), findsOneWidget);
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Minimum 8 characters required'), findsOneWidget);
  });

  testWidgets('ProfileTab renders initials avatar, edit controls, and Diortho version',
      (tester) async {
    final auth = _FakeAuthProvider(
      storage: storage,
      apiClient: apiClient,
      user: const AppUser(
        id: 4,
        username: 'requester1',
        email: 'alex@campus.edu',
        firstName: 'Alex',
        lastName: 'Garcia',
        fullName: 'Alex Garcia',
        role: 'REQUESTER',
        roleDisplay: 'Requester',
        department: 'BS Computer Science',
        phoneNumber: '0917-555-0104',
        isActive: true,
      ),
    );
    final reqProvider = _FakeRequestsProvider(apiClient: apiClient);
    final notifProvider = _FakeNotificationsProvider(apiClient: apiClient);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: apiClient),
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<RequestsProvider>.value(value: reqProvider),
          ChangeNotifierProvider<NotificationsProvider>.value(value: notifProvider),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const ProfileTab()),
      ),
    );

    expect(find.text('AG'), findsOneWidget);
    expect(find.text('Alex Garcia'), findsOneWidget);
    expect(find.text('@requester1'), findsOneWidget);
    expect(find.text('Edit Profile'), findsOneWidget);
    expect(find.text('Change Photo'), findsOneWidget);
    expect(find.text('Diortho v1.0.0'), findsOneWidget);
    expect(find.textContaining('CampusFix'), findsNothing);
  });

  testWidgets('NotificationsScreen disables Mark All Read once all alerts are read',
      (tester) async {
    final auth = _FakeAuthProvider(storage: storage, apiClient: apiClient);
    final reqProvider = _FakeRequestsProvider(apiClient: apiClient);
    final notifProvider = _FakeNotificationsProvider(apiClient: apiClient);

    notifProvider.setNotificationsForTest([
      AppNotification.fromJson({
        'id': 1,
        'service_request': 10,
        'ticket_number': 'REQ-2026-0010',
        'title': 'Technician Assigned',
        'message': 'Juan Dela Cruz has been assigned to your request.',
        'is_read': false,
        'created_at': '2026-12-10T08:00:00Z',
      }),
    ]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<RequestsProvider>.value(value: reqProvider),
          ChangeNotifierProvider<NotificationsProvider>.value(value: notifProvider),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const NotificationsScreen()),
      ),
    );

    // Enabled while unread notification exists
    final markAllFinder = find.widgetWithText(TextButton, 'Mark All Read');
    expect(markAllFinder, findsOneWidget);
    expect(tester.widget<TextButton>(markAllFinder).onPressed, isNotNull);

    // Tapping marks all read and disables the button
    await tester.tap(markAllFinder);
    await tester.pump();
    expect(tester.widget<TextButton>(markAllFinder).onPressed, isNull);
  });

  testWidgets('StatusBadge and PriorityBadge display labels', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: Row(
            children: [
              StatusBadge(status: 'IN_PROGRESS', label: 'In Progress'),
              PriorityBadge(priority: 'URGENT', label: 'Urgent'),
            ],
          ),
        ),
      ),
    );

    expect(find.text('In Progress'), findsOneWidget);
    expect(find.text('Urgent'), findsOneWidget);
  });

  testWidgets('MyRequestsScreen renders Campus/My Requests toggle, attribution, and list states',
      (tester) async {
    final provider = _FakeRequestsProvider(apiClient: apiClient);
    final auth = _FakeAuthProvider(
      storage: storage,
      apiClient: apiClient,
      user: const AppUser(
        id: 4,
        username: 'requester1',
        email: 'alex@campus.edu',
        firstName: 'Alex',
        lastName: 'Garcia',
        fullName: 'Alex Garcia',
        role: 'REQUESTER',
        roleDisplay: 'Requester',
        department: 'BSCS',
        phoneNumber: '',
        isActive: true,
      ),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<RequestsProvider>.value(value: provider),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const MyRequestsScreen()),
      ),
    );

    // Scope segmented toggle rendered
    expect(find.text('Campus'), findsOneWidget);
    expect(find.text('My Requests'), findsOneWidget);

    // 1. Loading state (Campus scope default)
    provider.setStateForTest(loading: true);
    await tester.pump();
    expect(find.text('Loading campus requests...'), findsOneWidget);

    // 2. Offline / error state
    provider.setStateForTest(
      error: 'Unable to reach the server.',
      offline: true,
    );
    await tester.pump();
    expect(find.text('Connection Unavailable'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    // 3. Empty state
    provider.setStateForTest();
    await tester.pump();
    expect(find.text('No Campus Requests Yet'), findsOneWidget);

    // 4. Switch to My Requests tab
    await tester.tap(find.text('My Requests'));
    await tester.pump();
    expect(provider.selectedScope, 'mine');
    expect(find.text('No Service Requests Yet'), findsOneWidget);

    // 5. Populated ticket card + KPI strip + requester attribution
    provider.setStateForTest(
      requests: [
        ServiceRequest.fromJson({
          'id': 1,
          'ticket_number': 'REQ-2026-0001',
          'title': 'Broken projector HDMI',
          'status': 'SUBMITTED',
          'status_display': 'Submitted',
          'priority': 'HIGH',
          'priority_display': 'High',
          'room': 4,
          'room_label': 'ENGG 201',
          'building_code': 'ENGG',
          'building_name': 'Engineering & IT Building',
          'category': 3,
          'category_name': 'IT Equipment',
          'requester': 4,
          'requester_name': 'Alex Garcia',
          'requester_initials': 'AG',
          'assigned_technician': null,
          'assigned_technician_name': null,
          'attachment_count': 1,
          'created_at': '2026-11-30T06:00:00Z',
          'updated_at': '2026-11-30T06:00:00Z',
        }),
      ],
    );
    await tester.pump();
    expect(find.text('Total'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Resolved'), findsOneWidget);
    expect(find.text('REQ-2026-0001'), findsOneWidget);
    expect(find.text('Broken projector HDMI'), findsOneWidget);
    expect(find.text('ENGG 201'), findsOneWidget);
    expect(find.text('AG'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    expect(find.textContaining('Alex Garcia', findRichText: true), findsOneWidget);
  });

  testWidgets('AssignedJobsScreen renders loading, offline, empty, and job card states',
      (tester) async {
    final provider = _FakeRequestsProvider(apiClient: apiClient);

    await tester.pumpWidget(
      ChangeNotifierProvider<RequestsProvider>.value(
        value: provider,
        child: MaterialApp(theme: AppTheme.light(), home: const AssignedJobsScreen()),
      ),
    );

    // 1. Loading state
    provider.setStateForTest(loading: true);
    await tester.pump();
    expect(find.text('Loading assigned jobs...'), findsOneWidget);

    // 2. Offline / error state
    provider.setStateForTest(
      error: 'Unable to reach the server.',
      offline: true,
    );
    await tester.pump();
    expect(find.text('Connection Unavailable'), findsOneWidget);

    // 3. Empty state
    provider.setStateForTest();
    await tester.pump();
    expect(find.text('No Assigned Jobs Yet'), findsOneWidget);

    // 4. Populated assigned job card + KPI strip
    provider.setStateForTest(
      requests: [
        ServiceRequest.fromJson({
          'id': 2,
          'ticket_number': 'REQ-2026-0002',
          'title': 'Aircon not cooling properly',
          'status': 'ASSIGNED',
          'status_display': 'Assigned',
          'priority': 'URGENT',
          'priority_display': 'Urgent',
          'room': 2,
          'room_label': 'MAIN 102',
          'building_code': 'MAIN',
          'building_name': 'Main Academic Building',
          'category': 4,
          'category_name': 'HVAC / Air Conditioning',
          'requester': 4,
          'requester_name': 'Alex Garcia',
          'assigned_technician': 2,
          'assigned_technician_name': 'Ben Torres',
          'attachment_count': 2,
          'created_at': '2026-12-01T08:00:00Z',
          'updated_at': '2026-12-01T09:00:00Z',
        }),
      ],
    );
    await tester.pump();
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('REQ-2026-0002'), findsOneWidget);
    expect(find.text('Aircon not cooling properly'), findsOneWidget);
    expect(find.text('MAIN 102'), findsOneWidget);
    expect(find.text('Alex Garcia'), findsOneWidget);
  });

  testWidgets('CompleteJobScreen requires work notes before submission', (tester) async {
    final provider = _FakeRequestsProvider(apiClient: apiClient);
    final req = ServiceRequest.fromJson({
      'id': 2,
      'ticket_number': 'REQ-2026-0002',
      'title': 'Aircon not cooling properly',
      'status': 'IN_PROGRESS',
      'status_display': 'In Progress',
      'priority': 'HIGH',
      'priority_display': 'High',
      'room': 2,
      'room_label': 'MAIN 102',
      'building_code': 'MAIN',
      'building_name': 'Main Academic Building',
      'category': 4,
      'category_name': 'HVAC / Air Conditioning',
      'requester': 4,
      'requester_name': 'Alex Garcia',
      'assigned_technician': 2,
      'assigned_technician_name': 'Ben Torres',
      'attachment_count': 1,
      'created_at': '2026-12-01T08:00:00Z',
      'updated_at': '2026-12-01T09:00:00Z',
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<RequestsProvider>.value(
        value: provider,
        child: MaterialApp(theme: AppTheme.light(), home: CompleteJobScreen(request: req)),
      ),
    );

    expect(find.text('Complete REQ-2026-0002'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Submit Completion'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Submit Completion'));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Work notes are required before marking completed'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );

    expect(
      find.text('Work notes are required before marking completed'),
      findsOneWidget,
    );
  });
}
