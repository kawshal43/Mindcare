import 'package:flutter/material.dart';
import 'student_counsellor_chat_screen.dart';

class StudentSupportScreen extends StatefulWidget {
  const StudentSupportScreen({super.key});

  @override
  State<StudentSupportScreen> createState() => _StudentSupportScreenState();
}

class _StudentSupportScreenState extends State<StudentSupportScreen> {
  static const _blue = Color(0xFF1469FF);
  static const _ink = Color(0xFF14223B);
  static const _muted = Color(0xFF7C8798);
  String _query = '';
  String? _selectedCounsellor;
  bool _available = true;
  Map<String, List<ChatMessage>>? _sessionChats;
  Map<String, List<ChatMessage>> get _chats => _sessionChats ??= {};

  void _openChat(String name, bool available) {
    _chats.putIfAbsent(name, () => []);
    setState(() {
      _selectedCounsellor = name;
      _available = available;
    });
  }

  bool _matches(String text) => text.toLowerCase().contains(_query);

  void _preview(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedCounsellor != null) {
      return StudentCounsellorChatScreen(
        key: ValueKey(_selectedCounsellor),
        counsellor: _selectedCounsellor!,
        available: _available,
        messages: _chats[_selectedCounsellor!]!,
        onBack: () => setState(() => _selectedCounsellor = null),
      );
    }
    final showA = _matches('Campus counsellor A Available anonymous chat');
    final showB = _matches('Campus counsellor B Away leave a message');
    final showResources = _matches(
        'Campus wellbeing resources student guidance university contacts');
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            children: [
              const Text('FIND SUPPORT',
                  style: TextStyle(
                      fontSize: 10, fontWeight: FontWeight.w700, color: _blue)),
              const SizedBox(height: 12),
              const Text('Talk to someone',
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                      letterSpacing: -0.5)),
              const SizedBox(height: 10),
              const Text('Find campus support on your terms.',
                  style: TextStyle(fontSize: 12, color: _muted)),
              const SizedBox(height: 16),
              TextField(
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
                style: const TextStyle(fontSize: 13, color: _ink),
                decoration: InputDecoration(
                  hintText: 'Search support options',
                  hintStyle: const TextStyle(fontSize: 13, color: _muted),
                  prefixIcon: const Icon(Icons.search, color: _blue),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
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
                child: Row(children: [
                  _icon(Icons.shield_outlined, const Color(0xFFD9D9D9)),
                  const SizedBox(width: 12),
                  const Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('A safe space to talk',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _ink)),
                        SizedBox(height: 8),
                        Text(
                            'Chat without showing your name. Safety concerns may need follow-up.',
                            style: TextStyle(
                                fontSize: 12, height: 1.6, color: _muted)),
                      ])),
                ]),
              ),
              const SizedBox(height: 18),
              if (showA || showB) ...[
                const Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      Text('Campus counsellors',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: _ink)),
                      Text('Sample statuses',
                          style: TextStyle(fontSize: 10, color: _blue)),
                    ]),
                const SizedBox(height: 10),
                if (showA) _counsellor('Campus counsellor A', true),
                if (showB) _counsellor('Campus counsellor B', false),
              ],
              if (showResources) ...[
                const SizedBox(height: 8),
                const Text('Campus resources',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: _ink)),
                const SizedBox(height: 10),
                Material(
                    color: const Color(0xFFFF6A13),
                    borderRadius: BorderRadius.circular(22),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _preview('Wellbeing resources',
                          'Student guidance and university wellbeing contacts will be available once campus resources are connected.'),
                      child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(children: [
                            _icon(Icons.menu_book_outlined, _ink),
                            const SizedBox(width: 12),
                            const Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text('Wellbeing resources',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13)),
                                  SizedBox(height: 8),
                                  Text(
                                      'Student guidance and university wellbeing contacts.',
                                      style: TextStyle(
                                          color: _ink,
                                          fontSize: 12,
                                          height: 1.6)),
                                ])),
                          ])),
                    )),
              ],
              if (!showA && !showB && !showResources)
                const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text('No support options found. Try another search.',
                        style: TextStyle(color: _muted))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _icon(IconData icon, Color color) => Container(
        padding: const EdgeInsets.all(10),
        decoration:
            const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
        child: Icon(icon, color: color, size: 23),
      );

  Widget _counsellor(String name, bool available) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: const Color(0xFFFFB04F),
          borderRadius: BorderRadius.circular(22)),
      child: Row(children: [
        CircleAvatar(
            radius: 21,
            backgroundColor:
                available ? const Color(0xFFF9EBCB) : const Color(0xFFDAEEDF),
            child: const Icon(Icons.person, color: _ink, size: 28)),
        const SizedBox(width: 12),
        Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              Text(name,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600, color: _ink)),
              const SizedBox(height: 8),
              Text(available ? 'Available · sample' : 'Away · sample',
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xFF5B563F))),
              const SizedBox(height: 6),
              FilledButton(
                onPressed: () => _openChat(name, available),
                style: FilledButton.styleFrom(
                    backgroundColor: available ? _blue : Colors.white,
                    foregroundColor:
                        available ? Colors.white : const Color(0xFF757575),
                    minimumSize: const Size.fromHeight(42),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12)),
                child: Text(
                    available ? 'Start anonymous chat' : 'Leave a message',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            ])),
      ]),
    );
  }
}
