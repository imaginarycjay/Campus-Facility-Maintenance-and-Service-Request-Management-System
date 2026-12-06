import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';

Future<void> showServerUrlDialog(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  final controller = TextEditingController(text: auth.baseUrl);
  String? statusText;
  bool statusOk = false;
  bool testing = false;

  await showDialog<void>(
    context: context,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            title: const Text('API Server URL'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Use http://127.0.0.1:8000 over USB (with adb reverse) or your PC Wi-Fi IP (e.g. http://10.128.104.223:8000).',
                  style: TextStyle(fontSize: 12, color: Color(0xFF475569)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Backend Base URL',
                    hintText: 'http://127.0.0.1:8000',
                  ),
                ),
                if (statusText != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        statusOk ? Icons.check_circle_outline : Icons.error_outline,
                        size: 16,
                        color: statusOk ? const Color(0xFF15803D) : const Color(0xFFDC2626),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          statusText!,
                          style: TextStyle(
                            fontSize: 12,
                            color: statusOk ? const Color(0xFF15803D) : const Color(0xFFDC2626),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: testing
                    ? null
                    : () async {
                        setState(() {
                          testing = true;
                          statusText = null;
                        });
                        final ok = await auth.testConnection(controller.text);
                        if (!ctx.mounted) return;
                        setState(() {
                          testing = false;
                          statusOk = ok;
                          statusText = ok
                              ? 'Connected to Django & PostgreSQL!'
                              : 'Could not reach /api/health/ at that URL.';
                        });
                      },
                child: Text(testing ? 'Testing...' : 'Test & Save'),
              ),
              FilledButton(
                onPressed: testing
                    ? null
                    : () async {
                        await auth.updateBaseUrl(controller.text);
                        if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                      },
                child: const Text('Save'),
              ),
            ],
          );
        },
      );
    },
  );
  controller.dispose();
}
