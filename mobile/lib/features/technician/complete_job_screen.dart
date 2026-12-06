import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/api_exception.dart';
import '../../models/service_request.dart';
import '../../providers/requests_provider.dart';

class CompleteJobScreen extends StatefulWidget {
  final ServiceRequest request;

  const CompleteJobScreen({super.key, required this.request});

  @override
  State<CompleteJobScreen> createState() => _CompleteJobScreenState();
}

class _CompleteJobScreenState extends State<CompleteJobScreen> {
  final _formKey = GlobalKey<FormState>();
  final _workNotesCtrl = TextEditingController();
  final _remarksCtrl = TextEditingController();
  final _captionCtrl = TextEditingController();
  final _picker = ImagePicker();

  File? _afterPhoto;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    if (widget.request.workNotes.isNotEmpty) {
      _workNotesCtrl.text = widget.request.workNotes;
    }
  }

  @override
  void dispose() {
    _workNotesCtrl.dispose();
    _remarksCtrl.dispose();
    _captionCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked != null && mounted) {
      setState(() => _afterPhoto = File(picked.path));
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitError = null);
    final provider = context.read<RequestsProvider>();

    try {
      await provider.completeJob(
        requestId: widget.request.id,
        workNotes: _workNotesCtrl.text.trim(),
        remarks: _remarksCtrl.text.trim(),
        afterPhoto: _afterPhoto,
        photoCaption: _captionCtrl.text.trim(),
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _submitError = e.message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSubmitting = context.watch<RequestsProvider>().isSubmitting;

    return Scaffold(
      appBar: AppBar(
        title: Text('Complete ${widget.request.ticketNumber}'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: const Color(0xFFF8FAFC),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.request.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.request.buildingCode} — ${widget.request.roomLabel} • ${widget.request.categoryName}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_submitError != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFCA5A5)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Color(0xFF991B1B), size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _submitError!,
                        style: const TextStyle(
                          color: Color(0xFF991B1B),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            TextFormField(
              controller: _workNotesCtrl,
              decoration: const InputDecoration(
                labelText: 'Work Completed Notes *',
                hintText: 'Describe the repair performed, parts replaced, and verification...',
                alignLabelWithHint: true,
              ),
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Work notes are required before marking completed';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _remarksCtrl,
              decoration: const InputDecoration(
                labelText: 'Status History Remark (optional)',
                hintText: 'e.g., Tested unit for 15 minutes — operating normally.',
              ),
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 18),
            const Text(
              'Completion ("After") Photo',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 4),
            const Text(
              'Attach photographic evidence of the completed repair (recommended).',
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isSubmitting ? null : () => _pickPhoto(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Camera'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isSubmitting ? null : () => _pickPhoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Gallery'),
                  ),
                ),
              ],
            ),
            if (_afterPhoto != null) ...[
              const SizedBox(height: 12),
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.file(
                      _afterPhoto!,
                      width: double.infinity,
                      height: 200,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton.filled(
                      tooltip: 'Remove photo',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: isSubmitting
                          ? null
                          : () => setState(() => _afterPhoto = null),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _captionCtrl,
                decoration: const InputDecoration(
                  labelText: 'Photo Caption (optional)',
                  hintText: 'e.g., Replaced breaker and verified voltage',
                ),
                textCapitalization: TextCapitalization.sentences,
              ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: isSubmitting ? null : _submit,
              icon: isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.task_alt),
              label: Text(isSubmitting ? 'Submitting...' : 'Submit Completion'),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
