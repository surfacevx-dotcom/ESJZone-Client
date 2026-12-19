import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material3_expressive_loading_indicator/material3_expressive_loading_indicator.dart'
    as m3;
export 'package:material3_expressive_loading_indicator/material3_expressive_loading_indicator.dart'
    show ExpressiveLinearProgressIndicator;
import '../services/app_settings.dart';
import 'liquid_glass.dart';
import 'liquid_glass_floating_window.dart';

/// 官方 Material 3 Expressive (M3E) 加載動畫組件
class ExpressiveLoadingIndicator extends StatelessWidget {
  final double size;
  final Color? color;
  final Color? secondaryColor;
  final bool outlined;

  const ExpressiveLoadingIndicator({
    super.key,
    this.size = 48.0,
    this.color,
    this.secondaryColor,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = color ?? theme.colorScheme.primary;

    return m3.ExpressiveLoadingIndicator(
      color: primaryColor,
      constraints: BoxConstraints(
        minWidth: size,
        minHeight: size,
        maxWidth: size,
        maxHeight: size,
      ),
      style: outlined
          ? m3.ExpressiveLoadingIndicatorStyle.outlined
          : m3.ExpressiveLoadingIndicatorStyle.filled,
    );
  }
}

/// 可全方位拖動、與液態玻璃設定聯動的正在載入懸浮窗。
class ExpressiveLoadingView extends StatelessWidget {
  final String? message;
  final double size;
  final ValueChanged<bool>? onInteractionChanged;

  const ExpressiveLoadingView({
    super.key,
    this.message,
    this.size = 52.0,
    this.onInteractionChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final defaultMsg = AppSettings.tr('正在載入...');
    final displayMsg = message != null ? AppSettings.tr(message!) : defaultMsg;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: InteractiveGlassFloatingWindow(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          borderRadius: 28,
          onInteractionChanged: onInteractionChanged,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExpressiveLoadingIndicator(size: size),
              const SizedBox(height: 18),
              Text(
                displayMsg,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 統一報錯訊息懸浮窗：
/// - 移除所有冗餘中文 Tips 說明，僅保留具體報錯資訊與「複製」／「重試」按鈕。
/// - 套用可交互、可全方位拖動並彈回原位的液態玻璃／實心懸浮窗樣式（與底部欄液態玻璃設定聯動）。
class ExpressiveErrorView extends StatelessWidget {
  final Object? error;
  final VoidCallback? onRetry;
  final String? customMessage;

  const ExpressiveErrorView({
    super.key,
    this.error,
    this.onRetry,
    this.customMessage,
  });

  void _copyError(BuildContext context, String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppSettings.tr('已複製到剪貼簿')),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _resolveErrorText() {
    final raw = error != null
        ? error.toString().replaceFirst(RegExp(r'^Exception:\s*'), '').trim()
        : '';
    if (raw.isNotEmpty) return raw;
    if (customMessage != null && customMessage!.trim().isNotEmpty) {
      return customMessage!.trim();
    }
    return 'Network Error';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final errorText = _resolveErrorText();

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: InteractiveGlassFloatingWindow(
            padding: const EdgeInsets.all(22),
            borderRadius: 28,
            accentBorderColor: theme.colorScheme.error,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.error_outline_rounded,
                        color: theme.colorScheme.onErrorContainer,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 220),
                        child: SingleChildScrollView(
                          physics: const ClampingScrollPhysics(),
                          child: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              errorText,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontFamily: 'monospace',
                                height: 1.45,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _copyError(context, errorText),
                      icon: const Icon(Icons.content_copy_rounded, size: 16),
                      label: Text(AppSettings.tr('複製')),
                    ),
                    if (onRetry != null)
                      FilledButton.icon(
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: Text(AppSettings.tr('重試')),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 載入懸浮窗覆蓋層：
/// - `isLoading == true` 時居中顯示可拖動的 [ExpressiveLoadingView] 懸浮窗；
/// - 當成功載入完成（`isLoading: true -> false` 且 `!hasError`）時，將新載入的頁面內容渲染於底層供液態玻璃即時折射，
///   並讓正在載入懸浮窗延遲 1 秒（[holdDuration]）後再以平滑縮放淡出動畫消失；
/// - 若載入失敗（`hasError == true`），立即隱藏載入懸浮窗以顯示報錯懸浮窗。
class DelayedLoadingOverlay extends StatefulWidget {
  const DelayedLoadingOverlay({
    super.key,
    required this.isLoading,
    required this.child,
    this.hasError = false,
    this.message,
    this.holdDuration = const Duration(seconds: 1),
  });

  final bool isLoading;
  final bool hasError;
  final String? message;
  final Duration holdDuration;
  final Widget child;

  @override
  State<DelayedLoadingOverlay> createState() => _DelayedLoadingOverlayState();
}

class _DelayedLoadingOverlayState extends State<DelayedLoadingOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _holdController;
  late final AnimationController _exitController;

  bool _holdingAfterSuccess = false;
  bool _exiting = false;
  bool _userInteracting = false;
  bool _pendingExitAfterRelease = false;
  String? _cachedMessage;

  @override
  void initState() {
    super.initState();
    _cachedMessage = widget.message;
    _holdController = AnimationController(
      vsync: this,
      duration: widget.holdDuration,
    )..addStatusListener(_onHoldStatus);
    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1.0,
    )..addStatusListener(_onExitStatus);
  }

  @override
  void didUpdateWidget(covariant DelayedLoadingOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.holdDuration != oldWidget.holdDuration) {
      _holdController.duration = widget.holdDuration;
    }
    if (widget.message != null) {
      _cachedMessage = widget.message;
    }

    if (widget.isLoading) {
      if (!oldWidget.isLoading || _holdingAfterSuccess || _exiting) {
        _holdController.stop();
        _exitController.stop();
        _exitController.value = 1.0;
        _holdingAfterSuccess = false;
        _exiting = false;
        _pendingExitAfterRelease = false;
      }
      return;
    }

    if (widget.hasError) {
      if (_holdingAfterSuccess || _exiting || _holdController.isAnimating) {
        _holdController.stop();
        _exitController.stop();
        _holdingAfterSuccess = false;
        _exiting = false;
        _pendingExitAfterRelease = false;
      }
      return;
    }

    // 成功載入完成：延遲 1 秒後再平滑消失
    if (oldWidget.isLoading && !widget.isLoading && !widget.hasError) {
      _holdingAfterSuccess = true;
      _exiting = false;
      _pendingExitAfterRelease = false;
      _exitController.value = 1.0;
      _holdController.forward(from: 0.0);
    }
  }

  void _onHoldStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    if (_userInteracting) {
      _pendingExitAfterRelease = true;
    } else {
      _beginExit();
    }
  }

  void _beginExit() {
    if (!mounted || !_holdingAfterSuccess || _exiting) return;
    setState(() {
      _exiting = true;
      _pendingExitAfterRelease = false;
    });
    _exitController.reverse(from: 1.0);
  }

  void _onExitStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && mounted) {
      setState(() {
        _holdingAfterSuccess = false;
        _exiting = false;
        _pendingExitAfterRelease = false;
      });
    }
  }

  void _handleInteractionChanged(bool interacting) {
    _userInteracting = interacting;
    if (!interacting && _pendingExitAfterRelease) {
      _beginExit();
    }
  }

  @override
  void dispose() {
    _holdController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showOverlay = widget.isLoading || _holdingAfterSuccess || _exiting;
    if (!showOverlay) {
      return widget.child;
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        AnimatedBuilder(
          animation: _exitController,
          child: ExpressiveLoadingView(
            message: widget.message ?? _cachedMessage,
            onInteractionChanged: _handleInteractionChanged,
          ),
          builder: (context, loadingWindow) {
            final t = Curves.easeOutCubic.transform(
              _exitController.value.clamp(0.0, 1.0),
            );
            final scale = 0.88 + 0.12 * t;
            return Opacity(
              opacity: t,
              child: Transform.scale(
                scale: scale,
                child: loadingWindow,
              ),
            );
          },
        ),
      ],
    );
  }
}

/// 確保空白／錯誤／少項目頁面依然具備垂直可捲動能力以觸發下拉重新載入。
class ExpressiveScrollablePlaceholder extends StatelessWidget {
  const ExpressiveScrollablePlaceholder({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: child),
        ),
      ],
    );
  }
}

enum _ExpressiveRefreshMode {
  idle,
  drag,
  armed,
  refresh,
  done,
  canceled,
}

/// 下拉重新載入容器，動畫圖示樣式套用與「正在載入」懸浮窗相同的 Material 3 Expressive
/// 多邊形有機形變指示器（並與液態玻璃設定聯動）。
class ExpressiveRefreshIndicator extends StatefulWidget {
  const ExpressiveRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
    this.displacement = 52.0,
    this.triggerOffset = 84.0,
    this.notificationPredicate = defaultScrollNotificationPredicate,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final double displacement;
  final double triggerOffset;
  final ScrollNotificationPredicate notificationPredicate;

  @override
  State<ExpressiveRefreshIndicator> createState() =>
      _ExpressiveRefreshIndicatorState();
}

class _ExpressiveRefreshIndicatorState extends State<ExpressiveRefreshIndicator>
    with TickerProviderStateMixin {
  late final AnimationController _positionController;
  late final AnimationController _scaleController;
  late final Listenable _indicatorAnimations;

  _ExpressiveRefreshMode _mode = _ExpressiveRefreshMode.idle;
  double _dragOffset = 0.0;

  @override
  void initState() {
    super.initState();
    _positionController = AnimationController(
      vsync: this,
      lowerBound: 0.0,
      upperBound: 1.6,
    );
    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1.0,
    );
    _indicatorAnimations = Listenable.merge([
      _positionController,
      _scaleController,
      AppSettings.bottomBarStyleNotifier,
      LiquidGlassShader.readiness,
    ]);
  }

  @override
  void dispose() {
    _positionController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  void _resetToIdle() {
    _positionController.stop();
    _scaleController.stop();
    _dragOffset = 0.0;
    _positionController.value = 0.0;
    _scaleController.value = 1.0;
    if (_mode != _ExpressiveRefreshMode.idle) {
      if (mounted) {
        setState(() {
          _mode = _ExpressiveRefreshMode.idle;
        });
      } else {
        _mode = _ExpressiveRefreshMode.idle;
      }
    }
  }

  bool _isDraggingOrArmed() =>
      _mode == _ExpressiveRefreshMode.drag ||
      _mode == _ExpressiveRefreshMode.armed;

  void _beginDrag() {
    if (!mounted) return;
    _positionController.stop();
    _scaleController.stop();
    setState(() {
      _mode = _ExpressiveRefreshMode.drag;
      _dragOffset = 0.0;
      _scaleController.value = 1.0;
      _positionController.value = 0.0;
    });
  }

  void _applyDragDelta(double delta) {
    if (!_isDraggingOrArmed()) return;
    _dragOffset = (_dragOffset + delta).clamp(0.0, widget.triggerOffset * 1.8);
    final progress = (_dragOffset / widget.triggerOffset).clamp(0.0, 1.5);
    _positionController.value = progress;
    final nextMode = _dragOffset >= widget.triggerOffset
        ? _ExpressiveRefreshMode.armed
        : _ExpressiveRefreshMode.drag;
    if (nextMode != _mode) {
      setState(() {
        _mode = nextMode;
      });
    }
  }

  void _cancelDrag() {
    if (!_isDraggingOrArmed()) return;
    if (_positionController.value <= 0.001) {
      _resetToIdle();
      return;
    }
    setState(() {
      _mode = _ExpressiveRefreshMode.canceled;
    });
    _positionController
        .animateBack(
          0.0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() {
      if (mounted && _mode == _ExpressiveRefreshMode.canceled) {
        _resetToIdle();
      }
    });
  }

  Future<void> _startRefresh() async {
    if (!mounted || _mode == _ExpressiveRefreshMode.refresh) return;
    setState(() {
      _mode = _ExpressiveRefreshMode.refresh;
      _scaleController.value = 1.0;
    });
    _positionController.animateTo(
      1.0,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutBack,
    );

    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        setState(() {
          _mode = _ExpressiveRefreshMode.done;
        });
        _scaleController.reverse(from: 1.0).whenComplete(() {
          if (mounted && _mode == _ExpressiveRefreshMode.done) {
            _resetToIdle();
          }
        });
      }
    }
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical ||
        !widget.notificationPredicate(notification)) {
      return false;
    }

    final metrics = notification.metrics;

    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0.0;
      if (metrics.extentBefore > 0.0 || notification.dragDetails == null) {
        if (_isDraggingOrArmed()) {
          _cancelDrag();
        }
        return false;
      }

      // BouncingScrollPhysics 下拉超過頂端時 pixels < minScrollExtent
      if (metrics.pixels < metrics.minScrollExtent && delta < 0.0) {
        final pastTop = metrics.minScrollExtent - metrics.pixels;
        final effectiveDelta = (-delta) < pastTop ? (-delta) : pastTop;
        if (_mode == _ExpressiveRefreshMode.idle ||
            _mode == _ExpressiveRefreshMode.canceled) {
          _beginDrag();
        }
        _applyDragDelta(effectiveDelta);
      } else if (_isDraggingOrArmed()) {
        if (delta > 0.0 || metrics.pixels < metrics.minScrollExtent) {
          _applyDragDelta(-delta);
        }
      }
      return false;
    }

    if (notification is OverscrollNotification) {
      if ((_mode == _ExpressiveRefreshMode.idle ||
              _mode == _ExpressiveRefreshMode.canceled) &&
          notification.overscroll < 0.0 &&
          metrics.extentBefore == 0.0 &&
          notification.dragDetails != null) {
        _beginDrag();
      }
      if (_isDraggingOrArmed()) {
        if (metrics.extentBefore > 0.0 || notification.dragDetails == null) {
          _cancelDrag();
        } else {
          _applyDragDelta(-notification.overscroll);
        }
      }
      return false;
    }

    if (notification is ScrollEndNotification) {
      if (_mode == _ExpressiveRefreshMode.armed) {
        _startRefresh();
      } else if (_mode == _ExpressiveRefreshMode.drag) {
        _cancelDrag();
      }
      return false;
    }

    return false;
  }

  Widget _buildRefreshPill(
    BuildContext context, {
    required bool useGlass,
    required double positionProgress,
    required double exitScale,
  }) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final armedScale = _mode == _ExpressiveRefreshMode.armed ? 1.08 : 1.0;
    final dragScale = (0.55 + 0.45 * positionProgress.clamp(0.0, 1.0)) *
        armedScale *
        exitScale;
    final opacity =
        (positionProgress.clamp(0.0, 0.35) / 0.35) * exitScale.clamp(0.0, 1.0);

    const pillSize = 48.0;
    const radius = BorderRadius.all(Radius.circular(24.0));

    final indicatorChild = const Center(
      child: ExpressiveLoadingIndicator(size: 30.0),
    );

    final pill = SizedBox(
      width: pillSize,
      height: pillSize,
      child: useGlass
          ? CustomPaint(
              foregroundPainter: const LiquidGlassShadowPainter(
                borderRadius: radius,
                elevation: 18.0,
                offset: Offset(0, 4),
                color: Color(0x22000000),
                alpha: 1.0,
              ),
              child: LiquidGlass(
                borderRadius: 24.0,
                blurSigma: 10.0,
                refractionHeight: 16.0,
                refractionAmount: 18.0,
                saturation: 1.5,
                highlight: 1.0,
                tint: isLight
                    ? const Color(0xFFFAFAFA).withValues(alpha: 0.62)
                    : const Color(0xFF141418).withValues(alpha: 0.64),
                child: indicatorChild,
              ),
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHigh,
                borderRadius: radius,
                border: Border.all(
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.45,
                  ),
                  width: 0.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isLight ? 0.14 : 0.3),
                    blurRadius: 16.0,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: indicatorChild,
            ),
    );

    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.scale(
        scale: dragScale,
        child: pill,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_mode != _ExpressiveRefreshMode.idle)
            AnimatedBuilder(
              animation: _indicatorAnimations,
              builder: (context, _) {
                final pos = _positionController.value;
                final exitScale = Curves.easeOutCubic.transform(
                  _scaleController.value.clamp(0.0, 1.0),
                );
                final topOffset = ui.lerpDouble(
                  -28.0,
                  widget.displacement,
                  pos.clamp(0.0, 1.35),
                )!;
                return Positioned(
                  top: topOffset,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: _buildRefreshPill(
                        context,
                        useGlass: AppSettings.isLiquidGlassEnabled,
                        positionProgress: pos,
                        exitScale: exitScale,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
