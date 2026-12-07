import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

const nationalHelplineName = '1926 - National Mental Health Helpline';
const nationalHelplineNumber = '1926';
const nationalHelplineCallUrl =
    'tel:1926?oai_link_source=model_response_hotline';
const nationalHelplineSmsUrl =
    'sms:1926?oai_link_source=model_response_hotline';
const nationalHelplineWebsite =
    'https://nimh.health.gov.lk/?oai_link_source=model_response_hotline';

const campusCounsellingName = 'OUSL Counselling Unit';
const campusCounsellingHours = 'Monday–Friday · 08:30–16:00 (Sri Lanka time)';
const campusCounsellingLocation = 'Healthcare Centre, Nawala';
const campusCounsellingPhone = '011 2881361';
const campusCounsellingCallUrl = 'tel:+94112881361';
const campusCounsellingMobile = '070 251 0820';
const campusCounsellingMobileUrl = 'tel:+94702510820';
const campusCounsellingWhatsAppUrl = 'https://wa.me/94702510820';
const campusCounsellingEmail = 'counsellor@ou.ac.lk';
const campusCounsellingEmailUrl = 'mailto:counsellor@ou.ac.lk';
const campusCounsellingWebsite = 'https://ou.ac.lk/counselling-unit/';
const supportContactsLastChecked = '7 December 2026';

Future<void> openStudentContact(
    BuildContext context, String url, String fallback) async {
  try {
    if (await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication)) {
      return;
    }
  } catch (_) {
    // A dialler, messaging app or browser may be unavailable on this device.
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: const Text('Could not open the app. You can copy the details.'),
    action: SnackBarAction(
      label: 'Copy details',
      onPressed: () => Clipboard.setData(ClipboardData(text: fallback)),
    ),
  ));
}
