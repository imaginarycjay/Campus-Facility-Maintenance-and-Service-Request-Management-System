import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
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
    final hasUnread = provider.unreadCount > 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (provider.notifications.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: TextButton(
                onPressed: hasUnread ? () => provider.markAllRead() : null,
                child: const Text('Mark All Read'),
              ),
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
              color: AppTheme.primary,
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
            color: AppTheme.primary,
            onRefresh: provider.loadNotifications,
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: provider.notifications.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final item = provider.notifications[index];
                      return InkWell(
                        onTap: () async {
                          await provider.markRead(item.id);
                          if (!context.mounted) return;
                          if (item.serviceRequestId != null) {
                            final isTechnician =
                                context.read<AuthProvider>().user?.isTechnician ??
                                    false;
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
                        child: Container(
                          color: item.isRead
                              ? AppTheme.surface
                              : AppTheme.primarySoft,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 5),
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: item.isRead
                                        ? AppTheme.border
                                        : AppTheme.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: TextStyle(
                                        fontWeight: item.isRead
                                            ? FontWeight.w500
                                            : FontWeight.w600,
                                        fontSize: 13.5,
                                        color: AppTheme.inkPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.message,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppTheme.inkSecondary,
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      dateFmt.format(item.createdAt.toLocal()),
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppTheme.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (item.serviceRequestId != null)
                                const Padding(
                                  padding: EdgeInsets.only(left: 8, top: 2),
                                  child: Icon(
                                    Icons.chevron_right,
                                    size: 19,
                                    color: AppTheme.inkMuted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
