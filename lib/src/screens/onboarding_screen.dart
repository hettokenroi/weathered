import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/location_service.dart';
import '../state/account.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../utils/language.dart';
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
      topBar: const Align(
        alignment: Alignment.centerRight,
        child: SizedBox(width: 128, child: _LanguageSwitch()),
      ),
      title: tr(
        'Xem thời tiết nơi bạn đang\u00A0ở',
        'See the weather where you\u00A0are',
      ),
      text: tr(
        'App chỉ cần vị trí gần đúng để lấy dự báo. Bạn có thể tắt trong '
            'Cài đặt bất cứ lúc nào.',
        'The app only needs your approximate location for the forecast. You '
            'can turn it off in Settings at any time.',
      ),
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
                    tr('Mở cài đặt của máy', 'Open device settings'),
                    onPressed: () =>
                        ref.read(locationServiceProvider).openSettings(problem),
                  ),
              ],
            ),
          ),
        BigButton(
          tr('Dùng vị trí của tôi', 'Use my location'),
          primary: true,
          busy: _busy,
          onPressed: _useLocation,
        ),
        BigButton(
          tr('Tự chọn thành phố', 'Choose a city'),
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
                '${tr('Đã đăng nhập:', 'Signed in as')} ${account.email}',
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
              tr('Đã có tài khoản? Đăng nhập', 'Have an account? Sign in'),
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

/// Đổi tiếng ngay ở màn đầu, vì lúc này chưa vào được Cài đặt.
class _LanguageSwitch extends ConsumerWidget {
  const _LanguageSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(userProvider.select((user) => user.settings));
    return Segmented(
      labels: [for (final each in AppLanguage.values) each.short],
      selected: settings.language.index,
      onChanged: (index) => ref
          .read(userProvider.notifier)
          .setSettings(settings.copyWith(language: AppLanguage.values[index])),
    );
  }
}
