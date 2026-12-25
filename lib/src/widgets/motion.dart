import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Nhanh lúc đầu, chậm dần rồi dừng êm, dùng cho các chuyển động nhỏ.
const smoothOut = Cubic(0.22, 0.9, 0.24, 1);

/// Cho cả màn hình phóng ra thu vào: lướt đều hơn để mắt kịp theo.
const bigMove = Cubic(0.32, 0.72, 0, 1);

/// Bằng 0 khi người dùng chọn giảm hiệu ứng trong máy.
Duration motion(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

/// Bấm vào thì hơi thu nhỏ lại, giống thẻ trên iPhone.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.97,
    this.radius = 20,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final double radius;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: widget.onTap,
        onHighlightChanged: (down) => setState(() => _down = down),
        borderRadius: BorderRadius.circular(widget.radius),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: motion(context, _down ? 120 : 320),
          curve: smoothOut,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Chạy một lần từ 0 đến 1 khi widget cuộn tới chỗ nhìn thấy.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    required this.builder,
    this.milliseconds = 900,
    this.delay = 0,
  });

  final Widget Function(BuildContext context, double t) builder;
  final int milliseconds;

  /// Phần đầu đứng yên, từ 0 đến 1, để nhiều dòng chạy lệch nhau.
  final double delay;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.milliseconds),
  );
  late final _curve = CurvedAnimation(
    parent: _run,
    curve: Interval(widget.delay, 1, curve: smoothOut),
  );
  ScrollPosition? _scroll;
  bool _waiting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scroll?.removeListener(_checkSoon);
    _scroll = null;
    if (_run.isCompleted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _run.value = 1;
      return;
    }
    _scroll = Scrollable.maybeOf(context, axis: Axis.vertical)?.position
      ?..addListener(_checkSoon);
    _checkSoon();
  }

  // Lúc nhận tin cuộn thì trang chưa dời chỗ, phải chờ hết khung hình.
  void _checkSoon() {
    if (_waiting) return;
    _waiting = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _waiting = false;
      _check();
    });
  }

  void _check() {
    if (!mounted || _run.isAnimating || _run.isCompleted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport is RenderBox) {
      final view = viewport as RenderBox;
      final top = box.localToGlobal(Offset.zero, ancestor: view).dy;
      if (top > view.size.height - 70) return;
    }
    _scroll?.removeListener(_checkSoon);
    _run.forward();
  }

  @override
  void dispose() {
    _scroll?.removeListener(_checkSoon);
    _curve.dispose();
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _curve,
    builder: (context, _) => widget.builder(context, _curve.value),
  );
}

/// Khối xám nhấp nháy nhẹ, giữ chỗ trong lúc chờ số liệu.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, required this.height});
  final double? width;
  final double height;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context)
        ? _pulse.stop()
        : _pulse.repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 0.45, end: 1.0).animate(_pulse),
    child: Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: const Color(0x24FFFFFF),
        borderRadius: BorderRadius.circular(widget.height > 40 ? 16 : 8),
      ),
    ),
  );
}
