import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../models/facility.dart';
import '../models/service_request.dart';

class RequestsProvider extends ChangeNotifier {
  final ApiClient apiClient;

  List<ServiceRequest> _requests = [];
  List<Building> _buildings = [];
  List<Room> _rooms = [];
  List<MaintenanceCategory> _categories = [];

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  bool _isOffline = false;
  String _selectedStatusFilter = '';
  String _searchQuery = '';
  String _selectedScope = 'campus';

  RequestsProvider({required this.apiClient});

  List<ServiceRequest> get requests => _requests;
  List<Building> get buildings => _buildings;
  List<Room> get rooms => _rooms;
  List<MaintenanceCategory> get categories => _categories;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  bool get isOffline => _isOffline;
  String get selectedStatusFilter => _selectedStatusFilter;
  String get searchQuery => _searchQuery;
  String get selectedScope => _selectedScope;

  void reset() {
    _requests = [];
    _errorMessage = null;
    _isOffline = false;
    _selectedStatusFilter = '';
    _searchQuery = '';
    _selectedScope = 'campus';
    notifyListeners();
  }

  void setScope(String scope) {
    if (_selectedScope == scope) return;
    _selectedScope = scope;
    notifyListeners();
    loadRequests();
  }

  void setStatusFilter(String status) {
    _selectedStatusFilter = status;
    loadRequests();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    loadRequests();
  }

  Future<void> loadRequests() async {
    _isLoading = true;
    _errorMessage = null;
    _isOffline = false;
    notifyListeners();

    try {
      _requests = await apiClient.fetchRequests(
        status: _selectedStatusFilter.isEmpty ? null : _selectedStatusFilter,
        search: _searchQuery.isEmpty ? null : _searchQuery,
        scope: _selectedScope,
      );
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _isOffline = e.isNetworkError;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadFacilities() async {
    final results = await Future.wait([
      apiClient.fetchBuildings(),
      apiClient.fetchCategories(),
    ]);
    _buildings = results[0] as List<Building>;
    _categories = results[1] as List<MaintenanceCategory>;
    notifyListeners();
  }

  Future<List<Room>> loadRoomsForBuilding(int buildingId) async {
    _rooms = await apiClient.fetchRooms(buildingId: buildingId);
    notifyListeners();
    return _rooms;
  }

  Future<ServiceRequest> loadRequestDetail(int id) async {
    return apiClient.fetchRequestDetail(id);
  }

  Future<ServiceRequest> submitRequest({
    required int roomId,
    required int categoryId,
    required String title,
    required String description,
    required String priority,
    File? beforePhoto,
    String photoCaption = '',
  }) async {
    _isSubmitting = true;
    notifyListeners();
    try {
      final created = await apiClient.createRequest(
        roomId: roomId,
        categoryId: categoryId,
        title: title,
        description: description,
        priority: priority,
      );
      if (beforePhoto != null) {
        await apiClient.uploadAttachment(
          created.id,
          file: beforePhoto,
          attachmentType: 'BEFORE',
          caption: photoCaption,
        );
      }
      final refreshed = await apiClient.fetchRequestDetail(created.id);
      await loadRequests();
      return refreshed;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<ServiceRequest> editRequest({
    required int requestId,
    required int roomId,
    required int categoryId,
    required String title,
    required String description,
    required String priority,
  }) async {
    _isSubmitting = true;
    notifyListeners();
    try {
      final updated = await apiClient.updateRequest(
        requestId,
        roomId: roomId,
        categoryId: categoryId,
        title: title,
        description: description,
        priority: priority,
      );
      await loadRequests();
      return updated;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> uploadBeforePhoto({
    required int requestId,
    required File file,
    String caption = '',
  }) async {
    await apiClient.uploadAttachment(
      requestId,
      file: file,
      attachmentType: 'BEFORE',
      caption: caption,
    );
    await loadRequests();
  }

  Future<ServiceRequest> acknowledgeResolution({
    required int requestId,
    String remarks = '',
  }) async {
    _isSubmitting = true;
    notifyListeners();
    try {
      final updated = await apiClient.transitionRequest(
        requestId,
        toStatus: 'CLOSED',
        remarks: remarks,
      );
      await loadRequests();
      return updated;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<ServiceRequest> startWork({
    required int requestId,
    String remarks = '',
  }) async {
    _isSubmitting = true;
    notifyListeners();
    try {
      final updated = await apiClient.transitionRequest(
        requestId,
        toStatus: 'IN_PROGRESS',
        remarks: remarks,
      );
      await loadRequests();
      return updated;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> uploadAfterPhoto({
    required int requestId,
    required File file,
    String caption = '',
  }) async {
    await apiClient.uploadAttachment(
      requestId,
      file: file,
      attachmentType: 'AFTER',
      caption: caption,
    );
    await loadRequests();
  }

  Future<ServiceRequest> completeJob({
    required int requestId,
    required String workNotes,
    String remarks = '',
    File? afterPhoto,
    String photoCaption = '',
  }) async {
    _isSubmitting = true;
    notifyListeners();
    try {
      // Upload AFTER photo while IN_PROGRESS so an upload error never leaves
      // the ticket prematurely marked COMPLETED, and so requesters/admins see
      // the completion photo immediately upon receiving the Completed alert.
      if (afterPhoto != null) {
        await apiClient.uploadAttachment(
          requestId,
          file: afterPhoto,
          attachmentType: 'AFTER',
          caption: photoCaption,
        );
      }
      await apiClient.transitionRequest(
        requestId,
        toStatus: 'COMPLETED',
        remarks: remarks,
        workNotes: workNotes,
      );
      final refreshed = await apiClient.fetchRequestDetail(requestId);
      await loadRequests();
      return refreshed;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }
}
