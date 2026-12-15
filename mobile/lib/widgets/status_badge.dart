import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

class StatusBadge extends StatelessWidget {
  final String status;
  final String label;

  const StatusBadge({
    super.key,
    required this.status,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, fg, borderColor) = switch (status) {
      'SUBMITTED' => (AppTheme.neutralBg, AppTheme.neutralInk, null),
      'UNDER_REVIEW' => (AppTheme.slateBg, AppTheme.slateInk, null),
      'ASSIGNED' => (AppTheme.primarySoft, AppTheme.primary, null),
      'IN_PROGRESS' => (AppTheme.warningBg, AppTheme.warningInk, null),
      'COMPLETED' => (AppTheme.operationalBg, AppTheme.operationalInk, null),
      'CLOSED' => (AppTheme.surfaceSubtle, AppTheme.inkSecondary, AppTheme.border),
      _ => (AppTheme.neutralBg, AppTheme.neutralInk, null),
    };

    return _EnterprisePill(
      label: label.isEmpty ? status : label,
      backgroundColor: bg,
      foregroundColor: fg,
      borderColor: borderColor,
    );
  }
}

class PriorityBadge extends StatelessWidget {
  final String priority;
  final String label;

  const PriorityBadge({
    super.key,
    required this.priority,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (priority) {
      'URGENT' => (AppTheme.dangerBg, AppTheme.danger),
      'HIGH' => (AppTheme.warningBg, AppTheme.warningInk),
      'MEDIUM' => (AppTheme.slateBg, AppTheme.slateInk),
      'LOW' => (AppTheme.neutralBg, AppTheme.neutralInk),
      _ => (AppTheme.neutralBg, AppTheme.neutralInk),
    };

    return _EnterprisePill(
      label: label.isEmpty ? priority : label,
      backgroundColor: bg,
      foregroundColor: fg,
      showDot: true,
    );
  }
}

class _EnterprisePill extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;
  final bool showDot;

  const _EnterprisePill({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.borderColor,
    this.showDot = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(4),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: foregroundColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: foregroundColor,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}
