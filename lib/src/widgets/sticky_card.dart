import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'motion.dart';

/// Vạch ngay dưới tên thành phố, thẻ cuộn tới đây thì dính lại.
class PinLine extends InheritedWidget {
  const PinLine({super.key, required this.y, required super.child});

  /// Tính từ mép trên của vùng cuộn.
  final double y;

  static double? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PinLine>()?.y;

  @override
  bool updateShouldNotify(PinLine old) => old.y != y;
}

/// Thẻ mờ trên nền trời. Khi cuộn tới [PinLine], phần đầu dính lại, nội dung
/// chui dần vào dưới nó rồi cả thẻ mờ đi, giống trên iPhone.
class StickyCard extends StatelessWidget {
  const StickyCard({
    super.key,
    required this.header,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 0, 16, 16),
    this.lateHeader = false,
    this.onTap,
    this.semanticLabel,
  });

  final Widget header;
  final Widget child;
  final EdgeInsets padding;

  /// Phần đầu chỉ hiện khi thẻ đã dính, lúc thường không chiếm chỗ.
  final bool lateHeader;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: semanticLabel,
    child: Pressable(
      onTap: onTap,
      child: _Sticky(
        scroll: Scrollable.maybeOf(context, axis: Axis.vertical)?.position,
        pin: PinLine.of(context),
        lateHeader: lateHeader,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 13, 16, 9),
            // Lúc chưa hiện thì trình đọc màn hình cũng bỏ qua.
            child: ExcludeSemantics(excluding: lateHeader, child: header),
          ),
          RepaintBoundary(
            child: Material(
              type: MaterialType.transparency,
              child: Padding(padding: padding, child: child),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Sticky extends MultiChildRenderObjectWidget {
  const _Sticky({
    required this.scroll,
    required this.pin,
    required this.lateHeader,
    required super.children,
  });

  final ScrollPosition? scroll;
  final double? pin;
  final bool lateHeader;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSticky(scroll, pin, lateHeader);

  @override
  void updateRenderObject(BuildContext context, _RenderSticky render) => render
    ..scroll = scroll
    ..pin = pin;
}

class _StickyParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderSticky extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _StickyParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _StickyParentData> {
  _RenderSticky(this._scroll, this._pin, this.lateHeader);

  final bool lateHeader;

  ScrollPosition? _scroll;
  set scroll(ScrollPosition? value) {
    if (value == _scroll) return;
    if (attached) _scroll?.removeListener(_onScroll);
    _scroll = value;
    if (attached) _scroll?.addListener(_onScroll);
    markNeedsPaint();
  }

  double? _pin;
  set pin(double? value) {
    if (value == _pin) return;
    _pin = value;
    markNeedsPaint();
  }

  /// Phần thẻ đã trôi qua vạch dính.
  double _hidden = 0;

  /// Chỗ của thẻ trong cả trang, để biết trước lúc nào cần vẽ lại.
  double _place = 0;

  RenderBox get _header => firstChild!;
  RenderBox get _body => lastChild!;

  void _onScroll() {
    final pin = _pin;
    if (pin == null) return;
    if (_hidden > 0 || pin - (_place - _scroll!.pixels) > 0) markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scroll?.addListener(_onScroll);
  }

  @override
  void detach() {
    _scroll?.removeListener(_onScroll);
    super.detach();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _StickyParentData) {
      child.parentData = _StickyParentData();
    }
  }

  @override
  bool get alwaysNeedsCompositing => true;

  double _headerSpace(double width) => lateHeader
      ? 0
      : _header.getDryLayout(BoxConstraints.tightFor(width: width)).height;

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      (lateHeader ? 0 : _header.getMaxIntrinsicHeight(width)) +
      _body.getMaxIntrinsicHeight(width);

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _header.getMinIntrinsicWidth(height),
    _body.getMinIntrinsicWidth(height),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => math.max(
    _header.getMaxIntrinsicWidth(height),
    _body.getMaxIntrinsicWidth(height),
  );

  BoxConstraints _bodyConstraints(BoxConstraints constraints, double header) =>
      BoxConstraints(
        minWidth: constraints.maxWidth,
        maxWidth: constraints.maxWidth,
        minHeight: math.max(0, constraints.minHeight - header),
        maxHeight: math.max(0, constraints.maxHeight - header),
      );

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final header = _headerSpace(constraints.maxWidth);
    final body = _body.getDryLayout(_bodyConstraints(constraints, header));
    return constraints.constrain(
      Size(constraints.maxWidth, header + body.height),
    );
  }

  @override
  void performLayout() {
    _header.layout(
      BoxConstraints.tightFor(width: constraints.maxWidth),
      parentUsesSize: true,
    );
    final header = lateHeader ? 0.0 : _header.size.height;
    _body.layout(_bodyConstraints(constraints, header), parentUsesSize: true);
    (_body.parentData! as _StickyParentData).offset = Offset(0, header);
    size = constraints.constrain(
      Size(constraints.maxWidth, header + _body.size.height),
    );
  }

  void _measure() {
    _hidden = 0;
    final pin = _pin;
    final viewport = pin == null ? null : RenderAbstractViewport.maybeOf(this);
    if (viewport == null) return;
    final top = MatrixUtils.transformPoint(
      getTransformTo(viewport),
      Offset.zero,
    ).dy;
    _place = top + (_scroll?.pixels ?? 0);
    _hidden = math.max(0, pin! - top);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _measure();
    final left = size.height - _hidden;
    if (left <= 0) return;
    final header = _header.size.height;
    // Còn lại ít hơn phần đầu thì cả thẻ trôi lên và mờ đi.
    final smallest = header + 6;
    final top = math.min(_hidden, size.height - smallest);
    final shown = lateHeader
        ? (_hidden / header).clamp(0.0, 1.0)
        : _hidden > 0
        ? 1.0
        : 0.0;
    final opacity = (left / smallest).clamp(0.0, 1.0);

    void card(PaintingContext context, Offset offset) {
      final box = Rect.fromLTRB(0, top, size.width, size.height);
      final shape = RRect.fromRectAndRadius(box, const Radius.circular(20));
      context.canvas.drawRRect(
        shape.shift(offset),
        Paint()..color = AppColors.cardFill,
      );
      final cut = _hidden > 0 ? top + header * (lateHeader ? shown : 1) : 0.0;
      context.pushClipRRect(true, offset, box, shape, (context, offset) {
        void body(PaintingContext context, Offset offset) => context.paintChild(
          _body,
          offset + (_body.parentData! as _StickyParentData).offset,
        );
        cut > 0
            ? context.pushClipRect(
                true,
                offset,
                Rect.fromLTRB(0, cut, size.width, size.height),
                body,
              )
            : body(context, offset);
        void head(PaintingContext context, Offset offset) =>
            context.paintChild(_header, offset + Offset(0, top));
        if (!lateHeader || shown == 1) {
          head(context, offset);
        } else if (shown > 0) {
          context.pushOpacity(offset, (shown * 255).round(), head);
        }
      });
    }

    opacity < 1
        ? context.pushOpacity(offset, (opacity * 255).round(), card)
        : card(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    // Phần đã chui vào trong thì không bấm được nữa.
    if (position.dy < _hidden) return false;
    if (!lateHeader && _header.hitTest(result, position: position)) return true;
    final at = (_body.parentData! as _StickyParentData).offset;
    return result.addWithPaintOffset(
      offset: at,
      position: position,
      hitTest: (result, local) => _body.hitTest(result, position: local),
    );
  }
}
