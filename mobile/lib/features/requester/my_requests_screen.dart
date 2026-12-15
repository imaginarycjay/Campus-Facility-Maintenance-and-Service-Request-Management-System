import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../models/service_request.dart';
import '../../providers/auth_provider.dart';
import '../../providers/requests_provider.dart';
import '../../widgets/diortho_logo.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/ticket_detail_sections.dart';
import 'request_detail_screen.dart';
import 'request_form_screen.dart';

class MyRequestsScreen extends StatefulWidget {
  const MyRequestsScreen({super.key});

  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {
  final _searchCtrl = TextEditingController();

  static const _statusFilters = <(String, String)>[
    ('', 'All'),
    ('SUBMITTED', 'Submitted'),
    ('UNDER_REVIEW', 'Under Review'),
    ('ASSIGNED', 'Assigned'),
    ('IN_PROGRESS', 'In Progress'),
    ('COMPLETED', 'Completed'),
    ('CLOSED', 'Closed'),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openCreateForm() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const RequestFormScreen()),
    );
    if (created == true && mounted) {
      await context.read<RequestsProvider>().loadRequests();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequestsProvider>();
    final currentUserId = context.select<AuthProvider?, int?>((a) => a?.user?.id);
    final apiClient = context.read<RequestsProvider>().apiClient;
    final isCampusScope = provider.selectedScope == 'campus';

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DiorthoLogo(size: 20, showWordmark: false),
            SizedBox(width: 10),
            Text('Requests'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh, size: 21),
            onPressed: provider.isLoading ? null : provider.loadRequests,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateForm,
        icon: const Icon(Icons.add, size: 20),
        label: const Text('New Request'),
      ),
      body: Column(
        children: [
          Container(
            color: AppTheme.surface,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              children: [
                _ScopeSegmentedToggle(
                  selectedScope: provider.selectedScope,
                  onSelect: provider.setScope,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  onSubmitted: provider.setSearchQuery,
                  decoration: InputDecoration(
                    hintText: isCampusScope
                        ? 'Search campus tickets, rooms, or issues...'
                        : 'Search ticket #, title, or room...',
                    prefixIcon: const Icon(Icons.search, size: 19, color: AppTheme.inkMuted),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18, color: AppTheme.inkMuted),
                            onPressed: () {
                              _searchCtrl.clear();
                              provider.setSearchQuery('');
                              setState(() {});
                            },
                          )
                        : null,
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _statusFilters.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final (code, label) = _statusFilters[index];
                      final selected = provider.selectedStatusFilter == code;
                      return ChoiceChip(
                        label: Text(label),
                        selected: selected,
                        onSelected: (_) => provider.setStatusFilter(code),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _buildBody(
              provider: provider,
              apiClient: apiClient,
              currentUserId: currentUserId,
              isCampusScope: isCampusScope,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody({
    required RequestsProvider provider,
    required ApiClient apiClient,
    required int? currentUserId,
    required bool isCampusScope,
  }) {
    if (provider.isLoading && provider.requests.isEmpty) {
      return LoadingView(
        message: isCampusScope
            ? 'Loading campus requests...'
            : 'Loading your requests...',
      );
    }
    if (provider.errorMessage != null && provider.requests.isEmpty) {
      return ErrorStateView(
        message: provider.errorMessage!,
        isOffline: provider.isOffline,
        onRetry: provider.loadRequests,
      );
    }
    if (provider.requests.isEmpty) {
      final hasFilter =
          provider.selectedStatusFilter.isNotEmpty || provider.searchQuery.isNotEmpty;
      return RefreshIndicator(
        color: AppTheme.primary,
        onRefresh: provider.loadRequests,
        child: ListView(
          children: [
            const SizedBox(height: 84),
            EmptyStateView(
              icon: Icons.inbox_outlined,
              title: hasFilter
                  ? 'No Matching Requests'
                  : (isCampusScope
                      ? 'No Campus Requests Yet'
                      : 'No Service Requests Yet'),
              subtitle: hasFilter
                  ? 'Try clearing your search text or status filter.'
                  : (isCampusScope
                      ? 'Campus maintenance reports submitted by students and staff will appear here.'
                      : 'Tap "New Request" below to report a campus maintenance issue.'),
              actionLabel: hasFilter ? 'Clear Filters' : 'Submit First Request',
              onAction: hasFilter
                  ? () {
                      _searchCtrl.clear();
                      provider.setStatusFilter('');
                      provider.setSearchQuery('');
                    }
                  : _openCreateForm,
            ),
          ],
        ),
      );
    }

    final totalCount = provider.requests.length;
    final resolvedCount = provider.requests
        .where((r) => r.status == 'COMPLETED' || r.status == 'CLOSED')
        .length;
    final openCount = totalCount - resolvedCount;

    return RefreshIndicator(
      color: AppTheme.primary,
      onRefresh: provider.loadRequests,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 88),
        itemCount: provider.requests.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index == 0) {
            return KpiSummaryStrip(
              metrics: [
                KpiMetric(label: 'Total', count: totalCount),
                KpiMetric(
                  label: 'Open',
                  count: openCount,
                  valueColor: openCount > 0 ? AppTheme.primary : AppTheme.inkPrimary,
                ),
                KpiMetric(
                  label: 'Resolved',
                  count: resolvedCount,
                  valueColor: AppTheme.operationalInk,
                ),
              ],
            );
          }

          final item = provider.requests[index - 1];
          return _RequestCard(
            item: item,
            apiClient: apiClient,
            isOwnedByCurrentUser: item.isOwnedBy(currentUserId),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RequestDetailScreen(requestId: item.id),
                ),
              );
              if (mounted) {
                provider.loadRequests();
              }
            },
          );
        },
      ),
    );
  }
}

class _ScopeSegmentedToggle extends StatelessWidget {
  final String selectedScope;
  final ValueChanged<String> onSelect;

  const _ScopeSegmentedToggle({
    required this.selectedScope,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.surfaceSubtle,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentItem(
              label: 'Campus',
              selected: selectedScope == 'campus',
              onTap: () => onSelect('campus'),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SegmentItem(
              label: 'My Requests',
              selected: selectedScope == 'mine',
              onTap: () => onSelect('mine'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentItem extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppTheme.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: selected ? AppTheme.border : Colors.transparent,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? AppTheme.primary : AppTheme.inkSecondary,
          ),
        ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  final ServiceRequest item;
  final ApiClient apiClient;
  final bool isOwnedByCurrentUser;
  final VoidCallback onTap;

  const _RequestCard({
    required this.item,
    required this.apiClient,
    required this.isOwnedByCurrentUser,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('MMM d, y');
    final avatarUrl = item.requesterAvatarUrl != null
        ? apiClient.resolveMediaUrl(item.requesterAvatarUrl!)
        : null;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    item.ticketNumber,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.inkMuted,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const Spacer(),
                  PriorityBadge(
                    priority: item.priority,
                    label: item.priorityDisplay,
                  ),
                  const SizedBox(width: 6),
                  StatusBadge(
                    status: item.status,
                    label: item.statusDisplay,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                item.title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.inkPrimary,
                  letterSpacing: -0.15,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 5,
                children: [
                  TicketMetaItem(icon: Icons.location_on_outlined, text: item.roomLabel),
                  TicketMetaItem(icon: Icons.category_outlined, text: item.categoryName),
                  TicketMetaItem(
                    icon: Icons.schedule,
                    text: dateFmt.format(item.createdAt.toLocal()),
                  ),
                  if (item.attachmentCount > 0)
                    TicketMetaItem(
                      icon: Icons.photo_camera_outlined,
                      text:
                          '${item.attachmentCount} photo${item.attachmentCount == 1 ? '' : 's'}',
                    ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 9),
              Row(
                children: [
                  SmallUserAvatar(
                    initials: item.requesterInitials,
                    imageUrl: avatarUrl,
                    size: 20,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: RichText(
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.inkSecondary,
                        ),
                        children: [
                          const TextSpan(
                            text: 'by: ',
                            style: TextStyle(color: AppTheme.inkMuted),
                          ),
                          TextSpan(
                            text: item.requesterName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w500,
                              color: AppTheme.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (isOwnedByCurrentUser)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.primarySoft,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'You',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
