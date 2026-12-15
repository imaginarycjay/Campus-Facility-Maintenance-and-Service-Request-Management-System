class RequestAttachment {
  final int id;
  final String attachmentType;
  final String attachmentTypeDisplay;
  final String imageUrl;
  final String caption;
  final int uploadedBy;
  final String uploadedByName;
  final DateTime uploadedAt;

  const RequestAttachment({
    required this.id,
    required this.attachmentType,
    required this.attachmentTypeDisplay,
    required this.imageUrl,
    required this.caption,
    required this.uploadedBy,
    required this.uploadedByName,
    required this.uploadedAt,
  });

  bool get isBefore => attachmentType == 'BEFORE';
  bool get isAfter => attachmentType == 'AFTER';

  factory RequestAttachment.fromJson(Map<String, dynamic> json) {
    return RequestAttachment(
      id: (json['id'] as num).toInt(),
      attachmentType: (json['attachment_type'] ?? 'BEFORE') as String,
      attachmentTypeDisplay: (json['attachment_type_display'] ?? '') as String,
      imageUrl: (json['image'] ?? '') as String,
      caption: (json['caption'] ?? '') as String,
      uploadedBy: (json['uploaded_by'] as num?)?.toInt() ?? 0,
      uploadedByName: (json['uploaded_by_name'] ?? '') as String,
      uploadedAt: DateTime.parse(json['uploaded_at'] as String),
    );
  }
}

class StatusHistoryEntry {
  final int id;
  final String fromStatus;
  final String fromStatusDisplay;
  final String toStatus;
  final String toStatusDisplay;
  final int changedBy;
  final String changedByName;
  final String remarks;
  final DateTime changedAt;

  const StatusHistoryEntry({
    required this.id,
    required this.fromStatus,
    required this.fromStatusDisplay,
    required this.toStatus,
    required this.toStatusDisplay,
    required this.changedBy,
    required this.changedByName,
    required this.remarks,
    required this.changedAt,
  });

  factory StatusHistoryEntry.fromJson(Map<String, dynamic> json) {
    return StatusHistoryEntry(
      id: (json['id'] as num).toInt(),
      fromStatus: (json['from_status'] ?? '') as String,
      fromStatusDisplay: (json['from_status_display'] ?? '') as String,
      toStatus: (json['to_status'] ?? '') as String,
      toStatusDisplay: (json['to_status_display'] ?? json['to_status'] ?? '') as String,
      changedBy: (json['changed_by'] as num?)?.toInt() ?? 0,
      changedByName: (json['changed_by_name'] ?? '') as String,
      remarks: (json['remarks'] ?? '') as String,
      changedAt: DateTime.parse(json['changed_at'] as String),
    );
  }
}

class ServiceRequest {
  final int id;
  final String ticketNumber;
  final String title;
  final String status;
  final String statusDisplay;
  final String priority;
  final String priorityDisplay;
  final int roomId;
  final String roomLabel;
  final String buildingCode;
  final String buildingName;
  final int categoryId;
  final String categoryName;
  final int requesterId;
  final String requesterName;
  final String requesterInitials;
  final String? requesterAvatarUrl;
  final int? assignedTechnicianId;
  final String? assignedTechnicianName;
  final int attachmentCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Detail fields (present on detail retrieve)
  final String description;
  final String workNotes;
  final DateTime? assignedAt;
  final DateTime? completedAt;
  final DateTime? closedAt;
  final double? turnaroundHours;
  final List<String> allowedNextStatuses;
  final List<RequestAttachment> attachments;
  final List<StatusHistoryEntry> statusHistory;

  const ServiceRequest({
    required this.id,
    required this.ticketNumber,
    required this.title,
    required this.status,
    required this.statusDisplay,
    required this.priority,
    required this.priorityDisplay,
    required this.roomId,
    required this.roomLabel,
    required this.buildingCode,
    required this.buildingName,
    required this.categoryId,
    required this.categoryName,
    required this.requesterId,
    required this.requesterName,
    this.requesterInitials = '?',
    this.requesterAvatarUrl,
    required this.assignedTechnicianId,
    required this.assignedTechnicianName,
    required this.attachmentCount,
    required this.createdAt,
    required this.updatedAt,
    this.description = '',
    this.workNotes = '',
    this.assignedAt,
    this.completedAt,
    this.closedAt,
    this.turnaroundHours,
    this.allowedNextStatuses = const [],
    this.attachments = const [],
    this.statusHistory = const [],
  });

  bool isOwnedBy(int? userId) => userId != null && requesterId == userId;

  bool get canRequesterEdit => status == 'SUBMITTED';
  bool get canRequesterAcknowledge => status == 'COMPLETED';
  bool get canRequesterAddBeforePhoto =>
      status == 'SUBMITTED' || status == 'UNDER_REVIEW';

  bool get canTechnicianStartWork => status == 'ASSIGNED';
  bool get canTechnicianComplete => status == 'IN_PROGRESS';
  bool get canTechnicianAddAfterPhoto =>
      status == 'IN_PROGRESS' || status == 'COMPLETED';

  factory ServiceRequest.fromJson(Map<String, dynamic> json) {
    DateTime? parseNullableDate(dynamic raw) {
      if (raw == null || raw.toString().isEmpty) return null;
      return DateTime.parse(raw as String);
    }

    final rawAttachments = json['attachments'] as List<dynamic>? ?? const [];
    final rawHistory = json['status_history'] as List<dynamic>? ?? const [];
    final rawAllowed = json['allowed_next_statuses'] as List<dynamic>? ?? const [];

    final requesterName = (json['requester_name'] ?? '') as String;
    final rawInitials = (json['requester_initials'] as String?)?.trim();
    final rawAvatar = (json['requester_avatar'] as String?)?.trim();

    String fallbackInitials(String name) {
      final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
      if (parts.length >= 2) {
        return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
      }
      if (parts.isNotEmpty) {
        final s = parts.first;
        return s.substring(0, s.length >= 2 ? 2 : 1).toUpperCase();
      }
      return '?';
    }

    return ServiceRequest(
      id: (json['id'] as num).toInt(),
      ticketNumber: (json['ticket_number'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      status: (json['status'] ?? 'SUBMITTED') as String,
      statusDisplay: (json['status_display'] ?? json['status'] ?? '') as String,
      priority: (json['priority'] ?? 'MEDIUM') as String,
      priorityDisplay: (json['priority_display'] ?? json['priority'] ?? '') as String,
      roomId: (json['room'] as num).toInt(),
      roomLabel: (json['room_label'] ?? '') as String,
      buildingCode: (json['building_code'] ?? '') as String,
      buildingName: (json['building_name'] ?? '') as String,
      categoryId: (json['category'] as num).toInt(),
      categoryName: (json['category_name'] ?? '') as String,
      requesterId: (json['requester'] as num).toInt(),
      requesterName: requesterName,
      requesterInitials: (rawInitials != null && rawInitials.isNotEmpty)
          ? rawInitials
          : fallbackInitials(requesterName),
      requesterAvatarUrl: (rawAvatar != null && rawAvatar.isNotEmpty) ? rawAvatar : null,
      assignedTechnicianId: (json['assigned_technician'] as num?)?.toInt(),
      assignedTechnicianName: json['assigned_technician_name'] as String?,
      attachmentCount: (json['attachment_count'] as num?)?.toInt() ?? rawAttachments.length,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      description: (json['description'] ?? '') as String,
      workNotes: (json['work_notes'] ?? '') as String,
      assignedAt: parseNullableDate(json['assigned_at']),
      completedAt: parseNullableDate(json['completed_at']),
      closedAt: parseNullableDate(json['closed_at']),
      turnaroundHours: (json['turnaround_hours'] as num?)?.toDouble(),
      allowedNextStatuses: rawAllowed.map((e) => e.toString()).toList(),
      attachments: rawAttachments
          .map((e) => RequestAttachment.fromJson(e as Map<String, dynamic>))
          .toList(),
      statusHistory: rawHistory
          .map((e) => StatusHistoryEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
