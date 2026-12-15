import 'package:campus_maintenance/core/api_exception.dart';
import 'package:campus_maintenance/core/secure_storage.dart';
import 'package:campus_maintenance/models/app_notification.dart';
import 'package:campus_maintenance/models/facility.dart';
import 'package:campus_maintenance/models/service_request.dart';
import 'package:campus_maintenance/models/user.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Model JSON deserialization', () {
    test('AppUser parses role helpers, avatarUrl, and initials correctly', () {
      final user = AppUser.fromJson({
        'id': 4,
        'username': 'requester1',
        'email': 'student1@campus.edu',
        'first_name': 'Alex',
        'last_name': 'Garcia',
        'full_name': 'Alex Garcia',
        'role': 'REQUESTER',
        'role_display': 'Requester',
        'department': 'BSCS',
        'phone_number': '0917-000-0004',
        'avatar': '/media/avatars/2026/12/alex.png',
        'is_active': true,
      });

      expect(user.id, 4);
      expect(user.fullName, 'Alex Garcia');
      expect(user.initials, 'AG');
      expect(user.avatarUrl, '/media/avatars/2026/12/alex.png');
      expect(user.isRequester, isTrue);
      expect(user.isTechnician, isFalse);
      expect(user.isAdmin, isFalse);

      final noAvatarUser = AppUser.fromJson({
        'id': 5,
        'username': 'tech1',
        'email': '',
        'first_name': '',
        'last_name': '',
        'full_name': 'tech1',
        'role': 'TECHNICIAN',
        'avatar': '',
      });
      expect(noAvatarUser.avatarUrl, isNull);
      expect(noAvatarUser.initials, 'TE');
    });

    test('Building, Room, and MaintenanceCategory parse cleanly', () {
      final bldg = Building.fromJson({
        'id': 1,
        'code': 'ENGG',
        'name': 'Engineering Building',
        'description': 'Labs',
        'is_active': true,
        'room_count': 3,
      });
      final room = Room.fromJson({
        'id': 10,
        'building': 1,
        'building_code': 'ENGG',
        'building_name': 'Engineering Building',
        'room_number': '201',
        'floor': '2nd Floor',
        'room_type': 'LABORATORY',
        'room_type_display': 'Laboratory',
        'is_active': true,
      });
      final cat = MaintenanceCategory.fromJson({
        'id': 2,
        'name': 'IT Equipment',
        'description': 'Projectors',
        'is_active': true,
      });

      expect(bldg.displayLabel, 'ENGG — Engineering Building');
      expect(room.displayLabel, 'Room 201 (2nd Floor)');
      expect(cat.name, 'IT Equipment');
    });

    test('ServiceRequest detail parses attachments and status history', () {
      final req = ServiceRequest.fromJson({
        'id': 3,
        'ticket_number': 'REQ-2026-0003',
        'title': 'Leaking faucet',
        'status': 'COMPLETED',
        'status_display': 'Completed',
        'priority': 'HIGH',
        'priority_display': 'High',
        'room': 3,
        'room_label': 'MAIN CR-1F',
        'building_code': 'MAIN',
        'building_name': 'Main Academic Building',
        'category': 2,
        'category_name': 'Plumbing',
        'requester': 4,
        'requester_name': 'Alex Garcia',
        'requester_initials': 'AG',
        'requester_avatar': '/media/avatars/2026/12/alex.png',
        'assigned_technician': 3,
        'assigned_technician_name': 'Carlo Reyes',
        'attachment_count': 1,
        'created_at': '2026-11-30T06:00:00Z',
        'updated_at': '2026-11-30T07:00:00Z',
        'description': 'Drips constantly',
        'work_notes': 'Replaced rubber washer',
        'turnaround_hours': 1.25,
        'allowed_next_statuses': ['CLOSED'],
        'attachments': [
          {
            'id': 11,
            'attachment_type': 'AFTER',
            'attachment_type_display': 'After Maintenance',
            'image': '/media/requests/2026/11/after.png',
            'caption': 'Fixed',
            'uploaded_by': 3,
            'uploaded_by_name': 'Carlo Reyes',
            'uploaded_at': '2026-11-30T06:55:00Z',
          }
        ],
        'status_history': [
          {
            'id': 21,
            'from_status': '',
            'from_status_display': '',
            'to_status': 'SUBMITTED',
            'to_status_display': 'Submitted',
            'changed_by': 4,
            'changed_by_name': 'Alex Garcia',
            'remarks': 'Request submitted.',
            'changed_at': '2026-11-30T06:00:00Z',
          }
        ],
      });

      expect(req.ticketNumber, 'REQ-2026-0003');
      expect(req.requesterInitials, 'AG');
      expect(req.requesterAvatarUrl, '/media/avatars/2026/12/alex.png');
      expect(req.isOwnedBy(4), isTrue);
      expect(req.isOwnedBy(99), isFalse);
      expect(req.canRequesterEdit, isFalse);
      expect(req.canRequesterAcknowledge, isTrue);
      expect(req.canTechnicianStartWork, isFalse);
      expect(req.canTechnicianComplete, isFalse);
      expect(req.canTechnicianAddAfterPhoto, isTrue);
      expect(req.attachments.length, 1);
      expect(req.attachments.first.isAfter, isTrue);
      expect(req.statusHistory.length, 1);
      expect(req.turnaroundHours, 1.25);
    });

    test('ServiceRequest technician workflow helpers reflect status rules', () {
      ServiceRequest buildWithStatus(String status) => ServiceRequest.fromJson({
            'id': 5,
            'ticket_number': 'REQ-2026-0005',
            'title': 'Flickering ceiling lamp',
            'status': status,
            'status_display': status,
            'priority': 'MEDIUM',
            'priority_display': 'Medium',
            'room': 1,
            'room_label': 'MAIN 101',
            'building_code': 'MAIN',
            'building_name': 'Main Academic Building',
            'category': 1,
            'category_name': 'Electrical',
            'requester': 4,
            'requester_name': 'Alex Garcia',
            'assigned_technician': 2,
            'assigned_technician_name': 'Ben Torres',
            'attachment_count': 0,
            'created_at': '2026-12-01T08:00:00Z',
            'updated_at': '2026-12-01T08:00:00Z',
          });

      final assigned = buildWithStatus('ASSIGNED');
      expect(assigned.canTechnicianStartWork, isTrue);
      expect(assigned.canTechnicianComplete, isFalse);
      expect(assigned.canTechnicianAddAfterPhoto, isFalse);

      final inProgress = buildWithStatus('IN_PROGRESS');
      expect(inProgress.canTechnicianStartWork, isFalse);
      expect(inProgress.canTechnicianComplete, isTrue);
      expect(inProgress.canTechnicianAddAfterPhoto, isTrue);

      final closed = buildWithStatus('CLOSED');
      expect(closed.canTechnicianStartWork, isFalse);
      expect(closed.canTechnicianComplete, isFalse);
      expect(closed.canTechnicianAddAfterPhoto, isFalse);
    });

    test('AppNotification and ApiException envelope parsing work', () {
      final notif = AppNotification.fromJson({
        'id': 9,
        'service_request': 3,
        'ticket_number': 'REQ-2026-0003',
        'title': 'Work Completed',
        'message': 'Please acknowledge',
        'is_read': false,
        'created_at': '2026-11-30T07:00:00Z',
      });
      expect(notif.isRead, isFalse);
      expect(notif.copyWith(isRead: true).isRead, isTrue);

      final exc = ApiException.fromResponse(
        statusCode: 400,
        data: {
          'detail': 'Validation or request error.',
          'errors': {
            'username': ['A user with that username already exists.'],
          },
        },
      );
      expect(exc.message, 'username: A user with that username already exists.');
      expect(
        SecureStorageService.normalizeBaseUrl('http://127.0.0.1:8000///'),
        'http://127.0.0.1:8000',
      );
    });
  });
}
