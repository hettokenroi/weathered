import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/location_service.dart';
import '../data/user_data.dart';
import '../state/account.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../utils/language.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';
import '../widgets/settings_group.dart';
import 'account_screen.dart';
import 'home_screen.dart' show locationHelp;
import 'sign_in_screen.dart';

const appVersion = '2.3.1';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(userProvider.select((user) => user.settings));
    final noticePlace = ref.watch(noticePlaceProvider);
    final inset = sideInset(context);
    void save(AppSettings next) =>
        ref.read(userProvider.notifier).setSettings(next);

    Future<bool> allowed() async {
      final ok = await ref
          .read(notificationServiceProvider)
          .requestPermission();
      if (!ok && context.mounted) {
        showNotice(
          context,
          tr(
            'Máy chưa cho app gửi thông báo. Bạn bật lại trong cài đặt của máy.',
            'Notifications are blocked. Turn them on in your device settings.',
          ),
        );
      }
      return ok;
    }

    final forPlace = noticePlace == null
        ? tr('Cần có ít nhất một thành phố', 'Add at least one city first')
        : noticePlace.isCurrent
        ? tr('Cho vị trí hiện tại', 'For your current location')
        : '${tr('Cho', 'For')} ${noticePlace.label}';

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(inset, 4, inset - 4, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('Cài đặt', 'Settings'),
                      style: AppText.title,
                    ),
                  ),
                  TextAction(
                    tr('Xong', 'Done'),
                    bold: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  inset,
                  0,
                  inset,
                  MediaQuery.paddingOf(context).bottom + 24,
                ),
                children: [
                  const _AccountCard(),
                  const _LocationGroup(),
                  SettingsGroup(
                    tr('Ngôn ngữ và đơn vị', 'Language and units'),
                    [
                      _ChoiceRow(
                        label: tr('Ngôn ngữ', 'Language'),
                        values: AppLanguage.values,
                        selected: settings.language,
                        name: (language) => language.label,
                        onSelected: (language) =>
                            save(settings.copyWith(language: language)),
                      ),
                      _ChoiceRow(
                        label: tr('Nhiệt độ', 'Temperature'),
                        values: TempUnit.values,
                        selected: settings.temp,
                        name: (unit) => unit.label,
                        onSelected: (unit) =>
                            save(settings.copyWith(temp: unit)),
                      ),
                      _ChoiceRow(
                        label: tr('Gió', 'Wind'),
                        values: WindUnit.values,
                        selected: settings.wind,
                        name: (unit) => unit.label,
                        onSelected: (unit) =>
                            save(settings.copyWith(wind: unit)),
                      ),
                      _ChoiceRow(
                        label: tr('Áp suất', 'Pressure'),
                        values: PressureUnit.values,
                        selected: settings.pressure,
                        name: (unit) => unit.label,
                        onSelected: (unit) =>
                            save(settings.copyWith(pressure: unit)),
                      ),
                      _ChoiceRow(
                        label: tr('Lượng mưa', 'Precipitation'),
                        values: RainUnit.values,
                        selected: settings.rain,
                        name: (unit) => unit.label,
                        onSelected: (unit) =>
                            save(settings.copyWith(rain: unit)),
                      ),
                    ],
                  ),
                  if (ref.watch(notificationServiceProvider).isSupported)
                    SettingsGroup(tr('Thông báo', 'Notifications'), [
                      _SwitchRow(
                        label: tr('Báo khi sắp mưa', 'Rain alerts'),
                        note: forPlace,
                        value: settings.rainAlert,
                        onChanged: (on) async {
                          if (on && !await allowed()) return;
                          save(settings.copyWith(rainAlert: on));
                        },
                      ),
                      _SwitchRow(
                        label: tr('Dự báo mỗi sáng', 'Morning forecast'),
                        note: tr(
                          'Lúc ${_time(settings.morningMinutes)}, bấm để '
                              'đổi giờ',
                          'At ${_time(settings.morningMinutes)}, tap to '
                              'change',
                        ),
                        value: settings.morningForecast,
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: context,
                            // Cả app viết giờ kiểu 24 giờ.
                            builder: (context, child) => MediaQuery(
                              data: MediaQuery.of(context)
                                  .copyWith(alwaysUse24HourFormat: true),
                              child: child!,
                            ),
                            initialTime: TimeOfDay(
                              hour: settings.morningMinutes ~/ 60,
                              minute: settings.morningMinutes % 60,
                            ),
                          );
                          if (picked == null) return;
                          save(
                            settings.copyWith(
                              morningMinutes: picked.hour * 60 + picked.minute,
                            ),
                          );
                        },
                        onChanged: (on) async {
                          if (on && !await allowed()) return;
                          save(settings.copyWith(morningForecast: on));
                        },
                      ),
                      if ((settings.rainAlert || settings.morningForecast) &&
                          ref.watch(onTimeProvider).valueOrNull == false)
                        SettingsRow(
                          label: tr(
                            'Cho phép báo đúng giờ',
                            'Allow on-time alerts',
                          ),
                          note: tr(
                            'Chưa bật thì có thể trễ tới 1 tiếng',
                            'Without this they can be up to 1 hour late',
                          ),
                          onTap: ref
                              .read(notificationServiceProvider)
                              .askToBeOnTime,
                        ),
                    ]),
                  SettingsGroup(tr('Thông tin', 'About'), [
                    SettingsRow(
                      label: tr('Nguồn dữ liệu', 'Data source'),
                      value: 'OpenWeather',
                      onTap: () => launchUrl(
                        Uri.parse('https://openweathermap.org/'),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                    SettingsRow(
                      label: tr('Số liệu bù', 'Extra data'),
                      value: 'Open-Meteo',
                      onTap: () => launchUrl(
                        Uri.parse('https://open-meteo.com/'),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                    SettingsRow(
                      label: tr('Phiên bản', 'Version'),
                      value: appVersion,
                    ),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _time(int minutes) =>
      '${'${minutes ~/ 60}'.padLeft(2, '0')}:'
      '${'${minutes % 60}'.padLeft(2, '0')}';
}

class _AccountCard extends ConsumerWidget {
  const _AccountCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider).valueOrNull;
    return Semantics(
      button: true,
      child: Material(
        color: AppColors.surfaceGroup,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => account == null
                  ? const SignInScreen()
                  : const AccountScreen(),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              spacing: 14,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.action,
                    shape: BoxShape.circle,
                  ),
                  child: const UiIcon(UiArt.user, size: 22),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        account?.email ?? tr('Đăng nhập', 'Sign in'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.button,
                      ),
                      Text(
                        account == null
                            ? tr(
                                'Lưu thành phố và đơn vị trên mọi máy',
                                'Sync your cities and units',
                              )
                            : syncNote(failed: ref.watch(syncFailedProvider)),
                        style: AppText.caption.tertiary,
                      ),
                    ],
                  ),
                ),
                const UiIcon(
                  UiArt.chevron,
                  size: 18,
                  color: AppColors.textTertiary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LocationGroup extends ConsumerStatefulWidget {
  const _LocationGroup();

  @override
  ConsumerState<_LocationGroup> createState() => _LocationGroupState();
}

class _LocationGroupState extends ConsumerState<_LocationGroup> {
  bool _busy = false;

  Future<void> _change(bool on) async {
    final notifier = ref.read(currentPlaceProvider.notifier);
    setState(() => _busy = true);
    try {
      on ? await notifier.turnOn() : await notifier.turnOff();
    } on LocationFailure catch (failure) {
      if (!mounted) return;
      showNotice(
        context,
        locationHelp(failure.problem),
        action: kIsWeb || failure.problem == LocationProblem.unavailable
            ? null
            : SnackBarAction(
                label: tr('Mở cài đặt', 'Open settings'),
                onPressed: () => ref
                    .read(locationServiceProvider)
                    .openSettings(failure.problem),
              ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      SettingsGroup(tr('Vị trí', 'Location'), [
        _SwitchRow(
          label: tr('Dùng vị trí của tôi', 'Use my location'),
          note: _busy
              ? tr('Đang tìm vị trí', 'Finding your location')
              : tr('Chỉ lấy vị trí gần đúng', 'Approximate location only'),
          value: ref.watch(userProvider.select((user) => user.useLocation)),
          onChanged: _busy ? null : _change,
        ),
      ]);
}

class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.values,
    required this.selected,
    required this.name,
    required this.onSelected,
  });

  final String label;
  final List<T> values;
  final T selected;
  final String Function(T value) name;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => SettingsRow(
    label: label,
    value: name(selected),
    onTap: () async {
      final picked = await showModalBottomSheet<T>(
        context: context,
        backgroundColor: AppColors.surfaceGroup,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: AppText.button),
              const SizedBox(height: 8),
              for (final value in values)
                ListTile(
                  title: Text(name(value), style: AppText.body),
                  selected: value == selected,
                  trailing: value == selected
                      ? const UiIcon(
                          UiArt.check,
                          size: 20,
                          color: AppColors.link,
                        )
                      : null,
                  onTap: () => Navigator.of(context).pop(value),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
      if (picked != null) onSelected(picked);
    },
  );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.note,
    required this.value,
    required this.onChanged,
    this.onTap,
  });

  final String label;
  final String note;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: onTap ?? (onChanged == null ? null : () => onChanged!(!value)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppText.body),
                  Text(note, style: AppText.caption.tertiary),
                ],
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              activeTrackColor: AppColors.action,
              inactiveTrackColor: AppColors.surfaceRaised,
              thumbColor: const WidgetStatePropertyAll(AppColors.textPrimary),
              trackOutlineColor: const WidgetStatePropertyAll(
                Colors.transparent,
              ),
              thumbIcon: const WidgetStatePropertyAll(Icon(null)),
            ),
          ],
        ),
      ),
    ),
  );
}
