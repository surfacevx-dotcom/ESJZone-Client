import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';

import '../services/app_settings.dart';
import 'liquid_glass.dart';

/// 可互動、可 360° 全方位拖動並自動彈回原位的懸浮窗容器。
///
/// - 與 [AppSettings.bottomBarStyleNotifier] 聯動：當設定選中「液態玻璃」時，自動啟用
///   `LiquidGlass` 背景折射、色散、邊緣高光與內外陰影；否則使用 Material 3 Expressive 實心容器。
/// - 點擊與拖曳交互形式與 `FloatingBottomBar` 按鈕一致：支援即時按壓放大、觸點徑向高光
///   (`InteractiveHighlight`)、2D 速度流體形變拉伸與阻尼橡皮筋拖動，放開後以彈簧動畫回到原位 `(0, 0)`。
class InteractiveGlassFloatingWindow extends StatefulWidget {
  const InteractiveGlassFloatingWindow({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
    this.borderRadius = 28.0,
    this.pressedScale = 1.045,
    this.maxDragRadius = 180.0,
    this.liquidGlassOverride,
    this.accentBorderColor,
    this.onTap,
    this.onInteractionChanged,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double pressedScale;
  final double maxDragRadius;
  final bool? liquidGlassOverride;
  final Color? accentBorderColor;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onInteractionChanged;

  @override
  State<InteractiveGlassFloatingWindow> createState() =>
      InteractiveGlassFloatingWindowState();
}

@visibleForTesting
class InteractiveGlassFloatingWindowState
    extends State<InteractiveGlassFloatingWindow>
    with TickerProviderStateMixin {
  static SpringDescription _spring(double dampingRatio, double stiffness) =>
      SpringDescription(
        mass: 1,
        stiffness: stiffness,
        damping: 2 * dampingRatio * math.sqrt(stiffness),
      );

  static final SpringDescription _pressSpring = _spring(1.0, 1000);
  static final SpringDescription _scaleSpring = _spring(0.6, 260);
  static final SpringDescription _interactiveSpring = _spring(0.5, 300);
  static final SpringDescription _returnSpring = _spring(0.68, 280);
  static final SpringDescription _velocitySpring = _spring(0.55, 300);

  late final AnimationController _press;
  late final AnimationController _interactivePress;
  late final AnimationController _scale;
  late final AnimationController _offsetX;
  late final AnimationController _offsetY;
  late final AnimationController _stretchVelX;
  late final AnimationController _stretchVelY;
  late final Listenable _mergedListenable;

  Offset _rawDragOffset = Offset.zero;
  Offset _touchLocalPos = Offset.zero;
  Size _lastSize = Size.zero;
  bool _hasTouchPos = false;
  bool _pointerDown = false;
  bool _dragging = false;
  bool _notifiedInteracting = false;

  int _lastMoveMicros = 0;
  Offset _smoothedVelocity = Offset.zero;
  VelocityTracker? _velocityTracker;
  ui.FragmentShader? _interactiveShader;

  /// 目前懸浮窗相對於原點的即時位移（供測試與動畫檢視）。
  Offset get currentOffset => Offset(_offsetX.value, _offsetY.value);

  @override
  void initState() {
    super.initState();
    _press = AnimationController.unbounded(vsync: this);
    _interactivePress = AnimationController.unbounded(vsync: this);
    _scale = AnimationController.unbounded(vsync: this, value: 1.0);
    _offsetX = AnimationController.unbounded(vsync: this);
    _offsetY = AnimationController.unbounded(vsync: this);
    _stretchVelX = AnimationController.unbounded(vsync: this);
    _stretchVelY = AnimationController.unbounded(vsync: this);
    _mergedListenable = Listenable.merge(<Listenable>[
      _press,
      _interactivePress,
      _scale,
      _offsetX,
      _offsetY,
      _stretchVelX,
      _stretchVelY,
      AppSettings.bottomBarStyleNotifier,
      LiquidGlassShader.readiness,
    ]);
  }

  @override
  void dispose() {
    _press.dispose();
    _interactivePress.dispose();
    _scale.dispose();
    _offsetX.dispose();
    _offsetY.dispose();
    _stretchVelX.dispose();
    _stretchVelY.dispose();
    _interactiveShader?.dispose();
    _interactiveShader = null;
    super.dispose();
  }

  ui.FragmentShader? _obtainInteractiveShader() {
    final program = LiquidGlassShader.interactiveHighlightProgram;
    if (program == null) return null;
    return _interactiveShader ??= program.fragmentShader();
  }

  void _springTo(
    AnimationController controller,
    double target,
    SpringDescription spring, {
    double initialVelocity = 0,
    double distanceTolerance = 0.001,
  }) {
    controller.animateWith(
      SpringSimulation(
        spring,
        controller.value,
        target,
        initialVelocity != 0
            ? initialVelocity
            : (controller.isAnimating ? controller.velocity : 0),
        tolerance: Tolerance(distance: distanceTolerance, velocity: 0.02),
      ),
    );
  }

  void _updateInteractionFlag() {
    final interacting = _pointerDown || _dragging;
    if (_notifiedInteracting != interacting) {
      _notifiedInteracting = interacting;
      widget.onInteractionChanged?.call(interacting);
    }
  }

  void _engagePress() {
    _springTo(_press, 1.0, _pressSpring);
    _springTo(_interactivePress, 1.0, _interactiveSpring);
    _springTo(_scale, widget.pressedScale, _scaleSpring);
  }

  void _releasePress() {
    _springTo(_press, 0.0, _pressSpring);
    _springTo(_interactivePress, 0.0, _interactiveSpring);
    _springTo(_scale, 1.0, _scaleSpring);
    if (!_dragging) {
      _springTo(_stretchVelX, 0.0, _velocitySpring);
      _springTo(_stretchVelY, 0.0, _velocitySpring);
    }
  }

  void _onPointerDown(PointerDownEvent event) {
    _pointerDown = true;
    _touchLocalPos = event.localPosition;
    _hasTouchPos = true;
    _engagePress();
    _updateInteractionFlag();
  }

  void _onPointerMove(PointerMoveEvent event) {
    _touchLocalPos = event.localPosition;
    _hasTouchPos = true;
  }

  void _onPointerUpOrCancel(PointerEvent _) {
    _pointerDown = false;
    if (!_dragging) {
      _releasePress();
    }
    _updateInteractionFlag();
  }

  int _eventTimeMicros(Duration? ts) =>
      ts?.inMicroseconds ?? DateTime.now().microsecondsSinceEpoch;

  Offset _damped2DOffset(Offset raw) {
    final maxR = widget.maxDragRadius;
    if (maxR <= 0) return Offset.zero;
    final dist = raw.distance;
    if (dist <= 1e-4) return Offset.zero;
    // 平滑漸進雙曲阻尼：近距離 1:1 跟手，遠距離具液態張力上限
    final dampedDist = maxR * (dist / (dist + maxR * 0.85)) * 1.6;
    return raw * (dampedDist / dist);
  }

  void _onPanStart(DragStartDetails details) {
    _dragging = true;
    _touchLocalPos = details.localPosition;
    _hasTouchPos = true;
    _engagePress();
    _updateInteractionFlag();

    _offsetX.stop();
    _offsetY.stop();
    _rawDragOffset = Offset(_offsetX.value, _offsetY.value);
    _smoothedVelocity = Offset.zero;
    _lastMoveMicros = _eventTimeMicros(details.sourceTimeStamp);

    _velocityTracker = VelocityTracker.withKind(PointerDeviceKind.touch);
    _velocityTracker?.addPosition(
      details.sourceTimeStamp ?? Duration(microseconds: _lastMoveMicros),
      details.globalPosition,
    );
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (!_dragging) return;
    final nowMicros = _eventTimeMicros(details.sourceTimeStamp);
    _velocityTracker?.addPosition(
      details.sourceTimeStamp ?? Duration(microseconds: nowMicros),
      details.globalPosition,
    );

    _touchLocalPos = details.localPosition;
    _hasTouchPos = true;
    _rawDragOffset += details.delta;
    final damped = _damped2DOffset(_rawDragOffset);
    _offsetX.value = damped.dx;
    _offsetY.value = damped.dy;

    final dt = (nowMicros - _lastMoveMicros) / 1000000.0;
    if (dt > 0.0005) {
      final instantVel = details.delta / dt;
      _smoothedVelocity = _smoothedVelocity * 0.35 + instantVel * 0.65;
      _lastMoveMicros = nowMicros;
      final normVx = (_smoothedVelocity.dx / 2400.0).clamp(-0.12, 0.12);
      final normVy = (_smoothedVelocity.dy / 2400.0).clamp(-0.12, 0.12);
      _springTo(_stretchVelX, normVx, _velocitySpring);
      _springTo(_stretchVelY, normVy, _velocitySpring);
    }
  }

  void _finishDrag([DragEndDetails? details]) {
    if (!_dragging) return;
    _dragging = false;
    _rawDragOffset = Offset.zero;

    final vel = _velocityTracker?.getVelocity().pixelsPerSecond ??
        details?.velocity.pixelsPerSecond ??
        Offset.zero;
    _velocityTracker = null;

    _releasePress();
    _springTo(
      _offsetX,
      0.0,
      _returnSpring,
      initialVelocity: vel.dx.clamp(-1800.0, 1800.0),
      distanceTolerance: 0.25,
    );
    _springTo(
      _offsetY,
      0.0,
      _returnSpring,
      initialVelocity: vel.dy.clamp(-1800.0, 1800.0),
      distanceTolerance: 0.25,
    );
    _springTo(_stretchVelX, 0.0, _velocitySpring);
    _springTo(_stretchVelY, 0.0, _velocitySpring);
    _updateInteractionFlag();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;
    final radius = BorderRadius.circular(widget.borderRadius);

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerUpOrCancel,
      onPointerCancel: _onPointerUpOrCancel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onPanStart: _onPanStart,
        onPanUpdate: _onPanUpdate,
        onPanEnd: _finishDrag,
        onPanCancel: _finishDrag,
        child: AnimatedBuilder(
          animation: _mergedListenable,
          child: Padding(
            padding: widget.padding,
            child: widget.child,
          ),
          builder: (context, paddedChild) {
            final useGlass =
                widget.liquidGlassOverride ?? AppSettings.isLiquidGlassEnabled;
            final press = _press.value.clamp(0.0, 1.0);
            final interactivePress = _interactivePress.value.clamp(0.0, 1.0);

            final vx = _stretchVelX.value.abs();
            final vy = _stretchVelY.value.abs();
            final stretchX = (vx * 0.7 - vy * 0.25).clamp(-0.08, 0.08);
            final stretchY = (vy * 0.7 - vx * 0.25).clamp(-0.08, 0.08);
            final scaleX = _scale.value * (1.0 + stretchX);
            final scaleY = _scale.value * (1.0 + stretchY);

            return Transform.translate(
              offset: Offset(_offsetX.value, _offsetY.value),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.diagonal3Values(scaleX, scaleY, 1.0),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return _MeasuredSurface(
                      onSize: (s) => _lastSize = s,
                      child: useGlass
                          ? _buildLiquidGlassSurface(
                              isLight: isLight,
                              radius: radius,
                              press: press,
                              interactivePress: interactivePress,
                              child: paddedChild!,
                            )
                          : _buildSolidExpressiveSurface(
                              scheme: scheme,
                              isLight: isLight,
                              radius: radius,
                              press: press,
                              interactivePress: interactivePress,
                              child: paddedChild!,
                            ),
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Offset _resolvedTouchPosition() {
    if (_hasTouchPos) return _touchLocalPos;
    if (!_lastSize.isEmpty) {
      return Offset(_lastSize.width * 0.5, _lastSize.height * 0.5);
    }
    return const Offset(120, 48);
  }

  Widget _buildLiquidGlassSurface({
    required bool isLight,
    required BorderRadius radius,
    required double press,
    required double interactivePress,
    required Widget child,
  }) {
    final baseTint = isLight
        ? const Color(0xFFFAFAFA).withValues(alpha: 0.56)
        : const Color(0xFF141418).withValues(alpha: 0.58);
    final tint = widget.accentBorderColor != null
        ? Color.alphaBlend(
            widget.accentBorderColor!.withValues(alpha: 0.08),
            baseTint,
          )
        : baseTint;
    final highlightColor = widget.accentBorderColor != null
        ? Color.lerp(
            const Color(0x99FFFFFF),
            widget.accentBorderColor!.withValues(alpha: 0.75),
            0.35,
          )!
        : const Color(0x88FFFFFF);

    return CustomPaint(
      foregroundPainter: LiquidGlassShadowPainter(
        borderRadius: radius,
        elevation: 24.0 + 8.0 * press,
        offset: Offset(0, 6.0 + 2.0 * press),
        color: const Color(0x22000000),
        alpha: 1.0,
      ),
      child: CustomPaint(
        foregroundPainter: LiquidGlassInnerShadowPainter(
          borderRadius: radius,
          blur: 8.0 * press,
          alpha: press,
        ),
        child: LiquidGlass(
          borderRadius: widget.borderRadius,
          blurSigma: 10.0,
          refractionHeight: 22.0 + 6.0 * press,
          refractionAmount: 24.0 + 8.0 * press,
          depthEffect: false,
          chromaticAberration: press > 0.01,
          chromaticAberrationIntensity: 0.75 * press,
          saturation: 1.5,
          highlight: 1.0,
          highlightStyle: LiquidGlassHighlight(
            width: 0.65,
            style: LiquidGlassHighlightStyle.defaultStyle(color: highlightColor),
          ),
          tint: tint,
          child: CustomPaint(
            painter: LiquidGlassInteractiveHighlightPainter(
              borderRadius: radius,
              progress: interactivePress,
              position: _resolvedTouchPosition(),
              shader: _obtainInteractiveShader(),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _buildSolidExpressiveSurface({
    required ColorScheme scheme,
    required bool isLight,
    required BorderRadius radius,
    required double press,
    required double interactivePress,
    required Widget child,
  }) {
    final borderColor = widget.accentBorderColor?.withValues(alpha: 0.45) ??
        scheme.outlineVariant.withValues(alpha: 0.45);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          scheme.primary.withValues(alpha: 0.04 * press),
          scheme.surfaceContainerHigh,
        ),
        borderRadius: radius,
        border: Border.all(color: borderColor, width: 0.8),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(
              alpha: (isLight ? 0.14 : 0.28) + 0.06 * press,
            ),
            blurRadius: 20.0 + 8.0 * press,
            offset: Offset(0, 6.0 + 2.0 * press),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: CustomPaint(
          painter: LiquidGlassInteractiveHighlightPainter(
            borderRadius: radius,
            progress: interactivePress * (isLight ? 0.55 : 0.85),
            position: _resolvedTouchPosition(),
            shader: _obtainInteractiveShader(),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _MeasuredSurface extends SingleChildRenderObjectWidget {
  const _MeasuredSurface({
    required this.onSize,
    required super.child,
  });

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasuredSurface(onSize);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderMeasuredSurface renderObject,
  ) {
    renderObject.onSize = onSize;
  }
}

class _RenderMeasuredSurface extends RenderProxyBox {
  _RenderMeasuredSurface(this.onSize);

  ValueChanged<Size> onSize;
  Size _reported = Size.zero;

  @override
  void performLayout() {
    super.performLayout();
    if (_reported != size) {
      _reported = size;
      onSize(size);
    }
  }
}

/// Material 3 Expressive 彈出式可收合懸浮窗動效包裝器（帶欠阻尼彈簧展開與俐落收合）。
class ExpressiveFloatingPopup extends StatefulWidget {
  const ExpressiveFloatingPopup({
    super.key,
    required this.visible,
    required this.child,
    this.scaleAlignment = Alignment.topRight,
  });

  final bool visible;
  final Widget child;
  final Alignment scaleAlignment;

  @override
  State<ExpressiveFloatingPopup> createState() =>
      _ExpressiveFloatingPopupState();
}

class _ExpressiveFloatingPopupState extends State<ExpressiveFloatingPopup>
    with SingleTickerProviderStateMixin {
  static final SpringDescription _openSpring = SpringDescription(
    mass: 1.0,
    stiffness: 380.0,
    damping: 2 * 0.72 * math.sqrt(380.0),
  );

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: widget.visible ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant ExpressiveFloatingPopup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible != oldWidget.visible) {
      if (widget.visible) {
        _controller.animateWith(
          SpringSimulation(_openSpring, _controller.value, 1.0, 0.0),
        );
      } else {
        _controller.animateTo(
          0.0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final raw = _controller.value;
        final opacity = raw.clamp(0.0, 1.0);
        if (!widget.visible && opacity <= 0.005 && !_controller.isAnimating) {
          return const SizedBox.shrink();
        }
        final scale = ui.lerpDouble(0.78, 1.0, raw)!;
        final dy = ui.lerpDouble(-14.0, 0.0, raw.clamp(0.0, 1.15))!;
        return IgnorePointer(
          ignoring: !widget.visible,
          child: Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: Offset(0, dy),
              child: Transform.scale(
                scale: scale,
                alignment: widget.scaleAlignment,
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}
