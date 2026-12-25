import 'dart:ui';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/user_data.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../utils/language.dart';
import '../utils/weather_text.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';
import '../widgets/motion.dart';
import '../widgets/sky.dart';
import '../widgets/zoom_route.dart';
import 'search_screen.dart';
import 'settings_screen.dart';

/// Danh sách thành phố: bấm để mở, giữ để đổi chỗ, vuốt trái để xoá.
class PlacesScreen extends ConsumerStatefulWidget {
  const PlacesScreen({super.key});

  @override
  ConsumerState<PlacesScreen> createState() => _PlacesScreenState();
}

class _PlacesScreenState extends ConsumerState<PlacesScreen> {
  static const _current = 'vị trí của máy';
  static const _searchHeight = 52.0;

  final _cards = <String, GlobalKey>{};
  final _rootKey = GlobalKey();
  late final HomeZoom _zoom = ref.read(homeZoomProvider);
  ScrollController? _scroll;

  @override
  void initState() {
    super.initState();
    _zoom
      ..measure = _measure
      ..copy = _copy;
  }

  @override
  void dispose() {
    // Màn mở sau có thể đã gán hàm của nó rồi.
    if (_zoom.measure == _measure) {
      _zoom
        ..measure = null
        ..copy = null;
    }
    _scroll?.dispose();
    super.dispose();
  }

  /// Nơi ứng với trang đang chọn, null là vị trí của máy.
  (bool, Place?) get _selected {
    final user = ref.read(userProvider);
    final page = ref.read(selectedPageProvider);
    return user.useLocation && page == 0
        ? (true, ref.read(currentPlaceProvider).valueOrNull)
        : (
            false,
            user.places.elementAtOrNull(page - (user.useLocation ? 1 : 0)),
          );
  }

  /// Chỗ của thẻ đang chọn, tính theo màn hình khi chưa co giãn.
  Rect? _measure() {
    final (current, place) = _selected;
    final id = current ? _current : place?.key;
    final box = _cards[id]?.currentContext?.findRenderObject();
    final root = _rootKey.currentContext?.findRenderObject();
    if (box is! RenderBox || root == null || !box.attached || !box.hasSize) {
      return null;
    }
    return MatrixUtils.transformRect(
      box.getTransformTo(root),
      Offset.zero & box.size,
    );
  }

  Widget _copy() {
    final (current, place) = _selected;
    return place == null
        ? current
              ? _LocationPending(
                  failed: ref.read(currentPlaceProvider).hasError,
                  onTap: () {},
                )
              : const SizedBox.shrink()
        : PlaceCard(place: place, onTap: () {});
  }

  void _open(int page) {
    ref.read(selectedPageProvider.notifier).state = page;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _remove(int index) {
    final place = ref.read(userProvider).places[index];
    final notifier = ref.read(userProvider.notifier)..removePlace(place);
    showNotice(
      context,
      tr('Đã xoá ${place.label}', 'Removed ${place.label}'),
      action: SnackBarAction(
        label: tr('Hoàn tác', 'Undo'),
        onPressed: () => notifier.insertPlace(index, place),
      ),
    );
  }

  /// Cuộn sẵn tới chỗ thấy được thẻ đang chọn.
  double _startOffset(double topInset, double bottomInset) {
    final height = 128 * MediaQuery.textScalerOf(context).scale(1);
    final user = ref.read(userProvider);
    final count = user.places.length + (user.useLocation ? 1 : 0);
    final view = MediaQuery.sizeOf(context).height - topInset - 70;
    final most = count * height + bottomInset + 60 - view;
    final page = ref.read(selectedPageProvider);
    return (page * height - (view - bottomInset - height) / 2).clamp(
      0.0,
      most < 0 ? 0.0 : most,
    );
  }

  Widget _card(String id, int page, Widget child) => ListenableBuilder(
    key: _cards[id] ??= GlobalKey(),
    listenable: _zoom,
    child: child,
    // Lúc đang phóng thì bản sao nằm trên cùng, thẻ thật ẩn đi.
    builder: (context, child) => Opacity(
      opacity: _zoom.isMoving && page == ref.read(selectedPageProvider) ? 0 : 1,
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final current = ref.watch(currentPlaceProvider);
    final inset = sideInset(context);
    final padding = MediaQuery.paddingOf(context);
    final bottom = padding.bottom + _searchHeight + 32;
    final scroll = _scroll ??= ScrollController(
      initialScrollOffset: _startOffset(padding.top, bottom),
    );

    return Scaffold(
      key: _rootKey,
      // Ô tìm nổi ở đáy nên thông báo phải nằm cao hơn nó.
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: SizedBox(
        width: MediaQuery.sizeOf(context).width - inset * 2,
        height: _searchHeight,
        child: const _SearchButton(),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(inset, 4, inset, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('Thời tiết', 'Weather'),
                      style: AppText.title,
                    ),
                  ),
                  RoundButton(
                    art: UiArt.more,
                    label: tr('Cài đặt', 'Settings'),
                    size: 44,
                    iconSize: 22,
                    fill: AppColors.surfaceGroup,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SettingsScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ReorderableListView.builder(
                scrollController: scroll,
                buildDefaultDragHandles: false,
                padding: EdgeInsets.fromLTRB(inset, 0, inset, bottom),
                header: user.useLocation
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _card(
                          _current,
                          0,
                          current.valueOrNull == null
                              ? _LocationPending(
                                  failed: current.hasError,
                                  onTap: () => _open(0),
                                )
                              : PlaceCard(
                                  place: current.value!,
                                  onTap: () => _open(0),
                                ),
                        ),
                      )
                    : null,
                footer: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                  child: Text(
                    user.places.isEmpty
                        ? tr(
                            'Tìm một thành phố ở ô phía dưới để thêm vào đây.',
                            'Search for a city below to add it here.',
                          )
                        : tr(
                            'Giữ một thẻ để đổi chỗ, vuốt sang trái để xoá.',
                            'Hold a card to move it. Swipe left to delete.',
                          ),
                    textAlign: TextAlign.center,
                    style: AppText.small.tertiary,
                  ),
                ),
                itemCount: user.places.length,
                onReorderItem: ref.read(userProvider.notifier).movePlace,
                onReorderStart: (_) => HapticFeedback.mediumImpact(),
                proxyDecorator: (child, _, animation) => AnimatedBuilder(
                  animation: animation,
                  builder: (context, child) => Transform.scale(
                    scale: 1 + 0.03 * smoothOut.transform(animation.value),
                    child: child,
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: child,
                  ),
                ),
                itemBuilder: (context, index) {
                  final place = user.places[index];
                  final page = index + (user.useLocation ? 1 : 0);
                  return ReorderableDelayedDragStartListener(
                    key: ValueKey(place.key),
                    index: index,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Dismissible(
                        key: ValueKey(place.key),
                        direction: DismissDirection.endToStart,
                        background: const _DeleteBackground(),
                        onDismissed: (_) => _remove(index),
                        child: Semantics(
                          customSemanticsActions: {
                            CustomSemanticsAction(
                              label: tr('Xoá', 'Delete'),
                            ): () =>
                                _remove(index),
                          },
                          child: _card(
                            place.key,
                            page,
                            PlaceCard(place: place, onTap: () => _open(page)),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ô tìm bằng kính mờ, nổi trên danh sách.
class _SearchButton extends StatelessWidget {
  const _SearchButton();

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Pressable(
      radius: 26,
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const SearchScreen())),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: const Color(0xB3262C3D),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: const Color(0x24FFFFFF)),
            ),
            child: Row(
              spacing: 10,
              children: [
                const UiIcon(
                  UiArt.search,
                  size: 19,
                  color: AppColors.textSecondary,
                ),
                Expanded(
                  child: Text(
                    tr('Tìm thành phố', 'Search for a city'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body.secondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground();

  @override
  Widget build(BuildContext context) => Container(
    alignment: Alignment.centerRight,
    padding: const EdgeInsets.only(right: 24),
    decoration: BoxDecoration(
      color: AppColors.danger,
      borderRadius: BorderRadius.circular(22),
    ),
    child: Text(tr('Xoá', 'Delete'), style: AppText.button),
  );
}

class _LocationPending extends StatelessWidget {
  const _LocationPending({required this.failed, required this.onTap});
  final bool failed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _CardShell(
    scene: SkyScene.waiting,
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(tr('Vị trí của tôi', 'My Location'), style: AppText.subtitle),
        Text(
          failed
              ? tr('Chưa lấy được vị trí', 'Couldn’t get your location')
              : tr('Đang tìm vị trí', 'Finding your location'),
          style: AppText.small,
        ),
      ],
    ),
  );
}

class _CardShell extends StatelessWidget {
  const _CardShell({
    required this.scene,
    required this.onTap,
    required this.child,
  });

  final SkyScene scene;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Pressable(
      radius: 22,
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            Positioned.fill(child: SkyBackground(scene, compact: true)),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 116),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                child: IntrinsicHeight(child: child),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Thẻ tóm tắt thời tiết của một nơi.
class PlaceCard extends ConsumerWidget {
  const PlaceCard({super.key, required this.place, required this.onTap});

  final Place place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weather = ref.watch(weatherProvider(place));
    final units = ref.watch(unitsProvider);
    final report = weather.valueOrNull?.report;
    final today = report?.today;
    final subtitle = place.isCurrent
        ? tr('Vị trí của tôi', 'My Location')
        : report == null
        ? place.subtitle
        : clockText(report.now);
    final status =
        report?.condition.text ??
        (weather.hasError
            ? tr('Chưa tải được', 'Couldn’t load')
            : tr('Đang tải', 'Loading'));

    return _CardShell(
      scene: report == null ? SkyScene.waiting : SkyScene.of(report, place),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              spacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Tên dài thì nhỏ lại trước, quá dài mới cắt bớt.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 260),
                        child: Text(
                          place.label,
                          style: AppText.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    Text(subtitle, style: AppText.caption.secondary),
                  ],
                ),
                Text(status, style: AppText.small),
              ],
            ),
          ),
          if (report != null && today != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(units.temp(report.temp), style: AppText.cardTemp),
                Text(highLow(units, today), style: AppText.small),
              ],
            ),
        ],
      ),
    );
  }
}
