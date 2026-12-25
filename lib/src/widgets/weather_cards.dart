import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/user_data.dart';
import '../data/weather_models.dart';
import '../screens/averages_sheet.dart';
import '../screens/moon_sheet.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../utils/language.dart';
import '../utils/metrics.dart';
import '../utils/moon.dart';
import '../utils/weather_text.dart';
import 'common.dart';
import 'gauges.dart';
import 'icons.dart';
import 'moon_view.dart';
import 'motion.dart';
import 'sticky_card.dart';

/// Chữ trong khung có bề rộng cố định, tự nhỏ lại khi người dùng phóng chữ.
class _Fit extends StatelessWidget {
  const _Fit(
    this.text,
    this.style, {
    this.width,
    this.alignment = Alignment.centerLeft,
  });

  final String text;
  final TextStyle style;
  final double? width;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(text, style: style, maxLines: 1),
    ),
  );
}

class HourlyCard extends StatelessWidget {
  const HourlyCard({
    super.key,
    required this.report,
    required this.units,
    this.onTap,
  });

  final WeatherReport report;
  final Units units;
  final VoidCallback? onTap;

  /// Lúc mặt trời mọc hoặc lặn nằm giữa hai giờ, true là mọc.
  (DateTime, bool)? _sunBetween(DateTime from, DateTime to) {
    for (final day in report.days) {
      for (final (time, up) in [(day.sunrise, true), (day.sunset, false)]) {
        if (time != null && time.isAfter(from) && !time.isAfter(to)) {
          return (time, up);
        }
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final hours = report.upcomingHours.take(25).toList();
    return StickyCard(
      onTap: onTap,
      lateHeader: true,
      header: CardLabel(UiArt.clock, tr('Dự báo từng giờ', 'Hourly forecast')),
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(summary(report, units), style: AppText.small),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: CardDivider(),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, hour) in hours.indexed) ...[
                  _HourCell(
                    label: index == 0
                        ? tr('Bây giờ', 'Now')
                        : hourText(hour.time.hour),
                    icon: WeatherIcon.of(
                      index == 0 ? report.condition : hour.condition,
                    ),
                    chance: index == 0 ? 0 : hour.rainChance,
                    text: units.temp(index == 0 ? report.temp : hour.temp),
                  ),
                  if (index + 1 < hours.length)
                    if (_sunBetween(
                          index == 0 ? report.now : hour.time,
                          hours[index + 1].time,
                        )
                        case (final time, final up))
                      _HourCell(
                        label: clockText(time),
                        icon: UiIcon(
                          up ? UiArt.sunrise : UiArt.sunset,
                          color: AppColors.sun,
                        ),
                        text: up ? tr('Mọc', 'Sunrise') : tr('Lặn', 'Sunset'),
                        small: true,
                      ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HourCell extends StatelessWidget {
  const _HourCell({
    required this.label,
    required this.icon,
    required this.text,
    this.chance = 0,
    this.small = false,
  });

  final String label;
  final Widget icon;
  final double chance;
  final String text;
  final bool small;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: SizedBox(
      // Rộng theo cỡ chữ để giờ của hai cột không dính nhau.
      width: MediaQuery.textScalerOf(context).scale(58),
      child: Column(
        spacing: 4,
        children: [
          _Fit(label, AppText.smallBold),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Column(
              children: [
                SizedBox(height: 28, child: icon),
                if (chance >= 0.2)
                  Text(
                    percent(chance),
                    style: AppText.caption.copyWith(color: AppColors.rain),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 25 * MediaQuery.textScalerOf(context).scale(1),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text,
                  style: small ? AppText.smallBold : AppText.row,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class DailyCard extends StatelessWidget {
  const DailyCard({
    super.key,
    required this.report,
    required this.units,
    this.onDayTap,
  });

  final WeatherReport report;
  final Units units;
  final ValueChanged<DayForecast>? onDayTap;

  @override
  Widget build(BuildContext context) {
    final days = report.upcomingDays;
    final low = days.map((day) => day.min).reduce((a, b) => a < b ? a : b);
    final high = days.map((day) => day.max).reduce((a, b) => a > b ? a : b);
    return StickyCard(
      header: CardLabel(
        UiArt.calendar,
        tr('Dự báo ${days.length} ngày', '${days.length}-day forecast'),
      ),
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (index, day) in days.indexed) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: CardDivider(),
            ),
            InkWell(
              onTap: onDayTap == null ? null : () => onDayTap!(day),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _DayRow(
                  name: dayName(day.date, report.now),
                  day: day,
                  units: units,
                  low: low,
                  high: high,
                  now: index == 0 ? report.temp : null,
                  delay: 0.5 * index / days.length,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.name,
    required this.day,
    required this.units,
    required this.low,
    required this.high,
    required this.delay,
    this.now,
  });

  final String name;
  final DayForecast day;
  final Units units;
  final double low;
  final double high;
  final double delay;
  final double? now;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 50),
      child: Row(
        spacing: 9,
        children: [
          _Fit(name, AppText.row, width: 82),
          SizedBox(
            width: 36,
            child: Column(
              children: [
                WeatherIcon.of(day.condition, size: 26),
                if (day.condition.isWet && day.rainChance >= 0.2)
                  Text(
                    percent(day.rainChance),
                    style: AppText.caption.copyWith(color: AppColors.rain),
                  ),
              ],
            ),
          ),
          _Fit(
            units.temp(day.min),
            AppText.row.secondary,
            width: 36,
            alignment: Alignment.centerRight,
          ),
          Expanded(
            child: TemperatureRange(
              min: day.min,
              max: day.max,
              weekMin: low,
              weekMax: high,
              now: now,
              delay: delay,
            ),
          ),
          _Fit(
            units.temp(day.max),
            AppText.row,
            width: 36,
            alignment: Alignment.centerRight,
          ),
        ],
      ),
    ),
  );
}

class AirCard extends StatelessWidget {
  const AirCard(this.air, {super.key});
  final AirQuality air;

  @override
  Widget build(BuildContext context) => StickyCard(
    header: CardLabel(UiArt.leaf, tr('Chất lượng không khí', 'Air quality')),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(airLevel(air.level), style: AppText.subtitle),
        const SizedBox(height: 8),
        Text(airNote(air), style: AppText.small),
        const SizedBox(height: 16),
        LevelBar((air.level - 0.5) / 5),
      ],
    ),
  );
}

/// Ô vuông nhỏ: nhãn, số lớn, phần giữa và phần giải thích ở đáy.
class InfoTile extends StatelessWidget {
  const InfoTile({
    super.key,
    required this.art,
    required this.title,
    this.value,
    this.middle,
    this.note = '',
    this.bottom,
    this.onTap,
  });

  final UiArt art;
  final String title;
  final String? value;
  final Widget? middle;
  final String note;
  final Widget? bottom;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => StickyCard(
    onTap: onTap,
    header: CardLabel(art, title),
    padding: const EdgeInsets.fromLTRB(16, 0, 14, 14),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 122),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              if (value case final value?) _Fit(value, AppText.figure),
              ?middle,
            ],
          ),
          if (note.isNotEmpty || bottom != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: bottom ?? Text(note, style: AppText.small),
            ),
        ],
      ),
    ),
  );
}

/// Hai ô cạnh nhau, cao bằng nhau.
class TilePair extends StatelessWidget {
  const TilePair(this.left, this.right, {super.key});
  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Expanded(child: left),
        Expanded(child: right),
      ],
    ),
  );
}

class WindCard extends StatelessWidget {
  const WindCard({
    super.key,
    required this.report,
    required this.units,
    this.onTap,
  });
  final WeatherReport report;
  final Units units;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => StickyCard(
    onTap: onTap,
    header: CardLabel(UiArt.wind, tr('Gió', 'Wind')),
    padding: const EdgeInsets.fromLTRB(16, 2, 18, 16),
    child: _RowsBesideArt(
      rows: [
        (tr('Tốc độ', 'Speed'), units.wind(report.windSpeed)),
        (tr('Gió giật', 'Gusts'), units.wind(report.windGust)),
        (tr('Hướng', 'Direction'), windBearing(report.windDegrees)),
      ],
      artSize: 120,
      art: Compass(
        degrees: report.windDegrees,
        value: units.windValue(report.windSpeed),
        unit: units.settings.wind.label,
      ),
    ),
  );
}

/// Các dòng số liệu nằm cạnh một hình tròn. Màn hẹp hay chữ to thì hình nhỏ
/// lại trước, rồi chữ bớt to, để không chữ nào bị bẻ làm đôi.
class _RowsBesideArt extends StatelessWidget {
  const _RowsBesideArt({
    required this.rows,
    required this.art,
    required this.artSize,
  });

  final List<(String, String)> rows;
  final Widget art;
  final double artSize;

  static const _gap = 20.0;

  /// Bề ngang của dòng dài nhất, "Direction 315° NW", khi chữ chưa phóng to.
  static const _rowWidth = 124.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final room = box.maxWidth - _gap;
      final wanted = MediaQuery.textScalerOf(context).scale(_rowWidth);
      final size = (room - wanted).clamp(90.0, artSize);
      return MediaQuery.withClampedTextScaling(
        maxScaleFactor: math.max(1, (room - size) / _rowWidth),
        child: Row(
          spacing: _gap,
          children: [
            Expanded(child: _Rows(rows)),
            SizedBox.square(
              dimension: size,
              child: FittedBox(child: art),
            ),
          ],
        ),
      );
    },
  );
}

/// Vài dòng tên và giá trị, cách nhau bằng một vạch.
class _Rows extends StatelessWidget {
  const _Rows(this.rows);
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (index, (name, value)) in rows.indexed) ...[
        if (index > 0) const CardDivider(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            spacing: 8,
            children: [
              Expanded(child: Text(name, style: AppText.small)),
              Text(value, style: AppText.small.secondary),
            ],
          ),
        ),
      ],
    ],
  );
}

/// Hôm nay nóng hay mát hơn mọi năm.
class AveragesTile extends ConsumerWidget {
  const AveragesTile({super.key, required this.place, required this.report});
  final Place place;
  final WeatherReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final today = report.today;
    final key = (place, today.date);
    final data = ref.watch(climateProvider(key));
    final climate = data.valueOrNull;
    final failed = data.hasError && !data.isLoading;
    Widget row(String name, String value) => Row(
      spacing: 6,
      children: [
        Expanded(child: Text(name, style: AppText.small.secondary)),
        Text(value, style: AppText.smallBold),
      ],
    );
    return InfoTile(
      art: UiArt.chart,
      title: tr('So với mọi năm', 'Averages'),
      onTap: failed
          ? () => ref.invalidate(climateProvider(key))
          : () => AveragesSheet.open(context, place, report),
      value: climate == null
          ? failed
                ? '--'
                : null
          : warmerBy(climate, today, units),
      middle: climate == null
          ? failed
                ? Text(
                    tr(
                      'Chưa tải được, bấm để thử lại.',
                      'Couldn’t load. Tap to try again.',
                    ),
                    style: AppText.small,
                  )
                : const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 10,
                    children: [
                      Skeleton(width: 64, height: 32),
                      Skeleton(width: 104, height: 14),
                    ],
                  )
          : Text(averageNote(climate, today, units), style: AppText.smallBold),
      bottom: climate == null
          ? null
          : Column(
              children: [
                row(tr('Hôm nay', 'Today'), units.temp(today.max)),
                row(tr('Mọi năm', 'Average'), units.temp(climate.high)),
              ],
            ),
    );
  }
}

/// Thẻ mặt trăng nằm ngang, bấm vào để xem trăng cỡ lớn.
class MoonCard extends StatelessWidget {
  const MoonCard({super.key, required this.place, required this.report});
  final Place place;
  final WeatherReport report;

  @override
  Widget build(BuildContext context) {
    final now = clock();
    final moon = MoonState.at(now);
    final up = moonIsUp(now, place.lat, place.lon);
    final next = moonTimes(
      now,
      now.add(const Duration(hours: 26)),
      place.lat,
      place.lon,
    );
    final time = up ? next.set : next.rise;
    return StickyCard(
      onTap: () => MoonSheet.open(context, place, report),
      header: CardLabel(UiArt.moon, moonName(moon.phase)),
      padding: const EdgeInsets.fromLTRB(16, 2, 18, 16),
      child: _RowsBesideArt(
        rows: [
          (tr('Phần sáng', 'Illumination'), percent(moon.lit)),
          (
            up ? tr('Trăng lặn', 'Moonset') : tr('Trăng mọc', 'Moonrise'),
            time == null
                ? '--'
                : clockText(
                    localTime(
                      time.millisecondsSinceEpoch ~/ 1000,
                      report.offset,
                    ),
                  ),
          ),
          (tr('Trăng tròn tới', 'Next full moon'), daysUntil(moon)),
        ],
        artSize: 108,
        art: MoonDisc(moon.phase, tilt: moon.tilt, size: 108),
      ),
    );
  }
}

/// Các ô số liệu ở nửa dưới màn hình, mỗi phần tử là một hàng.
List<Widget> detailTiles({
  required Place place,
  required WeatherReport report,
  required Units units,
  required void Function(Metric metric, {bool feelsLike}) onMetric,
}) {
  final days = report.upcomingDays;
  final today = days.first;
  final sun = sunTexts(report);
  final tomorrowRain = days.length > 1 ? days[1].rainMm : 0.0;
  final view = report.farthestView;
  return [
    TilePair(
      AveragesTile(place: place, report: report),
      InfoTile(
        art: UiArt.thermometer,
        title: tr('Cảm nhận', 'Feels like'),
        value: units.temp(report.feelsLike),
        note: feelsLikeNote(report),
        onTap: () => onMetric(Metric.temperature, feelsLike: true),
      ),
    ),
    WindCard(report: report, units: units, onTap: () => onMetric(Metric.wind)),
    TilePair(
      InfoTile(
        art: UiArt.sun,
        title: tr('Chỉ số UV', 'UV index'),
        value: '${report.uvi.round()}',
        onTap: () => onMetric(Metric.uv),
        note: uvNote(report),
        middle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text(uvLevel(report.uvi), style: AppText.smallBold),
            LevelBar(report.uvi / 11),
          ],
        ),
      ),
      InfoTile(
        art: sun.isSunrise ? UiArt.sunrise : UiArt.sunset,
        title: sun.title,
        value: sun.value,
        note: sun.note,
        middle: today.sunrise == null || today.sunset == null
            ? null
            : SunArc(
                sunrise: today.sunrise!,
                sunset: today.sunset!,
                now: report.now,
              ),
      ),
    ),
    TilePair(
      InfoTile(
        art: UiArt.umbrella,
        title: tr('Lượng mưa', 'Precipitation'),
        value: units.rain(today.rainMm),
        onTap: () => onMetric(Metric.rain),
        note: tomorrowRain < 0.1
            ? tr('Ngày mai không mưa.', 'No rain tomorrow.')
            : '${tr('Ngày mai:', 'Tomorrow:')} ${units.rain(tomorrowRain)}',
        middle: Text(tr('trong hôm nay', 'today'), style: AppText.smallBold),
      ),
      InfoTile(
        art: UiArt.eye,
        title: tr('Tầm nhìn', 'Visibility'),
        value: visibilityText(view),
        onTap: () => onMetric(Metric.visibility),
        note: visibilityNote(view),
      ),
    ),
    MoonCard(place: place, report: report),
    TilePair(
      InfoTile(
        art: UiArt.droplets,
        title: tr('Độ ẩm', 'Humidity'),
        value: '${report.humidity}%',
        onTap: () => onMetric(Metric.humidity),
        note:
            '${tr('Điểm sương:', 'Dew point:')} ${units.temp(report.dewPoint)}',
      ),
      InfoTile(
        art: UiArt.gauge,
        title: tr('Áp suất', 'Pressure'),
        onTap: () => onMetric(Metric.pressure),
        middle: Center(
          child: PressureDial(
            hpa: report.pressure,
            value: units.pressureValue(report.pressure),
            unit: units.settings.pressure.label,
            trend: report.hasMore ? pressureTrend(report) : null,
          ),
        ),
      ),
    ),
  ];
}
