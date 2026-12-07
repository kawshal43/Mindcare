import 'package:flutter/material.dart';
import 'package:mindcare_core/mindcare_core.dart';
import 'package:mindcare_data/mindcare_data.dart';

import '../resources/student_resources_screen.dart';
import '../sessions/student_sessions_screen.dart';
import 'student_counsellor_chat_screen.dart';

class StudentSupportScreen extends StatefulWidget {
  const StudentSupportScreen({
    super.key,
    this.messaging,
    this.profile,
    this.wellbeing,
    this.active = true,
    this.initialQuery = '',
  });

  final MindCareMessaging? messaging;
  final UserProfile? profile;
  final StudentWellbeing? wellbeing;
  final bool active;
  final String initialQuery;

  @override
  State<StudentSupportScreen> createState() => _StudentSupportScreenState();
}

class _StudentSupportScreenState extends State<StudentSupportScreen> {
  String _query = '';
  late final _search = TextEditingController(text: widget.initialQuery);
  String? _selectedConversationId;
  String _selectedCounsellorName = '';
  String? _selectedCounsellorId;
  String? _openingCounsellorId;
  String? _openError;
  Stream<List<CounsellorProfile>>? _counsellors;
  Stream<List<Conversation>>? _conversations;

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery.trim().toLowerCase();
    _connect();
  }

  @override
  void didUpdateWidget(covariant StudentSupportScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.messaging != widget.messaging ||
        oldWidget.profile?.uid != widget.profile?.uid) {
      _query = '';
      _search.clear();
      _selectedConversationId = null;
      _selectedCounsellorName = '';
      _selectedCounsellorId = null;
      _openingCounsellorId = null;
      _openError = null;
      _connect();
    }
  }

  void _connect() {
    final messaging = widget.messaging;
    final profile = widget.profile;
    if (messaging == null || profile == null) {
      _counsellors = null;
      _conversations = null;
      return;
    }
    _counsellors = messaging.watchCounsellors();
    _conversations = messaging.watchConversations(profile.uid, role: 'student');
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openChat(CounsellorProfile counsellor) async {
    final messaging = widget.messaging;
    final userId = widget.profile?.uid;
    if (messaging == null || userId == null || _openingCounsellorId != null) {
      return;
    }
    setState(() {
      _openingCounsellorId = counsellor.uid;
      _openError = null;
    });
    try {
      final conversationId = await messaging.openConversation(counsellor.uid);
      if (mounted && widget.profile?.uid == userId) {
        setState(() {
          _selectedConversationId = conversationId;
          _selectedCounsellorName = counsellor.displayName;
          _selectedCounsellorId = counsellor.uid;
        });
      }
    } catch (error) {
      if (mounted && widget.profile?.uid == userId) {
        setState(() => _openError = error is StateError
            ? error.message.toString()
            : 'Unable to open the conversation. Please retry.');
      }
    } finally {
      if (mounted && widget.profile?.uid == userId) {
        setState(() => _openingCounsellorId = null);
      }
    }
  }

  bool _matches(String text) => text.toLowerCase().contains(_query);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Conversation>>(
      stream: _conversations,
      builder: (context, conversationSnapshot) {
        return StreamBuilder<List<CounsellorProfile>>(
          stream: _counsellors,
          builder: (context, counsellorSnapshot) {
            final conversations = conversationSnapshot.data ?? [];
            final counsellors = counsellorSnapshot.data ?? [];
            final conversationId = _selectedConversationId;
            if (conversationId != null &&
                widget.messaging != null &&
                widget.profile != null) {
              Conversation? selected;
              for (final conversation in conversations) {
                if (conversation.id == conversationId) {
                  selected = conversation;
                  break;
                }
              }
              CounsellorProfile? directoryProfile;
              for (final counsellor in counsellors) {
                if (counsellor.uid ==
                    (selected?.counsellorId ?? _selectedCounsellorId)) {
                  directoryProfile = counsellor;
                  break;
                }
              }
              return StudentCounsellorChatScreen(
                key: ValueKey('${widget.profile!.uid}/$conversationId'),
                messaging: widget.messaging!,
                conversationId: conversationId,
                studentId: widget.profile!.uid,
                counsellorName:
                    selected?.counsellorName ?? _selectedCounsellorName,
                studentAlias: selected?.studentAlias,
                isOnDuty: directoryProfile?.isOnDuty,
                workingStartMinutes: directoryProfile?.workingStartMinutes,
                workingEndMinutes: directoryProfile?.workingEndMinutes,
                active: widget.active,
                onBack: () => setState(() => _selectedConversationId = null),
              );
            }
            return _buildSupport(conversationSnapshot, counsellorSnapshot);
          },
        );
      },
    );
  }

  Widget _buildSupport(
    AsyncSnapshot<List<Conversation>> conversationSnapshot,
    AsyncSnapshot<List<CounsellorProfile>> counsellorSnapshot,
  ) {
    final conversations = conversationSnapshot.data ?? [];
    final counsellors = counsellorSnapshot.data ?? [];
    final hasConnection = widget.messaging != null && widget.profile != null;
    final filteredCounsellors = <CounsellorProfile>[];
    for (final counsellor in counsellors) {
      if (_matches(counsellor.displayName)) {
        filteredCounsellors.add(counsellor);
      }
    }
    final filteredConversations = <Conversation>[];
    for (final conversation in conversations) {
      if (_matches(conversation.counsellorName)) {
        filteredConversations.add(conversation);
      }
    }
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: !hasConnection
                      ? null
                      : () =>
                          Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (context) => StudentSessionsScreen(
                                messaging: widget.messaging!,
                                studentId: widget.profile!.uid),
                          )),
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: const Text('Your sessions'),
                ),
              ),
              const Text('FIND SUPPORT',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1469FF))),
              const SizedBox(height: 12),
              const Text('Talk to someone',
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF14223B),
                      letterSpacing: -0.5)),
              const SizedBox(height: 10),
              const Text('Find campus support on your terms.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF7C8798))),
              const SizedBox(height: 16),
              TextField(
                key: ValueKey(widget.profile?.uid),
                controller: _search,
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'Search support options',
                  prefixIcon:
                      const Icon(Icons.search, color: Color(0xFF1469FF)),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: const Color(0xFFD9D9D9),
                    borderRadius: BorderRadius.circular(22)),
                child: const Text(
                    'Your privacy preference applies to new conversations. Existing conversations keep their saved display name. Replies depend on counsellor working hours.',
                    style: TextStyle(
                        fontSize: 12, height: 1.6, color: Color(0xFF14223B))),
              ),
              if (!hasConnection)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                      'Chat is unavailable. Sign in and reconnect to load counsellors and saved conversations.'),
                ),
              if (hasConnection) ...[
                const SizedBox(height: 18),
                const Text('Your conversations',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                if (conversationSnapshot.hasError)
                  _retry(
                      'Unable to load your conversations.',
                      () => setState(() => _conversations = widget.messaging!
                          .watchConversations(widget.profile!.uid,
                              role: 'student'))),
                if (!conversationSnapshot.hasError &&
                    conversationSnapshot.connectionState ==
                        ConnectionState.waiting)
                  const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator())),
                if (!conversationSnapshot.hasError &&
                    conversationSnapshot.connectionState !=
                        ConnectionState.waiting &&
                    conversations.isEmpty)
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                          'No conversations yet. Choose a counsellor below.')),
                if (!conversationSnapshot.hasError)
                  for (final conversation in filteredConversations)
                    Card(
                      color: Colors.white,
                      child: ListTile(
                        title: Text(conversation.counsellorName),
                        subtitle: Text(
                            conversation.lastMessage.isEmpty
                                ? 'Open your conversation'
                                : conversation.lastMessage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        trailing: conversation.isUnreadFor(widget.profile!.uid)
                            ? const Text('Unread',
                                style: TextStyle(color: Color(0xFF1469FF)))
                            : null,
                        onTap: () => setState(() {
                          _selectedConversationId = conversation.id;
                          _selectedCounsellorName = conversation.counsellorName;
                          _selectedCounsellorId = conversation.counsellorId;
                        }),
                      ),
                    ),
                const SizedBox(height: 18),
                const Text('Campus counsellors',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF14223B))),
                const SizedBox(height: 10),
                if (counsellorSnapshot.hasError)
                  _retry(
                      'Unable to load counsellors.',
                      () => setState(() =>
                          _counsellors = widget.messaging!.watchCounsellors())),
                if (!counsellorSnapshot.hasError &&
                    counsellorSnapshot.connectionState ==
                        ConnectionState.waiting)
                  const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator())),
                if (!counsellorSnapshot.hasError &&
                    counsellorSnapshot.connectionState !=
                        ConnectionState.waiting &&
                    counsellors.isEmpty)
                  const Text(
                      'No counsellors are listed right now. Check the campus resources below.'),
                if (!counsellorSnapshot.hasError)
                  for (final counsellor in filteredCounsellors)
                    _counsellor(counsellor),
                if (_query.isNotEmpty &&
                    filteredCounsellors.isEmpty &&
                    filteredConversations.isEmpty)
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                          'No support options found. Try another search.')),
              ],
              if (_openError != null)
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Semantics(
                        liveRegion: true,
                        child: Text(_openError!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error)))),
              if (_matches(
                  'Campus wellbeing resources student guidance university contacts')) ...[
                const SizedBox(height: 18),
                const Text('Campus resources',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                Material(
                  color: const Color(0xFFFF6A13),
                  borderRadius: BorderRadius.circular(22),
                  child: ListTile(
                    leading: const Icon(Icons.menu_book_outlined,
                        color: Color(0xFF14223B)),
                    title: const Text('Wellbeing resources',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                    subtitle: const Text(
                        'Student guidance and university wellbeing contacts.',
                        style:
                            TextStyle(color: Color(0xFF14223B), fontSize: 12)),
                    onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (context) => StudentResourcesScreen(
                                wellbeing: widget.wellbeing))),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _retry(String message, VoidCallback retry) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(message),
        TextButton(onPressed: retry, child: const Text('Retry')),
      ],
    );
  }

  Widget _counsellor(CounsellorProfile counsellor) {
    final start = _workingTime(counsellor.workingStartMinutes);
    final end = _workingTime(counsellor.workingEndMinutes);
    final hours = '$start–$end';
    final opening = _openingCounsellorId == counsellor.uid;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: const Color(0xFFFFB04F),
          borderRadius: BorderRadius.circular(22)),
      child: Row(children: [
        const CircleAvatar(
            radius: 21,
            backgroundColor: Color(0xFFF9EBCB),
            child: Icon(Icons.person, color: Color(0xFF14223B), size: 28)),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(counsellor.displayName,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF14223B))),
            const SizedBox(height: 8),
            Text(
                '${counsellor.isOnDuty ? 'On duty' : 'Off duty'} · Working hours $hours',
                style: const TextStyle(fontSize: 12, color: Color(0xFF5B563F))),
            const SizedBox(height: 6),
            FilledButton(
              onPressed: _openingCounsellorId != null
                  ? null
                  : () => _openChat(counsellor),
              style: FilledButton.styleFrom(
                  backgroundColor: counsellor.isOnDuty
                      ? const Color(0xFF1469FF)
                      : Colors.white,
                  foregroundColor: const Color(0xFF14223B)),
              child: Text(opening ? 'Opening...' : 'Open conversation',
                  textAlign: TextAlign.center),
            ),
          ]),
        ),
      ]),
    );
  }

  String _workingTime(int minutes) {
    final hour = (minutes ~/ 60).toString().padLeft(2, '0');
    final minute = (minutes % 60).toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
