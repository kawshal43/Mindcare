import 'package:flutter/material.dart';
import 'student_support_contacts.dart';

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
    final contact = await showDialog<({String url, String fallback})>(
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
            const Text(nationalHelplineName,
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text('24/7 support by phone and SMS in Sri Lanka.'),
            _contactChoice(dialogContext, 'Call 1926', Icons.call_outlined,
                nationalHelplineCallUrl, nationalHelplineNumber),
            _contactChoice(dialogContext, 'Text 1926', Icons.sms_outlined,
                nationalHelplineSmsUrl, nationalHelplineNumber),
            _contactChoice(
                dialogContext,
                'Helpline official source',
                Icons.open_in_new,
                nationalHelplineWebsite,
                nationalHelplineWebsite,
                detail: 'nimh.health.gov.lk'),
            const Divider(height: 32),
            const Text(campusCounsellingName,
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text('$campusCounsellingLocation\n$campusCounsellingHours\n'
                'Campus support is not a 24/7 emergency service.'),
            _contactChoice(dialogContext, 'Call OUSL', Icons.phone_outlined,
                campusCounsellingCallUrl, campusCounsellingPhone,
                detail: campusCounsellingPhone),
            _contactChoice(
                dialogContext,
                'Call OUSL mobile',
                Icons.phone_android,
                campusCounsellingMobileUrl,
                campusCounsellingMobile,
                detail: campusCounsellingMobile),
            _contactChoice(dialogContext, 'OUSL WhatsApp', Icons.chat_outlined,
                campusCounsellingWhatsAppUrl, campusCounsellingMobile,
                detail: campusCounsellingMobile),
            _contactChoice(dialogContext, 'Email OUSL', Icons.mail_outline,
                campusCounsellingEmailUrl, campusCounsellingEmail,
                detail: campusCounsellingEmail),
            _contactChoice(
                dialogContext,
                'OUSL official source',
                Icons.open_in_new,
                campusCounsellingWebsite,
                campusCounsellingWebsite,
                detail: 'ou.ac.lk/counselling-unit/'),
            const SizedBox(height: 12),
            const Text('Last checked: $supportContactsLastChecked',
                style: TextStyle(fontSize: 12, color: Color(0xFF7C8798))),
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

    if (contact == null || !context.mounted) return;
    await openStudentContact(context, contact.url, contact.fallback);
  }

  Widget _contactChoice(BuildContext context, String label, IconData icon,
      String url, String fallback,
      {String? detail}) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: const Color(0xFFEAF1FF),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(icon, color: _blue),
          title: Text(label),
          subtitle: detail == null ? null : Text(detail),
          onTap: () =>
              Navigator.of(context).pop((url: url, fallback: fallback)),
        ),
      ),
    );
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
                        'If you are in immediate danger, seek help from a nearby '
                        'trusted person and local emergency care or the nearest '
                        'emergency department. MindCare does not guarantee an '
                        'instant response.',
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
                        child: const Text('Contact support',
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
