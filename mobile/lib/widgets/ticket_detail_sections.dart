import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/theme.dart';
import '../models/service_request.dart';

class KpiMetric {
  final String label;
  final int count;
  final Color? valueColor;

  const KpiMetric({
    required this.label,
    required this.count,
    this.valueColor,
  });
}

/// Compact 1px-bordered 3-column KPI card mirroring the Diortho Web `Overview` card.
class KpiSummaryStrip extends StatelessWidget {
  final List<KpiMetric> metrics;

  const KpiSummaryStrip({super.key, required this.metrics});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.border),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (var i = 0; i < metrics.length; i++) ...[
              if (i > 0) const VerticalDivider(width: 1, color: AppTheme.hairline),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${metrics[i].count}',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: metrics[i].valueColor ?? AppTheme.inkPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      metrics[i].label,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class TicketMetaItem extends StatelessWidget {
  final IconData icon;
  final String text;

  const TicketMetaItem({
    super.key,
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: AppTheme.inkMuted),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(fontSize: 12, color: AppTheme.inkSecondary),
        ),
      ],
    );
  }
}

/// Compact circular avatar showing a resolved profile photo or monogram initials.
class SmallUserAvatar extends StatelessWidget {
  final String initials;
  final String? imageUrl;
  final double size;

  const SmallUserAvatar({
    super.key,
    required this.initials,
    this.imageUrl,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTheme.primarySoft,
        shape: BoxShape.circle,
        border: Border.all(color: AppTheme.border),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: imageUrl != null
          ? Image.network(
              imageUrl!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _buildInitials(),
            )
          : _buildInitials(),
    );
  }

  Widget _buildInitials() {
    return Text(
      initials,
      style: TextStyle(
        fontSize: size * 0.44,
        fontWeight: FontWeight.w700,
        color: AppTheme.primary,
        height: 1.0,
      ),
    );
  }
}

class DetailMetadataRow extends StatelessWidget {
  final String label;
  final String value;

  const DetailMetadataRow({
    super.key,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.inkMuted,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppTheme.inkPrimary,
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PhotoEvidenceCard extends StatelessWidget {
  final List<RequestAttachment> beforePhotos;
  final List<RequestAttachment> afterPhotos;
  final ApiClient apiClient;
  final Widget? trailingAction;
  final void Function(String url, String title) onPhotoTap;

  const PhotoEvidenceCard({
    super.key,
    required this.beforePhotos,
    required this.afterPhotos,
    required this.apiClient,
    required this.onPhotoTap,
    this.trailingAction,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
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
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: AppTheme.inkPrimary,
                      letterSpacing: -0.15,
                    ),
                  ),
                ),
                ?trailingAction,
              ],
            ),
            const SizedBox(height: 10),
            _PhotoStrip(
              title: 'Before Maintenance (${beforePhotos.length})',
              photos: beforePhotos,
              apiClient: apiClient,
              onTap: onPhotoTap,
            ),
            const SizedBox(height: 14),
            _PhotoStrip(
              title: 'After Maintenance (${afterPhotos.length})',
              photos: afterPhotos,
              apiClient: apiClient,
              onTap: onPhotoTap,
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoStrip extends StatelessWidget {
  final String title;
  final List<RequestAttachment> photos;
  final ApiClient apiClient;
  final void Function(String url, String title) onTap;

  const _PhotoStrip({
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
            color: AppTheme.inkSecondary,
          ),
        ),
        const SizedBox(height: 8),
        if (photos.isEmpty)
          const Text(
            'None attached.',
            style: TextStyle(fontSize: 12.5, color: AppTheme.inkMuted),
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
                  child: Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppTheme.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.network(
                      url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: AppTheme.surfaceSubtle,
                        child: const Icon(
                          Icons.broken_image_outlined,
                          color: AppTheme.inkMuted,
                        ),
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

class StatusTimelineCard extends StatelessWidget {
  final List<StatusHistoryEntry> entries;
  final DateFormat dateFormat;

  const StatusTimelineCard({
    super.key,
    required this.entries,
    required this.dateFormat,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Status History',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 15,
                color: AppTheme.inkPrimary,
                letterSpacing: -0.15,
              ),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < entries.length; i++)
              _TimelineRow(
                entry: entries[i],
                dateFormat: dateFormat,
                isLast: i == entries.length - 1,
              ),
          ],
        ),
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final StatusHistoryEntry entry;
  final DateFormat dateFormat;
  final bool isLast;

  const _TimelineRow({
    required this.entry,
    required this.dateFormat,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 18,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Container(
                  width: 9,
                  height: 9,
                  decoration: const BoxDecoration(
                    color: AppTheme.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: AppTheme.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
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
                      color: AppTheme.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${entry.changedByName} · ${dateFormat.format(entry.changedAt.toLocal())}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.inkMuted,
                    ),
                  ),
                  if (entry.remarks.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        entry.remarks,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.inkSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void showTicketPhotoDialog(BuildContext context, String fullUrl, String title) {
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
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
                  child: Text(
                    'Unable to load image',
                    style: TextStyle(color: AppTheme.inkSecondary),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
