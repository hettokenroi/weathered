import 'package:material_ui/material_ui.dart';

import '../data/weather_models.dart';
import '../theme.dart';
import '../utils/language.dart';
import '../utils/weather_text.dart';
import 'common.dart';
import 'gauges.dart';
import 'icons.dart';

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

  @override
  Widget build(BuildContext context) {
    final hours = report.upcomingHours.take(25).toList();
    return GlassCard(
      onTap: onTap,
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
                for (final (index, hour) in hours.indexed)
                  _HourCell(
                    label: index == 0
                        ? tr('Bây giờ', 'Now')
                        : hourText(hour.time.hour),
                    condition: index == 0 ? report.condition : hour.condition,
                    chance: index == 0 ? 0 : hour.rainChance,
                    temp: units.temp(index == 0 ? report.temp : hour.temp),
                  ),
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
    required this.condition,
    required this.chance,
    required this.temp,
  });

  final String label;
  final Condition condition;
  final double chance;
  final String temp;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: SizedBox(
      width: 58,
      child: Column(
        spacing: 4,
        children: [
          _Fit(label, AppText.smallBold),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Column(
              children: [
                WeatherIcon.of(condition),
                if (chance >= 0.2)
                  Text(
                    percent(chance),
                    style: AppText.caption.copyWith(color: AppColors.rain),
                  ),
              ],
            ),
          ),
          Text(temp, style: AppText.row),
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
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: CardLabel(
              UiArt.calendar,
              tr('Dự báo ${days.length} ngày', '${days.length}-day forecast'),
            ),
          ),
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
    this.now,
  });

  final String name;
  final DayForecast day;
  final Units units;
  final double low;
  final double high;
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
  Widget build(BuildContext context) => GlassCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CardLabel(UiArt.leaf, tr('Chất lượng không khí', 'Air quality')),
        const SizedBox(height: 8),
        Text(airLevel(air.level), style: AppText.subtitle),
        const SizedBox(height: 8),
        Text(airNote(air), style: AppText.small),
        const SizedBox(height: 16),
        LevelBar((air.level - 0.5) / 5),
      ],
    ),
  );
}

/// Ô vuông nhỏ: nhãn, số lớn, phần giữa và một câu giải thích ở đáy.
class InfoTile extends StatelessWidget {
  const InfoTile({
    super.key,
    required this.art,
    required this.title,
    this.value,
    this.middle,
    this.note = '',
    this.onTap,
  });

  final UiArt art;
  final String title;
  final String? value;
  final Widget? middle;
  final String note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GlassCard(
    onTap: onTap,
    padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 144),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              CardLabel(art, title),
              if (value case final value?) _Fit(value, AppText.figure),
              ?middle,
            ],
          ),
          if (note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(note, style: AppText.small),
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
  const WindCard({super.key, required this.report, required this.units});
  final WeatherReport report;
  final Units units;

  @override
  Widget build(BuildContext context) {
    Widget row(String name, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(child: Text(name, style: AppText.small)),
          Text(value, style: AppText.small.secondary),
        ],
      ),
    );
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          CardLabel(UiArt.wind, tr('Gió', 'Wind')),
          Row(
            spacing: 20,
            children: [
              Expanded(
                child: Column(
                  children: [
                    row(tr('Tốc độ', 'Speed'), units.wind(report.windSpeed)),
                    const CardDivider(),
                    row(
                      tr('Hướng', 'Direction'),
                      windDirection(report.windDegrees),
                    ),
                    const CardDivider(),
                    row(
                      tr('Cấp gió', 'Beaufort'),
                      '${tr('Cấp', 'Force')} ${windForce(report.windSpeed)}',
                    ),
                  ],
                ),
              ),
              Compass(
                degrees: report.windDegrees,
                value: units.windValue(report.windSpeed),
                unit: units.settings.wind.label,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Các ô số liệu ở nửa dưới màn hình.
class DetailTiles extends StatelessWidget {
  const DetailTiles({
    super.key,
    required this.report,
    required this.units,
    this.onUvTap,
  });

  final WeatherReport report;
  final Units units;
  final VoidCallback? onUvTap;

  @override
  Widget build(BuildContext context) {
    final days = report.upcomingDays;
    final today = days.first;
    final sun = sunTexts(report);
    final tomorrowRain = days.length > 1 ? days[1].rainMm : 0.0;
    return Column(
      spacing: 10,
      children: [
        TilePair(
          InfoTile(
            art: UiArt.thermometer,
            title: tr('Cảm nhận', 'Feels like'),
            value: units.temp(report.feelsLike),
            note: feelsLikeNote(report),
          ),
          InfoTile(
            art: UiArt.sun,
            title: tr('Chỉ số UV', 'UV index'),
            value: '${report.uvi.round()}',
            onTap: onUvTap,
            note:
                '${tr('Hôm nay cao nhất', 'Today’s high:')} ${today.uvi.round()}',
            middle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Text(uvLevel(report.uvi), style: AppText.smallBold),
                LevelBar(report.uvi / 11),
              ],
            ),
          ),
        ),
        WindCard(report: report, units: units),
        TilePair(
          InfoTile(
            art: UiArt.sunrise,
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
          InfoTile(
            art: UiArt.umbrella,
            title: tr('Lượng mưa', 'Precipitation'),
            value: units.rain(today.rainMm),
            note: tomorrowRain < 0.1
                ? tr('Ngày mai không mưa.', 'No rain tomorrow.')
                : '${tr('Ngày mai:', 'Tomorrow:')} ${units.rain(tomorrowRain)}',
            middle: Text(
              tr('trong hôm nay', 'today'),
              style: AppText.smallBold,
            ),
          ),
        ),
        TilePair(
          InfoTile(
            art: UiArt.eye,
            title: tr('Tầm nhìn', 'Visibility'),
            value: visibilityText(report.visibility),
            note: visibilityNote(report.visibility),
          ),
          InfoTile(
            art: UiArt.droplets,
            title: tr('Độ ẩm', 'Humidity'),
            value: '${report.humidity}%',
            note:
                '${tr('Điểm sương:', 'Dew point:')} ${units.temp(report.dewPoint)}',
          ),
        ),
        TilePair(
          InfoTile(
            art: UiArt.moon,
            title: tr('Mặt trăng', 'Moon'),
            note: moonName(today.moonPhase),
            middle: Center(child: MoonDisc(today.moonPhase)),
          ),
          InfoTile(
            art: UiArt.gauge,
            title: tr('Áp suất', 'Pressure'),
            middle: Center(
              child: PressureDial(
                hpa: report.pressure,
                value: units.pressureValue(report.pressure),
                unit: units.settings.pressure.label,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
