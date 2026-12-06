class Building {
  final int id;
  final String code;
  final String name;
  final String description;
  final bool isActive;
  final int roomCount;

  const Building({
    required this.id,
    required this.code,
    required this.name,
    required this.description,
    required this.isActive,
    required this.roomCount,
  });

  String get displayLabel => '$code — $name';

  factory Building.fromJson(Map<String, dynamic> json) {
    return Building(
      id: (json['id'] as num).toInt(),
      code: (json['code'] ?? '') as String,
      name: (json['name'] ?? '') as String,
      description: (json['description'] ?? '') as String,
      isActive: (json['is_active'] as bool?) ?? true,
      roomCount: (json['room_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class Room {
  final int id;
  final int buildingId;
  final String buildingCode;
  final String buildingName;
  final String roomNumber;
  final String floor;
  final String roomType;
  final String roomTypeDisplay;
  final bool isActive;

  const Room({
    required this.id,
    required this.buildingId,
    required this.buildingCode,
    required this.buildingName,
    required this.roomNumber,
    required this.floor,
    required this.roomType,
    required this.roomTypeDisplay,
    required this.isActive,
  });

  String get displayLabel {
    final floorInfo = floor.isNotEmpty ? ' ($floor)' : '';
    return 'Room $roomNumber$floorInfo';
  }

  factory Room.fromJson(Map<String, dynamic> json) {
    return Room(
      id: (json['id'] as num).toInt(),
      buildingId: (json['building'] as num).toInt(),
      buildingCode: (json['building_code'] ?? '') as String,
      buildingName: (json['building_name'] ?? '') as String,
      roomNumber: (json['room_number'] ?? '') as String,
      floor: (json['floor'] ?? '') as String,
      roomType: (json['room_type'] ?? '') as String,
      roomTypeDisplay: (json['room_type_display'] ?? '') as String,
      isActive: (json['is_active'] as bool?) ?? true,
    );
  }
}

class MaintenanceCategory {
  final int id;
  final String name;
  final String description;
  final bool isActive;

  const MaintenanceCategory({
    required this.id,
    required this.name,
    required this.description,
    required this.isActive,
  });

  factory MaintenanceCategory.fromJson(Map<String, dynamic> json) {
    return MaintenanceCategory(
      id: (json['id'] as num).toInt(),
      name: (json['name'] ?? '') as String,
      description: (json['description'] ?? '') as String,
      isActive: (json['is_active'] as bool?) ?? true,
    );
  }
}
