import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'common.dart';
import 'icons.dart';

/// Nhóm các dòng có tiêu đề, dùng ở màn Cài đặt và Tài khoản.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup(this.title, this.rows, {super.key});
  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(title, style: AppText.smallBold.tertiary),
        Material(
          color: AppColors.surfaceGroup,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (index, row) in rows.indexed) ...[
                if (index > 0)
                  const Padding(
                    padding: EdgeInsets.only(left: 16),
                    child: CardDivider(),
                  ),
                row,
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.label,
    this.value = '',
    this.note,
    this.color,
    this.onTap,
  });
  final String label;
  final String value;
  final String? note;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 54),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
        child: Row(
          spacing: 10,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppText.body.copyWith(color: color)),
                  if (note case final note?)
                    Text(note, style: AppText.caption.tertiary),
                ],
              ),
            ),
            Text(value, style: AppText.body.tertiary),
            if (onTap != null)
              const UiIcon(
                UiArt.chevron,
                size: 18,
                color: AppColors.textTertiary,
              ),
          ],
        ),
      ),
    ),
  );
}
