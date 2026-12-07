import 'package:flutter/material.dart';
import 'package:mindcare_data/mindcare_data.dart';

import 'student_auth_message.dart';
import 'student_login_screen.dart';

class StudentRegistrationScreen extends StatefulWidget {
  const StudentRegistrationScreen({super.key, this.auth});

  final MindCareAuth? auth;

  @override
  State<StudentRegistrationScreen> createState() =>
      _StudentRegistrationScreenState();
}

class _StudentRegistrationScreenState extends State<StudentRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _studentName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _acceptedTerms = false;
  bool _showTermsError = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _studentName.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Widget _field({
    required String label,
    required String hint,
    required IconData icon,
    required FormFieldValidator<String> validator,
    bool password = false,
    TextEditingController? controller,
    TextInputType? keyboardType,
    List<String>? autofillHints,
    TextInputAction textInputAction = TextInputAction.next,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF14223B))),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            enabled: !_isSubmitting,
            obscureText: password,
            autocorrect: false,
            enableSuggestions: !password,
            keyboardType: keyboardType,
            autofillHints: autofillHints,
            textInputAction: textInputAction,
            validator: validator,
            style: const TextStyle(fontSize: 13, color: Color(0xFF14223B)),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle:
                  const TextStyle(fontSize: 13, color: Color(0xFF7C8798)),
              prefixIcon: Icon(icon, size: 21, color: const Color(0xFF7C8798)),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(17)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(17),
                borderSide: const BorderSide(color: Color(0xFFEBF0FA)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(17),
                borderSide: const BorderSide(color: Color(0xFF1469FF)),
              ),
              errorMaxLines: 2,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }
    FocusScope.of(context).unfocus();
    final isValid = _formKey.currentState?.validate() ?? false;
    setState(() {
      _showTermsError = !_acceptedTerms;
    });
    if (!isValid || !_acceptedTerms) {
      return;
    }

    final auth = widget.auth;
    if (auth == null) {
      setState(() => _errorMessage =
          'Registration is unavailable. Please try again later.');
      return;
    }
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      await auth.registerStudent(
          _studentName.text.trim(), _email.text.trim(), _password.text);
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = studentAuthMessage(error));
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F0EC),
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(24, 48, 24, 52),
                        child: Text('Create your account',
                            style: TextStyle(
                                color: Color(0xFF14223B),
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.7)),
                      ),
                      Container(
                        padding: EdgeInsets.fromLTRB(24, 42, 24,
                            32 + MediaQuery.paddingOf(context).bottom),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          borderRadius:
                              BorderRadius.vertical(top: Radius.circular(32)),
                        ),
                        child: Form(
                          key: _formKey,
                          child: AutofillGroup(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _field(
                                        label: 'Full name',
                                        controller: _studentName,
                                        hint: 'Enter your full name',
                                        icon: Icons.person_outline,
                                        keyboardType: TextInputType.name,
                                        autofillHints: const [
                                          AutofillHints.name
                                        ],
                                        validator: (value) {
                                          final name = value?.trim() ?? '';
                                          if (name.isEmpty) {
                                            return 'Enter your full name';
                                          }
                                          if (name.length > 80) {
                                            return 'Use 80 characters or fewer for your name';
                                          }
                                          return null;
                                        },
                                      ),
                                      _field(
                                        label: 'University email',
                                        controller: _email,
                                        hint: 'name@university.ac.lk',
                                        icon: Icons.mail_outline,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        autofillHints: const [
                                          AutofillHints.email
                                        ],
                                        validator: (value) => RegExp(
                                                    r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                                .hasMatch(value?.trim() ?? '')
                                            ? null
                                            : 'Enter a valid university email',
                                      ),
                                      _field(
                                        label: 'Password',
                                        hint: 'Create a secure password',
                                        icon: Icons.lock_outline,
                                        password: true,
                                        controller: _password,
                                        autofillHints: const [
                                          AutofillHints.newPassword
                                        ],
                                        validator: (value) {
                                          final password = value ?? '';
                                          return password.length >= 8 &&
                                                  RegExp(r'[0-9]')
                                                      .hasMatch(password) &&
                                                  RegExp(r'[^\w\s]|_')
                                                      .hasMatch(password)
                                              ? null
                                              : 'Use 8+ characters, including a number and a symbol.';
                                        },
                                      ),
                                      _field(
                                        label: 'Confirm password',
                                        hint: 'Re-enter password',
                                        icon: Icons.lock_outline,
                                        password: true,
                                        textInputAction: TextInputAction.done,
                                        validator: (value) {
                                          if (value == null || value.isEmpty) {
                                            return 'Confirm your password';
                                          }
                                          if (value != _password.text) {
                                            return 'Passwords do not match';
                                          }
                                          return null;
                                        },
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 13),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFFB04F),
                                          borderRadius:
                                              BorderRadius.circular(16),
                                        ),
                                        child: const Text(
                                          'Use 8+ characters, including a number and a symbol.',
                                          style: TextStyle(
                                              fontSize: 12,
                                              height: 1.6,
                                              color: Color(0xFF14223B)),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          SizedBox(
                                            width: 28,
                                            child: Checkbox(
                                              value: _acceptedTerms,
                                              activeColor:
                                                  const Color(0xFF1469FF),
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(5)),
                                              onChanged: (value) =>
                                                  setState(() {
                                                _acceptedTerms = value ?? false;
                                                _showTermsError = false;
                                              }),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          const Expanded(
                                            child: Text(
                                              'I agree to the Privacy Policy and Terms.',
                                              style: TextStyle(
                                                  color: Color(0xFF7C8798),
                                                  fontSize: 11),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (_showTermsError)
                                        Text('Accept the terms to continue.',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .error)),
                                    ],
                                  ),
                                ),
                                if (_errorMessage != null)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 0, 16, 12),
                                    child: Semantics(
                                      liveRegion: true,
                                      child: Text(_errorMessage!,
                                          style: TextStyle(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .error)),
                                    ),
                                  ),
                                SizedBox(
                                  child: ElevatedButton(
                                    onPressed: _isSubmitting ? null : _submit,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF1469FF),
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size.fromHeight(54),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16, vertical: 16),
                                      elevation: 0,
                                      shape: const StadiumBorder(),
                                    ),
                                    child: Text(
                                        _isSubmitting
                                            ? 'Creating account...'
                                            : 'Create account',
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600)),
                                  ),
                                ),
                                const SizedBox(height: 24),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    const Text('Already registered?',
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFF7C8798))),
                                    TextButton(
                                      onPressed: () => Navigator.of(context)
                                          .pushReplacement(
                                              MaterialPageRoute<void>(
                                        builder: (context) =>
                                            StudentLoginScreen(
                                                auth: widget.auth),
                                      )),
                                      child: const Text('Sign in',
                                          style: TextStyle(
                                              color: Color(0xFF1469FF),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
