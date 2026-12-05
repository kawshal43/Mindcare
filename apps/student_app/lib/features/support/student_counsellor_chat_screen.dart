import 'package:flutter/material.dart';

typedef ChatMessage = ({String text, bool fromStudent, DateTime time});

class StudentCounsellorChatScreen extends StatefulWidget {
  const StudentCounsellorChatScreen({
    super.key,
    required this.counsellor,
    required this.available,
    required this.messages,
    required this.onBack,
  });

  final String counsellor;
  final bool available;
  final List<ChatMessage> messages;
  final VoidCallback onBack;

  @override
  State<StudentCounsellorChatScreen> createState() =>
      _StudentCounsellorChatScreenState();
}

class _StudentCounsellorChatScreenState
    extends State<StudentCounsellorChatScreen> {
  static const _blue = Color(0xFF1469FF);
  static const _ink = Color(0xFF14223B);
  static const _muted = Color(0xFF7C8798);
  final _message = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _message.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final text = _message.text.trim();
    if (text.isEmpty) return;
    setState(() {
      widget.messages
          .add((text: text, fromStudent: true, time: DateTime.now()));
    });
    _message.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Widget _notice(String text, {bool warning = false}) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: warning ? const Color(0xFFFF5598) : const Color(0xFFEAF0FF),
          borderRadius: BorderRadius.circular(19),
        ),
        child: Row(children: [
          Icon(warning ? Icons.warning_amber_rounded : Icons.shield_outlined,
              color: warning ? _ink : _blue, size: 20),
          const SizedBox(width: 10),
          Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 12,
                      height: 1.6,
                      color: warning ? _ink : _muted))),
        ]),
      );

  Widget _bubble(ChatMessage message) {
    return Align(
      alignment:
          message.fromStudent ? Alignment.centerRight : Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: 0.86,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: message.fromStudent ? _blue : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(21),
              topRight: const Radius.circular(21),
              bottomLeft: Radius.circular(message.fromStudent ? 21 : 5),
              bottomRight: Radius.circular(message.fromStudent ? 5 : 21),
            ),
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(message.text,
                style: TextStyle(
                    fontSize: 13,
                    height: 1.7,
                    color: message.fromStudent ? Colors.white : _ink)),
            const SizedBox(height: 8),
            Text(
                '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(message.time))}${message.fromStudent ? " · Preview" : " · Sample"}',
                style: TextStyle(
                    fontSize: 10,
                    color: message.fromStudent ? Colors.white70 : _muted)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) widget.onBack();
      },
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: LayoutBuilder(builder: (context, constraints) {
              return Column(children: [
                ConstrainedBox(
                  constraints:
                      BoxConstraints(maxHeight: constraints.maxHeight * 0.5),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                    child: Column(children: [
                      Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                              onPressed: widget.onBack,
                              icon: const Icon(Icons.arrow_back, size: 20),
                              label: const Text('Back'),
                              style: TextButton.styleFrom(
                                  foregroundColor: _ink,
                                  padding: EdgeInsets.zero))),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(23)),
                        child: Row(children: [
                          const CircleAvatar(
                              radius: 28,
                              backgroundColor: Color(0xFFF9EBCB),
                              child: Icon(Icons.person, color: _ink, size: 34)),
                          const SizedBox(width: 14),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(widget.counsellor,
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: _ink)),
                                const SizedBox(height: 6),
                                Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                        color: const Color(0xFFFFB04F),
                                        borderRadius:
                                            BorderRadius.circular(20)),
                                    child: Text(
                                        widget.available
                                            ? '◷ Available · sample'
                                            : '◷ Away · sample',
                                        style: const TextStyle(
                                            fontSize: 10, color: _ink))),
                                const SizedBox(height: 8),
                                const Text('Anonymous · Confidential',
                                    style:
                                        TextStyle(fontSize: 12, color: _muted)),
                                const SizedBox(height: 6),
                                const Text('Wellbeing support',
                                    style:
                                        TextStyle(fontSize: 12, color: _muted)),
                              ])),
                        ]),
                      ),
                    ]),
                  ),
                ),
                Expanded(
                    child: ListView(
                  controller: _scroll,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                  children: [
                    const SizedBox(height: 12),
                    _notice(
                        'Your name is hidden in chat. Safety concerns may require additional support.'),
                    const SizedBox(height: 12),
                    if (widget.messages.isEmpty)
                      _notice(widget.available
                          ? 'Start a conversation below. This is a chat preview.'
                          : 'This counsellor is away. You can compose a preview message below.'),
                    for (final message in widget.messages) _bubble(message),
                    const SizedBox(height: 4),
                    _notice(
                        'Preview only. Messages are not sent or monitored. This is not an emergency service.',
                        warning: true),
                  ],
                )),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                            child: TextField(
                          controller: _message,
                          minLines: 1,
                          maxLines: 4,
                          textCapitalization: TextCapitalization.sentences,
                          style: const TextStyle(fontSize: 13, color: _ink),
                          decoration: InputDecoration(
                            hintText: 'Type a message...',
                            hintStyle:
                                const TextStyle(fontSize: 13, color: _muted),
                            prefixIcon: const Icon(Icons.chat_bubble_outline,
                                color: _muted, size: 20),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 16),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(28),
                                borderSide: BorderSide.none),
                          ),
                        )),
                        const SizedBox(width: 12),
                        IconButton.filled(
                          tooltip: 'Add preview message',
                          onPressed: _send,
                          style: IconButton.styleFrom(
                              backgroundColor: _blue,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(54, 54)),
                          icon: const Icon(Icons.send_outlined, size: 25),
                        ),
                      ]),
                ),
              ]);
            }),
          ),
        ),
      ),
    );
  }
}
