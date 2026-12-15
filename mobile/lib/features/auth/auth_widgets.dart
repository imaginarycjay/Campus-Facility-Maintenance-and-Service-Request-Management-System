import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../widgets/diortho_logo.dart';

/// Okta-inspired bordered auth card with an optional hairline brand header.
class AuthCardFrame extends StatelessWidget {
  final Widget child;
  final bool showBrandHeader;
  final String? brandTagline;
  final double maxWidth;
  final EdgeInsetsGeometry bodyPadding;

  const AuthCardFrame({
    super.key,
    required this.child,
    this.showBrandHeader = true,
    this.brandTagline,
    this.maxWidth = 420,
    this.bodyPadding = const EdgeInsets.fromLTRB(24, 24, 24, 22),
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A19191B),
              blurRadius: 10,
              offset: Offset(0, 2),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showBrandHeader) ...[
              Container(
                color: const Color(0xFFF8F9FA),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: Column(
                  children: [
                    const DiorthoLogo(size: 26),
                    if (brandTagline != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        brandTagline!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.inkSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1),
            ],
            Padding(
              padding: bodyPadding,
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

/// Crisp stacked field label above bordered inputs.
class AuthFieldLabel extends StatelessWidget {
  final String text;

  const AuthFieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppTheme.inkPrimary,
        ),
      ),
    );
  }
}

/// Hairline-bordered notice or error alert for auth flows.
class AuthAlertBanner extends StatelessWidget {
  final String message;
  final bool isWarning;

  const AuthAlertBanner({
    super.key,
    required this.message,
    this.isWarning = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isWarning ? AppTheme.warningBg : AppTheme.dangerBg;
    final fg = isWarning ? AppTheme.warningInk : AppTheme.danger;
    final border = isWarning ? const Color(0xFFF59E0B) : const Color(0xFFF3B8B5);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border),
      ),
      child: Text(
        message,
        style: TextStyle(fontSize: 13, color: fg, height: 1.4),
      ),
    );
  }
}
