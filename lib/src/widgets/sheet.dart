import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../utils/language.dart';
import 'common.dart';
import 'icons.dart';
import 'motion.dart';

/// Mở một tấm trượt lên từ đáy, kéo xuống để đóng.
Future<void> openSheet(
  BuildContext context,
  Widget Function(BuildContext context, ScrollController scroll) builder, {
  Color color = AppColors.surfaceGroup,
}) {
  final height = MediaQuery.sizeOf(context).height;
  final top = MediaQuery.paddingOf(context).top;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x99000000),
    elevation: 0,
    constraints: BoxConstraints(maxWidth: 640, maxHeight: height - top - 8),
    sheetAnimationStyle: AnimationStyle(
      duration: motion(context, 480),
      reverseDuration: motion(context, 300),
      curve: smoothOut,
      reverseCurve: Curves.easeIn,
    ),
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 1,
      minChildSize: 0,
      snap: true,
      builder: (context, scroll) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        child: ColoredBox(color: color, child: builder(context, scroll)),
      ),
    ),
  );
}

/// Hàng tên và nút đóng trên đầu tấm.
class SheetTitle extends StatelessWidget {
  const SheetTitle({super.key, this.art, this.title = ''});

  final UiArt? art;
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 14, 6),
    child: Row(
      children: [
        const SizedBox(width: 44),
        Expanded(
          child: AnimatedSwitcher(
            duration: motion(context, 260),
            child: Row(
              key: ValueKey(title),
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                if (art case final art?) UiIcon(art, size: 20),
                Flexible(child: Text(title, style: AppText.button)),
              ],
            ),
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
  );
}

/// Một mục chữ trong tấm: tên mục rồi tới khung chứa nội dung.
class SheetSection extends StatelessWidget {
  const SheetSection({
    super.key,
    required this.title,
    this.text,
    this.note,
    this.child,
  });

  final String title;
  final String? text;
  final String? note;
  final Widget? child;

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
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            if (text case final text?) Text(text, style: AppText.body),
            ?child,
            if (note case final note?)
              Text(note, style: AppText.small.secondary),
          ],
        ),
      ),
    ],
  );
}
