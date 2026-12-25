import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// Chỗ của một widget trên màn hình.
Rect? rectOf(BuildContext? context) {
  final box = context?.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

double _part(double value, double from, double to) =>
    ((value - from) / (to - from)).clamp(0.0, 1.0);

/// Nối trang thành phố với thẻ của nó trong danh sách: mở danh sách thì trang
/// thu vào thẻ, bấm thẻ thì thẻ phóng ra thành trang.
class HomeZoom extends ChangeNotifier {
  Animation<double>? _animation;
  Animation<double>? _curve;

  /// Danh sách gán hai hàm này: chỗ của thẻ đang chọn và bản sao của thẻ.
  Rect? Function()? measure;
  Widget Function()? copy;

  /// Danh sách mở từ màn khác, lúc hiện ra chỉ mờ dần chứ không thu trang.
  bool _plain = false;

  /// Màn khác nằm trên danh sách tự lo phần chuyển cảnh khi về trang chính.
  bool skip = false;
  Rect? _last;

  void _attach(Animation<double> animation, {required bool plain}) {
    _plain = plain;
    skip = false;
    _last = null;
    _animation = animation..addListener(notifyListeners);
    _curve = CurvedAnimation(
      parent: animation,
      curve: bigMove,
      reverseCurve: bigMove.flipped,
    );
  }

  void _detach(Animation<double> animation) {
    if (_animation != animation) return;
    animation.removeListener(notifyListeners);
    _animation = _curve = null;
  }

  /// 0 là đang ở trang thành phố, 1 là đang ở danh sách.
  double get value => _curve?.value ?? 0;

  bool get isPlain =>
      skip || _plain && _animation?.status == AnimationStatus.forward;

  /// Đang giữa chừng, thẻ thật phải ẩn đi để nhường chỗ cho bản sao.
  bool get isMoving => value > 0 && value < 1 && !isPlain;

  Rect card(Size size) => _last =
      measure?.call() ??
      _last ??
      Rect.fromCenter(
        center: size.center(Offset.zero),
        width: size.width - 32,
        height: 116,
      );

  Rect rect(Size size) => Rect.lerp(Offset.zero & size, card(size), value)!;

  double get radius => (36 - 14 * value) * _part(value, 0, 0.1);
}

final homeZoomProvider = Provider((ref) {
  final zoom = HomeZoom();
  ref.onDispose(zoom.dispose);
  return zoom;
});

class _RoundedRect extends CustomClipper<RRect> {
  const _RoundedRect(this.rect, this.radius);
  final Rect rect;
  final double radius;

  @override
  RRect getClip(Size size) =>
      RRect.fromRectAndRadius(rect, Radius.circular(radius));

  @override
  bool shouldReclip(_RoundedRect old) =>
      old.rect != rect || old.radius != radius;
}

/// Bọc trang chính, thu nhỏ theo [HomeZoom] khi danh sách mở ra.
class HomeZoomView extends StatelessWidget {
  const HomeZoomView({super.key, required this.zoom, required this.child});
  final HomeZoom zoom;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return ListenableBuilder(
      listenable: zoom,
      child: child,
      builder: (context, child) {
        final moving = zoom.isMoving;
        final rect = moving ? zoom.rect(size) : Offset.zero & size;
        final scale = rect.width / size.width;
        return ClipRRect(
          clipBehavior: moving ? Clip.antiAlias : Clip.none,
          clipper: _RoundedRect(rect, zoom.radius),
          child: Transform(
            transform: Matrix4.translationValues(rect.left, rect.top, 0)
              ..scaleByDouble(scale, scale, 1, 1),
            child: child,
          ),
        );
      },
    );
  }
}

/// Đường mở danh sách thành phố.
class PlacesRoute extends PageRoute<void> {
  PlacesRoute({required this.zoom, required this.builder, this.plain = false});

  final HomeZoom zoom;
  final WidgetBuilder builder;
  final bool plain;

  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  bool get maintainState => true;
  @override
  Duration get transitionDuration => motion(navigator!.context, 620);
  @override
  Duration get reverseTransitionDuration => motion(navigator!.context, 580);

  @override
  void install() {
    super.install();
    zoom._attach(animation!, plain: plain);
  }

  @override
  void dispose() {
    zoom._detach(animation!);
    super.dispose();
  }

  @override
  Widget buildPage(BuildContext context, _, _) => builder(context);

  @override
  Widget buildTransitions(BuildContext context, _, _, Widget child) {
    final size = MediaQuery.sizeOf(context);
    return ListenableBuilder(
      listenable: zoom,
      child: child,
      builder: (context, child) {
        final value = zoom.value;
        final moving = zoom.isMoving;
        final rect = moving ? zoom.rect(size) : Rect.zero;
        final card = moving ? zoom.card(size) : Rect.zero;
        final scale = moving ? rect.width / card.width : 1.0;
        return Stack(
          fit: StackFit.expand,
          children: [
            Opacity(
              opacity: !zoom.isPlain
                  ? 1
                  : zoom.skip
                  ? 0
                  : value,
              child: ClipPath(
                clipBehavior: moving ? Clip.antiAlias : Clip.none,
                clipper: _Hole(rect, zoom.radius),
                child: Transform.scale(
                  scale: moving ? 0.92 + 0.08 * value : 1,
                  child: child,
                ),
              ),
            ),
            if (moving) ...[
              // Danh sách phía sau tối đi khi trang phóng ra.
              IgnorePointer(
                child: ClipPath(
                  clipper: _Hole(rect, zoom.radius),
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.5 * (1 - value)),
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: rect,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: _part(value, 0.45, 0.9),
                    child: ExcludeSemantics(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(zoom.radius),
                        child: FittedBox(
                          fit: BoxFit.fill,
                          child: SizedBox(
                            width: card.width,
                            height: rect.height / scale,
                            child: zoom.copy?.call(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Cả màn hình trừ một ô bo góc.
class _Hole extends CustomClipper<Path> {
  const _Hole(this.rect, this.radius);
  final Rect rect;
  final double radius;

  @override
  Path getClip(Size size) => Path()
    ..fillType = PathFillType.evenOdd
    // Rộng hơn màn hình một chút để mép danh sách không bị cắt lúc co giãn.
    ..addRect((Offset.zero & size).inflate(1))
    ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));

  @override
  bool shouldReclip(_Hole old) => old.rect != rect || old.radius != radius;
}

/// Màn mới nở ra từ [from], ví dụ từ thẻ bản đồ hoặc từ một nút.
class GrowRoute<T> extends PageRoute<T> {
  GrowRoute({required this.from, required this.builder});

  final Rect? from;
  final WidgetBuilder builder;

  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  bool get maintainState => true;
  @override
  Duration get transitionDuration => motion(navigator!.context, 580);
  @override
  Duration get reverseTransitionDuration => motion(navigator!.context, 420);

  @override
  Widget buildPage(BuildContext context, _, _) => builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    _,
    Widget child,
  ) {
    final full = Offset.zero & MediaQuery.sizeOf(context);
    final start = from ?? full.deflate(full.width * 0.1);
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final closing = animation.status == AnimationStatus.reverse;
        final value = (closing ? bigMove.flipped : bigMove).transform(
          animation.value,
        );
        final moving = !animation.isCompleted;
        final rect = Rect.lerp(start, full, value)!;
        final corner = 20 + (start.shortestSide / 2 - 20).clamp(-20, 8);
        return Stack(
          fit: StackFit.expand,
          children: [
            if (moving)
              ColoredBox(color: Colors.black.withValues(alpha: 0.45 * value)),
            Opacity(
              opacity: _part(value, 0, 0.18),
              child: ClipRRect(
                clipBehavior: moving ? Clip.antiAlias : Clip.none,
                clipper: _RoundedRect(rect, corner + 14 * value * (1 - value)),
                child: Transform.translate(
                  offset: rect.center - full.center,
                  child: child,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
