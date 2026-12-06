import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/service_request.dart';
import '../../providers/requests_provider.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_badge.dart';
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
        title: const Text('Assigned Jobs'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: provider.isLoading ? null : provider.loadRequests,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  onSubmitted: provider.setSearchQuery,
                  decoration: InputDecoration(
                    hintText: 'Search ticket #, title, or room...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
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
                        label: Text(label, style: const TextStyle(fontSize: 12)),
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
        onRefresh: provider.loadRequests,
        child: ListView(
          children: [
            const SizedBox(height: 90),
            EmptyStateView(
              icon: Icons.build_circle_outlined,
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

    return RefreshIndicator(
      onRefresh: provider.loadRequests,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        itemCount: provider.requests.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final item = provider.requests[index];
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
        borderRadius: BorderRadius.circular(12),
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
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF475569),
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
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  _JobMetaChip(icon: Icons.location_on_outlined, text: item.roomLabel),
                  _JobMetaChip(icon: Icons.category_outlined, text: item.categoryName),
                  _JobMetaChip(icon: Icons.person_outline, text: item.requesterName),
                  _JobMetaChip(
                    icon: Icons.schedule,
                    text: dateFmt.format(item.createdAt.toLocal()),
                  ),
                  if (item.attachmentCount > 0)
                    _JobMetaChip(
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

class _JobMetaChip extends StatelessWidget {
  final IconData icon;
  final String text;

  const _JobMetaChip({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF64748B)),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
        ),
      ],
    );
  }
}
