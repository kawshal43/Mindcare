import 'package:flutter/material.dart';

class AdminPasswordResetDialog extends StatefulWidget {
  const AdminPasswordResetDialog(
      {super.key, required this.resetPassword, required this.initialEmail});

  final Future<void> Function(String email) resetPassword;
  final String initialEmail;

  @override
  State<AdminPasswordResetDialog> createState() =>
      _AdminPasswordResetDialogState();
}

class _AdminPasswordResetDialogState extends State<AdminPasswordResetDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  bool _isSending = false;
  bool _sent = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendReset() async {
    if (_isSending || !_formKey.currentState!.validate()) return;
    setState(() {
      _isSending = true;
      _error = null;
    });
    try {
      await widget.resetPassword(_emailController.text.trim());
      if (mounted) setState(() => _sent = true);
    } catch (_) {
      if (mounted) {
        setState(() =>
            _error = 'Could not send a reset link. Please try again later.');
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reset password'),
      scrollable: true,
      content: SizedBox(
        width: 400,
        child: _sent
            ? const Text(
                'If an account uses this address, a reset link has been sent. Check your inbox.')
            : Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      key: const ValueKey('admin-reset-email'),
                      controller: _emailController,
                      enabled: !_isSending,
                      keyboardType: TextInputType.emailAddress,
                      decoration:
                          const InputDecoration(labelText: 'Email address'),
                      validator: (value) {
                        final email = (value ?? '').trim();
                        if (email.length > 254 ||
                            !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                .hasMatch(email)) {
                          return 'Enter a valid email address.';
                        }
                        return null;
                      },
                    ),
                    if (_error != null)
                      Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(_error!)),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close')),
        if (!_sent)
          FilledButton(
              onPressed: _isSending ? null : _sendReset,
              child: Text(_isSending ? 'Sending...' : 'Send reset link')),
      ],
    );
  }
}
