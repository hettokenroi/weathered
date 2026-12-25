import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'state/account.dart';
import 'state/providers.dart';
import 'theme.dart';

class WeatherApp extends ConsumerWidget {
  const WeatherApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Đồng bộ chạy suốt lúc app mở, ở màn nào cũng vậy.
    ref.watch(cloudSyncProvider);
    final hasPlace = ref.watch(
      userProvider.select((user) => user.useLocation || user.places.isNotEmpty),
    );
    return MaterialApp(
      title: 'Thời tiết',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi')],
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

/// Cho kéo bằng chuột, để bản web vuốt qua lại được như trên điện thoại.
class _DragAnywhere extends MaterialScrollBehavior {
  const _DragAnywhere();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
}
