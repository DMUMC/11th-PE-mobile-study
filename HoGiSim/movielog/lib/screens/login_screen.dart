import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/storage/email_preferences.dart';
import '../data/models/login_models.dart';
import '../theme/app_colors.dart';
import '../view_models/auth_view_model.dart';
import '../widgets/movielog_button.dart';
import 'sign_up_screen.dart' show SignUpValidators;

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _remember = false;
  bool _emailEdited = false;
  bool _hidePassword = true;
  bool _showLoginError = false;
  late final AuthViewModel _auth;
  late final EmailPreferences _preferences;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthViewModel>();
    _showLoginError = _auth.loginError != null;
    _preferences = context.read<EmailPreferences>();
    _loadEmail();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _auth.consumeSessionExpired()) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('세션이 만료되었습니다. 다시 로그인해 주세요.')),
          );
      }
    });
  }

  Future<void> _loadEmail() async {
    try {
      final email = await _preferences.read();
      if (!mounted || _emailEdited || email == null) return;
      setState(() {
        _email.text = email;
        _remember = true;
      });
    } catch (_) {
      // Remembering an email is optional and independent of sign-in.
    }
  }

  Future<void> _submit() async {
    if (_auth.status != AuthStatus.signedOut ||
        !_form.currentState!.validate()) {
      return;
    }
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final remember = _remember;
    setState(() => _showLoginError = true);
    final success = await _auth.login(
      LoginRequest(email: email, password: _password.text),
    );
    if (!success) return;
    if (mounted) _password.clear();
    try {
      await _preferences.save(remember ? email : null);
    } catch (_) {
      // The authenticated session does not depend on the email preference.
    }
  }

  void _clearError() {
    if (_showLoginError) setState(() => _showLoginError = false);
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final pending = auth.status == AuthStatus.signingIn;
    return PopScope(
      canPop: !pending,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Image.asset('assets/logos/movielog_logo.png', height: 70),
                      const SizedBox(height: 24),
                      Text(
                        '로그인',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 32),
                      TextFormField(
                        key: const Key('loginEmail'),
                        controller: _email,
                        enabled: !pending,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: '이메일',
                          border: OutlineInputBorder(),
                        ),
                        validator: SignUpValidators.email,
                        onChanged: (_) {
                          _emailEdited = true;
                          _clearError();
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        key: const Key('loginPassword'),
                        controller: _password,
                        enabled: !pending,
                        obscureText: _hidePassword,
                        enableSuggestions: false,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: '비밀번호',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            tooltip: _hidePassword ? '비밀번호 표시' : '비밀번호 숨기기',
                            onPressed: pending
                                ? null
                                : () => setState(
                                    () => _hidePassword = !_hidePassword,
                                  ),
                            icon: Icon(
                              _hidePassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                        validator: (value) =>
                            value?.isNotEmpty == true ? null : '비밀번호를 입력해 주세요.',
                        onChanged: (_) => _clearError(),
                        onFieldSubmitted: (_) => _submit(),
                      ),
                      CheckboxListTile(
                        key: const Key('rememberEmail'),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: const Text('이메일 저장'),
                        value: _remember,
                        onChanged: pending
                            ? null
                            : (value) => setState(() {
                                _emailEdited = true;
                                _remember = value ?? false;
                              }),
                      ),
                      if (_showLoginError && auth.loginError != null) ...[
                        Text(
                          auth.loginError!,
                          style: const TextStyle(color: AppColors.error),
                        ),
                        const SizedBox(height: 12),
                      ],
                      MovieLogButton(
                        key: const Key('loginSubmit'),
                        label: '로그인',
                        height: 52,
                        isLoading: pending,
                        onPressed: pending ? null : _submit,
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: pending
                            ? null
                            : () => context.push('/signup'),
                        child: const Text('회원가입'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
