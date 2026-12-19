import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 液態玻璃全套 Shader 載入與能力檢測（移植自 Kyant0/AndroidLiquidGlass）。
///
/// 在支援 [ui.ImageFilter.isShaderFilterSupported]（Impeller）的平台上啟用
/// SDF 圓角折射與色散濾鏡；高光與互動高亮 Shader 則於所有非 Web 平台載入。
class LiquidGlassShader {
  LiquidGlassShader._();

  static const String assetKey = 'shaders/liquid_glass.frag';
  static const String highlightAssetKey = 'shaders/liquid_glass_highlight.frag';
  static const String interactiveHighlightAssetKey =
      'shaders/liquid_glass_interactive_highlight.frag';

  static ui.FragmentProgram? _program;
  static ui.FragmentProgram? _highlightProgram;
  static ui.FragmentProgram? _interactiveHighlightProgram;
  static Future<ui.FragmentProgram?>? _loading;
  static bool _failed = false;
  static final ValueNotifier<int> _readiness = ValueNotifier<int>(0);

  /// Shader 載入完成的通知器，供已掛載的 RenderObject 在載入完成後自動重繪。
  static ValueListenable<int> get readiness => _readiness;

  /// 目前裝置的渲染引擎是否支援 Shader 背景濾鏡（需要 Impeller）。
  static bool get isSupported =>
      !kIsWeb && !_failed && ui.ImageFilter.isShaderFilterSupported;

  /// 已載入的背景折射 Shader；未載入或不支援時為 null。
  static ui.FragmentProgram? get program => _program;

  /// 已載入的邊緣高光 Shader；未載入時為 null。
  static ui.FragmentProgram? get highlightProgram => _highlightProgram;

  /// 已載入的互動按壓徑向高亮 Shader；未載入時為 null。
  static ui.FragmentProgram? get interactiveHighlightProgram =>
      _interactiveHighlightProgram;

  /// 預先載入液態玻璃所需的片元著色器（可於 `main()` 呼叫）。
  static Future<ui.FragmentProgram?> load() {
    if (kIsWeb) return Future<ui.FragmentProgram?>.value(null);
    return _loading ??= _loadAll();
  }

  static Future<ui.FragmentProgram?> _loadAll() async {
    await Future.wait<void>([
      _loadHighlight(),
      _loadInteractiveHighlight(),
      _loadLens(),
    ]);
    return _program;
  }

  static Future<void> _loadLens() async {
    if (!ui.ImageFilter.isShaderFilterSupported) return;
    try {
      _program = await ui.FragmentProgram.fromAsset(assetKey);
      _readiness.value++;
    } catch (_) {
      _failed = true;
    }
  }

  static Future<void> _loadHighlight() async {
    try {
      _highlightProgram = await ui.FragmentProgram.fromAsset(highlightAssetKey);
      _readiness.value++;
    } catch (_) {
      // 測試或受限環境無法載入時自動改用漸層描邊降級
    }
  }

  static Future<void> _loadInteractiveHighlight() async {
    try {
      _interactiveHighlightProgram = await ui.FragmentProgram.fromAsset(
        interactiveHighlightAssetKey,
      );
      _readiness.value++;
    } catch (_) {
      // 測試或受限環境無法載入時自動改用漸層降級
    }
  }
}

/// 液態玻璃高光渲染模式，對應 `HighlightStyle`。
enum LiquidGlassHighlightKind {
  /// 預設 45 度雙向高光描邊（`BlendMode.plus`）。
  defaultStyle,

  /// 環境方向光高光（左上主光＋右下微弱反光）。
  ambient,

  /// 純色統一高光描邊。
  plain,
}

/// 液態玻璃邊緣高光樣式設定。
class LiquidGlassHighlightStyle {
  const LiquidGlassHighlightStyle.defaultStyle({
    this.color = const Color(0x80FFFFFF),
    this.blendMode = ui.BlendMode.plus,
    this.angle = math.pi / 4,
    this.falloff = 1.0,
  }) : kind = LiquidGlassHighlightKind.defaultStyle;

  const LiquidGlassHighlightStyle.ambient({
    this.color = const Color(0x61FFFFFF),
    this.blendMode = ui.BlendMode.srcOver,
    this.angle = math.pi / 4,
    this.falloff = 1.0,
  }) : kind = LiquidGlassHighlightKind.ambient;

  const LiquidGlassHighlightStyle.plain({
    this.color = const Color(0x61FFFFFF),
    this.blendMode = ui.BlendMode.plus,
  })  : kind = LiquidGlassHighlightKind.plain,
        angle = math.pi / 4,
        falloff = 1.0;

  final LiquidGlassHighlightKind kind;
  final Color color;
  final ui.BlendMode blendMode;
  final double angle;
  final double falloff;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LiquidGlassHighlightStyle &&
        other.kind == kind &&
        other.color == color &&
        other.blendMode == blendMode &&
        other.angle == angle &&
        other.falloff == falloff;
  }

  @override
  int get hashCode => Object.hash(kind, color, blendMode, angle, falloff);
}

/// 液態玻璃高光參數（寬度、模糊半徑、透明度與樣式），對應 `Highlight`。
class LiquidGlassHighlight {
  const LiquidGlassHighlight({
    this.width = 0.5,
    double? blurRadius,
    this.alpha = 1.0,
    this.style = const LiquidGlassHighlightStyle.defaultStyle(),
  }) : blurRadius = blurRadius ?? width * 0.5;

  static const LiquidGlassHighlight defaultHighlight = LiquidGlassHighlight();

  final double width;
  final double blurRadius;
  final double alpha;
  final LiquidGlassHighlightStyle style;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LiquidGlassHighlight &&
        other.width == width &&
        other.blurRadius == blurRadius &&
        other.alpha == alpha &&
        other.style == style;
  }

  @override
  int get hashCode => Object.hash(width, blurRadius, alpha, style);
}

/// 圓角外陰影繪製器（挖空內部區域以避免透過半透明玻璃顯影）。
class LiquidGlassShadowPainter extends CustomPainter {
  const LiquidGlassShadowPainter({
    required this.borderRadius,
    this.elevation = 24.0,
    this.spread = 0.0,
    this.offset = const Offset(0, 4),
    this.color = const Color(0x1A000000),
    this.alpha = 1.0,
    this.excludeRRect,
  });

  final BorderRadius borderRadius;
  final double elevation;
  final double spread;
  final Offset offset;
  final Color color;
  final double alpha;
  final RRect? excludeRRect;

  @override
  void paint(Canvas canvas, Size size) {
    final effAlpha = (color.a * alpha).clamp(0.0, 1.0);
    if (effAlpha <= 0 || elevation <= 0 || size.isEmpty) return;

    final rrect = _clampRRect(Offset.zero & size, borderRadius);
    final shadowRRect = rrect.inflate(spread).shift(offset);
    final outerBounds =
        (Offset.zero & size).inflate(elevation * 2 + spread + 16);

    Path clipPath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(outerBounds)
      ..addRRect(rrect);
    if (excludeRRect != null) {
      clipPath = Path.combine(
        PathOperation.difference,
        clipPath,
        Path()..addRRect(excludeRRect!),
      );
    }

    canvas.save();
    canvas.clipPath(clipPath);
    canvas.drawRRect(
      shadowRRect,
      Paint()
        ..color = color.withValues(alpha: effAlpha)
        ..maskFilter = ui.MaskFilter.blur(
          ui.BlurStyle.normal,
          elevation * 0.57735,
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(LiquidGlassShadowPainter old) =>
      old.borderRadius != borderRadius ||
      old.elevation != elevation ||
      old.spread != spread ||
      old.offset != offset ||
      old.color != color ||
      old.alpha != alpha ||
      old.excludeRRect != excludeRRect;
}

/// 圓角內陰影繪製器（對應 `InnerShadowModifier`，以 `BlendMode.clear` + `TileMode.decal` 描繪頂部月牙陰影）。
class LiquidGlassInnerShadowPainter extends CustomPainter {
  const LiquidGlassInnerShadowPainter({
    required this.borderRadius,
    required this.blur,
    this.spread = 0.0,
    this.offset,
    this.color = const Color(0x26000000),
    this.alpha = 1.0,
  });

  final BorderRadius borderRadius;
  final double blur;
  final double spread;
  final Offset? offset;
  final Color color;
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    final effAlpha = (color.a * alpha).clamp(0.0, 1.0);
    if (effAlpha <= 0 || size.isEmpty) return;

    final resolvedOffset =
        offset ?? (blur > 0 ? Offset(0, blur) : Offset.zero);
    if (blur <= 0 && spread <= 0 && resolvedOffset == Offset.zero) return;

    final bounds = Offset.zero & size;
    final rrect = _clampRRect(bounds, borderRadius);
    final useOuterFill = resolvedOffset == Offset.zero && spread == 0;

    canvas.save();
    canvas.clipRRect(rrect);
    canvas.saveLayer(
      useOuterFill ? bounds.inflate(blur * 2) : bounds,
      Paint()
        ..imageFilter = blur > 0
            ? ui.ImageFilter.blur(
                sigmaX: blur,
                sigmaY: blur,
                tileMode: ui.TileMode.decal,
              )
            : null,
    );
    if (useOuterFill) {
      canvas.drawRect(
        bounds.inflate(blur * 2),
        Paint()..color = color.withValues(alpha: effAlpha),
      );
    } else {
      canvas.drawRRect(
        rrect,
        Paint()..color = color.withValues(alpha: effAlpha),
      );
    }
    canvas.drawRRect(
      rrect.deflate(spread).shift(resolvedOffset),
      Paint()..blendMode = ui.BlendMode.clear,
    );
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(LiquidGlassInnerShadowPainter old) =>
      old.borderRadius != borderRadius ||
      old.blur != blur ||
      old.spread != spread ||
      old.offset != offset ||
      old.color != color ||
      old.alpha != alpha;
}

RRect _clampRRect(Rect rect, BorderRadius borderRadius) {
  final maxR = rect.shortestSide * 0.5;
  return RRect.fromRectAndCorners(
    rect,
    topLeft: Radius.circular(borderRadius.topLeft.x.clamp(0.0, maxR)),
    topRight: Radius.circular(borderRadius.topRight.x.clamp(0.0, maxR)),
    bottomRight: Radius.circular(borderRadius.bottomRight.x.clamp(0.0, maxR)),
    bottomLeft: Radius.circular(borderRadius.bottomLeft.x.clamp(0.0, maxR)),
  );
}

/// 計算 `colorControls` / `vibrancy()` 的 4x5 RGBA 色彩矩陣。
List<double> vibrancyColorControlsMatrix({
  double saturation = 1.5,
  double brightness = 0.0,
  double contrast = 1.0,
}) {
  final invSat = 1.0 - saturation;
  final r = 0.213 * invSat * contrast;
  final g = 0.715 * invSat * contrast;
  final b = 0.072 * invSat * contrast;
  final sc = saturation * contrast;
  final translate = (0.5 * (1.0 - contrast) + brightness) * 255.0;
  return <double>[
    r + sc, g, b, 0, translate,
    r, g + sc, b, 0, translate,
    r, g, b + sc, 0, translate,
    0, 0, 0, 1, 0,
  ];
}

/// 設定 `shaders/liquid_glass.frag` 的透鏡折射與 subpass 原點 uniforms。
void configureLiquidGlassLensShader({
  required ui.FragmentShader shader,
  required Rect globalRect,
  required RRect localRRect,
  required double scale,
  required double devicePixelRatio,
  required double refractionHeight,
  required double refractionAmount,
  bool depthEffect = false,
  bool chromaticAberration = false,
  double chromaticAberrationIntensity = 1.0,
  double saturation = 1.0,
  double brightness = 0.0,
  double contrast = 1.0,
  required bool hasImmediateBlurSubpass,
  Rect? enclosingSubpassGlobalRect,
}) {
  final dpr = devicePixelRatio > 0 ? devicePixelRatio : 1.0;
  final hasLens = refractionHeight > 0 && refractionAmount > 0;

  shader
    ..setFloat(2, globalRect.left * dpr)
    ..setFloat(3, globalRect.top * dpr)
    ..setFloat(4, globalRect.width * dpr)
    ..setFloat(5, globalRect.height * dpr)
    ..setFloat(6, localRRect.tlRadiusX * scale * dpr)
    ..setFloat(7, localRRect.trRadiusX * scale * dpr)
    ..setFloat(8, localRRect.brRadiusX * scale * dpr)
    ..setFloat(9, localRRect.blRadiusX * scale * dpr)
    ..setFloat(10, (hasLens ? refractionHeight : 0.0) * scale * dpr)
    ..setFloat(11, (hasLens ? refractionAmount : 0.0) * scale * dpr)
    ..setFloat(12, depthEffect ? 1.0 : 0.0)
    ..setFloat(13, chromaticAberration ? chromaticAberrationIntensity : 0.0)
    ..setFloat(14, saturation)
    ..setFloat(15, brightness)
    ..setFloat(16, contrast)
    ..setFloat(17, dpr);

  if (hasImmediateBlurSubpass || enclosingSubpassGlobalRect != null) {
    final view = ui.PlatformDispatcher.instance.views.firstOrNull;
    Rect? windowLogicalRect;
    if (view != null && !view.physicalSize.isEmpty) {
      windowLogicalRect = Offset.zero & (view.physicalSize / dpr);
    }

    Rect parentRect = enclosingSubpassGlobalRect ?? globalRect;
    if (windowLogicalRect != null && !windowLogicalRect.isEmpty) {
      parentRect = parentRect.intersect(windowLogicalRect);
    }
    final Rect subpassRect = hasImmediateBlurSubpass
        ? parentRect.intersect(globalRect)
        : parentRect;

    if (subpassRect.width > 0 && subpassRect.height > 0) {
      final explicitOriginPx = (globalRect.topLeft - subpassRect.topLeft) * dpr;
      shader
        ..setFloat(18, explicitOriginPx.dx)
        ..setFloat(19, explicitOriginPx.dy)
        ..setFloat(20, 1.0);
      return;
    }
  }

  shader
    ..setFloat(18, 0.0)
    ..setFloat(19, 0.0)
    ..setFloat(20, 0.0);
}

/// 依 upstream `HighlightModifier.kt` 規格，於獨立離屏圖層繪製圓角玻璃高光描邊，
/// 避免 `Paint.shader` 與 `MaskFilter.blur` / `BlendMode.plus` 衝突並確保座標系歸零。
void paintLiquidGlassHighlight({
  required Canvas canvas,
  required Offset offset,
  required RRect targetRRect,
  required LiquidGlassHighlight highlight,
  required double devicePixelRatio,
  ui.FragmentShader? shader,
  RRect? cutoutRRect,
}) {
  final style = highlight.style;
  final effectiveAlpha = (style.color.a * highlight.alpha).clamp(0.0, 1.0);
  if (effectiveAlpha <= 0 ||
      highlight.width <= 0 ||
      targetRRect.width <= 0 ||
      targetRRect.height <= 0) {
    return;
  }

  final effectiveColor = style.color.withValues(alpha: effectiveAlpha);
  final zeroRRect =
      targetRRect.shift(Offset(-targetRRect.left, -targetRRect.top));
  final targetSize = Size(zeroRRect.width, zeroRRect.height);
  final localBounds = Offset.zero & targetSize;

  final dpr = devicePixelRatio > 0 ? devicePixelRatio : 1.0;
  final clampedWidth = math.min(highlight.width, targetSize.shortestSide * 0.5);
  final widthPx = math.max(1.0, (clampedWidth * dpr).ceilToDouble());
  final strokeWidth = (widthPx / dpr) * 2.0;

  final strokePaint = Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = strokeWidth;

  if (style.kind == LiquidGlassHighlightKind.plain) {
    strokePaint.color = effectiveColor;
  } else if (shader != null) {
    shader
      ..setFloat(0, targetSize.width)
      ..setFloat(1, targetSize.height)
      ..setFloat(2, zeroRRect.tlRadiusX)
      ..setFloat(3, zeroRRect.trRadiusX)
      ..setFloat(4, zeroRRect.brRadiusX)
      ..setFloat(5, zeroRRect.blRadiusX)
      ..setFloat(6, effectiveColor.r)
      ..setFloat(7, effectiveColor.g)
      ..setFloat(8, effectiveColor.b)
      ..setFloat(9, effectiveColor.a)
      ..setFloat(10, style.angle)
      ..setFloat(11, style.falloff)
      ..setFloat(
        12,
        style.kind == LiquidGlassHighlightKind.ambient ? 1.0 : 0.0,
      );
    strokePaint.shader = shader;
  } else {
    strokePaint.shader = _buildFallbackHighlightGradient(
      targetSize: targetSize,
      style: style,
      color: effectiveColor,
    );
  }

  final layerPaint = Paint()..blendMode = style.blendMode;
  if (highlight.blurRadius > 0) {
    final blurSigma = highlight.blurRadius * 0.57735;
    layerPaint.imageFilter = ui.ImageFilter.blur(
      sigmaX: blurSigma,
      sigmaY: blurSigma,
    );
  }

  canvas.save();
  canvas.translate(
    offset.dx + targetRRect.left,
    offset.dy + targetRRect.top,
  );
  if (cutoutRRect != null) {
    final zeroCutout =
        cutoutRRect.shift(Offset(-targetRRect.left, -targetRRect.top));
    canvas.clipPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRRect(zeroRRect),
        Path()..addRRect(zeroCutout),
      ),
    );
  } else {
    canvas.clipRRect(zeroRRect);
  }
  canvas.saveLayer(
    localBounds.inflate(highlight.blurRadius * 2.0 + 2.0),
    layerPaint,
  );
  canvas.drawRRect(zeroRRect, strokePaint);
  canvas.restore();
  canvas.restore();
}

/// 依 upstream `InteractiveHighlight.kt` 規格，於圓角範圍內繪製按壓微亮底層與徑向高光，
/// 嚴格裁切並繪製於 [targetRRect] 內，避免在 Impeller 子通道矩形角落溢出產生白邊。
void paintLiquidGlassInteractiveHighlight({
  required Canvas canvas,
  required Size size,
  required RRect targetRRect,
  required double progress,
  required Offset position,
  ui.FragmentShader? shader,
}) {
  if (progress <= 0.001 || size.isEmpty) return;

  canvas
    ..save()
    ..clipRRect(targetRRect);

  // 1. 全面板微亮底層（0.08 * progress）
  canvas.drawRRect(
    targetRRect,
    Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.08 * progress)
      ..blendMode = ui.BlendMode.plus,
  );

  // 2. 按壓／拖曳位置徑向平滑高亮（0.15 * progress, radius = 1.5 * shortestSide）
  final radius = size.shortestSide * 1.5;
  final glowPaint = Paint()..blendMode = ui.BlendMode.plus;
  if (shader != null) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, position.dx)
      ..setFloat(3, position.dy)
      ..setFloat(4, radius)
      ..setFloat(5, 1.0)
      ..setFloat(6, 1.0)
      ..setFloat(7, 1.0)
      ..setFloat(8, (0.15 * progress).clamp(0.0, 1.0));
    glowPaint.shader = shader;
  } else {
    glowPaint.shader = RadialGradient(
      colors: <Color>[
        const Color(0xFFFFFFFF)
            .withValues(alpha: (0.15 * progress).clamp(0.0, 1.0)),
        const Color(0x00FFFFFF),
      ],
      stops: const <double>[0.5, 1.0],
    ).createShader(Rect.fromCircle(center: position, radius: radius));
  }
  canvas.drawRRect(targetRRect, glowPaint);
  canvas.restore();
}

/// 圓角互動按壓徑向高亮繪製器（對應 `InteractiveHighlight`）。
class LiquidGlassInteractiveHighlightPainter extends CustomPainter {
  const LiquidGlassInteractiveHighlightPainter({
    required this.borderRadius,
    required this.progress,
    required this.position,
    this.shader,
  });

  final BorderRadius borderRadius;
  final double progress;
  final Offset position;
  final ui.FragmentShader? shader;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.001 || size.isEmpty) return;
    final targetRRect = _clampRRect(Offset.zero & size, borderRadius);
    paintLiquidGlassInteractiveHighlight(
      canvas: canvas,
      size: size,
      targetRRect: targetRRect,
      progress: progress,
      position: position,
      shader: shader,
    );
  }

  @override
  bool shouldRepaint(LiquidGlassInteractiveHighlightPainter old) =>
      old.borderRadius != borderRadius ||
      old.progress != progress ||
      old.position != position ||
      old.shader != shader;
}

ui.Gradient _buildFallbackHighlightGradient({
  required Size targetSize,
  required LiquidGlassHighlightStyle style,
  required Color color,
}) {
  final center = Offset(targetSize.width * 0.5, targetSize.height * 0.5);
  final extent = targetSize.longestSide * 0.5;
  final dir = Offset(math.cos(style.angle), math.sin(style.angle)) * extent;
  final start = center - dir;
  final end = center + dir;
  if (style.kind == LiquidGlassHighlightKind.ambient) {
    return ui.Gradient.linear(
      start,
      end,
      <Color>[
        color,
        color.withValues(alpha: 0.0),
        const Color(0xFF000000)
            .withValues(alpha: (color.a * 0.5).clamp(0.0, 1.0)),
      ],
      const <double>[0.0, 0.5, 1.0],
    );
  }
  return ui.Gradient.linear(
    start,
    end,
    <Color>[
      color,
      color.withValues(alpha: color.a * 0.15),
      color,
    ],
    const <double>[0.0, 0.5, 1.0],
  );
}

/// 套用 AndroidLiquidGlass 圓角玻璃效果的容器：
/// `colorControls -> blur -> lens (SDF refraction + dispersion) -> tint -> child -> Highlight`。
class LiquidGlass extends SingleChildRenderObjectWidget {
  const LiquidGlass({
    super.key,
    super.child,
    this.borderRadius = 0,
    this.customBorderRadius,
    this.blurSigma = 4.5,
    this.refractionHeight = 24,
    this.refractionAmount = 24,
    this.depthEffect = false,
    this.chromaticAberration = false,
    this.chromaticAberrationIntensity = 1.0,
    this.saturation = 1.5,
    this.brightness = 0.0,
    this.contrast = 1.0,
    this.highlight = 1,
    this.highlightStyle,
    this.highlightCutoutRRect,
    this.tint = const Color(0x00000000),
    this.backdropKey,
    this.enclosingSubpassGlobalRect,
  });

  final double borderRadius;
  final BorderRadiusGeometry? customBorderRadius;
  final double blurSigma;
  final double refractionHeight;
  final double refractionAmount;
  final bool depthEffect;
  final bool chromaticAberration;
  final double chromaticAberrationIntensity;
  final double saturation;
  final double brightness;
  final double contrast;
  final double highlight;
  final LiquidGlassHighlight? highlightStyle;
  final RRect? highlightCutoutRRect;
  final Color tint;
  final BackdropKey? backdropKey;
  final Rect? enclosingSubpassGlobalRect;

  BorderRadius _resolveBorderRadius(BuildContext context) {
    final custom = customBorderRadius;
    if (custom != null) {
      return custom.resolve(Directionality.maybeOf(context) ?? TextDirection.ltr);
    }
    return BorderRadius.circular(borderRadius);
  }

  double _resolveDevicePixelRatio(BuildContext context) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ??
        View.maybeOf(context)?.devicePixelRatio;
    if (dpr != null && dpr > 0) return dpr;
    final viewDpr = ui.PlatformDispatcher.instance.views.firstOrNull?.devicePixelRatio;
    return (viewDpr != null && viewDpr > 0) ? viewDpr : 1.0;
  }

  @override
  RenderLiquidGlass createRenderObject(BuildContext context) {
    return RenderLiquidGlass(
      borderRadius: _resolveBorderRadius(context),
      blurSigma: blurSigma,
      refractionHeight: refractionHeight,
      refractionAmount: refractionAmount,
      depthEffect: depthEffect,
      chromaticAberration: chromaticAberration,
      chromaticAberrationIntensity: chromaticAberrationIntensity,
      saturation: saturation,
      brightness: brightness,
      contrast: contrast,
      highlight: highlight,
      highlightStyle: highlightStyle,
      highlightCutoutRRect: highlightCutoutRRect,
      tint: tint,
      devicePixelRatio: _resolveDevicePixelRatio(context),
      backdropKey: backdropKey,
      enclosingSubpassGlobalRect: enclosingSubpassGlobalRect,
    );
  }

  @override
  void updateRenderObject(BuildContext context, RenderLiquidGlass renderObject) {
    renderObject
      ..borderRadius = _resolveBorderRadius(context)
      ..blurSigma = blurSigma
      ..refractionHeight = refractionHeight
      ..refractionAmount = refractionAmount
      ..depthEffect = depthEffect
      ..chromaticAberration = chromaticAberration
      ..chromaticAberrationIntensity = chromaticAberrationIntensity
      ..saturation = saturation
      ..brightness = brightness
      ..contrast = contrast
      ..highlight = highlight
      ..highlightStyle = highlightStyle
      ..highlightCutoutRRect = highlightCutoutRRect
      ..tint = tint
      ..devicePixelRatio = _resolveDevicePixelRatio(context)
      ..backdropKey = backdropKey
      ..enclosingSubpassGlobalRect = enclosingSubpassGlobalRect;
  }
}

class RenderLiquidGlass extends RenderProxyBox {
  RenderLiquidGlass({
    required BorderRadius borderRadius,
    required double blurSigma,
    required double refractionHeight,
    required double refractionAmount,
    required bool depthEffect,
    required bool chromaticAberration,
    double chromaticAberrationIntensity = 1.0,
    required double saturation,
    required double brightness,
    required double contrast,
    required double highlight,
    required LiquidGlassHighlight? highlightStyle,
    RRect? highlightCutoutRRect,
    required Color tint,
    required double devicePixelRatio,
    BackdropKey? backdropKey,
    Rect? enclosingSubpassGlobalRect,
  }) : this._raw(
          borderRadius,
          blurSigma,
          refractionHeight,
          refractionAmount,
          depthEffect,
          chromaticAberration,
          chromaticAberrationIntensity,
          saturation,
          brightness,
          contrast,
          highlight,
          highlightStyle,
          highlightCutoutRRect,
          tint,
          devicePixelRatio > 0 ? devicePixelRatio : 1.0,
          backdropKey,
          enclosingSubpassGlobalRect,
        );

  RenderLiquidGlass._raw(
    this._borderRadius,
    this._blurSigma,
    this._refractionHeight,
    this._refractionAmount,
    this._depthEffect,
    this._chromaticAberration,
    this._chromaticAberrationIntensity,
    this._saturation,
    this._brightness,
    this._contrast,
    this._highlight,
    this._highlightStyle,
    this._highlightCutoutRRect,
    this._tint,
    this._devicePixelRatio,
    this._backdropKey,
    this._enclosingSubpassGlobalRect,
  );

  BorderRadius _borderRadius;
  BorderRadius get borderRadius => _borderRadius;
  set borderRadius(BorderRadius v) {
    if (_borderRadius == v) return;
    _borderRadius = v;
    markNeedsPaint();
  }

  double _blurSigma;
  double get blurSigma => _blurSigma;
  set blurSigma(double v) {
    if (_blurSigma == v) return;
    final prev = _hasBackdropEffect;
    _blurSigma = v;
    _markBackdropChanged(prev);
  }

  double _refractionHeight;
  double get refractionHeight => _refractionHeight;
  set refractionHeight(double v) {
    if (_refractionHeight == v) return;
    final prev = _hasBackdropEffect;
    _refractionHeight = v;
    _markBackdropChanged(prev);
  }

  double _refractionAmount;
  double get refractionAmount => _refractionAmount;
  set refractionAmount(double v) {
    if (_refractionAmount == v) return;
    final prev = _hasBackdropEffect;
    _refractionAmount = v;
    _markBackdropChanged(prev);
  }

  bool _depthEffect;
  bool get depthEffect => _depthEffect;
  set depthEffect(bool v) {
    if (_depthEffect == v) return;
    _depthEffect = v;
    markNeedsPaint();
  }

  bool _chromaticAberration;
  bool get chromaticAberration => _chromaticAberration;
  set chromaticAberration(bool v) {
    if (_chromaticAberration == v) return;
    _chromaticAberration = v;
    markNeedsPaint();
  }

  double _chromaticAberrationIntensity;
  double get chromaticAberrationIntensity => _chromaticAberrationIntensity;
  set chromaticAberrationIntensity(double v) {
    if (_chromaticAberrationIntensity == v) return;
    _chromaticAberrationIntensity = v;
    markNeedsPaint();
  }

  double _saturation;
  double get saturation => _saturation;
  set saturation(double v) {
    if (_saturation == v) return;
    final prev = _hasBackdropEffect;
    _saturation = v;
    _markBackdropChanged(prev);
  }

  double _brightness;
  double get brightness => _brightness;
  set brightness(double v) {
    if (_brightness == v) return;
    final prev = _hasBackdropEffect;
    _brightness = v;
    _markBackdropChanged(prev);
  }

  double _contrast;
  double get contrast => _contrast;
  set contrast(double v) {
    if (_contrast == v) return;
    final prev = _hasBackdropEffect;
    _contrast = v;
    _markBackdropChanged(prev);
  }

  double _highlight;
  double get highlight => _highlight;
  set highlight(double v) {
    if (_highlight == v) return;
    _highlight = v;
    markNeedsPaint();
  }

  LiquidGlassHighlight? _highlightStyle;
  LiquidGlassHighlight? get highlightStyle => _highlightStyle;
  set highlightStyle(LiquidGlassHighlight? v) {
    if (_highlightStyle == v) return;
    _highlightStyle = v;
    markNeedsPaint();
  }

  RRect? _highlightCutoutRRect;
  RRect? get highlightCutoutRRect => _highlightCutoutRRect;
  set highlightCutoutRRect(RRect? v) {
    if (_highlightCutoutRRect == v) return;
    _highlightCutoutRRect = v;
    markNeedsPaint();
  }

  Color _tint;
  Color get tint => _tint;
  set tint(Color v) {
    if (_tint == v) return;
    _tint = v;
    markNeedsPaint();
  }

  double _devicePixelRatio;
  double get devicePixelRatio => _devicePixelRatio;
  set devicePixelRatio(double v) {
    final safe = v > 0 ? v : 1.0;
    if (_devicePixelRatio == safe) return;
    _devicePixelRatio = safe;
    markNeedsPaint();
  }

  BackdropKey? _backdropKey;
  BackdropKey? get backdropKey => _backdropKey;
  set backdropKey(BackdropKey? v) {
    if (_backdropKey == v) return;
    _backdropKey = v;
    markNeedsPaint();
  }

  Rect? _enclosingSubpassGlobalRect;
  Rect? get enclosingSubpassGlobalRect => _enclosingSubpassGlobalRect;
  set enclosingSubpassGlobalRect(Rect? v) {
    if (_enclosingSubpassGlobalRect == v) return;
    _enclosingSubpassGlobalRect = v;
    markNeedsPaint();
  }

  final LayerHandle<ClipRRectLayer> _clipLayer = LayerHandle<ClipRRectLayer>();
  final LayerHandle<BackdropFilterLayer> _blurBackdropLayer =
      LayerHandle<BackdropFilterLayer>();
  final LayerHandle<BackdropFilterLayer> _lensBackdropLayer =
      LayerHandle<BackdropFilterLayer>();

  ui.FragmentProgram? _lensShaderProgram;
  ui.FragmentShader? _lensShader;
  ui.FragmentProgram? _highlightShaderProgram;
  ui.FragmentShader? _highlightShader;

  @override
  bool get alwaysNeedsCompositing => _hasBackdropEffect;

  bool get _hasColorControls =>
      _saturation != 1.0 || _brightness != 0.0 || _contrast != 1.0;

  bool get _hasLensEffect => _refractionHeight > 0 && _refractionAmount > 0;

  bool get _hasBackdropEffect =>
      _blurSigma > 0 || _hasColorControls || _hasLensEffect;

  void _onShadersReady() {
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    LiquidGlassShader.readiness.addListener(_onShadersReady);
  }

  @override
  void detach() {
    LiquidGlassShader.readiness.removeListener(_onShadersReady);
    super.detach();
  }

  void _markBackdropChanged(bool prevHasBackdrop) {
    if (prevHasBackdrop != _hasBackdropEffect) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  LiquidGlassHighlight? get _effectiveHighlight {
    final config = _highlightStyle;
    if (config != null) {
      final a = (config.alpha * _highlight).clamp(0.0, 1.0);
      if (a <= 0 || config.width <= 0) return null;
      return LiquidGlassHighlight(
        width: config.width,
        blurRadius: config.blurRadius,
        alpha: a,
        style: config.style,
      );
    }
    final a = _highlight.clamp(0.0, 1.0);
    if (a <= 0) return null;
    return LiquidGlassHighlight(alpha: a);
  }

  void _disposeLensShader() {
    _lensShader?.dispose();
    _lensShader = null;
    _lensShaderProgram = null;
  }

  void _disposeHighlightShader() {
    _highlightShader?.dispose();
    _highlightShader = null;
    _highlightShaderProgram = null;
  }

  @override
  void dispose() {
    _disposeLensShader();
    _disposeHighlightShader();
    _clipLayer.layer = null;
    _blurBackdropLayer.layer = null;
    _lensBackdropLayer.layer = null;
    super.dispose();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<BorderRadius>('borderRadius', _borderRadius))
      ..add(DoubleProperty('blurSigma', _blurSigma))
      ..add(DoubleProperty('refractionHeight', _refractionHeight))
      ..add(DoubleProperty('refractionAmount', _refractionAmount))
      ..add(FlagProperty('depthEffect', value: _depthEffect, ifTrue: 'depthEffect'))
      ..add(
        FlagProperty(
          'chromaticAberration',
          value: _chromaticAberration,
          ifTrue: 'chromaticAberration',
        ),
      )
      ..add(
        DoubleProperty(
          'chromaticAberrationIntensity',
          _chromaticAberrationIntensity,
        ),
      )
      ..add(DoubleProperty('saturation', _saturation))
      ..add(DoubleProperty('brightness', _brightness))
      ..add(DoubleProperty('contrast', _contrast))
      ..add(DoubleProperty('highlight', _highlight))
      ..add(
        DiagnosticsProperty<LiquidGlassHighlight?>(
          'highlightStyle',
          _highlightStyle,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<RRect?>(
          'highlightCutoutRRect',
          _highlightCutoutRRect,
          defaultValue: null,
        ),
      )
      ..add(ColorProperty('tint', _tint))
      ..add(DoubleProperty('devicePixelRatio', _devicePixelRatio))
      ..add(
        DiagnosticsProperty<BackdropKey?>(
          'backdropKey',
          _backdropKey,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<Rect?>(
          'enclosingSubpassGlobalRect',
          _enclosingSubpassGlobalRect,
          defaultValue: null,
        ),
      );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) {
      _clipLayer.layer = null;
      _blurBackdropLayer.layer = null;
      _lensBackdropLayer.layer = null;
      _disposeLensShader();
      _disposeHighlightShader();
      return;
    }

    final bounds = Offset.zero & size;
    final localRRect = _clampRRect(bounds, _borderRadius);

    _clipLayer.layer = context.pushClipRRect(
      needsCompositing || _hasBackdropEffect,
      offset,
      bounds,
      localRRect,
      (ctx, off) {
        if (!_hasBackdropEffect) {
          _blurBackdropLayer.layer = null;
          _lensBackdropLayer.layer = null;
          _disposeLensShader();
          _paintSurfaceAndChild(ctx, off, localRRect);
          return;
        }

        final lensProgram = LiquidGlassShader.program;
        if (_blurSigma > 0) {
          // 1. 先套用 vibrancy/colorControls 再 blur，避免後續 lens 邊緣或高光被模糊
          final blurFilter = ui.ImageFilter.blur(
            sigmaX: _blurSigma,
            sigmaY: _blurSigma,
            tileMode: ui.TileMode.clamp,
          );
          final ui.ImageFilter firstFilter = _hasColorControls
              ? ui.ImageFilter.compose(
                  outer: blurFilter,
                  inner: ui.ColorFilter.matrix(
                    vibrancyColorControlsMatrix(
                      saturation: _saturation,
                      brightness: _brightness,
                      contrast: _contrast,
                    ),
                  ),
                )
              : blurFilter;
          final blurLayer = _blurBackdropLayer.layer ??= BackdropFilterLayer();
          blurLayer
            ..filter = firstFilter
            ..backdropKey = _backdropKey;

          ctx.pushLayer(blurLayer, (blurCtx, blurOff) {
            if (_hasLensEffect && lensProgram != null) {
              final lensLayer =
                  _lensBackdropLayer.layer ??= BackdropFilterLayer();
              lensLayer
                ..filter = _buildLensImageFilter(
                  lensProgram,
                  localRRect,
                  applyColorControls: false,
                  hasImmediateBlurSubpass: true,
                )
                ..backdropKey = null;
              blurCtx.pushLayer(
                lensLayer,
                (c, o) => _paintSurfaceAndChild(c, o, localRRect),
                blurOff,
              );
            } else {
              _lensBackdropLayer.layer = null;
              _disposeLensShader();
              _paintSurfaceAndChild(blurCtx, blurOff, localRRect);
            }
          }, off);
          return;
        }

        // 無 blur 時單層執行 lens + colorControls
        _blurBackdropLayer.layer = null;
        final ui.ImageFilter singleFilter;
        if (lensProgram != null && (_hasLensEffect || _hasColorControls)) {
          singleFilter = _buildLensImageFilter(
            lensProgram,
            localRRect,
            applyColorControls: true,
            hasImmediateBlurSubpass: false,
          );
        } else if (_hasColorControls) {
          _disposeLensShader();
          singleFilter = ui.ColorFilter.matrix(
            vibrancyColorControlsMatrix(
              saturation: _saturation,
              brightness: _brightness,
              contrast: _contrast,
            ),
          );
        } else {
          _lensBackdropLayer.layer = null;
          _disposeLensShader();
          _paintSurfaceAndChild(ctx, off, localRRect);
          return;
        }

        final lensLayer = _lensBackdropLayer.layer ??= BackdropFilterLayer();
        lensLayer
          ..filter = singleFilter
          ..backdropKey = _backdropKey;
        ctx.pushLayer(
          lensLayer,
          (c, o) => _paintSurfaceAndChild(c, o, localRRect),
          off,
        );
      },
      oldLayer: _clipLayer.layer,
    );
  }

  void _paintSurfaceAndChild(
    PaintingContext context,
    Offset offset,
    RRect localRRect,
  ) {
    final canvasRRect = localRRect.shift(offset);
    if (_tint.a > 0) {
      context.canvas.drawRRect(canvasRRect, Paint()..color = _tint);
    }

    if (child != null) {
      context.canvas
        ..save()
        ..clipRRect(canvasRRect);
      super.paint(context, offset);
      context.canvas.restore();
    }

    final hl = _effectiveHighlight;
    if (hl != null) {
      _paintHighlight(context.canvas, offset, localRRect, hl);
    } else {
      _disposeHighlightShader();
    }
  }

  void _paintHighlight(
    Canvas canvas,
    Offset offset,
    RRect localRRect,
    LiquidGlassHighlight hl,
  ) {
    ui.FragmentShader? shader;
    final program = LiquidGlassShader.highlightProgram;
    if (hl.style.kind != LiquidGlassHighlightKind.plain && program != null) {
      if (_highlightShaderProgram != program) {
        _disposeHighlightShader();
        _highlightShaderProgram = program;
        _highlightShader = program.fragmentShader();
      }
      shader = _highlightShader;
    } else {
      _disposeHighlightShader();
    }
    paintLiquidGlassHighlight(
      canvas: canvas,
      offset: offset,
      targetRRect: localRRect,
      highlight: hl,
      devicePixelRatio: _devicePixelRatio,
      shader: shader,
      cutoutRRect: _highlightCutoutRRect,
    );
  }

  ui.ImageFilter _buildLensImageFilter(
    ui.FragmentProgram program,
    RRect localRRect, {
    required bool applyColorControls,
    required bool hasImmediateBlurSubpass,
  }) {
    if (_lensShaderProgram != program) {
      _disposeLensShader();
      _lensShaderProgram = program;
      _lensShader = program.fragmentShader();
    }
    final shader = _lensShader!;

    final globalRect = MatrixUtils.transformRect(
      getTransformTo(null),
      Offset.zero & size,
    );
    final scaleX = size.width > 0 ? globalRect.width / size.width : 1.0;
    final scaleY = size.height > 0 ? globalRect.height / size.height : 1.0;
    final scale = math.min(scaleX, scaleY);

    configureLiquidGlassLensShader(
      shader: shader,
      globalRect: globalRect,
      localRRect: localRRect,
      scale: scale,
      devicePixelRatio: _devicePixelRatio,
      refractionHeight: _hasLensEffect ? _refractionHeight : 0.0,
      refractionAmount: _hasLensEffect ? _refractionAmount : 0.0,
      depthEffect: _depthEffect,
      chromaticAberration: _chromaticAberration,
      chromaticAberrationIntensity: _chromaticAberrationIntensity,
      saturation: applyColorControls ? _saturation : 1.0,
      brightness: applyColorControls ? _brightness : 0.0,
      contrast: applyColorControls ? _contrast : 1.0,
      hasImmediateBlurSubpass: hasImmediateBlurSubpass,
      enclosingSubpassGlobalRect: _enclosingSubpassGlobalRect,
    );

    return ui.ImageFilter.shader(shader);
  }
}
