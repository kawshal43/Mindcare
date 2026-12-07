import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';

import '../../../app/theme.dart';
import '../../../shared/widgets/notice_banner.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/responsive_page.dart';
import '../../../shared/widgets/status_badge.dart';
import '../risk_alert_format.dart';

class RiskAlertsScreen extends StatelessWidget {
  const RiskAlertsScreen({
    super.key,
    required this.alerts,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
    required this.onSelectAlert,
    required this.onBack,
  });

  final List<RiskAlert> alerts;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRetry;
  final ValueChanged<String> onSelectAlert;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return ResponsivePage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            label: 'COUNSELLOR REVIEW',
            title: 'Risk alerts',
            subtitle: 'Assigned messages flagged for human review.',
            trailing: IconButton(
              onPressed: onBack,
              tooltip: 'Back to dashboard',
              icon: const Icon(Icons.chevron_left),
            ),
          ),
          const SizedBox(height: 20),
          const NoticeBanner(
            title: 'Messages for human review',
            subtitle:
                'Automated flags can be incorrect or incomplete. Review the original message and decide on follow-up. Support is not immediate.',
          ),
          const SizedBox(height: 20),
          if (isLoading)
            const Center(child: CircularProgressIndicator())
          else if (errorMessage != null) ...[
            Text(errorMessage!),
            const SizedBox(height: 12),
            ElevatedButton(
                onPressed: onRetry, child: const Text('Retry alerts')),
          ] else if (alerts.isEmpty)
            const Text('No risk alerts assigned to you.'),
          if (!isLoading && errorMessage == null)
            for (final alert in alerts) ...[
              Card(
                color: AppColors.surface,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onSelectAlert(alert.id),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          alert.studentAlias,
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 10),
                        StatusBadge(
                          text: riskAlertStatusLabel(alert.status),
                          backgroundColor: AppColors.softBlue,
                        ),
                        const SizedBox(height: 10),
                        Text('Created: ${formatAlertTime(alert.createdAt)}'),
                        const SizedBox(height: 8),
                        const Text('Open review',
                            style: TextStyle(color: AppColors.primaryBlue)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}
