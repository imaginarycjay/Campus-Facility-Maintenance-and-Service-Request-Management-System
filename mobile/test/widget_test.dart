import 'package:campus_maintenance/core/api_client.dart';
import 'package:campus_maintenance/core/secure_storage.dart';
import 'package:campus_maintenance/features/auth/login_screen.dart';
import 'package:campus_maintenance/features/auth/register_screen.dart';
import 'package:campus_maintenance/features/requester/my_requests_screen.dart';
import 'package:campus_maintenance/features/technician/assigned_jobs_screen.dart';
import 'package:campus_maintenance/features/technician/complete_job_screen.dart';
import 'package:campus_maintenance/models/service_request.dart';
import 'package:campus_maintenance/providers/auth_provider.dart';
import 'package:campus_maintenance/providers/requests_provider.dart';
import 'package:campus_maintenance/widgets/campusfix_logo.dart';
import 'package:campus_maintenance/widgets/status_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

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

void main() {
  late SecureStorageService storage;
  late ApiClient apiClient;

  setUp(() {
    storage = SecureStorageService();
    apiClient = ApiClient(storage: storage);
  });

  testWidgets('LoginScreen validates empty fields and hides dev server UI', (tester) async {
    final auth = AuthProvider(storage: storage, apiClient: apiClient);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    // Brand logo rendered without dev server URL button or text
    expect(find.byType(CampusFixLogo), findsOneWidget);
    expect(find.text('campusfix'), findsOneWidget);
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
        child: const MaterialApp(home: RegisterScreen()),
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

  testWidgets('StatusBadge and PriorityBadge display labels', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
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

  testWidgets('MyRequestsScreen renders loading, empty, offline error, and list states', (tester) async {
    final provider = _FakeRequestsProvider(apiClient: apiClient);

    await tester.pumpWidget(
      ChangeNotifierProvider<RequestsProvider>.value(
        value: provider,
        child: const MaterialApp(home: MyRequestsScreen()),
      ),
    );

    // 1. Loading state
    provider.setStateForTest(loading: true);
    await tester.pump();
    expect(find.text('Loading your requests...'), findsOneWidget);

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
    expect(find.text('No Service Requests Yet'), findsOneWidget);

    // 4. Populated ticket card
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
          'assigned_technician': null,
          'assigned_technician_name': null,
          'attachment_count': 1,
          'created_at': '2026-11-30T06:00:00Z',
          'updated_at': '2026-11-30T06:00:00Z',
        }),
      ],
    );
    await tester.pump();
    expect(find.text('REQ-2026-0001'), findsOneWidget);
    expect(find.text('Broken projector HDMI'), findsOneWidget);
    expect(find.text('ENGG 201'), findsOneWidget);
  });

  testWidgets('AssignedJobsScreen renders loading, offline, empty, and job card states', (tester) async {
    final provider = _FakeRequestsProvider(apiClient: apiClient);

    await tester.pumpWidget(
      ChangeNotifierProvider<RequestsProvider>.value(
        value: provider,
        child: const MaterialApp(home: AssignedJobsScreen()),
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

    // 4. Populated assigned job card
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
        child: MaterialApp(home: CompleteJobScreen(request: req)),
      ),
    );

    expect(find.text('Complete REQ-2026-0002'), findsOneWidget);

    await tester.tap(find.text('Submit Completion'));
    await tester.pump();

    expect(
      find.text('Work notes are required before marking completed'),
      findsOneWidget,
    );
  });
}
