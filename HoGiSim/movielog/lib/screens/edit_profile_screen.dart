import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/network/api_error.dart';
import '../data/models/member_info.dart';
import '../view_models/auth_view_model.dart';
import '../widgets/movielog_button.dart';

class EditProfileScreen extends StatelessWidget {
  const EditProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final member = auth.member;
    return member == null
        ? Scaffold(
            appBar: AppBar(title: const Text('프로필 수정')),
            body: Center(
              child: auth.memberStatus == MemberLoadStatus.error
                  ? MovieLogButton(label: '다시 시도', onPressed: auth.loadMember)
                  : const CircularProgressIndicator(),
            ),
          )
        : _ProfileEditor(member: member);
  }
}

class _ProfileEditor extends StatefulWidget {
  const _ProfileEditor({required this.member});
  final MemberInfo member;

  @override
  State<_ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<_ProfileEditor> {
  final _form = GlobalKey<FormState>();
  late final _initialNickname = widget.member.nickname;
  late final _nickname = TextEditingController(text: _initialNickname);
  bool _saving = false;
  bool _confirming = false;
  String? _serverError;

  bool get _dirty => _nickname.text.trim() != _initialNickname;

  Future<void> _requestBack() async {
    if (_saving || _confirming) return;
    if (!_dirty) {
      context.go('/my');
      return;
    }

    _confirming = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('변경 사항을 버릴까요?'),
        content: const Text('저장하지 않은 닉네임 변경은 사라집니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('계속 수정'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('나가기'),
          ),
        ],
      ),
    );
    _confirming = false;
    if (mounted && confirmed == true) context.go('/my');
  }

  Future<void> _save() async {
    if (_saving || !_dirty || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final auth = context.read<AuthViewModel>();
    final version = auth.sessionVersion;
    final nickname = _nickname.text.trim();
    setState(() {
      _saving = true;
      _serverError = null;
    });
    try {
      await auth.updateNickname(nickname);
      if (!mounted || !auth.isCurrent(version)) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('닉네임을 수정했습니다.')));
      context.go('/my');
    } catch (error) {
      if (!mounted || !auth.isCurrent(version)) return;
      final code = apiErrorCode(error);
      final message = apiErrorMessage(error);
      if (code == 'MEMBER409_1' || code == 'COMMON400') {
        setState(() => _serverError = message ?? '닉네임을 확인해 주세요.');
      } else {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(message ?? '닉네임을 저장하지 못했습니다. 다시 시도해 주세요.')),
          );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _nickname.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving && !_dirty,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _requestBack();
    },
    child: Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leading: BackButton(onPressed: _saving ? () {} : _requestBack),
        title: const Text('프로필 수정'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            TextFormField(
              initialValue: widget.member.email,
              readOnly: true,
              decoration: const InputDecoration(
                labelText: '이메일',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            Form(
              key: _form,
              child: TextFormField(
                key: const Key('profileNickname'),
                controller: _nickname,
                enabled: !_saving,
                forceErrorText: _serverError,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                decoration: const InputDecoration(
                  labelText: '닉네임',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final length = value?.trim().runes.length ?? 0;
                  return length >= 2 && length <= 12
                      ? null
                      : '닉네임은 2~12자여야 합니다.';
                },
                onChanged: (_) => setState(() => _serverError = null),
                onFieldSubmitted: (_) => _save(),
              ),
            ),
            const SizedBox(height: 24),
            MovieLogButton(
              key: const Key('saveProfileButton'),
              label: '저장',
              height: 50,
              isLoading: _saving,
              onPressed: _dirty && _serverError == null && !_saving
                  ? _save
                  : null,
            ),
          ],
        ),
      ),
    ),
  );
}
