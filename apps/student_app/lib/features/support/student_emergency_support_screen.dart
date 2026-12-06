import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class StudentEmergencySupportScreen extends StatelessWidget {
  const StudentEmergencySupportScreen({
    super.key,
    required this.onBack,
    required this.onOpenBreathing,
  });

  final VoidCallback onBack;
  final VoidCallback onOpenBreathing;

  static const _blue = Color(0xFF1469FF);

  Future<void> _showEmergencyGuidance(BuildContext context) async {
    final contactUrl = await showDialog<Uri>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF1FF),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.support_agent_rounded,
                  color: Color(0xFF1469FF), size: 30),
            ),
            const SizedBox(height: 18),
            const Text('Contact options',
                style: TextStyle(
                    color: Color(0xFF14223B),
                    fontSize: 24,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            const Text('Choose how you would like to connect.',
                style: TextStyle(
                    color: Color(0xFF7C8798), fontSize: 13, height: 1.5)),
          ],
        ),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F6F8),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                children: [
                  Icon(Icons.phone_outlined,
                      color: Color(0xFF7C8798), size: 20),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text('0714001710',
                        style: TextStyle(
                            color: Color(0xFF14223B),
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Material(
              color: const Color(0xFF1469FF),
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                onTap: () => Navigator.of(dialogContext)
                    .pop(Uri(scheme: 'tel', path: '0714001710')),
                leading: const Icon(Icons.call_rounded,
                    color: Colors.white, size: 28),
                title: const Text('Direct call',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700)),
                subtitle: const Text('Open your phone dialler',
                    style: TextStyle(color: Color(0xFFDCE8FF), fontSize: 12)),
                trailing: const Icon(Icons.arrow_forward_rounded,
                    color: Colors.white, size: 20),
              ),
            ),
            const SizedBox(height: 12),
            Material(
              color: const Color(0xFFE8F7F0),
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                onTap: () => Navigator.of(dialogContext)
                    .pop(Uri.https('wa.me', '/94714001710')),
                leading: const Icon(Icons.chat_outlined,
                    color: Color(0xFF128C7E), size: 28),
                title: const Text('WhatsApp call',
                    style: TextStyle(
                        color: Color(0xFF116C51),
                        fontSize: 16,
                        fontWeight: FontWeight.w700)),
                subtitle: const Text('Continue in WhatsApp',
                    style: TextStyle(color: Color(0xFF467463), fontSize: 12)),
                trailing: const Icon(Icons.arrow_forward_rounded,
                    color: Color(0xFF128C7E), size: 20),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
                minimumSize: const Size(double.infinity, 48)),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child:
                const Text('Close', style: TextStyle(color: Color(0xFF1469FF))),
          ),
        ],
      ),
    );

    if (contactUrl == null || !context.mounted) return;

    try {
      final opened =
          await launchUrl(contactUrl, mode: LaunchMode.externalApplication);
      if (opened) return;
    } catch (_) {
      // A phone dialler or WhatsApp may be unavailable on this device.
    }

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: const Text('Could not open the app. You can copy 0714001710.'),
      action: SnackBarAction(
        label: 'Copy number',
        onPressed: () async {
          await Clipboard.setData(const ClipboardData(text: '0714001710'));
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) onBack();
      },
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back, size: 21),
                    label: const Text('Back',
                        style: TextStyle(color: Color(0xFF14223B))),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF14223B),
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text('You are not alone',
                    style: TextStyle(
                        color: Color(0xFF14223B),
                        fontSize: 24,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                const Text('Support when you need it most.',
                    style: TextStyle(color: Color(0xFF7C8798), fontSize: 12)),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Immediate support',
                          style: TextStyle(
                              color: Color(0xFFFF1768),
                              fontSize: 17,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      const Text(
                        'If you are in immediate danger, contact local emergency '
                        'services or go to the nearest emergency department. '
                        'Stay with someone you trust.',
                        style: TextStyle(
                            color: Color(0xFF14223B),
                            fontSize: 14,
                            height: 1.7),
                      ),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: () => _showEmergencyGuidance(context),
                        style: FilledButton.styleFrom(
                          backgroundColor: _blue,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 56),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 16),
                        ),
                        child: const Text('Emergency contact guidance',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                const Text('Calming resources',
                    style: TextStyle(
                        color: Color(0xFF14223B),
                        fontSize: 17,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Material(
                  color: Color(0xFF41F54E),
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onOpenBreathing,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: _resourceHeading(
                        Icons.air,
                        const Text('Mindful breathing',
                            style: TextStyle(
                                color: Color(0xFF14223B),
                                fontSize: 14,
                                fontWeight: FontWeight.w600)),
                        const Text('A gentle 2-minute exercise',
                            style: TextStyle(
                                color: Color(0xFF14223B), fontSize: 12)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Color(0xFFFF6A13),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _resourceHeading(
                        Icons.eco_outlined,
                        const Text('Grounding technique',
                            style: TextStyle(
                                color: Color(0xFFF7F8FC),
                                fontSize: 14,
                                fontWeight: FontWeight.w600)),
                        const Text('Try the 5–4–3–2–1 method',
                            style: TextStyle(
                                color: Color(0xFFFFFFFF), fontSize: 12)),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Notice 5 things you see, 4 you feel, 3 you hear, '
                        '2 you smell and 1 you taste.',
                        style: TextStyle(
                            color: Color(0xFFFFFFFF),
                            fontSize: 14,
                            height: 1.7),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _resourceHeading(IconData icon, Text title, Text subtitle) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: const Color(0xFF14223B), size: 23),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title,
              const SizedBox(height: 6),
              subtitle,
            ],
          ),
        ),
      ],
    );
  }
}
