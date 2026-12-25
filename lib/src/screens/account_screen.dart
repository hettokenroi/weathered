import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/account.dart';
import '../state/account.dart';
import '../theme.dart';
import '../utils/language.dart';
import '../widgets/common.dart';
import '../widgets/settings_group.dart';

String syncNote({required bool failed}) => failed
    ? tr(
        'Chưa đồng bộ được, app sẽ tự thử lại',
        'Couldn’t sync. The app will try again',
      )
    : tr('Đang đồng bộ', 'Syncing');

/// Tài khoản đang đăng nhập: đăng xuất hoặc xoá.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(accountActionsProvider).signOut();
    } on AccountFailure {
      if (context.mounted) {
        showNotice(context, tr('Chưa đăng xuất được.', 'Couldn’t sign out.'));
      }
      return;
    }
    if (!context.mounted) return;
    showNotice(
      context,
      tr(
        'Đã đăng xuất. Thành phố vẫn còn trên máy này.',
        'Signed out. Your cities are still on this device.',
      ),
    );
    Navigator.of(context).pop();
  }

  Future<void> _delete(BuildContext context, Account account) async {
    final deleted = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteDialog(account),
    );
    if (deleted != true || !context.mounted) return;
    showNotice(context, tr('Đã xoá tài khoản.', 'Account deleted.'));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider).valueOrNull;
    final inset = sideInset(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(inset, 4, inset, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(tr('Tài khoản', 'Account'), style: AppText.title),
                ),
                TextAction(
                  tr('Xong', 'Done'),
                  bold: true,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            if (account != null) ...[
              SettingsGroup(tr('Đang đăng nhập', 'Signed in as'), [
                SettingsRow(
                  label: account.email,
                  note: syncNote(failed: ref.watch(syncFailedProvider)),
                ),
              ]),
              const SizedBox(height: 10),
              Text(
                tr(
                  'Tài khoản lưu danh sách thành phố và đơn vị đo. Vị trí của '
                      'máy, ngôn ngữ và cài đặt thông báo chỉ nằm trên máy này.',
                  'Your account keeps your cities and units. Location, '
                      'language and notification settings stay on this device.',
                ),
                style: AppText.caption.tertiary,
              ),
              SettingsGroup(tr('Quản lý', 'Manage'), [
                SettingsRow(
                  label: tr('Đăng xuất', 'Sign out'),
                  onTap: () => _signOut(context, ref),
                ),
                SettingsRow(
                  label: tr('Xoá tài khoản', 'Delete account'),
                  color: AppColors.dangerText,
                  onTap: () => _delete(context, account),
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

class _DeleteDialog extends ConsumerStatefulWidget {
  const _DeleteDialog(this.account);
  final Account account;

  @override
  ConsumerState<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends ConsumerState<_DeleteDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final deleted = await ref
          .read(accountActionsProvider)
          .delete(
            widget.account,
            password: widget.account.hasPassword ? _password.text : null,
          );
      if (deleted && mounted) return Navigator.of(context).pop(true);
    } on AccountFailure catch (failure) {
      _error = switch (failure.problem) {
        AccountProblem.wrongPassword => tr(
          'Mật khẩu chưa đúng.',
          'Wrong password.',
        ),
        AccountProblem.other => tr(
          'Chưa xoá được. Bạn thử lại sau.',
          'Couldn’t delete it. Please try again later.',
        ),
        final problem => problem.message,
      };
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: AppColors.surfaceGroup,
    title: Text(
      tr('Xoá tài khoản?', 'Delete account?'),
      style: AppText.subtitle,
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        Text(
          widget.account.hasPassword
              ? tr(
                  'Dữ liệu trên tài khoản sẽ mất hẳn, không lấy lại được. '
                      'Thành phố trên máy này vẫn còn. Nhập mật khẩu để xác '
                      'nhận.',
                  'Everything saved to your account will be gone for good. '
                      'Cities on this device stay. Enter your password to '
                      'confirm.',
                )
              : tr(
                  'Dữ liệu trên tài khoản sẽ mất hẳn, không lấy lại được. '
                      'Thành phố trên máy này vẫn còn. Google sẽ hỏi lại tài '
                      'khoản để xác nhận.',
                  'Everything saved to your account will be gone for good. '
                      'Cities on this device stay. Google will ask for your '
                      'account again to confirm.',
                ),
          style: AppText.small.secondary,
        ),
        if (widget.account.hasPassword)
          FormInput(
            label: tr('Mật khẩu', 'Password'),
            controller: _password,
            obscure: true,
            autofillHints: const [AutofillHints.password],
            onSubmitted: _busy ? null : _delete,
          ),
        if (_error case final error?)
          Text(
            error,
            style: AppText.small.copyWith(color: AppColors.dangerText),
          ),
      ],
    ),
    actions: [
      TextAction(
        tr('Hủy', 'Cancel'),
        onPressed: _busy ? null : () => Navigator.of(context).pop(false),
      ),
      TextAction(
        _busy ? tr('Đang xoá', 'Deleting') : tr('Xoá', 'Delete'),
        bold: true,
        color: AppColors.dangerText,
        onPressed: _busy ? null : _delete,
      ),
    ],
  );
}
