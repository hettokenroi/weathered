import 'dart:async';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/location_service.dart';
import '../data/user_data.dart';
import '../data/weather_api.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../utils/language.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';
import '../widgets/sky.dart';
import '../widgets/weather_body.dart';
import 'map_screen.dart';
import 'places_screen.dart';

const _barHeight = 60.0;

/// Màn chính: vuốt ngang qua vị trí của máy và các thành phố đã lưu.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late final PageController _pages = PageController(
    initialPage: ref.read(selectedPageProvider),
  );
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: () {
      // Người dùng có thể vừa đổi quyền trong cài đặt của máy.
      ref.invalidate(onTimeProvider);
      _refreshOld();
    },
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _lifecycle; // Bắt đầu theo dõi lúc quay lại app.
    _timer = Timer.periodic(freshFor, (_) => _refreshOld());
    _forgetOldPlaces();
  }

  /// Bỏ dự báo của những nơi chỉ xem thử hoặc đã xoá.
  Future<void> _forgetOldPlaces() async {
    try {
      await ref.read(currentPlaceProvider.future);
    } on LocationFailure {
      // Không có vị trí thì chỉ giữ các thành phố đã lưu.
    }
    if (mounted) await ref.read(weatherCacheProvider).keepOnly(_shownPlaces);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    _pages.dispose();
    super.dispose();
  }

  List<Place> get _shownPlaces => [
    ?ref.read(currentPlaceProvider).valueOrNull,
    ...ref.read(userProvider).places,
  ];

  void _refreshOld() {
    if (ref.read(userProvider).useLocation) {
      ref.read(currentPlaceProvider.notifier).refresh();
    }
    for (final place in _shownPlaces) {
      if (ref.exists(weatherProvider(place))) {
        ref.read(weatherProvider(place).notifier).refreshIfOld();
      }
    }
  }

  void _openPlaces() =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const PlacesScreen()));

  void _openMap(int page, bool useLocation, List<Place> places) {
    final current = ref.read(currentPlaceProvider).valueOrNull;
    final index = page - (useLocation ? 1 : 0);
    final center = index < 0
        ? current ?? places.firstOrNull
        : places.elementAtOrNull(index);
    if (center == null) return;
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => MapScreen(center: center)));
  }

  @override
  Widget build(BuildContext context) {
    final useLocation = ref.watch(userProvider.select((u) => u.useLocation));
    final places = ref.watch(userProvider.select((u) => u.places));
    final count = places.length + (useLocation ? 1 : 0);
    final page = ref.watch(selectedPageProvider).clamp(0, count - 1);

    ref.listen(selectedPageProvider, (_, next) {
      // Màn danh sách chọn thành phố khác: nhảy thẳng tới trang đó.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pages.hasClients && _pages.page?.round() != next) {
          _pages.jumpToPage(next);
        }
      });
    });
    ref.listen(onlineProvider, (before, now) {
      if (now.valueOrNull == true && before?.valueOrNull != true) {
        _refreshOld();
      }
    });
    ref.watch(noticeSchedulerProvider);

    final bottom = _barHeight + MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pages,
            itemCount: count,
            onPageChanged: (index) =>
                ref.read(selectedPageProvider.notifier).state = index,
            itemBuilder: (context, index) {
              if (useLocation && index == 0) {
                return _CurrentPage(bottomInset: bottom, onList: _openPlaces);
              }
              final place = places[index - (useLocation ? 1 : 0)];
              return PlacePage(
                key: ValueKey(place.key),
                place: place,
                bottomInset: bottom,
                onList: _openPlaces,
              );
            },
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _BottomBar(
              page: page,
              count: count,
              hasLocation: useLocation,
              onMap: () => _openMap(page, useLocation, places),
              onList: _openPlaces,
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.page,
    required this.count,
    required this.hasLocation,
    required this.onMap,
    required this.onList,
  });

  final int page;
  final int count;
  final bool hasLocation;
  final VoidCallback onMap;
  final VoidCallback onList;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
      child: Container(
        height: _barHeight + MediaQuery.paddingOf(context).bottom,
        padding: EdgeInsets.fromLTRB(
          12,
          0,
          12,
          MediaQuery.paddingOf(context).bottom,
        ),
        decoration: const BoxDecoration(
          color: Color(0x8C1A2337),
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            RoundButton(
              art: UiArt.map,
              label: tr('Bản đồ', 'Map'),
              onPressed: onMap,
            ),
            Semantics(
              label: tr(
                'Trang ${page + 1} trên $count',
                'Page ${page + 1} of $count',
              ),
              child: Row(
                spacing: 8,
                children: [
                  for (var i = 0; i < count; i++)
                    i == 0 && hasLocation
                        ? UiIcon(
                            UiArt.navigation,
                            size: 12,
                            color: _dotColor(i == page),
                          )
                        : Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _dotColor(i == page),
                            ),
                          ),
                ],
              ),
            ),
            RoundButton(
              art: UiArt.list,
              label: tr('Danh sách thành phố', 'City list'),
              onPressed: onList,
            ),
          ],
        ),
      ),
    ),
  );

  Color _dotColor(bool active) =>
      active ? AppColors.textPrimary : const Color(0x66FFFFFF);
}

/// Trang của vị trí máy: tìm vị trí trước rồi mới tải thời tiết.
class _CurrentPage extends ConsumerWidget {
  const _CurrentPage({required this.bottomInset, required this.onList});
  final double bottomInset;
  final VoidCallback onList;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(currentPlaceProvider)
      .when(
        skipLoadingOnReload: true,
        data: (place) => place == null
            ? LoadingPage(
                tr('Đang tìm vị trí của bạn', 'Finding your location'),
              )
            : PlacePage(
                key: ValueKey(place.key),
                place: place,
                bottomInset: bottomInset,
                onList: onList,
              ),
        loading: () =>
            LoadingPage(tr('Đang tìm vị trí của bạn', 'Finding your location')),
        error: (error, _) {
          final problem = error is LocationFailure
              ? error.problem
              : LocationProblem.unavailable;
          return MessagePage(
            title: tr('Chưa lấy được vị trí', 'Couldn’t get your location'),
            text: locationHelp(problem),
            action: tr('Thử lại', 'Try again'),
            onAction: () => ref.invalidate(currentPlaceProvider),
            secondAction: tr('Mở danh sách thành phố', 'Open city list'),
            onSecondAction: onList,
          );
        },
      );
}

String locationHelp(LocationProblem problem) => switch (problem) {
  LocationProblem.denied || LocationProblem.blocked => tr(
    'App chưa được phép xem vị trí. Bạn bật quyền trong cài đặt của máy, '
        'hoặc tự chọn thành phố.',
    'The app isn’t allowed to see your location. Turn it on in your '
        'device settings, or choose a city.',
  ),
  LocationProblem.off => tr(
    'Máy đang tắt định vị. Bạn bật định vị rồi thử lại, hoặc tự chọn '
        'thành phố.',
    'Location is off on this device. Turn it on and try again, or choose '
        'a city.',
  ),
  LocationProblem.unavailable => tr(
    'Máy chưa trả về vị trí. Bạn thử lại, hoặc tự chọn thành phố.',
    'The device didn’t return a location. Try again, or choose a city.',
  ),
};

/// Thời tiết của một nơi, kèm lúc đang tải và lúc lỗi.
class PlacePage extends ConsumerWidget {
  const PlacePage({
    super.key,
    required this.place,
    required this.bottomInset,
    required this.onList,
    this.topInset = 0,
  });

  final Place place;
  final double topInset;
  final double bottomInset;
  final VoidCallback? onList;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(weatherProvider(place))
      .when(
        data: (view) => WeatherBody(
          place: place,
          view: view,
          topInset: topInset,
          bottomInset: bottomInset,
        ),
        loading: () => LoadingPage(place.label),
        error: (error, _) {
          final kind = error is WeatherFailure
              ? error.kind
              : FailureKind.server;
          return MessagePage(
            title: tr('Chưa tải được thời tiết', 'Couldn’t load the weather'),
            text: switch (kind) {
              FailureKind.offline => tr(
                'Kiểm tra mạng rồi thử lại. Danh sách thành phố của bạn '
                    'vẫn còn.',
                'Check your connection and try again. Your cities are '
                    'still here.',
              ),
              FailureKind.limit => tr(
                'Hôm nay đã hết lượt tải dữ liệu. Bạn thử lại vào ngày mai.',
                'Today’s data limit has been reached. Try again tomorrow.',
              ),
              FailureKind.server => tr(
                'Nguồn dữ liệu đang có trục trặc. Bạn thử lại sau ít phút.',
                'The data source is having trouble. Try again in a few minutes.',
              ),
            },
            action: tr('Thử lại', 'Try again'),
            onAction: () => ref.read(weatherProvider(place).notifier).refresh(),
            secondAction: onList == null
                ? null
                : tr('Mở danh sách thành phố', 'Open city list'),
            onSecondAction: onList,
          );
        },
      );
}

class LoadingPage extends StatelessWidget {
  const LoadingPage(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const SkyBackground(look: SkyLook.cloudyNight),
      Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 20,
            children: [
              Text(title, textAlign: TextAlign.center, style: AppText.subtitle),
              const SizedBox.square(
                dimension: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2.6,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class MessagePage extends StatelessWidget {
  const MessagePage({
    super.key,
    required this.title,
    required this.text,
    required this.action,
    required this.onAction,
    this.secondAction,
    this.onSecondAction,
  });

  final String title;
  final String text;
  final String action;
  final VoidCallback onAction;
  final String? secondAction;
  final VoidCallback? onSecondAction;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const SkyBackground(look: SkyLook.cloudyNight),
      Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 32, 32, 100),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              children: [
                const UiIcon(UiArt.cloudOff, size: 64),
                const SizedBox(height: 12),
                Text(title, textAlign: TextAlign.center, style: AppText.title),
                const SizedBox(height: 12),
                Text(text, textAlign: TextAlign.center, style: AppText.body),
                const SizedBox(height: 28),
                BigButton(action, primary: true, onPressed: onAction),
                if (secondAction case final label?) ...[
                  const SizedBox(height: 12),
                  BigButton(label, onPressed: onSecondAction),
                ],
              ],
            ),
          ),
        ),
      ),
    ],
  );
}
