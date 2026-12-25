import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/account.dart';
import '../state/account.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/settings_group.dart';

String syncNote({required bool failed}) =>
    failed ? 'Chưa đồng bộ được, app sẽ tự thử lại' : 'Đang đồng bộ';

/// Tài khoản đang đăng nhập: đăng xuất hoặc xoá.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(accountActionsProvider).signOut();
    } on AccountFailure {
      if (context.mounted) showNotice(context, 'Chưa đăng xuất được.');
      return;
    }
    if (!context.mounted) return;
    showNotice(context, 'Đã đăng xuất. Thành phố vẫn còn trên máy này.');
    Navigator.of(context).pop();
  }

  Future<void> _delete(BuildContext context, Account account) async {
    final deleted = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteDialog(account),
    );
    if (deleted != true || !context.mounted) return;
    showNotice(context, 'Đã xoá tài khoản.');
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
                const Expanded(child: Text('Tài khoản', style: AppText.title)),
                TextAction(
                  'Xong',
                  bold: true,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            if (account != null) ...[
              SettingsGroup('Đang đăng nhập', [
                SettingsRow(
                  label: account.email,
                  note: syncNote(failed: ref.watch(syncFailedProvider)),
                ),
              ]),
              const SizedBox(height: 10),
              Text(
                'Tài khoản lưu danh sách thành phố và đơn vị đo. Vị trí của '
                'máy và cài đặt thông báo chỉ nằm trên máy này.',
                style: AppText.caption.tertiary,
              ),
              SettingsGroup('Quản lý', [
                SettingsRow(
                  label: 'Đăng xuất',
                  onTap: () => _signOut(context, ref),
                ),
                SettingsRow(
                  label: 'Xoá tài khoản',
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
        AccountProblem.wrongPassword => 'Mật khẩu chưa đúng.',
        AccountProblem.other => 'Chưa xoá được. Bạn thử lại sau.',
        final problem => problem.message,
      };
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: AppColors.surfaceGroup,
    title: const Text('Xoá tài khoản?', style: AppText.subtitle),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        Text(
          widget.account.hasPassword
              ? 'Dữ liệu trên tài khoản sẽ mất hẳn, không lấy lại được. Thành '
                    'phố trên máy này vẫn còn. Nhập mật khẩu để xác nhận.'
              : 'Dữ liệu trên tài khoản sẽ mất hẳn, không lấy lại được. Thành '
                    'phố trên máy này vẫn còn. Google sẽ hỏi lại tài khoản để '
                    'xác nhận.',
          style: AppText.small.secondary,
        ),
        if (widget.account.hasPassword)
          FormInput(
            label: 'Mật khẩu',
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
        'Hủy',
        onPressed: _busy ? null : () => Navigator.of(context).pop(false),
      ),
      TextAction(
        _busy ? 'Đang xoá' : 'Xoá',
        bold: true,
        color: AppColors.dangerText,
        onPressed: _busy ? null : _delete,
      ),
    ],
  );
}
