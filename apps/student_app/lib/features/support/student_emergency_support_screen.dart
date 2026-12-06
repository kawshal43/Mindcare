import 'package:flutter/material.dart';

class StudentEmergencySupportScreen extends StatelessWidget {
  const StudentEmergencySupportScreen({
    super.key,
    required this.onBack,
    required this.onOpenBreathing,
  });

  final VoidCallback onBack;
  final VoidCallback onOpenBreathing;

  static const _blue = Color(0xFF1469FF);

  void _showEmergencyGuidance(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Emergency contact guidance',
            style: TextStyle(color: Color(0xFF14223B))),
        content: const Text(
          'If you are in immediate danger, contact local emergency services '
          'or go to the nearest emergency department. Stay with someone you '
          'trust. MINDCARE and campus chat are not emergency response services.',
          style: TextStyle(color: Color(0xFF14223B)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child:
                const Text('Close', style: TextStyle(color: Color(0xFF1469FF))),
          ),
        ],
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
                      const SizedBox(height: 12),
                      const Text(
                        'MINDCARE and campus chat are not emergency response services.',
                        style: TextStyle(
                            color: Color(0xFF7C8798),
                            fontSize: 12,
                            height: 1.7),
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
