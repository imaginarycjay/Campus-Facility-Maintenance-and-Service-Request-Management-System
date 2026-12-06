import 'package:material_ui/material_ui.dart';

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
    final color = switch (status) {
      'SUBMITTED' => const Color(0xFF475569),
      'UNDER_REVIEW' => const Color(0xFF0284C7),
      'ASSIGNED' => const Color(0xFF1D4ED8),
      'IN_PROGRESS' => const Color(0xFFD97706),
      'COMPLETED' => const Color(0xFF15803D),
      'CLOSED' => const Color(0xFF0F172A),
      _ => const Color(0xFF475569),
    };

    return _PillBadge(label: label.isEmpty ? status : label, color: color);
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
    final color = switch (priority) {
      'URGENT' => const Color(0xFFDC2626),
      'HIGH' => const Color(0xFFEA580C),
      'MEDIUM' => const Color(0xFF0284C7),
      'LOW' => const Color(0xFF64748B),
      _ => const Color(0xFF64748B),
    };

    return _PillBadge(label: label.isEmpty ? priority : label, color: color);
  }
}

class _PillBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _PillBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
