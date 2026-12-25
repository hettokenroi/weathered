import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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

UiArt metricArt(Metric metric) => switch (metric) {
  Metric.temperature => UiArt.thermometer,
  Metric.uv => UiArt.sun,
  Metric.wind => UiArt.wind,
  Metric.rain => UiArt.umbrella,
  Metric.humidity => UiArt.droplets,
  Metric.visibility => UiArt.eye,
  Metric.pressure => UiArt.gauge,
};

/// Chi tiết từng giờ của một loại số liệu, đổi được ngày và đổi được loại.
class MetricSheet extends ConsumerStatefulWidget {
  const MetricSheet({
    super.key,
    required this.report,
    required this.scroll,
    this.metric = Metric.temperature,
    this.day,
    this.feelsLike = false,
  });

  final WeatherReport report;
  final ScrollController scroll;
  final Metric metric;
  final DayForecast? day;
  final bool feelsLike;

  static Future<void> open(
    BuildContext context,
    WeatherReport report, {
    Metric metric = Metric.temperature,
    DayForecast? day,
    bool feelsLike = false,
  }) => openSheet(
    context,
    (context, scroll) => MetricSheet(
      report: report,
      scroll: scroll,
      metric: metric,
      day: day,
      feelsLike: feelsLike,
    ),
  );

  @override
  ConsumerState<MetricSheet> createState() => _MetricSheetState();
}

class _MetricSheetState extends ConsumerState<MetricSheet> {
  late Metric _metric = widget.metric;
  late DayForecast _day = widget.day ?? widget.report.today;
  late bool _feelsLike = widget.feelsLike;
  double? _hour;

  @override
  Widget build(BuildContext context) {
    final units = ref.watch(unitsProvider);
    final data = MetricDay(
      widget.report,
      _day,
      _metric,
      units,
      feelsLike: _feelsLike,
    );
    final hour = _hour;
    final shown = hour == null || !data.hasChart
        ? data.headline
        : data.at(hour, valueAt(data.points, hour));
    final compare = data.comparison;
    final summary = data.summary;

    return Column(
      children: [
        SheetTitle(art: metricArt(_metric), title: _metric.label),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: EdgeInsets.fromLTRB(
              0,
              4,
              0,
              MediaQuery.paddingOf(context).bottom + 28,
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
              const SizedBox(height: 12),
              const CardDivider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      longDate(_day.date),
                      textAlign: TextAlign.center,
                      style: AppText.smallBold,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(shown.value, style: AppText.figure),
                              ),
                              Text(
                                shown.note,
                                maxLines: 2,
                                style: AppText.small.secondary,
                              ),
                            ],
                          ),
                        ),
                        _MetricPicker(
                          selected: _metric,
                          onSelected: (metric) => setState(() {
                            _metric = metric;
                            _hour = null;
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (data.hasChart)
                      DayChart(
                        points: data.points,
                        second: data.second,
                        bars: _metric == Metric.rain,
                        ticks: data.ticks,
                        tickLabel: data.tickText,
                        colorAt: (value) => _color(_metric, value, units),
                        now: data.isToday
                            ? widget.report.now.hour +
                                  widget.report.now.minute / 60
                            : null,
                        head: _head(data, units),
                        selected: hour,
                        onSelected: (value) => setState(() => _hour = value),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Text(
                          tr(
                            'Ngày này chưa có dự báo từng giờ.',
                            'There is no hourly forecast for this day yet.',
                          ),
                          textAlign: TextAlign.center,
                          style: AppText.body.tertiary,
                        ),
                      ),
                    if (_metric == Metric.temperature) ...[
                      const SizedBox(height: 18),
                      Segmented(
                        labels: [
                          tr('Nhiệt độ thực', 'Actual'),
                          tr('Cảm nhận', 'Feels like'),
                        ],
                        selected: _feelsLike ? 1 : 0,
                        onChanged: (index) =>
                            setState(() => _feelsLike = index == 1),
                      ),
                    ],
                    if (_metric == Metric.wind && data.hasChart) ...[
                      const SizedBox(height: 14),
                      Row(
                        spacing: 16,
                        children: [
                          _Key(_windColor, tr('Gió', 'Wind')),
                          _Key(
                            _windColor.withValues(alpha: 0.5),
                            tr('Gió giật', 'Gusts'),
                          ),
                        ],
                      ),
                    ],
                    if (summary.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      SheetSection(
                        title: _metric == Metric.uv
                            ? tr('Nên làm gì', 'What to do')
                            : tr('Trong ngày', 'During the day'),
                        text: summary,
                        note: _note(data),
                      ),
                    ],
                    if (compare != null) ...[
                      const SizedBox(height: 22),
                      SheetSection(
                        title: tr('So với hôm trước', 'Daily comparison'),
                        text: compare.text,
                        child: _CompareBars(
                          compare,
                          _color(_metric, data.ticks.last * 0.7, units),
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    SheetSection(
                      title: _metric.aboutTitle,
                      text: _metric.about,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String? _note(MetricDay data) {
    if (_metric == Metric.temperature && !hasMiddayHours(widget.report, _day)) {
      return data.isToday
          ? tr(
              'Các giờ đã qua được vẽ ước chừng.',
              'Past hours are an estimate.',
            )
          : tr(
              'Ngày này chưa có dự báo từng giờ nên đường cong là ước chừng.',
              'There is no hourly forecast for this day yet, so the curve is '
                  'an estimate.',
            );
    }
    if (_metric == Metric.uv && uvPoints(widget.report, _day).estimated) {
      return tr(
        'Một phần đường cong được ước tính từ mức cao nhất trong ngày.',
        'Part of the curve is estimated from the day’s highest level.',
      );
    }
    return null;
  }

  /// Hàng nhỏ trên biểu đồ, cứ 3 giờ một ô.
  List<Widget>? _head(MetricDay data, Units units) {
    if (data.hours.length < 24) return null;
    final style = AppText.caption.secondary;
    return [
      for (var at = 1; at < 24; at += 3)
        () {
          final hour = data.hours[at];
          return switch (_metric) {
            Metric.temperature => WeatherIcon.of(hour.condition, size: 22),
            Metric.uv => Text('${hour.uvi.round()}', style: style),
            Metric.rain => Text(percent(hour.rainChance), style: style),
            Metric.humidity => Text('${hour.humidity.round()}%', style: style),
            Metric.wind => AnimatedRotation(
              // Mũi tên gốc chỉ lên trên, gió từ hướng Bắc thì thổi xuống.
              turns: hour.windDegrees / 360 + 0.5,
              duration: motion(context, 420),
              curve: smoothOut,
              child: Semantics(
                label: windDirection(hour.windDegrees),
                child: const UiIcon(
                  UiArt.arrowUp,
                  size: 17,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            Metric.pressure => Text(switch (data.hours[at + 1].pressure -
                data.hours[at - 1].pressure) {
              > 0.7 => '↑',
              < -0.7 => '↓',
              _ => '=',
            }, style: style),
            Metric.visibility => Text(
              '${(hour.visibility / 1000).round()}',
              style: style,
            ),
          };
        }(),
    ];
  }

  static const _windColor = Color(0xFF63D2E6);

  static Color _color(Metric metric, double value, Units units) =>
      switch (metric) {
        Metric.temperature => AppColors.temperature(
          units.tempValue(0) == 0 ? value : (value - 32) * 5 / 9,
        ),
        Metric.uv => _uvColor(value),
        Metric.wind => _windColor,
        Metric.rain => const Color(0xFF5AB4FF),
        Metric.humidity => const Color(0xFF6FB8FF),
        Metric.visibility => const Color(0xFFBCCDE4),
        Metric.pressure => const Color(0xFFB79CFF),
      };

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
}

/// Chấm màu và tên của một đường trên biểu đồ.
class _Key extends StatelessWidget {
  const _Key(this.color, this.label);
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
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
  );
}

class _MetricPicker extends StatelessWidget {
  const _MetricPicker({required this.selected, required this.onSelected});
  final Metric selected;
  final ValueChanged<Metric> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<Metric>(
    tooltip: tr('Chọn loại số liệu', 'Choose what to show'),
    initialValue: selected,
    onSelected: onSelected,
    color: AppColors.surfaceRaised,
    position: PopupMenuPosition.under,
    offset: const Offset(0, 6),
    constraints: const BoxConstraints(minWidth: 210),
    popUpAnimationStyle: AnimationStyle(
      duration: motion(context, 260),
      reverseDuration: motion(context, 160),
      curve: smoothOut,
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    itemBuilder: (context) => [
      for (final metric in Metric.values)
        PopupMenuItem(
          value: metric,
          height: 46,
          child: Row(
            spacing: 12,
            children: [
              UiIcon(metricArt(metric), size: 18),
              Expanded(child: Text(metric.label, style: AppText.body)),
              if (metric == selected) const UiIcon(UiArt.check, size: 16),
            ],
          ),
        ),
    ],
    child: Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          UiIcon(metricArt(selected), size: 18),
          const UiIcon(UiArt.down, size: 16, color: AppColors.textSecondary),
        ],
      ),
    ),
  );
}

class _DayStrip extends StatefulWidget {
  const _DayStrip({
    required this.days,
    required this.selected,
    required this.onSelected,
  });

  final List<DayForecast> days;
  final DayForecast selected;
  final ValueChanged<DayForecast> onSelected;

  @override
  State<_DayStrip> createState() => _DayStripState();
}

class _DayStripState extends State<_DayStrip> {
  final _scroll = ScrollController();
  static const _cell = 48.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _center(0));
  }

  @override
  void didUpdateWidget(_DayStrip old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _center(320);
  }

  /// Đưa ngày đang chọn vào giữa nếu hàng ngày dài hơn màn hình.
  void _center(int milliseconds) {
    if (!mounted || !_scroll.hasClients) return;
    final index = widget.days.indexOf(widget.selected);
    final position = _scroll.position;
    final to = ((index + 0.5) * _cell + 10 - position.viewportDimension / 2)
        .clamp(0.0, position.maxScrollExtent);
    final duration = motion(context, milliseconds);
    if (duration == Duration.zero) {
      _scroll.jumpTo(to);
    } else {
      _scroll.animateTo(to, duration: duration, curve: smoothOut);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _scroll,
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    child: Row(
      children: [
        for (final day in widget.days)
          Semantics(
            button: true,
            selected: day == widget.selected,
            label: longDate(day.date),
            excludeSemantics: true,
            onTap: () => widget.onSelected(day),
            child: Pressable(
              scale: 0.9,
              radius: 24,
              onTap: () => widget.onSelected(day),
              child: SizedBox(
                width: _cell,
                child: Column(
                  spacing: 6,
                  children: [
                    Text(
                      shortWeekday(day.date),
                      style: AppText.caption.secondary,
                    ),
                    AnimatedContainer(
                      duration: motion(context, 220),
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: day == widget.selected
                            ? AppColors.textPrimary
                            : AppColors.surfaceRaised,
                      ),
                      child: Text(
                        '${day.date.day}',
                        style: AppText.button.copyWith(
                          color: day == widget.selected
                              ? AppColors.textOnLight
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _CompareBars extends StatelessWidget {
  const _CompareBars(this.data, this.color);
  final DayComparison data;
  final Color color;

  @override
  Widget build(BuildContext context) {
    Widget bar(String name, String value, double part, Color color) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 5,
        children: [
          Row(
            children: [
              Expanded(child: Text(name, style: AppText.small)),
              Text(value, style: AppText.smallBold),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: AnimatedFractionallySizedBox(
              duration: motion(context, 420),
              curve: smoothOut,
              alignment: Alignment.centerLeft,
              widthFactor: part.clamp(0.03, 1),
              child: Container(
                height: 8,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Column(
      children: [
        bar(data.names.$1, data.values.$1, data.parts.$1, color),
        bar(
          data.names.$2,
          data.values.$2,
          data.parts.$2,
          const Color(0x4DFFFFFF),
        ),
      ],
    );
  }
}
