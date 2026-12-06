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
    required this.isActive,
  });

  bool get isRequester => role == 'REQUESTER';
  bool get isTechnician => role == 'TECHNICIAN';
  bool get isAdmin => role == 'ADMIN';

  factory AppUser.fromJson(Map<String, dynamic> json) {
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
      isActive: (json['is_active'] as bool?) ?? true,
    );
  }
}
