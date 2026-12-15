class AppUser {
  final int id;
  final String username;
  final String email;
  final String firstName;
  final String lastName;
  final String fullName;
  final String role;
  final String roleDisplay;
  final String department;
  final String phoneNumber;
  final String? avatarUrl;
  final bool isActive;

  const AppUser({
    required this.id,
    required this.username,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.fullName,
    required this.role,
    required this.roleDisplay,
    required this.department,
    required this.phoneNumber,
    this.avatarUrl,
    required this.isActive,
  });

  bool get isRequester => role == 'REQUESTER';
  bool get isTechnician => role == 'TECHNICIAN';
  bool get isAdmin => role == 'ADMIN';

  /// Two-letter monogram matching backend `User.initials`.
  String get initials {
    final f = firstName.trim();
    final l = lastName.trim();
    if (f.isNotEmpty && l.isNotEmpty) {
      return '${f[0]}${l[0]}'.toUpperCase();
    }
    final source = fullName.trim().isNotEmpty ? fullName.trim() : username.trim();
    if (source.isEmpty) return '?';
    final parts = source.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return source.substring(0, source.length >= 2 ? 2 : 1).toUpperCase();
  }

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final rawAvatar = (json['avatar'] as String?)?.trim();
    return AppUser(
      id: (json['id'] as num).toInt(),
      username: (json['username'] ?? '') as String,
      email: (json['email'] ?? '') as String,
      firstName: (json['first_name'] ?? '') as String,
      lastName: (json['last_name'] ?? '') as String,
      fullName: (json['full_name'] ?? json['username'] ?? '') as String,
      role: (json['role'] ?? 'REQUESTER') as String,
      roleDisplay: (json['role_display'] ?? json['role'] ?? '') as String,
      department: (json['department'] ?? '') as String,
      phoneNumber: (json['phone_number'] ?? '') as String,
      avatarUrl: (rawAvatar != null && rawAvatar.isNotEmpty) ? rawAvatar : null,
      isActive: (json['is_active'] as bool?) ?? true,
    );
  }
}
