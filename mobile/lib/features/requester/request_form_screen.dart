import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../models/facility.dart';
import '../../models/service_request.dart';
import '../../providers/requests_provider.dart';
import '../../widgets/state_views.dart';
import '../auth/auth_widgets.dart';

class RequestFormScreen extends StatefulWidget {
  final ServiceRequest? existingRequest;

  const RequestFormScreen({super.key, this.existingRequest});

  bool get isEditing => existingRequest != null;

  @override
  State<RequestFormScreen> createState() => _RequestFormScreenState();
}

class _RequestFormScreenState extends State<RequestFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _captionCtrl = TextEditingController();
  final _picker = ImagePicker();

  int? _selectedBuildingId;
  int? _selectedRoomId;
  int? _selectedCategoryId;
  String _selectedPriority = 'MEDIUM';
  File? _beforePhoto;

  bool _loadingMeta = true;
  bool _loadingRooms = false;
  String? _loadError;
  String? _submitError;
  List<Room> _rooms = [];

  static const _priorities = <(String, String)>[
    ('LOW', 'Low'),
    ('MEDIUM', 'Medium'),
    ('HIGH', 'High'),
    ('URGENT', 'Urgent'),
  ];

  @override
  void initState() {
    super.initState();
    final existing = widget.existingRequest;
    if (existing != null) {
      _titleCtrl.text = existing.title;
      _descCtrl.text = existing.description;
      _selectedPriority = existing.priority;
      _selectedCategoryId = existing.categoryId;
      _selectedRoomId = existing.roomId;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _initFacilities());
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _captionCtrl.dispose();
    super.dispose();
  }

  Future<void> _initFacilities() async {
    setState(() {
      _loadingMeta = true;
      _loadError = null;
    });
    try {
      final provider = context.read<RequestsProvider>();
      await provider.loadFacilities();

      final existing = widget.existingRequest;
      if (existing != null) {
        final matched = provider.buildings.where(
          (b) => b.code == existing.buildingCode,
        );
        if (matched.isNotEmpty) {
          _selectedBuildingId = matched.first.id;
          _rooms = await provider.loadRoomsForBuilding(_selectedBuildingId!);
        }
      } else if (provider.buildings.isNotEmpty) {
        _selectedBuildingId = provider.buildings.first.id;
        _rooms = await provider.loadRoomsForBuilding(_selectedBuildingId!);
        if (_rooms.isNotEmpty) {
          _selectedRoomId = _rooms.first.id;
        }
      }

      if (_selectedCategoryId == null && provider.categories.isNotEmpty) {
        _selectedCategoryId = provider.categories.first.id;
      }

      if (mounted) {
        setState(() => _loadingMeta = false);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loadingMeta = false;
          _loadError = e.message;
        });
      }
    }
  }

  Future<void> _onBuildingChanged(int? buildingId) async {
    if (buildingId == null) return;
    setState(() {
      _selectedBuildingId = buildingId;
      _selectedRoomId = null;
      _rooms = [];
      _loadingRooms = true;
    });
    try {
      final fetched =
          await context.read<RequestsProvider>().loadRoomsForBuilding(buildingId);
      if (mounted) {
        setState(() {
          _rooms = fetched;
          _selectedRoomId = fetched.isNotEmpty ? fetched.first.id : null;
          _loadingRooms = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loadingRooms = false;
          _submitError = e.message;
        });
      }
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked != null && mounted) {
      setState(() => _beforePhoto = File(picked.path));
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedRoomId == null || _selectedCategoryId == null) {
      setState(() => _submitError = 'Please select a building, room, and category.');
      return;
    }

    setState(() => _submitError = null);
    final provider = context.read<RequestsProvider>();

    try {
      if (widget.isEditing) {
        await provider.editRequest(
          requestId: widget.existingRequest!.id,
          roomId: _selectedRoomId!,
          categoryId: _selectedCategoryId!,
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          priority: _selectedPriority,
        );
      } else {
        await provider.submitRequest(
          roomId: _selectedRoomId!,
          categoryId: _selectedCategoryId!,
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          priority: _selectedPriority,
          beforePhoto: _beforePhoto,
          photoCaption: _captionCtrl.text.trim(),
        );
      }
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
    final provider = context.watch<RequestsProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Request' : 'New Maintenance Request'),
      ),
      body: Builder(
        builder: (context) {
          if (_loadingMeta) {
            return const LoadingView(message: 'Loading buildings & categories...');
          }
          if (_loadError != null) {
            return ErrorStateView(
              message: _loadError!,
              onRetry: _initFacilities,
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_submitError != null) ...[
                    AuthAlertBanner(message: _submitError!),
                    const SizedBox(height: 12),
                  ],

                  // Section 1: Location
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Location',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.inkPrimary,
                              letterSpacing: -0.15,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const AuthFieldLabel('Building *'),
                          DropdownButtonFormField<int>(
                            initialValue: _selectedBuildingId,
                            items: provider.buildings
                                .map(
                                  (b) => DropdownMenuItem<int>(
                                    value: b.id,
                                    child: Text(
                                      b.displayLabel,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: _onBuildingChanged,
                            validator: (v) => v == null ? 'Select a building' : null,
                          ),
                          const SizedBox(height: 12),
                          AuthFieldLabel(
                            _loadingRooms ? 'Loading rooms...' : 'Room / Area *',
                          ),
                          DropdownButtonFormField<int>(
                            key: ValueKey('room-for-$_selectedBuildingId-${_rooms.length}'),
                            initialValue: _selectedRoomId,
                            items: _rooms
                                .map(
                                  (r) => DropdownMenuItem<int>(
                                    value: r.id,
                                    child: Text(
                                      r.displayLabel,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: _loadingRooms
                                ? null
                                : (v) => setState(() => _selectedRoomId = v),
                            validator: (v) => v == null ? 'Select a room' : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Section 2: Issue Details
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Issue Details',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.inkPrimary,
                              letterSpacing: -0.15,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const AuthFieldLabel('Maintenance Category *'),
                          DropdownButtonFormField<int>(
                            initialValue: _selectedCategoryId,
                            items: provider.categories
                                .map(
                                  (c) => DropdownMenuItem<int>(
                                    value: c.id,
                                    child: Text(c.name),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) => setState(() => _selectedCategoryId = v),
                            validator: (v) => v == null ? 'Select a category' : null,
                          ),
                          const SizedBox(height: 12),
                          const AuthFieldLabel('Priority'),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedPriority,
                            items: _priorities
                                .map(
                                  (p) => DropdownMenuItem<String>(
                                    value: p.$1,
                                    child: Text(p.$2),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _selectedPriority = v);
                            },
                          ),
                          const SizedBox(height: 12),
                          const AuthFieldLabel('Issue Title *'),
                          TextFormField(
                            controller: _titleCtrl,
                            decoration: const InputDecoration(
                              hintText: 'e.g., Broken projector HDMI port',
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Enter a short title'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          const AuthFieldLabel('Description *'),
                          TextFormField(
                            controller: _descCtrl,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              hintText:
                                  'Describe the exact concern and location inside the room...',
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Describe the issue'
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Section 3: Before Photo
                  if (!widget.isEditing) ...[
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Before Photo (Optional)',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                                color: AppTheme.inkPrimary,
                                letterSpacing: -0.15,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Attach a photo showing the reported issue for faster triage.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (_beforePhoto != null) ...[
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppTheme.border),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Image.file(
                                  _beforePhoto!,
                                  height: 184,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(height: 12),
                              const AuthFieldLabel('Photo Caption (optional)'),
                              TextField(
                                controller: _captionCtrl,
                                decoration: const InputDecoration(
                                  hintText: 'Brief note about this photo',
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: () => setState(() => _beforePhoto = null),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppTheme.danger,
                                  ),
                                  icon: const Icon(Icons.delete_outline, size: 18),
                                  label: const Text('Remove Photo'),
                                ),
                              ),
                            ] else
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _pickPhoto(ImageSource.camera),
                                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                                      label: const Text('Camera'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _pickPhoto(ImageSource.gallery),
                                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                                      label: const Text('Gallery'),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: provider.isSubmitting ? null : _submit,
                    child: provider.isSubmitting
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(widget.isEditing ? 'Save Changes' : 'Submit Request'),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
