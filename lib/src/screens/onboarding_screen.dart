import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/location_service.dart';
import '../state/account.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';
import '../widgets/sky.dart';
import 'home_screen.dart' show locationHelp;
import 'intro_layout.dart';
import 'search_screen.dart';
import 'sign_in_screen.dart';

/// Màn đầu tiên khi chưa có thành phố nào.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  bool _busy = false;
  LocationProblem? _problem;

  Future<void> _useLocation() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await ref.read(currentPlaceProvider.notifier).turnOn();
    } on LocationFailure catch (failure) {
      if (mounted) setState(() => _problem = failure.problem);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final problem = _problem;
    final backend = ref.watch(backendProvider);
    final account = ref.watch(accountProvider).valueOrNull;
    return IntroLayout(
      look: SkyLook.dawn,
      art: WeatherArt.partlySunny,
      title: 'Xem thời tiết nơi bạn đang\u00A0ở',
      text:
          'App chỉ cần vị trí gần đúng để lấy dự báo. Bạn có thể tắt trong '
          'Cài đặt bất cứ lúc nào.',
      actions: [
        if (problem != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceGroup,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(locationHelp(problem), style: AppText.small),
                if (!kIsWeb &&
                    (problem == LocationProblem.blocked ||
                        problem == LocationProblem.off))
                  TextAction(
                    'Mở cài đặt của máy',
                    onPressed: () =>
                        ref.read(locationServiceProvider).openSettings(problem),
                  ),
              ],
            ),
          ),
        BigButton(
          'Dùng vị trí của tôi',
          primary: true,
          busy: _busy,
          onPressed: _useLocation,
        ),
        BigButton(
          'Tự chọn thành phố',
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const SearchScreen())),
        ),
        // Đang kết nối thì giữ sẵn chỗ, để hai nút trên không bị đẩy lên.
        if (account != null)
          SizedBox(
            height: 48,
            child: Center(
              child: Text(
                'Đã đăng nhập: ${account.email}',
                style: AppText.small,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
        else if (backend.isLoading || backend.valueOrNull != null)
          Visibility.maintain(
            visible: !backend.isLoading,
            child: TextAction(
              'Đã có tài khoản? Đăng nhập',
              color: AppColors.textPrimary,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SignInScreen()),
              ),
            ),
          ),
      ],
    );
  }
}
