import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/open_meteo.dart';
import '../data/user_data.dart';
import '../data/weather_models.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../utils/language.dart';
import '../utils/metrics.dart';
import '../utils/weather_text.dart';
import '../widgets/common.dart';
import '../widgets/day_chart.dart';
import '../widgets/icons.dart';
import '../widgets/motion.dart';
import '../widgets/sheet.dart';

/// Ngày hôm nay so với cùng thời gian của 10 năm trước.
class AveragesSheet extends ConsumerStatefulWidget {
  const AveragesSheet({
    super.key,
    required this.place,
    required this.report,
    required this.scroll,
  });

  final Place place;
  final WeatherReport report;
  final ScrollController scroll;

  static Future<void> open(
    BuildContext context,
    Place place,
    WeatherReport report,
  ) => openSheet(
    context,
    (context, scroll) =>
        AveragesSheet(place: place, report: report, scroll: scroll),
  );

  @override
  ConsumerState<AveragesSheet> createState() => _AveragesSheetState();
}

class _AveragesSheetState extends ConsumerState<AveragesSheet> {
  bool _rain = false;
  double? _at;

  @override
  Widget build(BuildContext context) {
    final key = (widget.place, widget.report.today.date);
    final climate = ref.watch(climateProvider(key));
    final units = ref.watch(unitsProvider);
    return Column(
      children: [
        SheetTitle(art: UiArt.chart, title: tr('So với mọi năm', 'Averages')),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              MediaQuery.paddingOf(context).bottom + 28,
            ),
            children: [
              Segmented(
                labels: [
                  tr('Nhiệt độ', 'Temperature'),
                  tr('Lượng mưa', 'Precipitation'),
                ],
                selected: _rain ? 1 : 0,
                onChanged: (index) => setState(() {
                  _rain = index == 1;
                  _at = null;
                }),
              ),
              const SizedBox(height: 20),
              AnimatedSwitcher(
                duration: motion(context, 320),
                child: climate.when(
                  data: (climate) => KeyedSubtree(
                    key: const ValueKey('số liệu'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _rain
                          ? _rainPart(climate, units)
                          : _temperaturePart(climate, units),
                    ),
                  ),
                  loading: () => const _Waiting(),
                  error: (_, _) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 60),
                    child: Column(
                      spacing: 16,
                      children: [
                        Text(
                          tr(
                            'Chưa tải được số liệu các năm trước.',
                            'Couldn’t load data from past years.',
                          ),
                          textAlign: TextAlign.center,
                          style: AppText.body,
                        ),
                        TextAction(
                          tr('Thử lại', 'Try again'),
                          onPressed: () => ref.invalidate(climateProvider(key)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _temperaturePart(Climate climate, Units units) {
    final report = widget.report, today = report.today;
    List<DayPoint> shown(Iterable<DayPoint> points) => [
      for (final point in points)
        DayPoint(point.hour, units.tempValue(point.value)),
    ];
    // Thêm mốc 24 giờ để vùng mờ chạm mép phải.
    List<DayPoint> band(List<double> hours) => shown([
      for (var hour = 0; hour <= 24; hour++)
        DayPoint(hour.toDouble(), hours[hour % 24]),
    ]);
    final points = shown(temperaturePoints(report, today));
    final low = band(climate.hourLow), high = band(climate.hourHigh);
    final all = [...points, ...low, ...high].map((point) => point.value);
    final ticks = niceTicks(
      all.reduce(math.min) - 0.5,
      all.reduce(math.max) + 0.5,
      const [2, 4, 5],
    );
    final now = report.now.hour + report.now.minute / 60;
    final at = _at;
    final hour = at == null ? 0 : at.round() % 24;
    return [
      _Headline(
        value: at == null
            ? warmerBy(climate, today, units)
            : '${valueAt(points, at).round()}°',
        note: at == null
            ? averageNote(climate, today, units)
            : tr(
                'Lúc ${hourText(hour)}, mọi năm '
                    '${units.temp(climate.hourLow[hour])}–'
                    '${units.temp(climate.hourHigh[hour])}',
                'At ${hourText(hour)}, normally '
                    '${units.temp(climate.hourLow[hour])}–'
                    '${units.temp(climate.hourHigh[hour])}',
              ),
      ),
      const SizedBox(height: 16),
      DayChart(
        key: const ValueKey('nhiệt độ'),
        points: points,
        bandLow: low,
        bandHigh: high,
        ticks: ticks,
        tickLabel: (value) => '${value.round()}°',
        colorAt: (value) => AppColors.temperature(
          units.tempValue(0) == 0 ? value : (value - 32) * 5 / 9,
        ),
        now: now,
        selected: at,
        onSelected: (value) => setState(() => _at = value),
      ),
      const SizedBox(height: 14),
      _Keys([
        (AppColors.temperature(30), tr('Hôm nay', 'Today')),
        (const Color(0x66FFFFFF), tr('Khoảng thường gặp', 'Normal range')),
      ]),
      const SizedBox(height: 22),
      SheetSection(
        title: tr('Tóm tắt', 'Summary'),
        text: tr(
          'Hôm nay cao nhất ${units.temp(today.max)}. Vào dịp này mọi năm, '
              'mức cao nhất trung bình là ${units.temp(climate.high)} và thấp '
              'nhất trung bình là ${units.temp(climate.low)}.',
          'Today’s high is ${units.temp(today.max)}. Around this date, the '
              'average high is ${units.temp(climate.high)} and the average '
              'low is ${units.temp(climate.low)}.',
        ),
      ),
      const SizedBox(height: 22),
      _about(),
    ];
  }

  List<Widget> _rainPart(Climate climate, Units units) {
    List<DayPoint> shown(List<double> days) => [
      for (final (index, value) in days.indexed)
        DayPoint(index.toDouble(), value * units.settings.rain.perMm),
    ];
    final points = shown(climate.rain), usual = shown(climate.usualRain);
    final top = [
      points.last.value,
      usual.last.value,
      5 * units.settings.rain.perMm,
    ].reduce(math.max);
    final span = climate.rain.length - 1.0;
    final today = widget.report.today.date;
    String date(double at) =>
        shortDate(today.subtract(Duration(days: (span - at).round())));
    final at = _at?.clamp(0.0, span);
    final total = climate.rain.last, normal = climate.usualRain.last;
    final difference = units.rain((total - normal).abs());
    return [
      _Headline(
        value: units.rain(at == null ? total : climate.rain[at.round()]),
        note: at == null
            ? tr('Tổng 30 ngày qua', 'Total for the last 30 days')
            : tr(
                'Tính đến ${date(at)}, mọi năm '
                    '${units.rain(climate.usualRain[at.round()])}',
                'By ${date(at)}, normally '
                    '${units.rain(climate.usualRain[at.round()])}',
              ),
      ),
      const SizedBox(height: 16),
      DayChart(
        key: const ValueKey('mưa'),
        points: points,
        second: usual,
        ticks: niceTicks(0, top),
        tickLabel: Units.short,
        colorAt: (_) => const Color(0xFF5AB4FF),
        span: span,
        labels: [for (var i = 0; i < 4; i++) date(span * i / 4)],
        selected: at,
        onSelected: (value) => setState(() => _at = value),
      ),
      const SizedBox(height: 14),
      _Keys([
        (const Color(0xFF5AB4FF), tr('Năm nay', 'This year')),
        (const Color(0x805AB4FF), tr('Mọi năm', 'Average')),
      ]),
      const SizedBox(height: 22),
      SheetSection(
        title: tr('Tóm tắt', 'Summary'),
        text: (total - normal).abs() < math.max(2, normal * 0.05)
            ? tr(
                '30 ngày qua mưa gần bằng mọi năm.',
                'Rainfall over the last 30 days is close to average.',
              )
            : total > normal
            ? tr(
                '30 ngày qua mưa nhiều hơn mọi năm $difference.',
                'The last 30 days had $difference more rain than average.',
              )
            : tr(
                '30 ngày qua mưa ít hơn mọi năm $difference.',
                'The last 30 days had $difference less rain than average.',
              ),
      ),
      const SizedBox(height: 22),
      _about(),
    ];
  }

  Widget _about() => SheetSection(
    title: tr('Số liệu từ đâu', 'About this data'),
    text: tr(
      'Tính từ 10 năm gần nhất, lấy các ngày quanh hôm nay. Khoảng thường '
          'gặp bỏ đi 10% nóng nhất và 10% lạnh nhất. Nguồn: Open-Meteo.',
      'Based on the last 10 years, using days around today’s date. The normal '
          'range leaves out the hottest 10% and coldest 10%. Source: '
          'Open-Meteo.',
    ),
  );
}

/// "+4°" hoặc "-2°" so với mức cao nhất trung bình.
String warmerBy(Climate climate, DayForecast today, Units units) {
  final difference =
      units.tempValue(today.max).round() -
      units.tempValue(climate.high).round();
  return difference > 0 ? '+$difference°' : '$difference°'.replaceAll('-', '−');
}

String averageNote(Climate climate, DayForecast today, Units units) {
  final difference =
      units.tempValue(today.max).round() -
      units.tempValue(climate.high).round();
  return difference == 0
      ? tr('Nóng bằng mọi năm', 'Same as the average high')
      : difference > 0
      ? tr('Nóng hơn mọi năm', 'Above the average high')
      : tr('Mát hơn mọi năm', 'Below the average high');
}

class _Headline extends StatelessWidget {
  const _Headline({required this.value, required this.note});
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(value, style: AppText.figure),
      Text(note, style: AppText.small.secondary),
    ],
  );
}

class _Keys extends StatelessWidget {
  const _Keys(this.items);
  final List<(Color, String)> items;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    runSpacing: 6,
    children: [
      for (final (color, label) in items)
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            ),
            Text(label, style: AppText.caption.secondary),
          ],
        ),
    ],
  );
}

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr('Đang tải', 'Loading'),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Skeleton(width: 90, height: 34),
        Skeleton(width: 190, height: 16),
        SizedBox(height: 4),
        Skeleton(height: 200),
        SizedBox(height: 10),
        Skeleton(width: 120, height: 22),
        Skeleton(height: 96),
      ],
    ),
  );
}
