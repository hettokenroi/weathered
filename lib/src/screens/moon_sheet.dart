import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/user_data.dart';
import '../data/weather_models.dart';
import '../theme.dart';
import '../utils/language.dart';
import '../utils/moon.dart';
import '../utils/weather_text.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';
import '../widgets/moon_view.dart';
import '../widgets/motion.dart';
import '../widgets/sheet.dart';

/// Mặt trăng cỡ lớn, kéo thước bên dưới để xem trước hoặc xem lại.
class MoonSheet extends StatefulWidget {
  const MoonSheet({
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
    color: Colors.black,
    (context, scroll) =>
        MoonSheet(place: place, report: report, scroll: scroll),
  );

  @override
  State<MoonSheet> createState() => _MoonSheetState();
}

class _MoonSheetState extends State<MoonSheet>
    with SingleTickerProviderStateMixin {
  /// Số ngày lệch so với lúc này.
  late final _shift = AnimationController.unbounded(vsync: this);
  final _start = clock();
  late DateTime _month = _monthOf(_local(_start));
  int _tick = 0;

  @override
  void initState() {
    super.initState();
    _shift.addListener(_onMove);
  }

  @override
  void dispose() {
    _shift.dispose();
    super.dispose();
  }

  DateTime _local(DateTime time) =>
      localTime(time.millisecondsSinceEpoch ~/ 1000, widget.report.offset);

  static DateTime _monthOf(DateTime day) => DateTime.utc(day.year, day.month);

  DateTime get _time => _start.add(
    Duration(seconds: (_shift.value * Duration.secondsPerDay).round()),
  );

  void _onMove() {
    // Mỗi vạch là 3 giờ, đi qua thì rung nhẹ.
    final tick = (_shift.value * 8).round();
    if (tick != _tick) {
      _tick = tick;
      HapticFeedback.selectionClick();
    }
    setState(() => _month = _monthOf(_local(_time)));
  }

  void _drag(double pixels) =>
      _shift.value = (_shift.value - pixels / _Ruler.day).clamp(-3650, 3650);

  void _fling(double velocity) {
    final speed = -velocity / _Ruler.day;
    if (speed.abs() < 0.3 || MediaQuery.disableAnimationsOf(context)) return;
    _shift.animateWith(FrictionSimulation(0.06, _shift.value, speed));
  }

  void _goTo(double days) {
    final duration = motion(context, 700);
    if (duration == Duration.zero) {
      _shift.value = days;
    } else {
      _shift.animateTo(days, duration: duration, curve: smoothOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final time = _time, local = _local(time);
    final moon = MoonState.at(time);
    // Đổi nửa đêm ở nơi đang xem về giờ thật rồi mới tính lúc mọc, lặn.
    final midnight = DateTime.utc(
      local.year,
      local.month,
      local.day,
    ).subtract(Duration(seconds: widget.report.offset));
    final times = moonTimes(
      midnight,
      midnight.add(const Duration(days: 1)),
      widget.place.lat,
      widget.place.lon,
    );
    String clockAt(DateTime? time) =>
        time == null ? '--' : clockText(_local(time));
    final size = math.min(MediaQuery.sizeOf(context).width * 0.66, 290.0);
    final away = _shift.value.abs() > 0.01;

    return Column(
      children: [
        SheetTitle(art: UiArt.moon, title: tr('Mặt trăng', 'Moon')),
        Expanded(
          child: ListView(
            controller: widget.scroll,
            padding: EdgeInsets.only(
              top: 12,
              bottom: MediaQuery.paddingOf(context).bottom + 28,
            ),
            children: [
              Center(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: Color(0x1FC9D2FF), blurRadius: 70),
                    ],
                  ),
                  child: MoonDisc(moon.phase, tilt: moon.tilt, size: size),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                moonName(moon.phase),
                textAlign: TextAlign.center,
                style: AppText.title,
              ),
              const SizedBox(height: 4),
              Text(
                '${longDate(local)}, ${clockText(local)}',
                textAlign: TextAlign.center,
                style: AppText.body.secondary,
              ),
              const SizedBox(height: 14),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (_) => _shift.stop(),
                onHorizontalDragUpdate: (details) => _drag(details.delta.dx),
                onHorizontalDragEnd: (details) =>
                    _fling(details.velocity.pixelsPerSecond.dx),
                child: Semantics(
                  slider: true,
                  label: tr('Thời điểm', 'Time'),
                  value: longDate(local),
                  increasedValue: longDate(local.add(const Duration(days: 1))),
                  decreasedValue: longDate(
                    local.subtract(const Duration(days: 1)),
                  ),
                  onIncrease: () => _goTo(_shift.value + 1),
                  onDecrease: () => _goTo(_shift.value - 1),
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: const Size(double.infinity, 58),
                      painter: _Ruler(
                        local,
                        MediaQuery.textScalerOf(context).scale(12),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 44,
                child: AnimatedOpacity(
                  opacity: away ? 1 : 0,
                  duration: motion(context, 220),
                  child: IgnorePointer(
                    ignoring: !away,
                    child: ExcludeSemantics(
                      excluding: !away,
                      child: Center(
                        child: TextAction(
                          tr('Về hiện tại', 'Back to now'),
                          onPressed: () => _goTo(0),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Rows([
                      (tr('Phần sáng', 'Illumination'), percent(moon.lit)),
                      (tr('Trăng mọc', 'Moonrise'), clockAt(times.rise)),
                      (tr('Trăng lặn', 'Moonset'), clockAt(times.set)),
                      (
                        tr('Âm lịch', 'Lunar calendar'),
                        tr('Ngày ${lunarDay(time)}', 'Day ${lunarDay(time)}'),
                      ),
                      (tr('Trăng tròn tới', 'Next full moon'), daysUntil(moon)),
                      (
                        tr('Khoảng cách', 'Distance'),
                        '${Units.whole(moon.distanceKm)} km',
                      ),
                    ]),
                    const SizedBox(height: 24),
                    _Calendar(
                      month: _month,
                      selected: local,
                      offset: widget.report.offset,
                      onMonth: (step) => setState(
                        () => _month = DateTime.utc(
                          _month.year,
                          _month.month + step,
                        ),
                      ),
                      onDay: (day) => _goTo(
                        _shift.value +
                            day
                                .difference(
                                  DateTime.utc(
                                    local.year,
                                    local.month,
                                    local.day,
                                  ),
                                )
                                .inDays,
                      ),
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
}

String daysUntil(MoonState moon) {
  final days = moon.nextFull.difference(moon.time).inDays;
  return days < 1
      ? tr('Trong 24 giờ', 'Within a day')
      : tr('$days ngày', days == 1 ? '1 day' : '$days days');
}

/// Bảng tên và giá trị, mỗi dòng cách nhau một vạch.
class _Rows extends StatelessWidget {
  const _Rows(this.rows);
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      color: const Color(0xFF1A1D26),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      children: [
        for (final (index, (name, value)) in rows.indexed) ...[
          if (index > 0) const CardDivider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              spacing: 12,
              children: [
                Expanded(child: Text(name, style: AppText.body)),
                Text(value, style: AppText.body.secondary),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

/// Thước thời gian, vạch dài là nửa đêm, vạch ngắn là 3 giờ.
class _Ruler extends CustomPainter {
  const _Ruler(this.time, this.fontSize);
  final DateTime time;
  final double fontSize;

  /// Bề ngang của một ngày.
  static const day = 88.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final middle = size.width / 2;
    final hour = time.hour + time.minute / 60 + time.second / 3600;
    final midnight = DateTime.utc(time.year, time.month, time.day);
    final reach = (middle / day).ceil() + 1;
    for (var step = -reach * 8; step <= reach * 8; step++) {
      final x = middle + (step * 3 - hour) * day / 24;
      if (x < -20 || x > size.width + 20) continue;
      final fade = 1 - ((x - middle).abs() / middle).clamp(0.0, 1.0) * 0.8;
      final major = step % 8 == 0;
      canvas.drawLine(
        Offset(x, 4),
        Offset(x, major ? 30 : 20),
        Paint()
          ..color = Colors.white.withValues(alpha: (major ? 0.9 : 0.45) * fade)
          ..strokeWidth = major ? 2 : 1.4
          ..strokeCap = StrokeCap.round,
      );
      if (!major) continue;
      final date = midnight.add(Duration(days: step ~/ 8));
      final text = TextPainter(
        text: TextSpan(
          text: '${date.day}/${date.month}',
          style: AppText.caption.copyWith(
            fontFamily: 'Inter',
            fontSize: fontSize,
            color: Colors.white.withValues(alpha: 0.8 * fade),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, Offset(x - text.width / 2, 36));
      text.dispose();
    }
    canvas.drawLine(
      Offset(middle, 0),
      Offset(middle, 34),
      Paint()
        ..color = AppColors.sun
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Ruler old) =>
      old.time != time || old.fontSize != fontSize;
}

class _Calendar extends StatelessWidget {
  const _Calendar({
    required this.month,
    required this.selected,
    required this.offset,
    required this.onMonth,
    required this.onDay,
  });

  final DateTime month;
  final DateTime selected;
  final int offset;
  final ValueChanged<int> onMonth;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    final count = DateTime.utc(month.year, month.month + 1, 0).day;
    final blank = month.weekday - 1;
    final weeks = ((blank + count) / 7).ceil();
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: Text(monthName(month), style: AppText.subtitle)),
            RotatedBox(
              quarterTurns: 2,
              child: RoundButton(
                art: UiArt.chevron,
                label: tr('Tháng trước', 'Previous month'),
                size: 44,
                iconSize: 20,
                onPressed: () => onMonth(-1),
              ),
            ),
            RoundButton(
              art: UiArt.chevron,
              label: tr('Tháng sau', 'Next month'),
              size: 44,
              iconSize: 20,
              onPressed: () => onMonth(1),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Text(
                  // Ngày 5/1/2026 là thứ Hai.
                  shortWeekday(DateTime.utc(2026, 1, 5 + i)),
                  textAlign: TextAlign.center,
                  style: AppText.caption.tertiary,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var week = 0; week < weeks; week++)
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(child: _day(context, week * 7 + i - blank + 1, count)),
            ],
          ),
      ],
    );
  }

  Widget _day(BuildContext context, int number, int count) {
    if (number < 1 || number > count) return const SizedBox(height: 62);
    final date = DateTime.utc(month.year, month.month, number);
    final chosen = sameDay(date, selected);
    final noon = date.add(Duration(hours: 12, seconds: -offset));
    final moon = MoonState.at(noon);
    return Semantics(
      button: true,
      selected: chosen,
      label: '${longDate(date)}, ${moonName(moon.phase)}',
      excludeSemantics: true,
      onTap: () => onDay(date),
      child: Pressable(
        scale: 0.9,
        radius: 14,
        onTap: () => onDay(date),
        child: Container(
          height: 62,
          decoration: BoxDecoration(
            color: chosen ? const Color(0x29FFFFFF) : null,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 4,
            children: [
              RepaintBoundary(
                child: MoonDisc(moon.phase, tilt: moon.tilt, size: 26),
              ),
              FittedBox(
                child: Text(
                  '$number',
                  style: chosen ? AppText.smallBold : AppText.caption.secondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
