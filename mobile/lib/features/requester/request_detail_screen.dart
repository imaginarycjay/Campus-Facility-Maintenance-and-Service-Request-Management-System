import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../models/service_request.dart';
import '../../providers/auth_provider.dart';
import '../../providers/requests_provider.dart';
import '../../widgets/state_views.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/ticket_detail_sections.dart';
import 'request_form_screen.dart';

class RequestDetailScreen extends StatefulWidget {
  final int requestId;

  const RequestDetailScreen({super.key, required this.requestId});

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends State<RequestDetailScreen> {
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

  Future<void> _addBeforePhoto() async {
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
                title: const Text('Take Photo with Camera'),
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
      await context.read<RequestsProvider>().uploadBeforePhoto(
            requestId: widget.requestId,
            file: File(picked.path),
          );
      await _loadDetail();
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

  Future<void> _acknowledgeResolution() async {
    final remarksCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Acknowledge Resolution',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Confirm that this maintenance issue has been resolved and close the request?',
              style: TextStyle(fontSize: 13.5, color: AppTheme.inkSecondary, height: 1.45),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: remarksCtrl,
              decoration: const InputDecoration(
                hintText: 'Feedback / remarks (optional)',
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
            child: const Text('Confirm & Close'),
          ),
        ],
      ),
    );

    final remarks = remarksCtrl.text.trim();
    remarksCtrl.dispose();
    if (confirmed != true || !mounted) return;

    setState(() => _busyAction = true);
    try {
      await context.read<RequestsProvider>().acknowledgeResolution(
            requestId: widget.requestId,
            remarks: remarks,
          );
      await _loadDetail();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request acknowledged and closed.')),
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
    final currentUserId = context.select<AuthProvider?, int?>((a) => a?.user?.id);
    final isOwner = sr != null && sr.isOwnedBy(currentUserId);
    final dateFmt = DateFormat('MMM d, y · h:mm a');

    return Scaffold(
      appBar: AppBar(
        title: Text(sr?.ticketNumber ?? 'Request Details'),
        actions: [
          if (sr != null && isOwner && sr.canRequesterEdit)
            IconButton(
              tooltip: 'Edit Pending Request',
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: () async {
                final edited = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => RequestFormScreen(existingRequest: sr),
                  ),
                );
                if (edited == true) {
                  await _loadDetail();
                }
              },
            ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (_loading) {
            return const LoadingView(message: 'Loading ticket details...');
          }
          if (_error != null || sr == null) {
            return ErrorStateView(
              message: _error ?? 'Request not found.',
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
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const SizedBox(
                                width: 96,
                                child: Text(
                                  'Reported by',
                                  style: TextStyle(
                                    color: AppTheme.inkMuted,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              SmallUserAvatar(
                                initials: sr.requesterInitials,
                                imageUrl: sr.requesterAvatarUrl != null
                                    ? apiClient.resolveMediaUrl(sr.requesterAvatarUrl!)
                                    : null,
                                size: 22,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isOwner
                                      ? '${sr.requesterName} (You)'
                                      : sr.requesterName,
                                  style: const TextStyle(
                                    color: AppTheme.inkPrimary,
                                    fontWeight: FontWeight.w500,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        DetailMetadataRow(
                          label: 'Building',
                          value: '${sr.buildingCode} — ${sr.buildingName}',
                        ),
                        DetailMetadataRow(label: 'Room', value: sr.roomLabel),
                        DetailMetadataRow(label: 'Category', value: sr.categoryName),
                        DetailMetadataRow(
                          label: 'Technician',
                          value: sr.assignedTechnicianName ?? 'Not yet assigned',
                        ),
                        DetailMetadataRow(
                          label: 'Submitted',
                          value: dateFmt.format(sr.createdAt.toLocal()),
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

                if (sr.workNotes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Technician Work Notes',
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

                if (!isOwner) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.visibility_outlined,
                          size: 16,
                          color: AppTheme.inkMuted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Reported by ${sr.requesterName} · View-only mode',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.inkSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                if (isOwner && sr.canRequesterAcknowledge) ...[
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _busyAction ? null : _acknowledgeResolution,
                    icon: const Icon(Icons.check_circle_outline, size: 19),
                    label: Text(_busyAction ? 'Submitting...' : 'Acknowledge Resolution'),
                  ),
                ],

                const SizedBox(height: 12),
                PhotoEvidenceCard(
                  beforePhotos: beforePhotos,
                  afterPhotos: afterPhotos,
                  apiClient: apiClient,
                  onPhotoTap: (url, title) => showTicketPhotoDialog(context, url, title),
                  trailingAction: (isOwner && sr.canRequesterAddBeforePhoto)
                      ? TextButton.icon(
                          onPressed: _busyAction ? null : _addBeforePhoto,
                          icon: const Icon(Icons.add_a_photo_outlined, size: 17),
                          label: const Text('Add Photo'),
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
