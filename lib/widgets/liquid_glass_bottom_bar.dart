import 'dart:async' show scheduleMicrotask;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';

import 'liquid_glass.dart';

/// 懸浮底部欄的單一分頁項目。
class FloatingBarItem {
  const FloatingBarItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// 可拖動的懸浮膠囊底部欄。
///
/// 互動與動畫邏輯移植自 Kyant0/AndroidLiquidGlass 範例元件
/// `LiquidBottomTabs`、`InteractiveHighlight` 與 `DampedDragAnimation`：
/// - 選取指示器可左右拖動，放開後依慣性與位置吸附到最近分頁
/// - 按壓時指示器放大（78/56）、依阻尼平滑速度產生流體拉伸形變
/// - 拖動時面板產生橡皮筋位移並呈現互動徑向高亮
/// - 支援以雙層 `tabsBackdrop` 挖空＋強調色放大層供指示器透鏡折射與色散
///
/// [liquidGlass] 為 true 時，面板與指示器使用液態玻璃（折射 / 色散 / 高光 / 內陰影）效果；
/// 為 false 時則為一般實心懸浮樣式。
class FloatingBottomBar extends StatefulWidget {
  const FloatingBottomBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.liquidGlass = false,
    this.debugForceCombinedBackdrop = false,
  });

  final List<FloatingBarItem> items;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final bool liquidGlass;
  final bool debugForceCombinedBackdrop;

  @override
  State<FloatingBottomBar> createState() => _FloatingBottomBarState();
}

class _FloatingBottomBarState extends State<FloatingBottomBar>
    with TickerProviderStateMixin {
  static const double _barHeight = 64;
  static const double _indicatorHeight = 56;
  static const double _inset = 4;
  static const double _pressedScale = 78 / 56;

  // Compose spring(dampingRatio, stiffness) 等效的彈簧參數
  static SpringDescription _spring(double dampingRatio, double stiffness) =>
      SpringDescription(
        mass: 1,
        stiffness: stiffness,
        damping: 2 * dampingRatio * math.sqrt(stiffness),
      );

  static final SpringDescription _valueSpring = _spring(1, 1000);
  static final SpringDescription _pressSpring = _spring(1, 1000);
  static final SpringDescription _scaleXSpring = _spring(0.6, 250);
  static final SpringDescription _scaleYSpring = _spring(0.7, 250);
  static final SpringDescription _offsetSpring = _spring(1, 300);
  static final SpringDescription _velocitySpring = _spring(0.5, 300);
  static final SpringDescription _interactiveSpring = _spring(0.5, 300);

  late final AnimationController _value;
  late final AnimationController _press;
  late final AnimationController _scaleX;
  late final AnimationController _scaleY;
  late final AnimationController _offset;
  late final AnimationController _stretchVelocity;
  late final AnimationController _interactivePress;
  late final Listenable _animations;

  late double _target;
  double _dragTargetValue = 0;
  bool _isSpringCatchingUp = false;
  bool _dragging = false;
  bool _pendingRelease = false;
  double _tabWidth = 1;
  double _panelWidth = 1;

  double _dragStartValue = 0;
  double _dragVelocity = 0;
  int _lastDragTimeMicros = 0;
  VelocityTracker? _velocityTracker;
  ui.FragmentShader? _interactiveShader;
  final BackdropKey _rawBackdropKey = BackdropKey();

  int get _maxIndex => math.max(widget.items.length - 1, 0);

  @override
  void initState() {
    super.initState();
    _target = widget.selectedIndex.clamp(0, _maxIndex).toDouble();
    _dragTargetValue = _target;
    _value = AnimationController.unbounded(vsync: this, value: _target)
      ..addListener(_onValueTick);
    _press = AnimationController.unbounded(vsync: this);
    _scaleX = AnimationController.unbounded(vsync: this, value: 1);
    _scaleY = AnimationController.unbounded(vsync: this, value: 1);
    _offset = AnimationController.unbounded(vsync: this);
    _stretchVelocity = AnimationController.unbounded(vsync: this);
    _interactivePress = AnimationController.unbounded(vsync: this);
    _animations = Listenable.merge([
      _value,
      _press,
      _scaleX,
      _scaleY,
      _offset,
      _stretchVelocity,
      _interactivePress,
      LiquidGlassShader.readiness,
    ]);
  }

  @override
  void didUpdateWidget(covariant FloatingBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final maxIdx = _maxIndex;
    if (_target > maxIdx) {
      _target = maxIdx.toDouble();
    }
    if (!_dragging && _value.value > maxIdx) {
      _value.value = _value.value.clamp(0.0, maxIdx.toDouble());
    }
    final clampedSelected = widget.selectedIndex.clamp(0, maxIdx);
    if (!_dragging &&
        widget.selectedIndex != oldWidget.selectedIndex &&
        clampedSelected != _target.round()) {
      _animateToIndex(clampedSelected, notify: false);
    }
  }

  @override
  void dispose() {
    _value.dispose();
    _press.dispose();
    _scaleX.dispose();
    _scaleY.dispose();
    _offset.dispose();
    _stretchVelocity.dispose();
    _interactivePress.dispose();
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
    AnimationController c,
    double target,
    SpringDescription spring, {
    double initialVelocity = 0,
    double distanceTolerance = 0.001,
  }) {
    c.animateWith(
      SpringSimulation(
        spring,
        c.value,
        target,
        initialVelocity != 0
            ? initialVelocity
            : (c.isAnimating ? c.velocity : 0),
        tolerance: Tolerance(distance: distanceTolerance, velocity: 0.01),
      ),
    );
  }

  void _pressDown() {
    _pendingRelease = false;
    _springTo(_press, 1, _pressSpring);
    _springTo(_interactivePress, 1, _interactiveSpring);
    _springTo(_scaleX, _pressedScale, _scaleXSpring);
    _springTo(_scaleY, _pressedScale, _scaleYSpring);
  }

  void _releaseInteractiveHighlight() {
    _springTo(_interactivePress, 0, _interactiveSpring);
  }

  void _releaseUp() {
    _pendingRelease = false;
    _springTo(_press, 0, _pressSpring);
    _releaseInteractiveHighlight();
    _springTo(_scaleX, 1, _scaleXSpring);
    _springTo(_scaleY, 1, _scaleYSpring);
    if (!_dragging) {
      _springTo(_stretchVelocity, 0, _velocitySpring);
    }
  }

  void _onValueTick() {
    if (!_dragging && _pendingRelease && _value.isAnimating) {
      final normVel =
          (_value.velocity / math.max(_maxIndex, 1) / 10.0).clamp(-0.35, 0.35);
      _stretchVelocity.value =
          ui.lerpDouble(_stretchVelocity.value, normVel, 0.35)!;
    }
    _checkRelease();
  }

  /// 等指示器接近目標位置後才放開（同 DampedDragAnimation.release）
  void _checkRelease() {
    if (!_pendingRelease || _dragging) return;
    final threshold = math.max(_maxIndex, 1) * 0.025;
    if ((_value.value - _target).abs() < threshold || !_value.isAnimating) {
      _releaseUp();
    }
  }

  void _animateToIndex(
    int index, {
    bool notify = true,
    double initialVelocity = 0,
  }) {
    final clamped = index.clamp(0, _maxIndex);
    _target = clamped.toDouble();
    _dragTargetValue = _target;
    _pressDown();
    _springTo(
      _value,
      _target,
      _valueSpring,
      initialVelocity: initialVelocity,
    );
    _pendingRelease = true;
    if (notify && clamped != widget.selectedIndex) {
      widget.onDestinationSelected(clamped);
    }
  }

  // ---------------- 手勢（跟手滑動 + 阻尼液態形變） ----------------

  bool get _isLtr => Directionality.of(context) == TextDirection.ltr;

  int _indexAt(double dx, double width) {
    final local = _isLtr ? dx - _inset : width - dx - _inset;
    return (local / _tabWidth).floor().clamp(0, _maxIndex);
  }

  int _eventTimeMicros(Duration? sourceTimeStamp) =>
      sourceTimeStamp?.inMicroseconds ?? DateTime.now().microsecondsSinceEpoch;

  void _onTapDown(TapDownDetails details) {
    if (!_dragging) {
      _pressDown();
    }
  }

  void _onTapCancel() {
    // 水平拖曳搶贏手勢競爭場時，onTapCancel 會在 onHorizontalDragStart 之前觸發；
    // 延後至微任務確認確實未進入拖曳或放開吸附流程再執行復歸，避免抖動。
    scheduleMicrotask(() {
      if (mounted && !_dragging && !_pendingRelease) {
        _releaseUp();
      }
    });
  }

  void _onDragStart(DragStartDetails details) {
    _dragging = true;
    _pendingRelease = false;
    _pressDown();

    final touchedIndex = _indexAt(details.localPosition.dx, _panelWidth);
    if (touchedIndex != _target.round()) {
      _isSpringCatchingUp = true;
      _dragTargetValue = touchedIndex.toDouble();
      _springTo(_value, _dragTargetValue, _valueSpring);
    } else {
      _isSpringCatchingUp = false;
      _value.stop(); // 立即停止吸附動畫，轉為手指直接操控
      _dragTargetValue = _value.value;
    }

    _dragStartValue = _dragTargetValue;
    _dragVelocity = 0;
    _lastDragTimeMicros = _eventTimeMicros(details.sourceTimeStamp);

    _velocityTracker = VelocityTracker.withKind(PointerDeviceKind.touch);
    _velocityTracker?.addPosition(
      details.sourceTimeStamp ?? Duration(microseconds: _lastDragTimeMicros),
      details.globalPosition,
    );
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!_dragging) return;

    final nowMicros = _eventTimeMicros(details.sourceTimeStamp);
    _velocityTracker?.addPosition(
      details.sourceTimeStamp ?? Duration(microseconds: nowMicros),
      details.globalPosition,
    );

    final step = (details.delta.dx / _tabWidth) * (_isLtr ? 1.0 : -1.0);

    // 嚴格對齊 upstream LiquidBottomTabs.kt / KSU FloatingBottomBar.kt：
    // targetValue 限制於 [0, tabsCount - 1] 不越出底欄兩端，越界拖曳張力交由 panelOffset (±4dp) 承接。
    final prevTargetValue = _dragTargetValue;
    final nextValue =
        (prevTargetValue + step).clamp(0.0, _maxIndex.toDouble());
    final actualStep = nextValue - prevTargetValue;
    _dragTargetValue = nextValue;

    if (_isSpringCatchingUp) {
      if ((_dragTargetValue - _value.value).abs() <= 0.15) {
        _isSpringCatchingUp = false;
        _value.stop();
        _value.value = _dragTargetValue;
      } else {
        _springTo(
          _value,
          _dragTargetValue,
          _valueSpring,
        );
        final normVel =
            (_value.velocity / math.max(_maxIndex, 1) / 10.0).clamp(-0.35, 0.35);
        _stretchVelocity.value =
            ui.lerpDouble(_stretchVelocity.value, normVel, 0.35)!;
      }
    } else {
      if (_value.isAnimating) {
        _value.stop();
      }
      _value.value = _dragTargetValue;

      // 依 DampedDragAnimation.kt 以實際受限後的位移量計算速度：觸底／觸頂時速度立即歸零避免指示器過度拉伸出界
      final dt = (nowMicros - _lastDragTimeMicros) / 1000000.0;
      if (dt > 0.0005) {
        final instantSpeed = actualStep / dt;
        _dragVelocity = _dragVelocity * 0.35 + instantSpeed * 0.65;
        _lastDragTimeMicros = nowMicros;
        final normalizedVel =
            (_dragVelocity / math.max(_maxIndex, 1) / 8).clamp(-0.35, 0.35);
        _springTo(_stretchVelocity, normalizedVel, _velocitySpring);
      }
    }

    // 面板橡皮筋位移（完整累計 px 位移，於建構階段換算為 easeOut 最大 ±4dp）
    _offset.value =
        (_offset.value + details.delta.dx).clamp(-_panelWidth, _panelWidth);
  }

  void _onDragEnd([DragEndDetails? details]) {
    if (!_dragging) return;
    _dragging = false;
    _isSpringCatchingUp = false;

    // 手指釋放時的即時速度
    final velocityEstimate = _velocityTracker?.getVelocity();
    final vPx = velocityEstimate?.pixelsPerSecond.dx ??
        details?.velocity.pixelsPerSecond.dx ??
        0.0;
    final vSigned = vPx * (_isLtr ? 1.0 : -1.0);
    final vIndex = vSigned / _tabWidth;

    // 根據滑動目標位置、拖曳距離與慣性速度決定最終吸附目標（同 Kyant0/KSU 使用 targetValue）
    final currentTarget = _dragTargetValue;
    final dragDelta = currentTarget - _dragStartValue;
    int targetIndex;
    if (vIndex > 0.6) {
      targetIndex = (currentTarget + 0.3).ceil();
    } else if (vIndex >= 0 && dragDelta > 0.2) {
      targetIndex = (currentTarget + 0.25).ceil();
    } else if (vIndex < -0.6) {
      targetIndex = (currentTarget - 0.3).floor();
    } else if (vIndex <= 0 && dragDelta < -0.2) {
      targetIndex = (currentTarget - 0.25).floor();
    } else {
      targetIndex = currentTarget.round();
    }
    targetIndex = targetIndex.clamp(0, _maxIndex);

    // 面板與拉伸速度彈簧回位
    _releaseInteractiveHighlight();
    _springTo(_offset, 0.0, _offsetSpring, distanceTolerance: 0.5);
    _springTo(_stretchVelocity, 0.0, _velocitySpring);

    // 帶著釋放時的初速度啟動彈簧吸附
    _animateToIndex(
      targetIndex,
      initialVelocity: vIndex.clamp(-16.0, 16.0),
    );
  }

  double _resolveDevicePixelRatio(BuildContext context) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ??
        View.maybeOf(context)?.devicePixelRatio;
    if (dpr != null && dpr > 0) return dpr;
    final viewDpr =
        ui.PlatformDispatcher.instance.views.firstOrNull?.devicePixelRatio;
    return (viewDpr != null && viewDpr > 0) ? viewDpr : 1.0;
  }

  // ---------------- 建構 ----------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;
    final glass = widget.liquidGlass;
    final dpr = _resolveDevicePixelRatio(context);

    // 嚴格對齊 LiquidBottomTabs.kt 配色（#0088FF / #0091FF 與純黑/純白非選中色）
    final activeColor = glass
        ? (isLight ? const Color(0xFF0088FF) : const Color(0xFF0091FF))
        : scheme.onSecondaryContainer;
    final inactiveColor = glass
        ? (isLight ? const Color(0xFF000000) : const Color(0xFFFFFFFF))
        : scheme.onSurfaceVariant;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 12, 28, 12),
        child: Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.max(widget.items.length, 1) * 84.0 + _inset * 2,
            ),
            child: SizedBox(
              height: _barHeight,
              child: widget.items.isEmpty
                  ? const SizedBox.shrink()
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        final count = widget.items.length;
                        _panelWidth = math.max(width, 1);
                        _tabWidth = math.max((width - _inset * 2) / count, 1);

                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: _onTapDown,
                          onTapUp: (d) {
                            _animateToIndex(
                              _indexAt(d.localPosition.dx, width),
                            );
                            _releaseInteractiveHighlight();
                          },
                          onTapCancel: _onTapCancel,
                          onHorizontalDragStart: _onDragStart,
                          onHorizontalDragUpdate: _onDragUpdate,
                          onHorizontalDragEnd: _onDragEnd,
                          onHorizontalDragCancel: _onDragEnd,
                          child: AnimatedBuilder(
                            animation: _animations,
                            builder: (context, _) {
                              final press = _press.value.clamp(0.0, 1.0);
                              final interactivePress =
                                  _interactivePress.value.clamp(0.0, 1.0);
                              final value = _value.value;
                              final useCombinedBackdrop = glass &&
                                  (LiquidGlassShader.isSupported ||
                                      widget.debugForceCombinedBackdrop) &&
                                  press > 0.001;

                              // 面板橡皮筋位移（最大 ±4dp）
                              final fraction =
                                  (_offset.value / _panelWidth).clamp(-1.0, 1.0);
                              final panelOffset = 4 *
                                  fraction.sign *
                                  Curves.easeOut.transform(fraction.abs());
                              final panelScale = ui.lerpDouble(
                                1.0,
                                1.0 + 16.0 / _panelWidth,
                                press,
                              )!;
                              final scaledPanelRect = Rect.fromCenter(
                                center: Offset(
                                  width * 0.5 + panelOffset,
                                  _barHeight * 0.5,
                                ),
                                width: width * panelScale,
                                height: _barHeight * panelScale,
                              );
                              final panelRadius = math.min(
                                    scaledPanelRect.width,
                                    scaledPanelRect.height,
                                  ) *
                                  0.5;

                              // 指示器阻尼流體拉伸形變（與 LiquidBottomTabs 一致 ±0.2 上限）
                              final absVel = _stretchVelocity.value.abs();
                              final stretchX = (absVel * 0.75).clamp(0.0, 0.2);
                              final stretchY = (absVel * 0.25).clamp(0.0, 0.2);
                              final indicatorScaleX =
                                  _scaleX.value / (1.0 - stretchX);
                              final indicatorScaleY =
                                  _scaleY.value * (1.0 - stretchY);

                              final indicatorLeftLocal = _isLtr
                                  ? _inset + value * _tabWidth
                                  : width - _inset - (value + 1) * _tabWidth;
                              final baseIndicatorRect = Rect.fromLTWH(
                                indicatorLeftLocal,
                                (_barHeight - _indicatorHeight) / 2,
                                _tabWidth,
                                _indicatorHeight,
                              );
                              final scaledIndicatorRect = Rect.fromCenter(
                                center: baseIndicatorRect.center,
                                width: _tabWidth * indicatorScaleX,
                                height: _indicatorHeight * indicatorScaleY,
                              );
                              final indicatorRadius = math.min(
                                    scaledIndicatorRect.width,
                                    scaledIndicatorRect.height,
                                  ) *
                                  0.5;
                              final scaledIndicatorRRect = RRect.fromRectAndRadius(
                                scaledIndicatorRect,
                                Radius.circular(indicatorRadius),
                              );

                              final tabsCenterX = _isLtr
                                  ? _inset + (value + 0.5) * _tabWidth
                                  : width - _inset - (value + 0.5) * _tabWidth;
                              final tabsHighlightPosition = Offset(
                                tabsCenterX.clamp(0.0, width),
                                _indicatorHeight * 0.5,
                              );
                              final highlightPos = Offset(
                                (tabsCenterX + panelOffset - scaledPanelRect.left)
                                    .clamp(0.0, scaledPanelRect.width),
                                scaledPanelRect.height * 0.5,
                              );

                              final indicatorScreenRect = scaledIndicatorRect
                                  .shift(Offset(panelOffset, 0));
                              final unionBackdropRect = scaledPanelRect
                                  .expandToInclude(indicatorScreenRect);
                              final indicatorInPanelRRect =
                                  scaledIndicatorRRect.shift(
                                Offset(
                                  panelOffset - scaledPanelRect.left,
                                  -scaledPanelRect.top,
                                ),
                              );

                              final indicator = Positioned.fromRect(
                                rect: indicatorScreenRect,
                                child: IgnorePointer(
                                  child: glass
                                      ? _GlassIndicator(
                                          press: press,
                                          isLight: isLight,
                                          borderRadius: indicatorRadius,
                                          refractionScale: indicatorScaleX,
                                        )
                                      : _SolidIndicator(
                                          press: press,
                                          color: scheme.secondaryContainer,
                                          borderRadius: indicatorRadius,
                                        ),
                                ),
                              );

                              final tabsRow = Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: _inset,
                                ),
                                child: Row(
                                  children: [
                                    for (var i = 0; i < widget.items.length; i++)
                                      Expanded(
                                        child: _TabItem(
                                          item: widget.items[i],
                                          selectedness: (1 - (value - i).abs())
                                              .clamp(0.0, 1.0),
                                        ),
                                      ),
                                  ],
                                ),
                              );

                              return Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  // 0. 按壓／拖曳時預先於「面板 ∪ 指示器」完整聯集範圍擷取純淨原始背景至 _rawBackdropKey
                                  if (useCombinedBackdrop)
                                    Positioned.fromRect(
                                      rect: unionBackdropRect,
                                      child: _RawBackdropCapture(
                                        backdropKey: _rawBackdropKey,
                                      ),
                                    ),
                                  // 1. 面板背景（無 Transform.scale 包裹，維持純正膠囊圓角與 Impeller 恆等變換）
                                  Positioned.fromRect(
                                    rect: scaledPanelRect,
                                    child: glass
                                        ? _GlassPanel(
                                            isLight: isLight,
                                            borderRadius: panelRadius,
                                            interactivePress: interactivePress,
                                            highlightPosition: highlightPos,
                                            backdropKey: useCombinedBackdrop
                                                ? _rawBackdropKey
                                                : null,
                                            indicatorCutoutRRect:
                                                useCombinedBackdrop
                                                    ? indicatorInPanelRRect
                                                    : null,
                                            interactiveShader:
                                                _obtainInteractiveShader(),
                                          )
                                        : _SolidPanel(
                                            scheme: scheme,
                                            borderRadius: panelRadius,
                                          ),
                                  ),
                                  // 2. 實心樣式的指示器位於圖示下方
                                  if (!glass) indicator,
                                  // 3. 分頁圖示：雙層膠囊裁切＋tabsBackdrop 離屏合成＋逐格以自身中心放大
                                  Positioned.fromRect(
                                    rect: Rect.fromLTWH(
                                      panelOffset,
                                      0,
                                      width,
                                      _barHeight,
                                    ),
                                    child: _DualGlassTabs(
                                      indicatorRRect: scaledIndicatorRRect,
                                      tabScale: glass
                                          ? ui.lerpDouble(1.0, 1.2, press)!
                                          : 1.0,
                                      tabsCount: count,
                                      inset: _inset,
                                      activeColor: activeColor,
                                      inactiveColor: inactiveColor,
                                      press: press,
                                      interactivePress: interactivePress,
                                      tabsHighlightPosition:
                                          tabsHighlightPosition,
                                      isLight: isLight,
                                      devicePixelRatio: dpr,
                                      rawBackdropKey: useCombinedBackdrop
                                          ? _rawBackdropKey
                                          : null,
                                      child: tabsRow,
                                    ),
                                  ),
                                  // 4. 液態玻璃指示器位於上方，對 CombinedBackdrop(rawBackdrop, tabsBackdrop) 做折射色散
                                  if (glass) indicator,
                                ],
                              );
                            },
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.item,
    required this.selectedness,
  });

  final FloatingBarItem item;
  final double selectedness;

  @override
  Widget build(BuildContext context) {
    final selected = selectedness > 0.5;

    final content = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          selected ? item.selectedIcon : item.icon,
          color: Colors.white,
          size: 24,
        ),
        const SizedBox(height: 2),
        Text(
          item.label,
          maxLines: 1,
          overflow: TextOverflow.fade,
          softWrap: false,
          style: TextStyle(
            fontSize: 11,
            height: 1.1,
            color: Colors.white,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );

    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      excludeSemantics: true,
      child: content,
    );
  }
}

const double _kIndicatorHeight = 56.0;

// 用於 BackdropKey 共享取樣的恆等矩陣濾鏡，避免 BlendMode.dst 被 DisplayList
// 視為 no-op 簡化為 nullptr 而略過緩存原始背景、繪出全黑 subpass。
const ui.ColorFilter _kRawBackdropIdentityFilter = ui.ColorFilter.matrix(
  <double>[
    1, 0, 0, 0, 0,
    0, 1, 0, 0, 0,
    0, 0, 1, 0, 0,
    0, 0, 0, 1, 0,
  ],
);

/// 於面板與指示器聯集範圍內預先擷取未模糊、無陰影的純淨頁面背景至 [backdropKey]。
class _RawBackdropCapture extends LeafRenderObjectWidget {
  const _RawBackdropCapture({required this.backdropKey});

  final BackdropKey backdropKey;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRawBackdropCapture(backdropKey);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderRawBackdropCapture renderObject,
  ) {
    renderObject.backdropKey = backdropKey;
  }
}

class _RenderRawBackdropCapture extends RenderBox {
  _RenderRawBackdropCapture(this._backdropKey);

  BackdropKey _backdropKey;
  set backdropKey(BackdropKey v) {
    if (_backdropKey == v) return;
    _backdropKey = v;
    markNeedsPaint();
  }

  final LayerHandle<ClipRRectLayer> _clipLayer = LayerHandle<ClipRRectLayer>();
  final LayerHandle<BackdropFilterLayer> _backdropLayer =
      LayerHandle<BackdropFilterLayer>();

  @override
  bool get sizedByParent => true;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void dispose() {
    _clipLayer.layer = null;
    _backdropLayer.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) {
      _clipLayer.layer = null;
      _backdropLayer.layer = null;
      return;
    }
    final bounds = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      bounds,
      Radius.circular(math.min(12.0, size.shortestSide * 0.5)),
    );
    _clipLayer.layer = context.pushClipRRect(
      true,
      offset,
      bounds,
      rrect,
      (ctx, off) {
        final layer = _backdropLayer.layer ??= BackdropFilterLayer();
        layer
          ..filter = _kRawBackdropIdentityFilter
          ..blendMode = ui.BlendMode.srcOver
          ..backdropKey = _backdropKey;
        ctx.pushLayer(layer, (_, _) {}, off);
      },
      oldLayer: _clipLayer.layer,
    );
  }
}

/// 液態玻璃分頁雙層合成器（對應 `LiquidBottomTabs` `tabsBackdrop` 與 `LiquidBottomTab`）：
/// 指示器外側維持原比例 `inactiveColor` 並以差集挖空；
/// 按壓時透過 `rawBackdropKey` 還原底層未模糊背景並建立 56dp 離屏 `tabsBackdrop`
/// （vibrancy + blur 8 + lens 24*p + containerColor + InteractiveHighlight + 1.2x 強調色分頁），
/// 供上方 78dp 指示器以 `CombinedBackdrop(backdrop, tabsBackdrop)` 進行透鏡折射。
class _DualGlassTabs extends SingleChildRenderObjectWidget {
  const _DualGlassTabs({
    required this.indicatorRRect,
    required this.tabScale,
    required this.tabsCount,
    required this.inset,
    required this.activeColor,
    required this.inactiveColor,
    required this.press,
    required this.interactivePress,
    required this.tabsHighlightPosition,
    required this.isLight,
    required this.devicePixelRatio,
    required this.rawBackdropKey,
    required super.child,
  });

  final RRect indicatorRRect;
  final double tabScale;
  final int tabsCount;
  final double inset;
  final Color activeColor;
  final Color inactiveColor;
  final double press;
  final double interactivePress;
  final Offset tabsHighlightPosition;
  final bool isLight;
  final double devicePixelRatio;
  final BackdropKey? rawBackdropKey;

  @override
  _RenderDualGlassTabs createRenderObject(BuildContext context) {
    return _RenderDualGlassTabs(
      indicatorRRect: indicatorRRect,
      tabScale: tabScale,
      tabsCount: tabsCount,
      inset: inset,
      activeColor: activeColor,
      inactiveColor: inactiveColor,
      press: press,
      interactivePress: interactivePress,
      tabsHighlightPosition: tabsHighlightPosition,
      isLight: isLight,
      devicePixelRatio: devicePixelRatio,
      rawBackdropKey: rawBackdropKey,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderDualGlassTabs renderObject,
  ) {
    renderObject
      ..indicatorRRect = indicatorRRect
      ..tabScale = tabScale
      ..tabsCount = tabsCount
      ..inset = inset
      ..activeColor = activeColor
      ..inactiveColor = inactiveColor
      ..press = press
      ..interactivePress = interactivePress
      ..tabsHighlightPosition = tabsHighlightPosition
      ..isLight = isLight
      ..devicePixelRatio = devicePixelRatio
      ..rawBackdropKey = rawBackdropKey;
  }
}

class _RenderDualGlassTabs extends RenderProxyBox {
  _RenderDualGlassTabs({
    required RRect indicatorRRect,
    required double tabScale,
    required int tabsCount,
    required double inset,
    required Color activeColor,
    required Color inactiveColor,
    required double press,
    required double interactivePress,
    required Offset tabsHighlightPosition,
    required bool isLight,
    required double devicePixelRatio,
    required BackdropKey? rawBackdropKey,
  }) : this._raw(
          indicatorRRect,
          tabScale,
          tabsCount,
          inset,
          activeColor,
          inactiveColor,
          press,
          interactivePress,
          tabsHighlightPosition,
          isLight,
          devicePixelRatio > 0 ? devicePixelRatio : 1.0,
          rawBackdropKey,
        );

  _RenderDualGlassTabs._raw(
    this._indicatorRRect,
    this._tabScale,
    this._tabsCount,
    this._inset,
    this._activeColor,
    this._inactiveColor,
    this._press,
    this._interactivePress,
    this._tabsHighlightPosition,
    this._isLight,
    this._devicePixelRatio,
    this._rawBackdropKey,
  );

  RRect _indicatorRRect;
  set indicatorRRect(RRect v) {
    if (_indicatorRRect == v) return;
    _indicatorRRect = v;
    markNeedsPaint();
  }

  double _tabScale;
  set tabScale(double v) {
    if (_tabScale == v) return;
    _tabScale = v;
    markNeedsPaint();
  }

  int _tabsCount;
  set tabsCount(int v) {
    if (_tabsCount == v) return;
    _tabsCount = v;
    markNeedsPaint();
  }

  double _inset;
  set inset(double v) {
    if (_inset == v) return;
    _inset = v;
    markNeedsPaint();
  }

  Color _activeColor;
  set activeColor(Color v) {
    if (_activeColor == v) return;
    _activeColor = v;
    markNeedsPaint();
  }

  Color _inactiveColor;
  set inactiveColor(Color v) {
    if (_inactiveColor == v) return;
    _inactiveColor = v;
    markNeedsPaint();
  }

  double _press;
  set press(double v) {
    if (_press == v) return;
    final prevCombined = _useCombined;
    _press = v;
    _markCombinedChanged(prevCombined);
  }

  double _interactivePress;
  set interactivePress(double v) {
    if (_interactivePress == v) return;
    _interactivePress = v;
    markNeedsPaint();
  }

  Offset _tabsHighlightPosition;
  set tabsHighlightPosition(Offset v) {
    if (_tabsHighlightPosition == v) return;
    _tabsHighlightPosition = v;
    markNeedsPaint();
  }

  bool _isLight;
  set isLight(bool v) {
    if (_isLight == v) return;
    _isLight = v;
    markNeedsPaint();
  }

  double _devicePixelRatio;
  set devicePixelRatio(double v) {
    final safe = v > 0 ? v : 1.0;
    if (_devicePixelRatio == safe) return;
    _devicePixelRatio = safe;
    markNeedsPaint();
  }

  BackdropKey? _rawBackdropKey;
  set rawBackdropKey(BackdropKey? v) {
    if (_rawBackdropKey == v) return;
    final prevCombined = _useCombined;
    _rawBackdropKey = v;
    _markCombinedChanged(prevCombined);
  }

  bool get _useCombined => _rawBackdropKey != null && _press > 0.001;

  @override
  bool get alwaysNeedsCompositing => _useCombined;

  final LayerHandle<ClipRRectLayer> _restoreClipLayer =
      LayerHandle<ClipRRectLayer>();
  final LayerHandle<BackdropFilterLayer> _restoreBackdropLayer =
      LayerHandle<BackdropFilterLayer>();
  final LayerHandle<ClipRRectLayer> _tabsClipLayer =
      LayerHandle<ClipRRectLayer>();
  final LayerHandle<BackdropFilterLayer> _tabsBlurLayer =
      LayerHandle<BackdropFilterLayer>();
  final LayerHandle<BackdropFilterLayer> _tabsLensLayer =
      LayerHandle<BackdropFilterLayer>();

  ui.FragmentProgram? _tabsLensProgram;
  ui.FragmentShader? _tabsLensShader;
  ui.FragmentProgram? _tabsInteractiveProgram;
  ui.FragmentShader? _tabsInteractiveShader;

  void _markCombinedChanged(bool prevCombined) {
    if (prevCombined != _useCombined) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  void _clearCombinedLayers() {
    _restoreClipLayer.layer = null;
    _restoreBackdropLayer.layer = null;
    _tabsClipLayer.layer = null;
    _tabsBlurLayer.layer = null;
    _tabsLensLayer.layer = null;
  }

  void _disposeTabsLensShader() {
    _tabsLensShader?.dispose();
    _tabsLensShader = null;
    _tabsLensProgram = null;
  }

  void _disposeTabsInteractiveShader() {
    _tabsInteractiveShader?.dispose();
    _tabsInteractiveShader = null;
    _tabsInteractiveProgram = null;
  }

  ui.FragmentShader? _obtainTabsInteractiveShader() {
    final program = LiquidGlassShader.interactiveHighlightProgram;
    if (program == null) return null;
    if (_tabsInteractiveProgram != program) {
      _disposeTabsInteractiveShader();
      _tabsInteractiveProgram = program;
      _tabsInteractiveShader = program.fragmentShader();
    }
    return _tabsInteractiveShader;
  }

  @override
  void dispose() {
    _clearCombinedLayers();
    _disposeTabsLensShader();
    _disposeTabsInteractiveShader();
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty || child == null) {
      _clearCombinedLayers();
      return;
    }

    final canvas = context.canvas;
    final bounds = offset & size;
    final shiftedIndicator = _indicatorRRect.shift(offset);

    // 1. 指示器外側：未選取分頁（inactiveColor，1.0x 原比例）
    final outerClip = Path.combine(
      PathOperation.difference,
      Path()..addRect(bounds),
      Path()..addRRect(shiftedIndicator),
    );
    canvas
      ..save()
      ..clipPath(outerClip)
      ..saveLayer(
        bounds,
        Paint()
          ..colorFilter = ui.ColorFilter.mode(_inactiveColor, ui.BlendMode.srcIn),
      );
    super.paint(context, offset);
    canvas
      ..restore()
      ..restore();

    // 2. 指示器內側：非 CombinedBackdrop 時直接繪製強調色分頁
    if (!_useCombined) {
      _clearCombinedLayers();
      if (_tabsCount <= 0) return;
      final innerLayerBounds = shiftedIndicator.outerRect.intersect(bounds);
      if (innerLayerBounds.isEmpty) return;

      canvas
        ..save()
        ..clipRRect(shiftedIndicator);
      _paintScaledActiveTabs(context, canvas, offset, innerLayerBounds);
      canvas.restore();
      return;
    }

    // 3. CombinedBackdrop(rawBackdrop, tabsBackdrop)：
    //    先在 shiftedIndicator 範圍內以 rawBackdropKey 還原未模糊底層，
    //    再於 56dp tabsBackdrop 膠囊內合成 blur(8) + lens(24*p) + 強調色分頁 + Highlight。
    final indicatorBoundsLocal = _indicatorRRect.outerRect;
    final tabsBackdropRect = Rect.fromLTWH(
      0,
      (size.height - _kIndicatorHeight) * 0.5,
      size.width,
      _kIndicatorHeight,
    );
    final tabsBackdropRRect = RRect.fromRectAndRadius(
      tabsBackdropRect,
      Radius.circular(tabsBackdropRect.shortestSide * 0.5),
    );
    final containerColor = _isLight
        ? const Color(0xFFFAFAFA).withValues(alpha: 0.4)
        : const Color(0xFF121212).withValues(alpha: 0.4);

    final rootTransform = getTransformTo(null);
    final indicatorGlobalRect =
        MatrixUtils.transformRect(rootTransform, indicatorBoundsLocal);
    final tabsBackdropGlobalRect =
        MatrixUtils.transformRect(rootTransform, tabsBackdropRect);

    _restoreClipLayer.layer = context.pushClipRRect(
      true,
      offset,
      indicatorBoundsLocal,
      _indicatorRRect,
      (restoreCtx, restoreOff) {
        final restoreLayer =
            _restoreBackdropLayer.layer ??= BackdropFilterLayer();
        restoreLayer
          ..filter = _kRawBackdropIdentityFilter
          ..blendMode = ui.BlendMode.srcOver
          ..backdropKey = _rawBackdropKey;

        restoreCtx.pushLayer(restoreLayer, (subCtx, subOff) {
          if (!tabsBackdropRect.overlaps(indicatorBoundsLocal)) {
            _tabsClipLayer.layer = null;
            _tabsBlurLayer.layer = null;
            _tabsLensLayer.layer = null;
            _disposeTabsLensShader();
            return;
          }

          _tabsClipLayer.layer = subCtx.pushClipRRect(
            true,
            subOff,
            tabsBackdropRect,
            tabsBackdropRRect,
            (clipCtx, clipOff) {
              final blurLayer =
                  _tabsBlurLayer.layer ??= BackdropFilterLayer();
              blurLayer
                ..filter = ui.ImageFilter.compose(
                  outer: ui.ImageFilter.blur(
                    sigmaX: 8.0,
                    sigmaY: 8.0,
                    tileMode: ui.TileMode.clamp,
                  ),
                  inner: ui.ColorFilter.matrix(
                    vibrancyColorControlsMatrix(saturation: 1.5),
                  ),
                )
                ..backdropKey = null;

              clipCtx.pushLayer(blurLayer, (blurCtx, blurOff) {
                final lensProgram = LiquidGlassShader.program;
                if (lensProgram != null) {
                  if (_tabsLensProgram != lensProgram) {
                    _disposeTabsLensShader();
                    _tabsLensProgram = lensProgram;
                    _tabsLensShader = lensProgram.fragmentShader();
                  }
                  final scaleX = tabsBackdropRect.width > 0
                      ? tabsBackdropGlobalRect.width / tabsBackdropRect.width
                      : 1.0;
                  final scaleY = tabsBackdropRect.height > 0
                      ? tabsBackdropGlobalRect.height / tabsBackdropRect.height
                      : 1.0;
                  final scale = math.min(scaleX, scaleY);
                  configureLiquidGlassLensShader(
                    shader: _tabsLensShader!,
                    globalRect: tabsBackdropGlobalRect,
                    localRRect: tabsBackdropRRect.shift(
                      -tabsBackdropRect.topLeft,
                    ),
                    scale: scale,
                    devicePixelRatio: _devicePixelRatio,
                    refractionHeight: 24.0 * _press,
                    refractionAmount: 24.0 * _press,
                    depthEffect: false,
                    chromaticAberration: false,
                    hasImmediateBlurSubpass: true,
                    enclosingSubpassGlobalRect: indicatorGlobalRect,
                  );

                  final lensLayer =
                      _tabsLensLayer.layer ??= BackdropFilterLayer();
                  lensLayer
                    ..filter = ui.ImageFilter.shader(_tabsLensShader!)
                    ..backdropKey = null;

                  blurCtx.pushLayer(
                    lensLayer,
                    (tabsCtx, tabsOff) => _paintTabsBackdropContent(
                      tabsCtx,
                      tabsOff,
                      tabsBackdropRect,
                      tabsBackdropRRect,
                      containerColor,
                    ),
                    blurOff,
                  );
                } else {
                  _tabsLensLayer.layer = null;
                  _disposeTabsLensShader();
                  _paintTabsBackdropContent(
                    blurCtx,
                    blurOff,
                    tabsBackdropRect,
                    tabsBackdropRRect,
                    containerColor,
                  );
                }
              }, clipOff);
            },
            oldLayer: _tabsClipLayer.layer,
          );
        }, restoreOff);
      },
      oldLayer: _restoreClipLayer.layer,
    );
  }

  void _paintTabsBackdropContent(
    PaintingContext tabsCtx,
    Offset tabsOff,
    Rect tabsBackdropRect,
    RRect tabsBackdropRRect,
    Color containerColor,
  ) {
    final canvas = tabsCtx.canvas;
    final shiftedTabsRRect = tabsBackdropRRect.shift(tabsOff);
    canvas
      ..save()
      ..clipRRect(shiftedTabsRRect)
      ..drawRRect(
        shiftedTabsRRect,
        Paint()..color = containerColor,
      );

    if (_interactivePress > 0.001) {
      final zeroTabsRRect = RRect.fromRectAndRadius(
        Offset.zero & tabsBackdropRect.size,
        Radius.circular(tabsBackdropRect.shortestSide * 0.5),
      );
      canvas
        ..save()
        ..translate(
          tabsOff.dx + tabsBackdropRect.left,
          tabsOff.dy + tabsBackdropRect.top,
        );
      paintLiquidGlassInteractiveHighlight(
        canvas: canvas,
        size: tabsBackdropRect.size,
        targetRRect: zeroTabsRRect,
        progress: _interactivePress,
        position: _tabsHighlightPosition,
        shader: _obtainTabsInteractiveShader(),
      );
      canvas.restore();
    }

    if (_tabsCount > 0) {
      final clipBounds = tabsBackdropRect
          .shift(tabsOff)
          .intersect(_indicatorRRect.outerRect.shift(tabsOff));
      if (!clipBounds.isEmpty) {
        _paintScaledActiveTabs(tabsCtx, canvas, tabsOff, clipBounds);
      }
    }
    canvas.restore();
  }

  void _paintScaledActiveTabs(
    PaintingContext context,
    Canvas canvas,
    Offset offset,
    Rect innerLayerBounds,
  ) {
    final shiftedIndicatorRect = _indicatorRRect.outerRect.shift(offset);
    canvas.saveLayer(
      innerLayerBounds.inflate(16),
      Paint()
        ..colorFilter = ui.ColorFilter.mode(_activeColor, ui.BlendMode.srcIn),
    );
    if (_tabScale == 1.0) {
      super.paint(context, offset);
    } else {
      final tabWidth = (size.width - _inset * 2) / _tabsCount;
      if (tabWidth > 0) {
        for (var i = 0; i < _tabsCount; i++) {
          final tabRect = Rect.fromLTWH(
            offset.dx + _inset + i * tabWidth,
            offset.dy,
            tabWidth,
            size.height,
          );
          if (!tabRect.overlaps(shiftedIndicatorRect)) continue;
          final tabCenter = tabRect.center;
          canvas
            ..save()
            ..clipRect(tabRect)
            ..translate(tabCenter.dx, tabCenter.dy)
            ..scale(_tabScale, _tabScale)
            ..translate(-tabCenter.dx, -tabCenter.dy);
          super.paint(context, offset);
          canvas.restore();
        }
      }
    }
    canvas.restore();
  }
}

// ---------------- 面板 ----------------

class _SolidPanel extends StatelessWidget {
  const _SolidPanel({
    required this.scheme,
    required this.borderRadius,
  });

  final ColorScheme scheme;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.4),
          width: 0.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _GlassPanel extends StatelessWidget {
  const _GlassPanel({
    required this.isLight,
    required this.borderRadius,
    required this.interactivePress,
    required this.highlightPosition,
    required this.backdropKey,
    required this.indicatorCutoutRRect,
    required this.interactiveShader,
  });

  final bool isLight;
  final double borderRadius;
  final double interactivePress;
  final Offset highlightPosition;
  final BackdropKey? backdropKey;
  final RRect? indicatorCutoutRRect;
  final ui.FragmentShader? interactiveShader;

  @override
  Widget build(BuildContext context) {
    // 對應 LiquidBottomTabs.kt：vibrancy() + blur(8dp) + lens(24dp, 24dp) + Shadow.Default + InteractiveHighlight
    // 重要：外陰影置於 foregroundPainter（在 LiquidGlass 取樣 _rawBackdropKey 之後才繪製），
    // 並挖空 indicatorCutoutRRect，徹底杜絕外陰影與其挖空亮圈被寫入 _rawBackdropKey 而在兩側顯影出白邊。
    return CustomPaint(
      foregroundPainter: LiquidGlassShadowPainter(
        borderRadius: BorderRadius.circular(borderRadius),
        elevation: 24,
        offset: const Offset(0, 4),
        color: const Color(0x1A000000),
        alpha: 1,
        excludeRRect: indicatorCutoutRRect,
      ),
      child: LiquidGlass(
        borderRadius: borderRadius,
        blurSigma: 8.0,
        refractionHeight: 24,
        refractionAmount: 24,
        saturation: 1.5,
        highlight: 1.0,
        highlightCutoutRRect: indicatorCutoutRRect,
        backdropKey: backdropKey,
        tint: isLight
            ? const Color(0xFFFAFAFA).withValues(alpha: 0.4)
            : const Color(0xFF121212).withValues(alpha: 0.4),
        child: CustomPaint(
          painter: LiquidGlassInteractiveHighlightPainter(
            borderRadius: BorderRadius.circular(borderRadius),
            progress: interactivePress,
            position: highlightPosition,
            shader: interactiveShader,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

// ---------------- 指示器 ----------------

class _SolidIndicator extends StatelessWidget {
  const _SolidIndicator({
    required this.press,
    required this.color,
    required this.borderRadius,
  });

  final double press;
  final Color color;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          if (press > 0)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18 * press),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
        ],
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _GlassIndicator extends StatelessWidget {
  const _GlassIndicator({
    required this.press,
    required this.isLight,
    required this.borderRadius,
    required this.refractionScale,
  });

  final double press;
  final bool isLight;
  final double borderRadius;
  final double refractionScale;

  @override
  Widget build(BuildContext context) {
    // 嚴格對應 LiquidBottomTabs.kt 指示器：
    // lens(10dp * p, 14dp * p, depthEffect = false, chromaticAberration = true [1.0])
    // Highlight.Default(alpha = p) / Shadow.Default(alpha = p) / InnerShadow(radius = 8dp * p, alpha = p)
    final idle = (isLight ? Colors.black : Colors.white)
        .withValues(alpha: 0.1 * (1 - press));
    final pressed = Colors.black.withValues(alpha: 0.03 * press);
    final tint = Color.alphaBlend(pressed, idle);
    final radius = BorderRadius.circular(borderRadius);

    return CustomPaint(
      foregroundPainter: LiquidGlassShadowPainter(
        borderRadius: radius,
        elevation: 24,
        offset: const Offset(0, 4),
        color: const Color(0x1A000000),
        alpha: press,
      ),
      child: CustomPaint(
        foregroundPainter: LiquidGlassInnerShadowPainter(
          borderRadius: radius,
          blur: 8 * press,
          alpha: press,
        ),
        child: LiquidGlass(
          borderRadius: borderRadius,
          blurSigma: 0,
          refractionHeight: 10 * press * refractionScale,
          refractionAmount: 14 * press * refractionScale,
          depthEffect: true,
          chromaticAberration: true,
          chromaticAberrationIntensity: 0.65,
          saturation: 1,
          highlight: press,
          highlightStyle: LiquidGlassHighlight.defaultHighlight,
          tint: tint,
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}
