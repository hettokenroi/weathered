import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/user_data.dart';
import '../data/weather_api.dart';
import '../data/weather_models.dart';
import '../screens/map_screen.dart';
import '../screens/metric_sheet.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../utils/language.dart';
import '../utils/metrics.dart';
import '../utils/weather_text.dart';
import 'common.dart';
import 'icons.dart';
import 'motion.dart';
import 'sky.dart';
import 'sticky_card.dart';
import 'weather_cards.dart';
import 'weather_map.dart';
import 'zoom_route.dart';

const _bannerHeight = 60.0;

/// Toàn bộ thời tiết của một nơi: nền trời, tên và nhiệt độ thu gọn dần khi
/// cuộn, rồi tới các thẻ.
class WeatherBody extends ConsumerStatefulWidget {
  const WeatherBody({
    super.key,
    required this.place,
    required this.view,
    this.topInset = 0,
    this.bottomInset = 24,
  });

  final Place place;
  final WeatherView view;

  /// Phần trên cùng dành cho thanh khác, chưa tính thanh trạng thái.
  final double topInset;
  final double bottomInset;

  @override
  ConsumerState<WeatherBody> createState() => _WeatherBodyState();
}

class _WeatherBodyState extends ConsumerState<WeatherBody> {
  final _scroll = ScrollController();
  final _refresh = GlobalKey<RefreshIndicatorState>();
  final _mapKey = GlobalKey();
  bool _pulled = false;

  /// Bầu trời chung của trang chính, hoặc của riêng trang này.
  late final _sky = SharedSky.of(context)?.scroll ?? SkyScroll();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(
      () => _sky.set(widget.place, (_scroll.offset / 130).clamp(0, 1)),
    );
  }

  /// RefreshIndicator đòi kéo gần nửa màn hình mới tải lại. Ở đây kéo quá đầu
  /// trang khoảng 70 là đủ, giống trên iPhone.
  bool _onScroll(ScrollNotification notice) {
    if (notice.metrics.axis != Axis.vertical) return false;
    if (notice is ScrollStartNotification) _pulled = false;
    if (notice is ScrollUpdateNotification &&
        notice.dragDetails != null &&
        notice.metrics.pixels < -70 &&
        !_pulled) {
      _pulled = true;
      _refresh.currentState?.show();
    }
    return false;
  }

  @override
  void dispose() {
    _sky.forget(widget.place);
    _scroll.dispose();
    super.dispose();
  }

  void _openDetail(Metric metric, {DayForecast? day, bool feelsLike = false}) =>
      MetricSheet.open(
        context,
        widget.view.report,
        metric: metric,
        day: day,
        feelsLike: feelsLike,
      );

  @override
  Widget build(BuildContext context) {
    final report = widget.view.report;
    final units = ref.watch(unitsProvider);
    final scale = MediaQuery.textScalerOf(context).scale(100) / 100;
    final banner = widget.view.failure == null ? 0.0 : _bannerHeight;
    final top = MediaQuery.paddingOf(context).top + widget.topInset + banner;
    final located = widget.place.isCurrent;
    final expanded = 52 + scale * (200 + (located ? 16 : 0));
    final collapsed = 34 + scale * 67;
    final inset = sideInset(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        PageSky(
          SkyScene.of(report, widget.place),
          scroll: _sky,
          place: widget.place,
        ),
        ClipRect(
          clipper: _BelowHeader(_scroll, top + collapsed, top + expanded),
          child: RefreshIndicator(
            key: _refresh,
            onRefresh: () =>
                ref.read(weatherProvider(widget.place).notifier).refresh(),
            // Vòng xoay nằm ngay trên tên thành phố.
            edgeOffset: math.max(-6, top - 32),
            displacement: 10,
            color: AppColors.textOnLight,
            backgroundColor: AppColors.textPrimary,
            child: NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: PinLine(
                y: top + collapsed,
                child: ListView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    inset,
                    top + expanded,
                    inset,
                    widget.bottomInset + 28,
                  ),
                  children: [
                    HourlyCard(
                      report: report,
                      units: units,
                      onTap: () => _openDetail(Metric.temperature),
                    ),
                    const SizedBox(height: 10),
                    DailyCard(
                      report: report,
                      units: units,
                      onDayTap: (day) =>
                          _openDetail(Metric.temperature, day: day),
                    ),
                    if (report.air case final air?) ...[
                      const SizedBox(height: 10),
                      AirCard(air),
                    ],
                    const SizedBox(height: 10),
                    RainMapCard(
                      place: widget.place,
                      temperature: units.temp(report.temp),
                      mapKey: _mapKey,
                      onTap: () => Navigator.of(context).push(
                        GrowRoute<void>(
                          from: rectOf(_mapKey.currentContext),
                          builder: (_) => MapScreen(center: widget.place),
                        ),
                      ),
                    ),
                    for (final row in detailTiles(
                      place: widget.place,
                      report: report,
                      units: units,
                      onMetric: _openDetail,
                    )) ...[const SizedBox(height: 10), row],
                    const SizedBox(height: 10),
                    _OpenInMaps(widget.place),
                    const SizedBox(height: 24),
                    Text(
                      '${tr('Thời tiết cho', 'Weather for')} ${widget.place.label}',
                      textAlign: TextAlign.center,
                      style: AppText.smallBold,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${report.hasMore ? tr('Dữ liệu từ OpenWeather và Open-Meteo', 'Data from OpenWeather and Open-Meteo') : tr('Dữ liệu từ OpenWeather', 'Data from OpenWeather')}, '
                      '${tr('cập nhật lúc', 'updated at')} '
                      '${fetchedText(report.fetchedAt)}',
                      textAlign: TextAlign.center,
                      style: AppText.caption.secondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: top,
          left: 0,
          right: 0,
          height: expanded,
          child: IgnorePointer(
            child: _Header(
              scroll: _scroll,
              place: widget.place,
              report: report,
              units: units,
              scale: scale,
              expanded: expanded,
              collapsed: collapsed,
            ),
          ),
        ),
        if (widget.view.failure case final failure?)
          Positioned(
            top: top - banner,
            left: inset,
            right: inset,
            child: _OldDataBanner(
              failure: failure,
              fetchedAt: report.fetchedAt,
              onRetry: () =>
                  ref.read(weatherProvider(widget.place).notifier).refresh(),
            ),
          ),
      ],
    );
  }
}

double _offset(ScrollController scroll) =>
    scroll.hasClients ? scroll.positions.last.pixels : 0;

/// Cắt phần thẻ trôi lên dưới tên thành phố.
class _BelowHeader extends CustomClipper<Rect> {
  _BelowHeader(this.scroll, this.collapsed, this.expanded)
    : super(reclip: scroll);

  final ScrollController scroll;
  final double collapsed;
  final double expanded;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    0,
    // Chỉ cắt khi đã cuộn, để vòng tải lại không bị che.
    _offset(scroll) <= 0
        ? 0
        : math.max(collapsed, expanded - _offset(scroll)) - 1,
    size.width,
    size.height,
  );

  @override
  bool shouldReclip(_BelowHeader old) =>
      old.collapsed != collapsed || old.expanded != expanded;
}

class _Header extends StatelessWidget {
  const _Header({
    required this.scroll,
    required this.place,
    required this.report,
    required this.units,
    required this.scale,
    required this.expanded,
    required this.collapsed,
  });

  final ScrollController scroll;
  final Place place;
  final WeatherReport report;
  final Units units;
  final double scale;
  final double expanded;
  final double collapsed;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: scroll,
    builder: (context, _) {
      final offset = _offset(scroll);
      final travel = expanded - collapsed;
      final progress = (offset / travel).clamp(0.0, 1.0);
      final bottom = expanded - offset.clamp(0.0, travel);
      final pull = offset < 0 ? -offset : 0.0;
      final located = place.isCurrent;
      final nameTop = 22 + (located ? 16 * scale : 0);
      final tempTop = nameTop + 42 * scale;
      final conditionTop = tempTop + 104 * scale;
      final rangeTop = conditionTop + 27 * scale;

      // Mỗi dòng mờ đi ngay trước khi thẻ bên dưới chạm tới.
      double visible(double lineBottom) =>
          ((bottom - lineBottom - 4) / 22).clamp(0.0, 1.0);

      Widget line(double top, double opacity, Widget child) => Positioned(
        top: top + pull * 0.5,
        left: 16,
        right: 16,
        child: Opacity(
          opacity: opacity,
          child: Center(
            child: FittedBox(fit: BoxFit.scaleDown, child: child),
          ),
        ),
      );

      final today = report.today;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          if (located)
            line(
              22 - 6 * progress,
              (1 - progress * 3).clamp(0.0, 1.0),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 5,
                children: [
                  UiIcon(UiArt.navigation, size: 11),
                  Text(
                    tr('Vị trí của tôi', 'My Location'),
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
          line(
            nameTop + (16 - nameTop) * progress,
            1,
            Text(place.label, style: AppText.place),
          ),
          line(
            16 + 42 * scale,
            ((progress - 0.75) * 4).clamp(0.0, 1.0),
            Text(
              '${units.temp(report.temp)}  |  ${report.condition.text}',
              style: AppText.row,
            ),
          ),
          line(
            tempTop,
            visible(tempTop + 92 * scale),
            // Dấu độ không tính vào chỗ căn giữa, giống bản thiết kế.
            Text(' ${units.temp(report.temp)}', style: AppText.hugeTemp),
          ),
          line(
            conditionTop,
            visible(conditionTop + 27 * scale),
            Text(report.condition.text, style: AppText.subtitle),
          ),
          line(
            rangeTop,
            visible(rangeTop + 27 * scale),
            Text(
              highLow(units, today),
              style: AppText.subtitle,
              semanticsLabel:
                  '${tr('Cao nhất', 'High')} ${units.temp(today.max)}, '
                  '${tr('thấp nhất', 'low')} ${units.temp(today.min)}',
            ),
          ),
        ],
      );
    },
  );
}

/// Mở nơi đang xem trong Google Maps.
class _OpenInMaps extends StatelessWidget {
  const _OpenInMaps(this.place);
  final Place place;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Pressable(
      onTap: () => launchUrl(
        Uri.https('www.google.com', '/maps/search/', {
          'api': '1',
          'query':
              '${place.lat.toStringAsFixed(3)},${place.lon.toStringAsFixed(3)}',
        }),
        mode: LaunchMode.externalApplication,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.cardFill,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Text(
                tr('Mở trong Google Maps', 'Open in Google Maps'),
                style: AppText.body,
              ),
            ),
            const UiIcon(
              UiArt.external,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    ),
  );
}

class _OldDataBanner extends StatelessWidget {
  const _OldDataBanner({
    required this.failure,
    required this.fetchedAt,
    required this.onRetry,
  });

  final WeatherFailure failure;
  final DateTime fetchedAt;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final reason = switch (failure.kind) {
      FailureKind.offline => tr('Không có mạng.', 'You’re offline.'),
      FailureKind.server => tr('Chưa cập nhật được.', 'Couldn’t update.'),
      FailureKind.limit => tr(
        'Đã hết lượt tải hôm nay.',
        'Today’s limit reached.',
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        constraints: const BoxConstraints(minHeight: _bannerHeight - 8),
        padding: const EdgeInsets.only(left: 14, right: 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceRaised,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          spacing: 10,
          children: [
            const UiIcon(UiArt.cloudOff, size: 20),
            Expanded(
              child: Text(
                '$reason ${tr('Dữ liệu lúc', 'Data from')} '
                '${fetchedText(fetchedAt)}.',
                style: AppText.small,
                maxLines: 2,
              ),
            ),
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.link,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                textStyle: AppText.smallBold.copyWith(fontFamily: 'Inter'),
              ),
              child: Text(tr('Thử lại', 'Try again')),
            ),
          ],
        ),
      ),
    );
  }
}
