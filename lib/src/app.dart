import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'state/account.dart';
import 'state/providers.dart';
import 'theme.dart';
import 'utils/language.dart';

class WeatherApp extends ConsumerWidget {
  const WeatherApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Đồng bộ chạy suốt lúc app mở, ở màn nào cũng vậy.
    ref.watch(cloudSyncProvider);
    // Chữ lấy từ hàm tr() nên đổi tiếng thì phải vẽ lại mọi màn đang mở.
    final chosen = userProvider.select((user) => user.settings.language);
    ref.listen(chosen, (_, _) => _redrawAll(context as Element));
    final locale = Locale(ref.watch(chosen).name);
    final hasPlace = ref.watch(
      userProvider.select((user) => user.useLocation || user.places.isNotEmpty),
    );
    return MaterialApp(
      title: tr('Thời tiết', 'Weather'),
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: locale,
      supportedLocales: [
        for (final each in AppLanguage.values) Locale(each.name),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      scrollBehavior: const _DragAnywhere(),
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarContrastEnforced: false,
        ),
        // Chữ to hơn 1,3 lần thì các bảng số không còn chỗ.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: child!,
        ),
      ),
      home: hasPlace ? const HomeScreen() : const OnboardingScreen(),
    );
  }
}

void _redrawAll(Element element) {
  element.markNeedsBuild();
  element.visitChildren(_redrawAll);
}

/// Cho kéo bằng chuột, để bản web vuốt qua lại được như trên điện thoại.
class _DragAnywhere extends MaterialScrollBehavior {
  const _DragAnywhere();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
}
