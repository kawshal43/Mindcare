import 'package:flutter/material.dart';
import 'package:mindcare_data/mindcare_data.dart';
import '../support/student_support_contacts.dart';

/// Shows campus contacts and published support content for active students.
///
/// Firestore rules keep admin drafts outside the student resource feed.
class StudentResourcesScreen extends StatefulWidget {
  const StudentResourcesScreen(
      {super.key, this.wellbeing, this.initialQuery = ''});

  final StudentWellbeing? wellbeing;
  final String initialQuery;

  @override
  State<StudentResourcesScreen> createState() => _StudentResourcesScreenState();
}

class _StudentResourcesScreenState extends State<StudentResourcesScreen> {
  late var _resources = widget.wellbeing?.watchPublishedResources();
  late final _search = TextEditingController(text: widget.initialQuery);
  late String _query = widget.initialQuery.trim().toLowerCase();

  @override
  void didUpdateWidget(covariant StudentResourcesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.wellbeing != widget.wellbeing) {
      _resources = widget.wellbeing?.watchPublishedResources();
      _search.clear();
      _query = '';
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Widget _section(String title, Widget child) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(24)),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF14223B))),
          const SizedBox(height: 14),
          child,
        ]),
      );

  Widget _contact(BuildContext context, IconData icon, String title,
          String detail, String url,
          {String? note}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
            color: const Color(0xFFEAF0FF),
            borderRadius: BorderRadius.circular(17),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => openStudentContact(context, url, detail),
              child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    Icon(icon, color: const Color(0xFF1469FF), size: 23),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(title,
                              style: const TextStyle(
                                  fontSize: 12, color: Color(0xFF7C8798))),
                          const SizedBox(height: 5),
                          Text(detail,
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF14223B))),
                          if (note != null) ...[
                            const SizedBox(height: 5),
                            Text(note,
                                style: const TextStyle(
                                    fontSize: 11, color: Color(0xFF7C8798))),
                          ],
                        ])),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_outward,
                        size: 18, color: Color(0xFF1469FF)),
                  ])),
            )),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F0EC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF1F0EC),
        foregroundColor: const Color(0xFF14223B),
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
            tooltip: 'Back to dashboard',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back)),
        title: const Text('Resources',
            style: TextStyle(
                color: Color(0xFF14223B),
                fontSize: 17,
                fontWeight: FontWeight.w600)),
      ),
      body: SafeArea(
        top: false,
        child: Center(
            child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              children: [
                Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                        color: const Color(0xFF1469FF),
                        borderRadius: BorderRadius.circular(26)),
                    child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.support_agent_rounded,
                              color: Colors.white, size: 36),
                          SizedBox(height: 18),
                          Text('Someone to listen',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 27,
                                  fontWeight: FontWeight.w700)),
                          SizedBox(height: 10),
                          Text(campusCounsellingName,
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600)),
                          SizedBox(height: 12),
                          Text(
                              'Contact the OUSL Counselling Unit at the Healthcare Centre, Nawala.',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  height: 1.7)),
                          SizedBox(height: 16),
                          DecoratedBox(
                              decoration: BoxDecoration(
                                  color: Color(0xFFFFB04F),
                                  borderRadius:
                                      BorderRadius.all(Radius.circular(20))),
                              child: Padding(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 9),
                                  child: Text('Campus counselling service',
                                      style: TextStyle(
                                          color: Color(0xFF14223B),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700)))),
                        ])),
                const SizedBox(height: 20),
                if (_resources != null)
                  _section(
                      'Published resources',
                      Column(children: [
                        TextField(
                          controller: _search,
                          maxLength: 256,
                          onChanged: (value) => setState(
                              () => _query = value.trim().toLowerCase()),
                          decoration: const InputDecoration(
                            labelText: 'Search published resources',
                            prefixIcon: Icon(Icons.search),
                            counterText: '',
                          ),
                        ),
                        const SizedBox(height: 12),
                        StreamBuilder(
                          stream: _resources,
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return Column(children: [
                                const Text(
                                    'Could not load published resources.'),
                                const SizedBox(height: 4),
                                const Text(
                                    'Check your connection and retry. Campus contact details are below.'),
                                TextButton(
                                  onPressed: () => setState(() => _resources =
                                      widget.wellbeing!
                                          .watchPublishedResources()),
                                  child: const Text('Retry'),
                                ),
                              ]);
                            }
                            if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              return const Text('Loading resources…');
                            }
                            final resources = snapshot.data ?? [];
                            if (resources.isEmpty) {
                              return const Text('No published resources yet.');
                            }
                            final matches = resources.where((item) =>
                                '${item.title} ${item.description} ${item.category}'
                                    .toLowerCase()
                                    .contains(_query));
                            if (matches.isEmpty) {
                              return const Text(
                                  'No resources match your search. Try another word.');
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (final item in matches)
                                  Material(
                                    color: Colors.transparent,
                                    child: ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(item.title),
                                      subtitle: Text(
                                          '${item.category}\n${item.description}'),
                                      trailing: item.link.isEmpty
                                          ? null
                                          : Tooltip(
                                              message:
                                                  'Open ${item.title} link',
                                              child: const Icon(
                                                  Icons.arrow_outward),
                                            ),
                                      onTap: item.link.isEmpty
                                          ? null
                                          : () {
                                              final uri =
                                                  Uri.tryParse(item.link);
                                              if (uri != null &&
                                                  uri.scheme == 'https' &&
                                                  uri.host.isNotEmpty &&
                                                  uri.userInfo.isEmpty) {
                                                openStudentContact(context,
                                                    item.link, item.link);
                                              } else {
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                  const SnackBar(
                                                      content: Text(
                                                          'This resource link is unavailable. You can still read the description above.')),
                                                );
                                              }
                                            },
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ])),
                _section(
                    'Support for everyday challenges',
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final topic in [
                        'Stress & anxiety',
                        'Low mood',
                        'Study difficulties',
                        'Adjusting to change',
                        'Relationships & family',
                        'Work concerns',
                        'Addiction',
                        'Confidence',
                        'Peer pressure'
                      ])
                        Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                                color: const Color(0xFFEAF0FF),
                                borderRadius: BorderRadius.circular(14)),
                            child: Text(topic,
                                style: const TextStyle(
                                    fontSize: 12, color: Color(0xFF14223B)))),
                    ])),
                _section(
                    'Ways to get support',
                    Column(children: [
                      for (final service in [
                        (
                          'Individual counselling',
                          'One-to-one support for personal and emotional concerns.',
                          Icons.person_outline
                        ),
                        (
                          'Group counselling',
                          'Explore shared experiences in a confidential group.',
                          Icons.groups_outlined
                        ),
                        (
                          'Workshops & talks',
                          'Wellbeing sessions arranged around campus needs.',
                          Icons.menu_book_outlined
                        ),
                        (
                          'Staff skills training',
                          'Counselling and psychology development for staff.',
                          Icons.school_outlined
                        ),
                      ])
                        Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(service.$3,
                                      color: const Color(0xFF1469FF), size: 25),
                                  const SizedBox(width: 12),
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(service.$1,
                                            style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF14223B))),
                                        const SizedBox(height: 6),
                                        Text(service.$2,
                                            style: const TextStyle(
                                                fontSize: 12,
                                                height: 1.6,
                                                color: Color(0xFF7C8798))),
                                      ])),
                                ])),
                    ])),
                _section(
                    'Plan your visit',
                    const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(campusCounsellingHours,
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1469FF))),
                          SizedBox(height: 12),
                          Text(campusCounsellingLocation,
                              style: TextStyle(
                                  fontSize: 13,
                                  height: 1.7,
                                  color: Color(0xFF14223B))),
                          SizedBox(height: 12),
                          Text(
                              'Contact the unit during the listed hours to ask about an appointment. Campus support is not a 24/7 emergency service.',
                              style: TextStyle(
                                  fontSize: 12,
                                  height: 1.7,
                                  color: Color(0xFF7C8798))),
                        ])),
                _section(
                    'Get in touch',
                    Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _contact(context, Icons.phone_outlined, 'Telephone',
                              campusCounsellingPhone, campusCounsellingCallUrl,
                              note: 'Call during campus consultation hours'),
                          _contact(
                              context,
                              Icons.phone_android,
                              'Mobile',
                              campusCounsellingMobile,
                              campusCounsellingMobileUrl),
                          _contact(
                              context,
                              Icons.chat_outlined,
                              'WhatsApp',
                              campusCounsellingMobile,
                              campusCounsellingWhatsAppUrl,
                              note: 'Opens WhatsApp; campus hours apply'),
                          _contact(
                              context,
                              Icons.mail_outline,
                              'Email',
                              campusCounsellingEmail,
                              campusCounsellingEmailUrl),
                        ])),
                FilledButton.icon(
                    onPressed: () => openStudentContact(context,
                        campusCounsellingWebsite, campusCounsellingWebsite),
                    icon: const Icon(Icons.open_in_new, size: 19),
                    label: const Text('Visit OUSL counselling page',
                        textAlign: TextAlign.center),
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1469FF),
                        minimumSize: const Size.fromHeight(54),
                        padding: const EdgeInsets.all(16))),
                const SizedBox(height: 14),
                const Text(
                    'Source: OUSL Counselling Unit\n'
                    'ou.ac.lk/counselling-unit/\n'
                    'Last checked: $supportContactsLastChecked\n'
                    'Check the official page for updated hours and contact details.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Color(0xFF7C8798), fontSize: 11, height: 1.6)),
              ]),
        )),
      ),
    );
  }
}
