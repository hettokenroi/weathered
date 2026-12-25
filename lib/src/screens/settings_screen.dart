import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/location_service.dart';
import '../data/user_data.dart';
import '../state/account.dart';
import '../state/providers.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/icons.dart';
import '../widgets/settings_group.dart';
import 'account_screen.dart';
import 'home_screen.dart' show locationHelp;
import 'sign_in_screen.dart';

const appVersion = '2.1';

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
          'Máy chưa cho app gửi thông báo. Bạn bật lại trong cài đặt của máy.',
        );
      }
      return ok;
    }

    final forPlace = noticePlace == null
        ? 'Cần có ít nhất một thành phố'
        : noticePlace.isCurrent
        ? 'Cho vị trí hiện tại'
        : 'Cho ${noticePlace.name}';

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(inset, 4, inset - 4, 14),
              child: Row(
                children: [
                  const Expanded(child: Text('Cài đặt', style: AppText.title)),
                  TextAction(
                    'Xong',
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
                  SettingsGroup('Đơn vị', [
                    _ChoiceRow(
                      label: 'Nhiệt độ',
                      values: TempUnit.values,
                      selected: settings.temp,
                      name: (unit) => unit.label,
                      onSelected: (unit) => save(settings.copyWith(temp: unit)),
                    ),
                    _ChoiceRow(
                      label: 'Gió',
                      values: WindUnit.values,
                      selected: settings.wind,
                      name: (unit) => unit.label,
                      onSelected: (unit) => save(settings.copyWith(wind: unit)),
                    ),
                    _ChoiceRow(
                      label: 'Áp suất',
                      values: PressureUnit.values,
                      selected: settings.pressure,
                      name: (unit) => unit.label,
                      onSelected: (unit) =>
                          save(settings.copyWith(pressure: unit)),
                    ),
                    _ChoiceRow(
                      label: 'Lượng mưa',
                      values: RainUnit.values,
                      selected: settings.rain,
                      name: (unit) => unit.label,
                      onSelected: (unit) => save(settings.copyWith(rain: unit)),
                    ),
                  ]),
                  if (ref.watch(notificationServiceProvider).isSupported)
                    SettingsGroup('Thông báo', [
                      _SwitchRow(
                        label: 'Báo khi sắp mưa',
                        note: forPlace,
                        value: settings.rainAlert,
                        onChanged: (on) async {
                          if (on && !await allowed()) return;
                          save(settings.copyWith(rainAlert: on));
                        },
                      ),
                      _SwitchRow(
                        label: 'Dự báo mỗi sáng',
                        note:
                            'Lúc ${_time(settings.morningMinutes)}, bấm để '
                            'đổi giờ',
                        value: settings.morningForecast,
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: context,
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
                          label: 'Cho phép báo đúng giờ',
                          note: 'Chưa bật thì có thể trễ tới 1 tiếng',
                          onTap: ref
                              .read(notificationServiceProvider)
                              .askToBeOnTime,
                        ),
                    ]),
                  SettingsGroup('Thông tin', [
                    SettingsRow(
                      label: 'Nguồn dữ liệu',
                      value: 'OpenWeather',
                      onTap: () => launchUrl(
                        Uri.parse('https://openweathermap.org/'),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                    const SettingsRow(label: 'Phiên bản', value: appVersion),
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
                        account?.email ?? 'Đăng nhập',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.button,
                      ),
                      Text(
                        account == null
                            ? 'Lưu thành phố và đơn vị trên mọi máy'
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
                label: 'Mở cài đặt',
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
  Widget build(BuildContext context) => SettingsGroup('Vị trí', [
    _SwitchRow(
      label: 'Dùng vị trí của tôi',
      note: _busy ? 'Đang tìm vị trí' : 'Chỉ lấy vị trí gần đúng',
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
