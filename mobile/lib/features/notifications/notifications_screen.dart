import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/requests_provider.dart';
import '../../widgets/state_views.dart';
import '../requester/request_detail_screen.dart';
import '../technician/technician_job_detail_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<NotificationsProvider>().loadNotifications();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationsProvider>();
    final dateFmt = DateFormat('MMM d, h:mm a');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (provider.unreadCount > 0)
            TextButton(
              onPressed: () => provider.markAllRead(),
              child: const Text('Mark All Read'),
            ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (provider.isLoading && provider.notifications.isEmpty) {
            return const LoadingView(message: 'Loading notifications...');
          }
          if (provider.errorMessage != null && provider.notifications.isEmpty) {
            return ErrorStateView(
              message: provider.errorMessage!,
              isOffline: provider.isOffline,
              onRetry: provider.loadNotifications,
            );
          }
          if (provider.notifications.isEmpty) {
            return RefreshIndicator(
              onRefresh: provider.loadNotifications,
              child: ListView(
                children: const [
                  SizedBox(height: 120),
                  EmptyStateView(
                    icon: Icons.notifications_none_rounded,
                    title: 'No Notifications',
                    subtitle: 'Updates on your maintenance tickets will appear here.',
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: provider.loadNotifications,
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: provider.notifications.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = provider.notifications[index];
                return Card(
                  color: item.isRead ? Colors.white : const Color(0xFFEFF6FF),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    leading: Icon(
                      item.isRead
                          ? Icons.notifications_none_rounded
                          : Icons.notifications_active_rounded,
                      color: item.isRead
                          ? const Color(0xFF64748B)
                          : const Color(0xFF1D4ED8),
                    ),
                    title: Text(
                      item.title,
                      style: TextStyle(
                        fontWeight: item.isRead ? FontWeight.w500 : FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 3),
                        Text(item.message, style: const TextStyle(fontSize: 13)),
                        const SizedBox(height: 4),
                        Text(
                          dateFmt.format(item.createdAt.toLocal()),
                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                    trailing: item.serviceRequestId != null
                        ? const Icon(Icons.chevron_right)
                        : null,
                    onTap: () async {
                      await provider.markRead(item.id);
                      if (!context.mounted) return;
                      if (item.serviceRequestId != null) {
                        final isTechnician =
                            context.read<AuthProvider>().user?.isTechnician ?? false;
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => isTechnician
                                ? TechnicianJobDetailScreen(
                                    requestId: item.serviceRequestId!,
                                  )
                                : RequestDetailScreen(
                                    requestId: item.serviceRequestId!,
                                  ),
                          ),
                        );
                        if (context.mounted) {
                          context.read<RequestsProvider>().loadRequests();
                        }
                      }
                    },
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
