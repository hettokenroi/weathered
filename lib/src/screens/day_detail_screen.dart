import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/weather_models.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../utils/language.dart';
import '../utils/weather_text.dart';
import '../widgets/common.dart';
import '../widgets/day_chart.dart';
import '../widgets/icons.dart';

/// Chi tiết nhiệt độ hoặc chỉ số UV của từng ngày.
class DayDetailScreen extends ConsumerStatefulWidget {
  const DayDetailScreen({
    super.key,
    required this.report,
    this.initialDay,
    this.showUv = false,
  });

  final WeatherReport report;
  final DayForecast? initialDay;
  final bool showUv;

  @override
  ConsumerState<DayDetailScreen> createState() => _DayDetailScreenState();
}

class _DayDetailScreenState extends ConsumerState<DayDetailScreen> {
  late DayForecast _day = widget.initialDay ?? widget.report.today;
  bool _feelsLike = false;
  double? _hour;

  @override
  Widget build(BuildContext context) {
    final units = ref.watch(unitsProvider);
    final inset = sideInset(context);
    return Scaffold(
      backgroundColor: AppColors.surfaceGroup,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
              child: Row(
                children: [
                  const SizedBox(width: 44),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 8,
                      children: [
                        UiIcon(
                          widget.showUv ? UiArt.sun : UiArt.thermometer,
                          size: 20,
                        ),
                        Text(
                          widget.showUv
                              ? tr('Chỉ số UV', 'UV index')
                              : tr('Nhiệt độ', 'Temperature'),
                          style: AppText.button,
                        ),
                      ],
                    ),
                  ),
                  RoundButton(
                    art: UiArt.close,
                    label: tr('Đóng', 'Close'),
                    size: 44,
                    iconSize: 18,
                    fill: AppColors.surfaceRaised,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  inset,
                  8,
                  inset,
                  MediaQuery.paddingOf(context).bottom + 24,
                ),
                children: [
                  _DayStrip(
                    days: widget.report.upcomingDays,
                    selected: _day,
                    onSelected: (day) => setState(() {
                      _day = day;
                      _hour = null;
                    }),
                  ),
                  const SizedBox(height: 18),
                  ...(widget.showUv ? _uv() : _temperature(units)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _temperature(Units units) {
    final points = temperaturePoints(
      widget.report,
      _day,
      feelsLike: _feelsLike,
    );
    final shown = [
      for (final point in points)
        DayPoint(point.hour, units.tempValue(point.value)),
    ];
    final scale = _niceScale(shown);
    final hour = _hour;
    final hourly = hoursOf(widget.report, _day).toList();
    final low = points.map((point) => point.value).reduce(math.min);
    final high = points.map((point) => point.value).reduce(math.max);

    return [
      _Summary(
        caption: longDate(_day.date),
        value: hour == null
            ? units.temp(_feelsLike ? high : _day.max)
            : '${valueAt(shown, hour).round()}°',
        note: hour == null
            ? '${tr('Thấp nhất', 'Low')} ${units.temp(_feelsLike ? low : _day.min)}'
            : tr(
                'Lúc ${hourText(hour.round())}',
                'At ${hourText(hour.round())}',
              ),
      ),
      const SizedBox(height: 18),
      if (hourly.length == 24)
        Padding(
          padding: EdgeInsets.only(
            right: 43 * MediaQuery.textScalerOf(context).scale(1),
            bottom: 10,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final at in const [1, 5, 8, 12, 15, 19, 22])
                WeatherIcon.of(hourly[at].condition, size: 22),
            ],
          ),
        ),
      DayChart(
        points: shown,
        min: scale.first,
        max: scale.last,
        ticks: scale,
        tickLabel: (value) => '${value.round()}°',
        colorAt: (value) => AppColors.temperature(
          units.tempValue(0) == 0 ? value : (value - 32) * 5 / 9,
        ),
        selected: hour,
        onSelected: (value) => setState(() => _hour = value),
      ),
      const SizedBox(height: 18),
      Segmented(
        labels: [tr('Nhiệt độ thực', 'Actual'), tr('Cảm nhận', 'Feels like')],
        selected: _feelsLike ? 1 : 0,
        onChanged: (index) => setState(() => _feelsLike = index == 1),
      ),
      const SizedBox(height: 18),
      _TextCard(
        title: tr('Trong ngày', 'During the day'),
        text: dayNote(widget.report, _day, units),
        note: hasMiddayHours(widget.report, _day)
            ? null
            : _day == widget.report.today
            ? tr(
                'Các giờ đã qua được vẽ ước chừng.',
                'Past hours are an estimate.',
              )
            : tr(
                'Ngày này chưa có dự báo từng giờ nên đường cong là ước '
                    'chừng.',
                'There is no hourly forecast for this day yet, so the '
                    'curve is an estimate.',
              ),
      ),
    ];
  }

  List<Widget> _uv() {
    final data = uvPoints(widget.report, _day);
    final hour = _hour;
    final value = hour == null ? _day.uvi : valueAt(data.points, hour);
    final peak = data.points.reduce((a, b) => b.value > a.value ? b : a);
    final top = math.max(12.0, (_day.uvi / 3).ceil() * 3.0);
    return [
      _Summary(
        caption: longDate(_day.date),
        value: '${value.round()}  ${uvLevel(value)}',
        note: hour == null
            ? tr(
                'Cao nhất lúc ${hourText(peak.hour.round())}',
                'Highest at ${hourText(peak.hour.round())}',
              )
            : tr(
                'Lúc ${hourText(hour.round())}',
                'At ${hourText(hour.round())}',
              ),
      ),
      const SizedBox(height: 18),
      DayChart(
        points: data.points,
        min: 0,
        max: top,
        ticks: [for (var tick = 0.0; tick <= top; tick += 3) tick],
        tickLabel: (value) => '${value.round()}',
        colorAt: _uvColor,
        selected: hour,
        onSelected: (value) => setState(() => _hour = value),
      ),
      const SizedBox(height: 18),
      _TextCard(
        title: tr('Nên làm gì', 'What to do'),
        text: uvAdvice(data.points),
        note: data.estimated
            ? tr(
                'Một phần đường cong được ước tính từ mức cao nhất trong '
                    'ngày.',
                'Part of the curve is estimated from the day’s highest '
                    'level.',
              )
            : null,
      ),
      const SizedBox(height: 18),
      _TextCard(
        title: tr('Chỉ số UV là gì', 'What is the UV index?'),
        text: tr(
          'Con số cho biết tia cực tím mạnh tới đâu. Số càng cao thì da '
              'càng nhanh bị cháy nắng.',
          'It tells you how strong the sun’s ultraviolet rays are. The '
              'higher the number, the faster skin burns.',
        ),
      ),
    ];
  }

  static Color _uvColor(double uvi) {
    const marks = [0.0, 3.4, 6.0, 8.4, 12.0];
    for (var i = 1; i < marks.length; i++) {
      if (uvi <= marks[i]) {
        return Color.lerp(
          AppColors.levels[i - 1],
          AppColors.levels[i],
          (uvi - marks[i - 1]) / (marks[i] - marks[i - 1]),
        )!;
      }
    }
    return AppColors.levels.last;
  }

  /// Các vạch chia tròn số, khoảng 4 vạch, phủ hết giá trị.
  static List<double> _niceScale(List<DayPoint> points) {
    final low = points.map((point) => point.value).reduce(math.min);
    final high = points.map((point) => point.value).reduce(math.max);
    for (final step in const [2.0, 4.0, 5.0, 10.0, 20.0]) {
      final from = ((low - 0.5) / step).floor() * step;
      final to = ((high + 0.5) / step).ceil() * step;
      if ((to - from) / step > 4) continue;
      return [for (var tick = from; tick <= to; tick += step) tick];
    }
    return [low.floorToDouble(), high.ceilToDouble()];
  }
}

class _DayStrip extends StatelessWidget {
  const _DayStrip({
    required this.days,
    required this.selected,
    required this.onSelected,
  });

  final List<DayForecast> days;
  final DayForecast selected;
  final ValueChanged<DayForecast> onSelected;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      for (final day in days)
        Flexible(
          child: Semantics(
            button: true,
            selected: day == selected,
            label: longDate(day.date),
            excludeSemantics: true,
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => onSelected(day),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  spacing: 6,
                  children: [
                    Text(
                      shortWeekday(day.date),
                      style: AppText.caption.secondary,
                    ),
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: day == selected
                            ? AppColors.textPrimary
                            : AppColors.surfaceRaised,
                      ),
                      child: Text(
                        '${day.date.day}',
                        style: AppText.button.copyWith(
                          color: day == selected ? AppColors.textOnLight : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.caption,
    required this.value,
    required this.note,
  });

  final String caption;
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(caption, style: AppText.small.secondary),
      Text(value, style: AppText.figure),
      Text(note, style: AppText.small.secondary),
    ],
  );
}

class _TextCard extends StatelessWidget {
  const _TextCard({required this.title, required this.text, this.note});

  final String title;
  final String text;
  final String? note;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Text(title, style: AppText.subtitle),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surfaceRaised,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text(text, style: AppText.body),
            if (note case final note?)
              Text(note, style: AppText.small.secondary),
          ],
        ),
      ),
    ],
  );
}
