import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../models/service_request.dart';
import '../../providers/requests_provider.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_badge.dart';
import 'complete_job_screen.dart';

class TechnicianJobDetailScreen extends StatefulWidget {
  final int requestId;

  const TechnicianJobDetailScreen({super.key, required this.requestId});

  @override
  State<TechnicianJobDetailScreen> createState() =>
      _TechnicianJobDetailScreenState();
}

class _TechnicianJobDetailScreenState extends State<TechnicianJobDetailScreen> {
  ServiceRequest? _request;
  bool _loading = true;
  bool _busyAction = false;
  String? _error;
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDetail());
  }

  Future<void> _loadDetail() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await context
          .read<RequestsProvider>()
          .loadRequestDetail(widget.requestId);
      if (mounted) {
        setState(() {
          _request = detail;
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _startWork() async {
    final remarksCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Start Maintenance Work'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Mark this job as In Progress? The requester will be notified that work has started.',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: remarksCtrl,
              decoration: const InputDecoration(
                labelText: 'Remarks (optional)',
                hintText: 'e.g., Inspecting unit on-site',
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Start Work'),
          ),
        ],
      ),
    );

    final remarks = remarksCtrl.text.trim();
    remarksCtrl.dispose();
    if (confirmed != true || !mounted) return;

    setState(() => _busyAction = true);
    try {
      await context.read<RequestsProvider>().startWork(
            requestId: widget.requestId,
            remarks: remarks,
          );
      await _loadDetail();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Job marked as In Progress.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _openCompleteJobForm(ServiceRequest sr) async {
    final completed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => CompleteJobScreen(request: sr)),
    );
    if (completed == true && mounted) {
      await _loadDetail();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Job marked as Completed.')),
        );
      }
    }
  }

  Future<void> _addAfterPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take Completion Photo'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;

    setState(() => _busyAction = true);
    try {
      await context.read<RequestsProvider>().uploadAfterPhoto(
            requestId: widget.requestId,
            file: File(picked.path),
          );
      await _loadDetail();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('After photo uploaded.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  void _openPhotoViewer(String fullUrl, String title) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              title: Text(title, style: const TextStyle(fontSize: 15)),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
            InteractiveViewer(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 460),
                child: Image.network(
                  fullUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('Unable to load image'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sr = _request;
    final apiClient = context.read<ApiClient>();
    final dateFmt = DateFormat('MMM d, y • h:mm a');

    return Scaffold(
      appBar: AppBar(
        title: Text(sr?.ticketNumber ?? 'Job Details'),
      ),
      body: Builder(
        builder: (context) {
          if (_loading) {
            return const LoadingView(message: 'Loading job details...');
          }
          if (_error != null || sr == null) {
            return ErrorStateView(
              message: _error ?? 'Job not found.',
              onRetry: _loadDetail,
            );
          }

          final beforePhotos = sr.attachments.where((a) => a.isBefore).toList();
          final afterPhotos = sr.attachments.where((a) => a.isAfter).toList();

          return RefreshIndicator(
            onRefresh: _loadDetail,
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                // Summary Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            StatusBadge(status: sr.status, label: sr.statusDisplay),
                            const SizedBox(width: 8),
                            PriorityBadge(priority: sr.priority, label: sr.priorityDisplay),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          sr.title,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        Text(sr.description, style: const TextStyle(fontSize: 14, height: 1.4)),
                        const Divider(height: 24),
                        _DetailRow(
                          label: 'Building',
                          value: '${sr.buildingCode} — ${sr.buildingName}',
                        ),
                        _DetailRow(label: 'Room', value: sr.roomLabel),
                        _DetailRow(label: 'Category', value: sr.categoryName),
                        _DetailRow(label: 'Requester', value: sr.requesterName),
                        _DetailRow(
                          label: 'Submitted',
                          value: dateFmt.format(sr.createdAt.toLocal()),
                        ),
                        if (sr.assignedAt != null)
                          _DetailRow(
                            label: 'Assigned',
                            value: dateFmt.format(sr.assignedAt!.toLocal()),
                          ),
                        if (sr.completedAt != null)
                          _DetailRow(
                            label: 'Completed',
                            value: dateFmt.format(sr.completedAt!.toLocal()),
                          ),
                        if (sr.turnaroundHours != null)
                          _DetailRow(
                            label: 'Turnaround',
                            value: '${sr.turnaroundHours} hours',
                          ),
                      ],
                    ),
                  ),
                ),

                // Primary Technician Workflow Actions
                if (sr.canTechnicianStartWork) ...[
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _busyAction ? null : _startWork,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(_busyAction ? 'Updating...' : 'Start Work'),
                  ),
                ],
                if (sr.canTechnicianComplete) ...[
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _busyAction ? null : () => _openCompleteJobForm(sr),
                    icon: const Icon(Icons.task_alt),
                    label: const Text('Mark Completed'),
                  ),
                ],

                if (sr.workNotes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Work Notes',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(height: 6),
                          Text(sr.workNotes, style: const TextStyle(fontSize: 14, height: 1.4)),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 12),
                // Photographic Evidence
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Photographic Evidence',
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                              ),
                            ),
                            if (sr.canTechnicianAddAfterPhoto)
                              TextButton.icon(
                                onPressed: _busyAction ? null : _addAfterPhoto,
                                icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                                label: const Text('Add After Photo'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _PhotoGroup(
                          title: 'Before Maintenance (${beforePhotos.length})',
                          photos: beforePhotos,
                          apiClient: apiClient,
                          onTap: _openPhotoViewer,
                        ),
                        const SizedBox(height: 12),
                        _PhotoGroup(
                          title: 'After Maintenance (${afterPhotos.length})',
                          photos: afterPhotos,
                          apiClient: apiClient,
                          onTap: _openPhotoViewer,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),
                // Status History
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Status History',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                        const SizedBox(height: 12),
                        ...sr.statusHistory.map(
                          (entry) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 5),
                                  child: Icon(Icons.circle, size: 9, color: Color(0xFF1D4ED8)),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        entry.fromStatus.isEmpty
                                            ? entry.toStatusDisplay
                                            : '${entry.fromStatusDisplay} → ${entry.toStatusDisplay}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        '${entry.changedByName} • ${dateFmt.format(entry.changedAt.toLocal())}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                      if (entry.remarks.isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 2),
                                          child: Text(
                                            entry.remarks,
                                            style: const TextStyle(fontSize: 13),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoGroup extends StatelessWidget {
  final String title;
  final List<RequestAttachment> photos;
  final ApiClient apiClient;
  final void Function(String url, String caption) onTap;

  const _PhotoGroup({
    required this.title,
    required this.photos,
    required this.apiClient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 6),
        if (photos.isEmpty)
          const Text(
            'None attached.',
            style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
          )
        else
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final photo = photos[i];
                final url = apiClient.resolveMediaUrl(photo.imageUrl);
                final label = photo.caption.isEmpty
                    ? (photo.isBefore ? 'Before Photo' : 'After Photo')
                    : photo.caption;
                return GestureDetector(
                  onTap: () => onTap(url, label),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      url,
                      width: 92,
                      height: 92,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 92,
                        height: 92,
                        color: const Color(0xFFE2E8F0),
                        child: const Icon(Icons.broken_image_outlined),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
