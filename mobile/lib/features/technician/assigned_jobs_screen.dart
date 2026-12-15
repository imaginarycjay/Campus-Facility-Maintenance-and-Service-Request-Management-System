import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/service_request.dart';
import '../../providers/requests_provider.dart';
import '../../widgets/diortho_logo.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/ticket_detail_sections.dart';
import 'technician_job_detail_screen.dart';

class AssignedJobsScreen extends StatefulWidget {
  const AssignedJobsScreen({super.key});

  @override
  State<AssignedJobsScreen> createState() => _AssignedJobsScreenState();
}

class _AssignedJobsScreenState extends State<AssignedJobsScreen> {
  final _searchCtrl = TextEditingController();

  static const _statusFilters = <(String, String)>[
    ('', 'All'),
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequestsProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DiorthoLogo(size: 20, showWordmark: false),
            SizedBox(width: 10),
            Text('Assigned Jobs'),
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
      body: Column(
        children: [
          Container(
            color: AppTheme.surface,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  onSubmitted: provider.setSearchQuery,
                  decoration: InputDecoration(
                    hintText: 'Search ticket #, title, or room...',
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
            child: _buildBody(provider),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(RequestsProvider provider) {
    if (provider.isLoading && provider.requests.isEmpty) {
      return const LoadingView(message: 'Loading assigned jobs...');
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
            const SizedBox(height: 90),
            EmptyStateView(
              icon: Icons.assignment_outlined,
              title: hasFilter ? 'No Matching Jobs' : 'No Assigned Jobs Yet',
              subtitle: hasFilter
                  ? 'Try clearing your search text or status filter.'
                  : 'Maintenance jobs assigned to you by an administrator will appear here.',
              actionLabel: hasFilter ? 'Clear Filters' : 'Refresh',
              onAction: hasFilter
                  ? () {
                      _searchCtrl.clear();
                      provider.reset();
                      provider.loadRequests();
                    }
                  : provider.loadRequests,
            ),
          ],
        ),
      );
    }

    final assignedCount =
        provider.requests.where((r) => r.status == 'ASSIGNED').length;
    final inProgressCount =
        provider.requests.where((r) => r.status == 'IN_PROGRESS').length;
    final doneCount = provider.requests
        .where((r) => r.status == 'COMPLETED' || r.status == 'CLOSED')
        .length;

    return RefreshIndicator(
      color: AppTheme.primary,
      onRefresh: provider.loadRequests,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        itemCount: provider.requests.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index == 0) {
            return KpiSummaryStrip(
              metrics: [
                KpiMetric(
                  label: 'Assigned',
                  count: assignedCount,
                  valueColor: assignedCount > 0 ? AppTheme.primary : AppTheme.inkPrimary,
                ),
                KpiMetric(
                  label: 'In Progress',
                  count: inProgressCount,
                  valueColor: inProgressCount > 0 ? AppTheme.warningInk : AppTheme.inkPrimary,
                ),
                KpiMetric(
                  label: 'Done',
                  count: doneCount,
                  valueColor: AppTheme.operationalInk,
                ),
              ],
            );
          }

          final item = provider.requests[index - 1];
          return _AssignedJobCard(
            item: item,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => TechnicianJobDetailScreen(requestId: item.id),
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

class _AssignedJobCard extends StatelessWidget {
  final ServiceRequest item;
  final VoidCallback onTap;

  const _AssignedJobCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('MMM d, y');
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
                  TicketMetaItem(icon: Icons.person_outline, text: item.requesterName),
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
            ],
          ),
        ),
      ),
    );
  }
}
