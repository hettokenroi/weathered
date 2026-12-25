import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/user_data.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../utils/weather_text.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';
import '../widgets/sky.dart';
import 'search_screen.dart';
import 'settings_screen.dart';

/// Danh sách thành phố: bấm để mở, giữ để đổi chỗ, vuốt trái để xoá.
class PlacesScreen extends ConsumerWidget {
  const PlacesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userProvider);
    final current = ref.watch(currentPlaceProvider);
    final inset = sideInset(context);

    void open(int page) {
      ref.read(selectedPageProvider.notifier).state = page;
      Navigator.of(context).popUntil((route) => route.isFirst);
    }

    void remove(int index) {
      final place = user.places[index];
      final notifier = ref.read(userProvider.notifier);
      notifier.removePlace(place);
      showNotice(
        context,
        'Đã xoá ${place.name}',
        action: SnackBarAction(
          label: 'Hoàn tác',
          onPressed: () => notifier.insertPlace(index, place),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(inset, 4, inset, 14),
              child: Column(
                spacing: 8,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Thời tiết', style: AppText.title),
                      ),
                      RoundButton(
                        art: UiArt.more,
                        label: 'Cài đặt',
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
                  const _SearchButton(),
                ],
              ),
            ),
            Expanded(
              child: ReorderableListView.builder(
                buildDefaultDragHandles: false,
                padding: EdgeInsets.fromLTRB(
                  inset,
                  0,
                  inset,
                  MediaQuery.paddingOf(context).bottom + 24,
                ),
                header: user.useLocation
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: current.valueOrNull == null
                            ? _LocationPending(
                                failed: current.hasError,
                                onTap: () => open(0),
                              )
                            : PlaceCard(
                                place: current.value!,
                                onTap: () => open(0),
                              ),
                      )
                    : null,
                footer: user.places.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          'Tìm một thành phố ở ô phía trên để thêm vào đây.',
                          textAlign: TextAlign.center,
                          style: AppText.small.tertiary,
                        ),
                      )
                    : null,
                itemCount: user.places.length,
                onReorderItem: ref.read(userProvider.notifier).movePlace,
                proxyDecorator: (child, _, _) =>
                    Material(type: MaterialType.transparency, child: child),
                itemBuilder: (context, index) {
                  final place = user.places[index];
                  return ReorderableDelayedDragStartListener(
                    key: ValueKey(place.key),
                    index: index,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Dismissible(
                        key: ValueKey(place.key),
                        direction: DismissDirection.endToStart,
                        background: const _DeleteBackground(),
                        onDismissed: (_) => remove(index),
                        child: Semantics(
                          customSemanticsActions: {
                            const CustomSemanticsAction(label: 'Xoá'): () =>
                                remove(index),
                          },
                          child: PlaceCard(
                            place: place,
                            onTap: () =>
                                open(index + (user.useLocation ? 1 : 0)),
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

class _SearchButton extends StatelessWidget {
  const _SearchButton();

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: AppColors.surfaceGroup,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const SearchScreen())),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            spacing: 8,
            children: [
              const UiIcon(
                UiArt.search,
                size: 18,
                color: AppColors.textTertiary,
              ),
              Expanded(
                child: Text('Tìm thành phố', style: AppText.body.tertiary),
              ),
            ],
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
    child: const Text('Xoá', style: AppText.button),
  );
}

class _LocationPending extends StatelessWidget {
  const _LocationPending({required this.failed, required this.onTap});
  final bool failed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _CardShell(
    gradient: SkyLook.cloudyNight.gradient,
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text('Vị trí của tôi', style: AppText.subtitle),
        Text(
          failed ? 'Chưa lấy được vị trí' : 'Đang tìm vị trí',
          style: AppText.small,
        ),
      ],
    ),
  );
}

class _CardShell extends StatelessWidget {
  const _CardShell({
    required this.gradient,
    required this.onTap,
    required this.child,
  });

  final Gradient gradient;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      type: MaterialType.transparency,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(gradient: gradient),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 116),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: IntrinsicHeight(child: child),
            ),
          ),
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
    final look = report == null ? SkyLook.cloudyNight : SkyLook.of(report);
    final subtitle = place.isCurrent
        ? 'Vị trí của tôi'
        : report == null
        ? place.subtitle
        : clockText(report.now);
    final status =
        report?.condition.text ??
        (weather.hasError ? 'Chưa tải được' : 'Đang tải');

    return _CardShell(
      gradient: look.gradient,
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
                    Text(
                      place.name,
                      style: AppText.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
                Text(
                  'C:${units.temp(today.max)}  T:${units.temp(today.min)}',
                  style: AppText.small,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
