import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/service_request.dart';
import '../../providers/requests_provider.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_badge.dart';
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Service Requests'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: provider.isLoading ? null : provider.loadRequests,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateForm,
        icon: const Icon(Icons.add),
        label: const Text('New Request'),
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
      return const LoadingView(message: 'Loading your requests...');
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
              icon: Icons.inbox_outlined,
              title: hasFilter ? 'No Matching Requests' : 'No Service Requests Yet',
              subtitle: hasFilter
                  ? 'Try clearing your search text or status filter.'
                  : 'Tap "New Request" below to report a campus maintenance issue.',
              actionLabel: hasFilter ? 'Clear Filters' : 'Submit First Request',
              onAction: hasFilter
                  ? () {
                      _searchCtrl.clear();
                      provider.reset();
                      provider.loadRequests();
                    }
                  : _openCreateForm,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: provider.loadRequests,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 88),
        itemCount: provider.requests.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final item = provider.requests[index];
          return _RequestCard(
            item: item,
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

class _RequestCard extends StatelessWidget {
  final ServiceRequest item;
  final VoidCallback onTap;

  const _RequestCard({required this.item, required this.onTap});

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
                  _MetaChip(icon: Icons.location_on_outlined, text: item.roomLabel),
                  _MetaChip(icon: Icons.category_outlined, text: item.categoryName),
                  _MetaChip(
                    icon: Icons.schedule,
                    text: dateFmt.format(item.createdAt.toLocal()),
                  ),
                  if (item.attachmentCount > 0)
                    _MetaChip(
                      icon: Icons.photo_camera_outlined,
                      text: '${item.attachmentCount} photo${item.attachmentCount == 1 ? '' : 's'}',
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

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String text;

  const _MetaChip({required this.icon, required this.text});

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
