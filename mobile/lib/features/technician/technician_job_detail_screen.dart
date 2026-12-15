import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../models/service_request.dart';
import '../../providers/requests_provider.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/ticket_detail_sections.dart';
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
        title: const Text(
          'Start Maintenance Work',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Mark this job as In Progress? The requester will be notified that work has started.',
              style: TextStyle(fontSize: 13.5, color: AppTheme.inkSecondary, height: 1.45),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: remarksCtrl,
              decoration: const InputDecoration(
                hintText: 'Optional remark (e.g., Inspecting unit on-site)',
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
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined, color: AppTheme.inkPrimary),
                title: const Text('Take Completion Photo'),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: AppTheme.inkPrimary),
                title: const Text('Choose from Gallery'),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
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

  @override
  Widget build(BuildContext context) {
    final sr = _request;
    final apiClient = context.read<ApiClient>();
    final dateFmt = DateFormat('MMM d, y · h:mm a');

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
            color: AppTheme.primary,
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
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.25,
                            color: AppTheme.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          sr.description,
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 1.5,
                            color: AppTheme.inkSecondary,
                          ),
                        ),
                        const Divider(height: 24),
                        DetailMetadataRow(
                          label: 'Building',
                          value: '${sr.buildingCode} — ${sr.buildingName}',
                        ),
                        DetailMetadataRow(label: 'Room', value: sr.roomLabel),
                        DetailMetadataRow(label: 'Category', value: sr.categoryName),
                        DetailMetadataRow(label: 'Requester', value: sr.requesterName),
                        DetailMetadataRow(
                          label: 'Submitted',
                          value: dateFmt.format(sr.createdAt.toLocal()),
                        ),
                        if (sr.assignedAt != null)
                          DetailMetadataRow(
                            label: 'Assigned',
                            value: dateFmt.format(sr.assignedAt!.toLocal()),
                          ),
                        if (sr.completedAt != null)
                          DetailMetadataRow(
                            label: 'Completed',
                            value: dateFmt.format(sr.completedAt!.toLocal()),
                          ),
                        if (sr.turnaroundHours != null)
                          DetailMetadataRow(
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
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: Text(_busyAction ? 'Updating...' : 'Start Work'),
                  ),
                ],
                if (sr.canTechnicianComplete) ...[
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _busyAction ? null : () => _openCompleteJobForm(sr),
                    icon: const Icon(Icons.task_alt, size: 19),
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
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                              color: AppTheme.inkPrimary,
                              letterSpacing: -0.15,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            sr.workNotes,
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.5,
                              color: AppTheme.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 12),
                PhotoEvidenceCard(
                  beforePhotos: beforePhotos,
                  afterPhotos: afterPhotos,
                  apiClient: apiClient,
                  onPhotoTap: (url, title) => showTicketPhotoDialog(context, url, title),
                  trailingAction: sr.canTechnicianAddAfterPhoto
                      ? TextButton.icon(
                          onPressed: _busyAction ? null : _addAfterPhoto,
                          icon: const Icon(Icons.add_a_photo_outlined, size: 17),
                          label: const Text('Add After Photo'),
                        )
                      : null,
                ),

                const SizedBox(height: 12),
                StatusTimelineCard(
                  entries: sr.statusHistory,
                  dateFormat: dateFmt,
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
