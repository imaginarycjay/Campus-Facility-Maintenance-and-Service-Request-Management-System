import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../models/app_notification.dart';

class NotificationsProvider extends ChangeNotifier {
  final ApiClient apiClient;

  List<AppNotification> _notifications = [];
  bool _isLoading = false;
  String? _errorMessage;
  bool _isOffline = false;

  NotificationsProvider({required this.apiClient});

  List<AppNotification> get notifications => _notifications;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isOffline => _isOffline;
  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  void reset() {
    _notifications = [];
    _errorMessage = null;
    _isOffline = false;
    notifyListeners();
  }

  Future<void> loadNotifications() async {
    _isLoading = true;
    _errorMessage = null;
    _isOffline = false;
    notifyListeners();

    try {
      _notifications = await apiClient.fetchNotifications();
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _isOffline = e.isNetworkError;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> markRead(int id) async {
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx != -1 && _notifications[idx].isRead) return;

    await apiClient.markNotificationRead(id);
    if (idx != -1) {
      _notifications[idx] = _notifications[idx].copyWith(isRead: true);
      notifyListeners();
    }
  }

  Future<void> markAllRead() async {
    await apiClient.markAllNotificationsRead();
    _notifications = _notifications.map((n) => n.copyWith(isRead: true)).toList();
    notifyListeners();
  }
}
