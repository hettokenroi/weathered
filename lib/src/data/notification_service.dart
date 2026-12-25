import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../utils/language.dart';
import '../utils/weather_text.dart';
import 'user_data.dart';
import 'weather_models.dart';

/// Một thông báo sẽ hiện lúc [at] (giờ máy).
class PlannedNotice {
  const PlannedNotice(this.id, this.at, this.title, this.body);
  final int id;
  final DateTime at;
  final String title;
  final String body;
}

/// Tính các thông báo từ dự báo mới nhất. Không cần máy chủ, nhưng nếu lâu
/// không mở app thì nội dung theo dự báo của lần mở gần nhất.
List<PlannedNotice> planNotices(
  WeatherReport report,
  Place place,
  AppSettings settings, {
  bool onTime = true,
}) {
  final now = clock();
  // Máy có thể báo trễ tới 1 tiếng thì phải hẹn sớm hơn, để còn kịp trước mưa.
  final lead = Duration(minutes: onTime ? 30 : 60);
  final units = Units(settings);
  final notices = <PlannedNotice>[];
  DateTime toDevice(DateTime local) => DateTime.fromMillisecondsSinceEpoch(
    local.millisecondsSinceEpoch - report.offset * 1000,
  );

  if (settings.rainAlert) {
    final hours = report.hours;
    for (var i = 1; i < hours.length && notices.length < 4; i++) {
      final starts =
          hours[i].condition.isWet &&
          hours[i].rainChance >= 0.5 &&
          !hours[i - 1].condition.isWet;
      final at = toDevice(hours[i].time).subtract(lead);
      if (!starts || !at.isAfter(now)) continue;
      notices.add(
        PlannedNotice(
          100 + notices.length,
          at,
          tr('Sắp mưa ở ${place.label}', 'Rain soon in ${place.label}'),
          tr(
            '${hours[i].condition.text} từ khoảng '
                '${hourText(hours[i].time.hour)}, '
                'khả năng ${percent(hours[i].rainChance)}.',
            '${hours[i].condition.text} from around '
                '${hourText(hours[i].time.hour)}, '
                '${percent(hours[i].rainChance)} chance.',
          ),
        ),
      );
    }
  }

  if (settings.morningForecast) {
    for (final (index, day) in report.upcomingDays.indexed) {
      final at = DateTime(
        day.date.year,
        day.date.month,
        day.date.day,
        settings.morningMinutes ~/ 60,
        settings.morningMinutes % 60,
      );
      if (!at.isAfter(now)) continue;
      final rain = day.rainChance >= 0.2
          ? tr(
              ' Khả năng mưa ${percent(day.rainChance)}.',
              ' ${percent(day.rainChance)} chance of rain.',
            )
          : '';
      notices.add(
        PlannedNotice(
          200 + index,
          at,
          tr('Thời tiết ${place.label} hôm nay', 'Today in ${place.label}'),
          '${day.condition.text}, ${units.temp(day.min)} '
          '${tr('đến', 'to')} ${units.temp(day.max)}.$rain',
        ),
      );
    }
  }
  return notices;
}

class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;
  Future<void> _queue = Future.value();

  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _init() => _ready ??= _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_notification'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ),
  );

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Android đời mới chỉ báo đúng giờ khi người dùng cho phép riêng việc đó,
  /// nếu không thì có thể trễ tới 1 tiếng.
  Future<bool> canBeOnTime() async {
    if (!isSupported) return true;
    await _init();
    return await _android?.canScheduleExactNotifications() ?? true;
  }

  /// Mở màn cài đặt của máy để cho phép báo đúng giờ.
  Future<void> askToBeOnTime() async =>
      _android?.requestExactAlarmsPermission();

  /// Hỏi quyền gửi thông báo, trả về true nếu được phép.
  Future<bool> requestPermission() async {
    if (!isSupported) return false;
    await _init();
    final android = _android;
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  /// Thay toàn bộ thông báo đang chờ bằng [notices].
  Future<void> replaceAll(List<PlannedNotice> notices, {bool onTime = false}) {
    if (!isSupported) return Future.value();
    // Xếp hàng để hai lần đặt sát nhau không xen vào nhau.
    return _queue = _queue.then(
      (_) => _replaceAll(notices, onTime),
      onError: (_) {},
    );
  }

  Future<void> _replaceAll(List<PlannedNotice> notices, bool onTime) async {
    await _init();
    await _plugin.cancelAll();
    for (final notice in notices) {
      await _plugin.zonedSchedule(
        id: notice.id,
        title: notice.title,
        body: notice.body,
        scheduledDate: tz.TZDateTime.from(notice.at.toUtc(), tz.UTC),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'forecast',
            tr('Dự báo thời tiết', 'Weather forecast'),
            channelDescription: tr(
              'Báo sắp mưa và dự báo mỗi sáng',
              'Rain alerts and the morning forecast',
            ),
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        androidScheduleMode: onTime
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
