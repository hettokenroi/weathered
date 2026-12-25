import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'icons.dart';

/// Lề hai bên: 16 trên điện thoại, dồn nội dung vào giữa trên màn hình rộng.
double sideInset(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  return width > 592 ? (width - 560) / 2 : 16;
}

class CardDivider extends StatelessWidget {
  const CardDivider({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: double.infinity,
    height: 1,
    child: ColoredBox(color: AppColors.divider),
  );
}

/// Thẻ mờ nằm trên nền trời.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: semanticLabel,
    child: Material(
      color: AppColors.cardFill,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

class CardLabel extends StatelessWidget {
  const CardLabel(this.art, this.text, {super.key});
  final UiArt art;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      UiIcon(art, size: 15, color: AppColors.textSecondary),
      Flexible(child: Text(text, style: AppText.caption.secondary)),
    ],
  );
}

class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.art,
    required this.label,
    required this.onPressed,
    this.size = 48,
    this.iconSize = 24,
    this.fill = Colors.transparent,
  });

  final UiArt art;
  final String label;
  final VoidCallback onPressed;
  final double size;
  final double iconSize;
  final Color fill;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      button: true,
      label: label,
      child: Material(
        color: fill,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox.square(
            dimension: size,
            child: Center(child: UiIcon(art, size: iconSize)),
          ),
        ),
      ),
    ),
  );
}

/// Chữ bấm được, vùng chạm cao 44.
class TextAction extends StatelessWidget {
  const TextAction(
    this.text, {
    super.key,
    required this.onPressed,
    this.color = AppColors.link,
    this.bold = false,
  });

  final String text;
  final VoidCallback? onPressed;
  final Color color;
  final bool bold;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      minimumSize: const Size(44, 44),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      foregroundColor: color,
      disabledForegroundColor: AppColors.textTertiary,
      textStyle: (bold ? AppText.button : AppText.body).copyWith(
        fontFamily: 'Inter',
      ),
    ),
    child: Text(text),
  );
}

class BigButton extends StatelessWidget {
  const BigButton(
    this.text, {
    super.key,
    required this.onPressed,
    this.primary = false,
    this.busy = false,
  });

  final String text;
  final VoidCallback? onPressed;
  final bool primary;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final ink = primary ? AppColors.textOnLight : AppColors.textPrimary;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          backgroundColor: primary ? AppColors.textPrimary : AppColors.track,
          disabledBackgroundColor: primary
              ? AppColors.textSecondary
              : AppColors.track,
          foregroundColor: ink,
          disabledForegroundColor: ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: AppText.button.copyWith(fontFamily: 'Inter'),
        ),
        child: busy
            ? SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: ink),
              )
            : Text(text, textAlign: TextAlign.center),
      ),
    );
  }
}

/// Ô nhập có nhãn ở trên, dùng cho email và mật khẩu.
class FormInput extends StatelessWidget {
  const FormInput({
    super.key,
    required this.label,
    required this.controller,
    this.note,
    this.obscure = false,
    this.keyboardType,
    this.autofillHints,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final String? note;
  final bool obscure;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;

  /// Có thì đây là ô cuối, phím Enter sẽ gửi luôn.
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      ExcludeSemantics(child: Text(label, style: AppText.small.secondary)),
      Semantics(
        label: label,
        child: TextField(
          controller: controller,
          obscureText: obscure,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: keyboardType,
          autofillHints: autofillHints,
          textInputAction: onSubmitted == null
              ? TextInputAction.next
              : TextInputAction.done,
          onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
          style: AppText.body.copyWith(color: AppColors.textPrimary),
          cursorColor: AppColors.link,
          decoration: InputDecoration(
            helperText: note,
            helperStyle: AppText.caption.tertiary,
            filled: true,
            fillColor: AppColors.surfaceRaised,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.link, width: 1.5),
            ),
          ),
        ),
      ),
    ],
  );
}

/// Hàng nút chọn một trong vài kiểu.
class Segmented extends StatelessWidget {
  const Segmented({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surfaceRaised,
    borderRadius: BorderRadius.circular(14),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        spacing: 4,
        children: [
          for (final (index, label) in labels.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: index == selected,
                child: Material(
                  color: index == selected
                      ? const Color(0x33FFFFFF)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onChanged(index),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 36),
                      child: Center(
                        child: Text(
                          label,
                          maxLines: 1,
                          style: index == selected
                              ? AppText.smallBold
                              : AppText.small,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

void showNotice(BuildContext context, String text, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), action: action));
}
