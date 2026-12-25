import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/account.dart';
import '../state/account.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';
import '../widgets/sky.dart';
import 'email_sign_in_screen.dart';
import 'intro_layout.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  bool _busy = false;

  /// Báo rồi trả về false nếu bản này chưa dùng được tài khoản.
  bool _ready() {
    final backend = ref.read(backendProvider);
    if (backend.valueOrNull != null) return true;
    showNotice(
      context,
      backend.isLoading || backend.hasError
          ? 'Chưa kết nối được để đăng nhập. Bạn thử lại sau ít giây.'
          : 'Bản này chưa mở đăng nhập. Thành phố và cài đặt của bạn đang '
                'được lưu trên máy.',
    );
    if (backend.hasError) ref.invalidate(backendProvider);
    return false;
  }

  Future<void> _google() async {
    if (!_ready()) return;
    setState(() => _busy = true);
    try {
      final accounts = ref.read(backendProvider).requireValue!.accounts;
      if (await accounts.signInWithGoogle() && mounted) {
        return Navigator.of(context).pop();
      }
    } on AccountFailure catch (failure) {
      if (mounted) showNotice(context, failure.problem.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _email() async {
    if (!_ready()) return;
    final done = await Navigator.of(
      context,
    ).push(MaterialPageRoute<bool>(builder: (_) => const EmailSignInScreen()));
    if (done == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    // Bắt đầu kết nối ngay khi mở màn này, nếu trước đó chưa được.
    ref.watch(backendProvider);
    return IntroLayout(
      look: SkyLook.night,
      art: WeatherArt.partlyMoon,
      title: 'Giữ thành phố của bạn trên mọi máy',
      text:
          'Đăng nhập để danh sách thành phố và đơn vị đo có sẵn khi bạn đổi '
          'điện thoại.',
      actions: [
        BigButton(
          'Tiếp tục với Google',
          primary: true,
          busy: _busy,
          onPressed: _google,
        ),
        BigButton('Tiếp tục với email', onPressed: _busy ? null : _email),
        TextAction(
          'Dùng không cần tài khoản',
          color: AppColors.textPrimary,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
