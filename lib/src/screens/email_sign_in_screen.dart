import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/account.dart';
import '../state/account.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Đăng nhập hoặc tạo tài khoản bằng email. Trả về true khi xong.
class EmailSignInScreen extends ConsumerStatefulWidget {
  const EmailSignInScreen({super.key});

  @override
  ConsumerState<EmailSignInScreen> createState() => _EmailSignInScreenState();
}

class _EmailSignInScreenState extends ConsumerState<EmailSignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _creating = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  AccountService get _accounts =>
      ref.read(backendProvider).requireValue!.accounts;

  /// Chạy [action], hiện lỗi ngay dưới ô nhập. Trả về true nếu thành công.
  Future<bool> _run(Future<void> Function(String email) action) async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = AccountProblem.badEmail.message);
      return false;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(email);
      return true;
    } on AccountFailure catch (failure) {
      _error = failure.problem.message;
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    final password = _password.text;
    if (_email.text.contains('@') && password.isEmpty) {
      setState(() => _error = 'Bạn nhập mật khẩu giúp.');
      return;
    }
    final ok = await _run(
      (email) => _creating
          ? _accounts.createWithEmail(email, password)
          : _accounts.signInWithEmail(email, password),
    );
    if (!ok || !mounted) return;
    // Để máy hỏi lưu mật khẩu.
    TextInput.finishAutofillContext();
    Navigator.of(context).pop(true);
  }

  Future<void> _forgot() async {
    final ok = await _run((email) => _accounts.sendPasswordReset(email));
    if (!ok || !mounted) return;
    showNotice(
      context,
      'Nếu email này có tài khoản, thư đặt lại mật khẩu sẽ tới trong ít phút. '
      'Bạn xem cả mục thư rác.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final inset = sideInset(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(inset, 4, inset, 24),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextAction(
                'Hủy',
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _creating ? 'Tạo tài khoản' : 'Đăng nhập bằng email',
              style: AppText.title,
            ),
            const SizedBox(height: 20),
            AutofillGroup(
              child: Column(
                spacing: 14,
                children: [
                  FormInput(
                    label: 'Email',
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                  ),
                  FormInput(
                    label: 'Mật khẩu',
                    note: _creating ? 'Ít nhất 6 ký tự' : null,
                    controller: _password,
                    obscure: true,
                    autofillHints: [
                      _creating
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
                    onSubmitted: _busy ? null : _submit,
                  ),
                ],
              ),
            ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: AppText.small.copyWith(color: AppColors.dangerText),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            BigButton(
              _creating ? 'Tạo tài khoản' : 'Đăng nhập',
              primary: true,
              busy: _busy,
              onPressed: _submit,
            ),
            const SizedBox(height: 8),
            TextAction(
              _creating
                  ? 'Đã có tài khoản? Đăng nhập'
                  : 'Chưa có tài khoản? Tạo mới',
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _creating = !_creating;
                      _error = null;
                    }),
            ),
            if (!_creating)
              TextAction('Quên mật khẩu?', onPressed: _busy ? null : _forgot),
          ],
        ),
      ),
    );
  }
}
