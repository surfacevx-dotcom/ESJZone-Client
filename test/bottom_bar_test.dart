import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:esjdev/screens/home_screen.dart';
import 'package:esjdev/screens/settings_screen.dart';
import 'package:esjdev/services/app_settings.dart';
import 'package:esjdev/widgets/liquid_glass.dart';
import 'package:esjdev/widgets/liquid_glass_bottom_bar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });

  group('底部導覽列樣式與偏好設定測試', () {
    test('AppSettings 支援 classic, floating, liquid_glass 三種樣式並持久化', () async {
      expect(AppSettings.bottomBarStyleNotifier.value, AppSettings.bottomBarClassic);

      await AppSettings.setBottomBarStyle(AppSettings.bottomBarFloating);
      expect(AppSettings.bottomBarStyleNotifier.value, AppSettings.bottomBarFloating);

      await AppSettings.setBottomBarStyle(AppSettings.bottomBarLiquidGlass);
      expect(AppSettings.bottomBarStyleNotifier.value, AppSettings.bottomBarLiquidGlass);

      // 重新 init 驗證持久化
      await AppSettings.init();
      expect(AppSettings.bottomBarStyleNotifier.value, AppSettings.bottomBarLiquidGlass);
    });

    testWidgets('FloatingBottomBar 能正常渲染並響應點選與切換', (WidgetTester tester) async {
      int selectedIndex = 0;
      final items = [
        const FloatingBarItem(
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
          label: '首頁',
        ),
        const FloatingBarItem(
          icon: Icons.category_outlined,
          selectedIcon: Icons.category,
          label: '分類',
        ),
        const FloatingBarItem(
          icon: Icons.search_outlined,
          selectedIcon: Icons.search,
          label: '搜尋',
        ),
        const FloatingBarItem(
          icon: Icons.person_outline,
          selectedIcon: Icons.person,
          label: '個人',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: StatefulBuilder(
              builder: (context, setState) {
                return FloatingBottomBar(
                  items: items,
                  selectedIndex: selectedIndex,
                  liquidGlass: false,
                  onDestinationSelected: (idx) {
                    setState(() {
                      selectedIndex = idx;
                    });
                  },
                );
              },
            ),
          ),
        ),
      );

      // 檢查 4 個標籤皆顯示
      expect(find.text('首頁'), findsOneWidget);
      expect(find.text('分類'), findsOneWidget);
      expect(find.text('搜尋'), findsOneWidget);
      expect(find.text('個人'), findsOneWidget);

      // 點擊「分類」
      await tester.tap(find.text('分類'));
      await tester.pumpAndSettle();
      expect(selectedIndex, 1);

      // 點擊「個人」
      await tester.tap(find.text('個人'));
      await tester.pumpAndSettle();
      expect(selectedIndex, 3);
    });

    testWidgets('FloatingBottomBar 在 liquidGlass 模式下能正常渲染', (WidgetTester tester) async {
      final items = [
        const FloatingBarItem(
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
          label: '首頁',
        ),
        const FloatingBarItem(
          icon: Icons.category_outlined,
          selectedIcon: Icons.category,
          label: '分類',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: FloatingBottomBar(
              items: items,
              selectedIndex: 0,
              liquidGlass: true,
              onDestinationSelected: (_) {},
            ),
          ),
        ),
      );

      expect(find.byType(LiquidGlass), findsWidgets);
      expect(find.text('首頁'), findsOneWidget);
      expect(find.text('分類'), findsOneWidget);
    });

    testWidgets('FloatingBottomBar 支援水平拖動滑動切換', (WidgetTester tester) async {
      int selectedIndex = 0;
      final items = [
        const FloatingBarItem(
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
          label: '首頁',
        ),
        const FloatingBarItem(
          icon: Icons.category_outlined,
          selectedIcon: Icons.category,
          label: '分類',
        ),
        const FloatingBarItem(
          icon: Icons.search_outlined,
          selectedIcon: Icons.search,
          label: '搜尋',
        ),
        const FloatingBarItem(
          icon: Icons.person_outline,
          selectedIcon: Icons.person,
          label: '個人',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: StatefulBuilder(
              builder: (context, setState) {
                return FloatingBottomBar(
                  items: items,
                  selectedIndex: selectedIndex,
                  liquidGlass: true,
                  onDestinationSelected: (idx) {
                    setState(() {
                      selectedIndex = idx;
                    });
                  },
                );
              },
            ),
          ),
        ),
      );

      // 模擬從「首頁」區域向右滑動至「搜尋」區域
      final homeFinder = find.text('首頁');
      await tester.drag(homeFinder, const Offset(200, 0), warnIfMissed: false);
      await tester.pumpAndSettle();

      // 滑動後應切換至後續的分頁
      expect(selectedIndex, greaterThan(0));
    });

    testWidgets('FloatingBottomBar 拖動中途能即時 1:1 跟手滑動', (WidgetTester tester) async {
      int selectedIndex = 0;
      final items = [
        const FloatingBarItem(
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
          label: '首頁',
        ),
        const FloatingBarItem(
          icon: Icons.category_outlined,
          selectedIcon: Icons.category,
          label: '分類',
        ),
        const FloatingBarItem(
          icon: Icons.search_outlined,
          selectedIcon: Icons.search,
          label: '搜尋',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: StatefulBuilder(
              builder: (context, setState) {
                return FloatingBottomBar(
                  items: items,
                  selectedIndex: selectedIndex,
                  liquidGlass: true,
                  onDestinationSelected: (idx) {
                    setState(() {
                      selectedIndex = idx;
                    });
                  },
                );
              },
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(tester.getCenter(find.text('首頁')));
      await tester.pump();

      // 向右滑動 60 像素
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();

      // 繼續滑動 120 像素
      await gesture.moveBy(const Offset(120, 0));
      await tester.pump();

      // 抬起手指，觸發慣性吸附
      await gesture.up();
      await tester.pumpAndSettle();

      expect(selectedIndex, greaterThan(0));
    });

    testWidgets('偏好設定頁面 SettingsScreen 提供底部導覽列樣式切換', (WidgetTester tester) async {
      await AppSettings.setBottomBarStyle(AppSettings.bottomBarClassic);

      await tester.pumpWidget(
        const MaterialApp(
          home: SettingsScreen(),
        ),
      );

      expect(find.text('底部導覽列樣式'), findsOneWidget);
      expect(find.text('原樣式'), findsOneWidget);
      expect(find.text('懸浮'), findsOneWidget);
      expect(find.text('液態玻璃'), findsOneWidget);
      expect(find.textContaining('使用預設的 Material 3 底部導覽列'), findsNothing);

      // 點擊切換為「懸浮」
      await tester.tap(find.text('懸浮'));
      await tester.pumpAndSettle();
      expect(AppSettings.bottomBarStyleNotifier.value, AppSettings.bottomBarFloating);
      expect(find.textContaining('懸浮膠囊底部欄'), findsNothing);

      // 點擊切換為「液態玻璃」
      await tester.tap(find.text('液態玻璃'));
      await tester.pumpAndSettle();
      expect(AppSettings.bottomBarStyleNotifier.value, AppSettings.bottomBarLiquidGlass);
      expect(find.textContaining('懸浮膠囊底部欄'), findsNothing);
    });

    testWidgets('HomeScreen 根據偏好設定切換 NavigationBar 與 FloatingBottomBar', (WidgetTester tester) async {
      await AppSettings.setBottomBarStyle(AppSettings.bottomBarClassic);

      await tester.pumpWidget(
        const MaterialApp(
          home: HomeScreen(),
        ),
      );

      // 原樣式下應有 Material 3 NavigationBar
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(FloatingBottomBar), findsNothing);

      // 切換為懸浮底部欄
      await AppSettings.setBottomBarStyle(AppSettings.bottomBarFloating);
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(FloatingBottomBar), findsOneWidget);

      // 切換為液態玻璃
      await AppSettings.setBottomBarStyle(AppSettings.bottomBarLiquidGlass);
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(FloatingBottomBar), findsOneWidget);
      expect(find.byType(LiquidGlass), findsWidgets);
    });
  });

  group('AndroidLiquidGlass 對標修復驗證', () {
    testWidgets(
      'LiquidGlass 支援自訂四角半徑、colorControls 與獨立高光樣式並正確釋放',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 240,
                height: 64,
                child: LiquidGlass(
                  customBorderRadius: BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(16),
                    bottomRight: Radius.circular(8),
                    bottomLeft: Radius.circular(20),
                  ),
                  blurSigma: 5,
                  refractionHeight: 20,
                  refractionAmount: 20,
                  chromaticAberration: true,
                  brightness: 0.05,
                  contrast: 1.1,
                  highlightStyle: LiquidGlassHighlight(
                    width: 0.75,
                    style: LiquidGlassHighlightStyle.ambient(),
                  ),
                  child: Center(child: Text('Glass')),
                ),
              ),
            ),
          ),
        );

        final renderGlass =
            tester.renderObject<RenderLiquidGlass>(find.byType(LiquidGlass));
        expect(renderGlass.alwaysNeedsCompositing, isTrue);
        expect(find.text('Glass'), findsOneWidget);

        // 高光已獨立於 BackdropFilterLayer 外繪製；當無 blur/lens/colorControls 時不應建立 BackdropFilterLayer
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 240,
                height: 64,
                child: LiquidGlass(
                  borderRadius: 16,
                  blurSigma: 0,
                  refractionHeight: 0,
                  refractionAmount: 0,
                  saturation: 1,
                  brightness: 0,
                  contrast: 1,
                  highlightStyle: LiquidGlassHighlight(
                    style: LiquidGlassHighlightStyle.plain(),
                  ),
                  child: Center(child: Text('PlainHighlight')),
                ),
              ),
            ),
          ),
        );

        final updatedRenderGlass =
            tester.renderObject<RenderLiquidGlass>(find.byType(LiquidGlass));
        expect(updatedRenderGlass.alwaysNeedsCompositing, isFalse);

        // 卸載時應正確釋放所有 layer 與 shader 資源且無例外
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );

    testWidgets(
      'LiquidGlassShadowPainter 與 LiquidGlassInnerShadowPainter 可正常繪製各種模式',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  SizedBox(
                    width: 200,
                    height: 56,
                    child: CustomPaint(
                      painter: LiquidGlassShadowPainter(
                        borderRadius: BorderRadius.circular(28),
                      ),
                      foregroundPainter: LiquidGlassInnerShadowPainter(
                        borderRadius: BorderRadius.circular(28),
                        blur: 8,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 200,
                    height: 56,
                    child: CustomPaint(
                      painter: LiquidGlassShadowPainter(
                        borderRadius: BorderRadius.circular(28),
                        alpha: 0,
                      ),
                      foregroundPainter: LiquidGlassInnerShadowPainter(
                        borderRadius: BorderRadius.circular(28),
                        blur: 8,
                        offset: Offset.zero,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.byType(CustomPaint), findsWidgets);
      },
    );

    testWidgets(
      'FloatingBottomBar 拖動產生可觀測面板橡皮筋位移並在釋放後復歸',
      (WidgetTester tester) async {
        const items = [
          FloatingBarItem(
            icon: Icons.home_outlined,
            selectedIcon: Icons.home,
            label: '首頁',
          ),
          FloatingBarItem(
            icon: Icons.explore_outlined,
            selectedIcon: Icons.explore,
            label: '探索',
          ),
          FloatingBarItem(
            icon: Icons.person_outline,
            selectedIcon: Icons.person,
            label: '我的',
          ),
        ];

        var selected = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: 400,
                  child: FloatingBottomBar(
                    items: items,
                    selectedIndex: selected,
                    liquidGlass: true,
                    onDestinationSelected: (i) => selected = i,
                  ),
                ),
              ),
            ),
          ),
        );

        final glassPanelFinder = find
            .descendant(
              of: find.byType(FloatingBottomBar),
              matching: find.byType(LiquidGlass),
            )
            .first;
        final glassIndicatorFinder = find
            .descendant(
              of: find.byType(FloatingBottomBar),
              matching: find.byType(LiquidGlass),
            )
            .last;
        final initialCenterX = tester.getCenter(glassPanelFinder).dx;
        expect(
          tester.renderObject<RenderLiquidGlass>(glassIndicatorFinder).needsCompositing,
          isFalse,
        );

        // 每個分頁只存在一組語義/文字節點（雙層合成不重複複製子樹）
        expect(find.text('首頁'), findsOneWidget);
        expect(find.text('探索'), findsOneWidget);

        final startPos = tester.getCenter(find.text('首頁'));
        final gesture = await tester.startGesture(startPos);
        await tester.pump();
        await gesture.moveBy(const Offset(40, 0));
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.moveBy(const Offset(120, 0));
        await tester.pump(const Duration(milliseconds: 16));

        // 拖曳期間指示器應即時更新 compositing bit，且所有 BackdropFilterLayer 皆受 ClipRRectLayer 裁切
        expect(
          tester.renderObject<RenderLiquidGlass>(glassIndicatorFinder).needsCompositing,
          isTrue,
        );
        for (final backdropLayer in tester.layers.whereType<BackdropFilterLayer>()) {
          Layer? p = backdropLayer.parent;
          var hasClipRRectAncestor = false;
          while (p != null) {
            if (p is ClipRRectLayer) {
              hasClipRRectAncestor = true;
              break;
            }
            p = p.parent;
          }
          expect(
            hasClipRRectAncestor,
            isTrue,
            reason: 'BackdropFilterLayer 必須位於 ClipRRectLayer 內，不可外溢全頁',
          );
        }

        final draggedCenterX = tester.getCenter(glassPanelFinder).dx;
        final deltaX = draggedCenterX - initialCenterX;
        expect(deltaX, greaterThan(1.0));
        expect(deltaX, lessThanOrEqualTo(4.01));

        await gesture.up();
        await tester.pumpAndSettle();

        final settledCenterX = tester.getCenter(glassPanelFinder).dx;
        expect((settledCenterX - initialCenterX).abs(), lessThan(0.5));
        expect(selected, 2);
      },
    );

    testWidgets(
      'FloatingBottomBar 支援 RTL 拖曳、動態縮減分頁數與空列表保護',
      (WidgetTester tester) async {
        const items4 = [
          FloatingBarItem(icon: Icons.looks_one_outlined, selectedIcon: Icons.looks_one, label: '一'),
          FloatingBarItem(icon: Icons.looks_two_outlined, selectedIcon: Icons.looks_two, label: '二'),
          FloatingBarItem(icon: Icons.looks_3_outlined, selectedIcon: Icons.looks_3, label: '三'),
          FloatingBarItem(icon: Icons.looks_4_outlined, selectedIcon: Icons.looks_4, label: '四'),
        ];

        var selected = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: SizedBox(
                    width: 400,
                    child: StatefulBuilder(
                      builder: (context, setState) {
                        return FloatingBottomBar(
                          items: items4,
                          selectedIndex: selected,
                          liquidGlass: true,
                          onDestinationSelected: (i) =>
                              setState(() => selected = i),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        // RTL 下第 0 個分頁位於最右側，向左輕推不超過一個分頁寬度應選到第 1 個分頁
        await tester.drag(find.text('一'), const Offset(-60, 0));
        await tester.pumpAndSettle();
        expect(selected, 1);

        // 動態縮減分頁數（從 4 個變 2 個且先前選第 4 個）不應拋出越界例外
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: 400,
                  child: FloatingBottomBar(
                    items: items4,
                    selectedIndex: 3,
                    liquidGlass: true,
                    onDestinationSelected: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: 400,
                  child: FloatingBottomBar(
                    items: items4.take(2).toList(),
                    selectedIndex: 3,
                    liquidGlass: true,
                    onDestinationSelected: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('二'), findsOneWidget);

        // 空列表不崩潰
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: FloatingBottomBar(
                  items: const [],
                  selectedIndex: 0,
                  liquidGlass: true,
                  onDestinationSelected: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();
      },
    );

    testWidgets(
      'LiquidGlass 動態從無濾鏡切換為折射／調色時正確建立 ClipRRectLayer 與 BackdropFilterLayer',
      (WidgetTester tester) async {
        Widget buildGlass(double refraction, double contrast) => MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 120,
                    height: 56,
                    child: LiquidGlass(
                      borderRadius: 28,
                      blurSigma: 0,
                      refractionHeight: refraction,
                      refractionAmount: refraction,
                      saturation: 1,
                      contrast: contrast,
                      highlight: 0,
                    ),
                  ),
                ),
              ),
            );

        await tester.pumpWidget(buildGlass(0, 1));
        final ro =
            tester.renderObject<RenderLiquidGlass>(find.byType(LiquidGlass));
        expect(ro.needsCompositing, isFalse);
        expect(tester.layers.whereType<BackdropFilterLayer>(), isEmpty);

        // 切換為動態折射 + colorControls（即使在非 Impeller 下也須推進 compositing bit 與 ClipRRectLayer）
        await tester.pumpWidget(buildGlass(10, 1.1));
        expect(ro.needsCompositing, isTrue);
        final backdrops = tester.layers.whereType<BackdropFilterLayer>().toList();
        expect(backdrops, isNotEmpty);
        for (final b in backdrops) {
          expect(b.parent, isA<ClipRRectLayer>());
        }

        // 歸零後應 cleanly 卸除 BackdropFilterLayer 與 ClipRRectLayer
        await tester.pumpWidget(buildGlass(0, 1));
        expect(ro.needsCompositing, isFalse);
        expect(tester.layers.whereType<BackdropFilterLayer>(), isEmpty);
      },
    );

    testWidgets(
      'RenderLiquidGlass 提供完整 getters 與 debugFillProperties 並支援色散強度與高光裁切',
      (WidgetTester tester) async {
        final cutout = RRect.fromRectAndRadius(
          const Rect.fromLTWH(20, 0, 80, 56),
          const Radius.circular(28),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 240,
                  height: 64,
                  child: LiquidGlass(
                    borderRadius: 32,
                    blurSigma: 4.5,
                    refractionHeight: 10,
                    refractionAmount: 14,
                    depthEffect: true,
                    chromaticAberration: true,
                    chromaticAberrationIntensity: 0.5,
                    saturation: 1.5,
                    brightness: 0.02,
                    contrast: 1.05,
                    highlight: 0.85,
                    highlightCutoutRRect: cutout,
                    tint: const Color(0x66FAFAFA),
                  ),
                ),
              ),
            ),
          ),
        );

        final ro =
            tester.renderObject<RenderLiquidGlass>(find.byType(LiquidGlass));
        expect(ro.borderRadius, BorderRadius.circular(32));
        expect(ro.blurSigma, 4.5);
        expect(ro.refractionHeight, 10);
        expect(ro.refractionAmount, 14);
        expect(ro.depthEffect, isTrue);
        expect(ro.chromaticAberration, isTrue);
        expect(ro.chromaticAberrationIntensity, 0.5);
        expect(ro.saturation, 1.5);
        expect(ro.brightness, 0.02);
        expect(ro.contrast, 1.05);
        expect(ro.highlight, 0.85);
        expect(ro.highlightCutoutRRect, cutout);
        expect(ro.tint, const Color(0x66FAFAFA));
        expect(ro.devicePixelRatio, greaterThan(0));

        final builder = DiagnosticPropertiesBuilder();
        ro.debugFillProperties(builder);
        expect(
          builder.properties.any((p) => p.name == 'chromaticAberrationIntensity'),
          isTrue,
        );
        expect(
          builder.properties.any((p) => p.name == 'highlightCutoutRRect'),
          isTrue,
        );
      },
    );

    testWidgets(
      '點擊遠距離分頁時產生流體拉伸形變並維持正膠囊與單一分頁節點',
      (WidgetTester tester) async {
        const items4 = [
          FloatingBarItem(icon: Icons.looks_one_outlined, selectedIcon: Icons.looks_one, label: '一'),
          FloatingBarItem(icon: Icons.looks_two_outlined, selectedIcon: Icons.looks_two, label: '二'),
          FloatingBarItem(icon: Icons.looks_3_outlined, selectedIcon: Icons.looks_3, label: '三'),
          FloatingBarItem(icon: Icons.looks_4_outlined, selectedIcon: Icons.looks_4, label: '四'),
        ];

        var selected = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: 400,
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      return FloatingBottomBar(
                        items: items4,
                        selectedIndex: selected,
                        liquidGlass: true,
                        onDestinationSelected: (i) => setState(() => selected = i),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );

        final glassIndicatorFinder = find
            .descendant(
              of: find.byType(FloatingBottomBar),
              matching: find.byType(LiquidGlass),
            )
            .last;
        final baseSize = tester.getSize(glassIndicatorFinder);

        await tester.tap(find.text('四'));
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 16));

        final midFlightSize = tester.getSize(glassIndicatorFinder);
        expect(midFlightSize.width, greaterThan(baseSize.width * 1.05));
        expect(selected, 3);

        await tester.pumpAndSettle();
        final settledSize = tester.getSize(glassIndicatorFinder);
        expect((settledSize.height - 56.0).abs(), lessThan(0.5));
        expect((settledSize.width - baseSize.width).abs(), lessThan(0.5));
      },
    );

    testWidgets(
      '從未選取分頁起手拖曳會平滑滑向目標，且寬螢幕下保持緊湊膠囊比例',
      (WidgetTester tester) async {
        const items4 = [
          FloatingBarItem(icon: Icons.looks_one_outlined, selectedIcon: Icons.looks_one, label: '一'),
          FloatingBarItem(icon: Icons.looks_two_outlined, selectedIcon: Icons.looks_two, label: '二'),
          FloatingBarItem(icon: Icons.looks_3_outlined, selectedIcon: Icons.looks_3, label: '三'),
          FloatingBarItem(icon: Icons.looks_4_outlined, selectedIcon: Icons.looks_4, label: '四'),
        ];

        var selected = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: 1200,
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      return FloatingBottomBar(
                        items: items4,
                        selectedIndex: selected,
                        liquidGlass: true,
                        onDestinationSelected: (i) => setState(() => selected = i),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );

        final glassPanelFinder = find
            .descendant(
              of: find.byType(FloatingBottomBar),
              matching: find.byType(LiquidGlass),
            )
            .first;
        // 寬螢幕下應限制最大寬度，維持緊湊膠囊比例（<= 420dp）
        expect(tester.getSize(glassPanelFinder).width, lessThanOrEqualTo(420.0));

        // 從未選取的「三」起手向右拖曳至「四」
        final gesture = await tester.startGesture(tester.getCenter(find.text('三')));
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.moveBy(const Offset(80, 0));
        await tester.pump(const Duration(milliseconds: 16));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(selected, 3);
      },
    );

    testWidgets(
      'LiquidGlass Highlight.Default 在非零位移下正確繪製 45° 高光邊緣',
      (WidgetTester tester) async {
        await tester.runAsync(LiquidGlassShader.load);
        final boundaryKey = GlobalKey();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: RepaintBoundary(
                key: boundaryKey,
                child: const SizedBox(
                  width: 240,
                  height: 160,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ColoredBox(color: Color(0xFF0A0A0A)),
                      ),
                      Positioned(
                        left: 52,
                        top: 44,
                        width: 120,
                        height: 56,
                        child: LiquidGlass(
                          borderRadius: 28,
                          blurSigma: 0,
                          refractionHeight: 0,
                          refractionAmount: 0,
                          saturation: 1,
                          highlight: 1.0,
                          highlightStyle: LiquidGlassHighlight(
                            width: 1.5,
                            blurRadius: 0.5,
                          ),
                          tint: Color(0x66121212),
                          child: SizedBox.expand(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final ByteData bytes = (await tester.runAsync<ByteData?>(() async {
          final img = await boundary.toImage(pixelRatio: 2.0);
          try {
            return await img.toByteData(format: ui.ImageByteFormat.rawRgba);
          } finally {
            img.dispose();
          }
        }))!;

        double lumaAtLogical(double lx, double ly) {
          final px = (lx * 2.0).round().clamp(0, 479);
          final py = (ly * 2.0).round().clamp(0, 319);
          final idx = (py * 480 + px) * 4;
          final r = bytes.getUint8(idx);
          final g = bytes.getUint8(idx + 1);
          final b = bytes.getUint8(idx + 2);
          return (r + g + b) / 3.0;
        }

        double maxLumaAround(double cx, double cy) {
          var best = 0.0;
          for (var dx = -2.0; dx <= 2.0; dx += 0.5) {
            for (var dy = -2.0; dy <= 2.0; dy += 0.5) {
              final l = lumaAtLogical(cx + dx, cy + dy);
              if (l > best) best = l;
            }
          }
          return best;
        }

        // 膠囊位於 (52, 44, 120x56), 半徑 R = 28
        const left = 52.0;
        const top = 44.0;
        const w = 120.0;
        const h = 56.0;
        const r = 28.0;
        final diagOffset = (r - 1.0) * math.cos(math.pi / 4);

        final topLeftRim = maxLumaAround(
          left + r - diagOffset,
          top + r - diagOffset,
        );
        final bottomRightRim = maxLumaAround(
          left + w - r + diagOffset,
          top + h - r + diagOffset,
        );
        final topRightNullRim = lumaAtLogical(
          left + w - r + diagOffset,
          top + r - diagOffset,
        );
        final interior = lumaAtLogical(left + w * 0.5, top + h * 0.5);

        expect(topLeftRim, greaterThan(interior + 12.0));
        expect(bottomRightRim, greaterThan(interior + 12.0));
        expect(topLeftRim, greaterThan(topRightNullRim + 10.0));
      },
    );

    testWidgets(
      'FloatingBottomBar 指示器於底欄中央按壓拖曳時保持與底欄背景的視覺區分',
      (WidgetTester tester) async {
        await tester.runAsync(LiquidGlassShader.load);
        final boundaryKey = GlobalKey();
        const items3 = [
          FloatingBarItem(
            icon: Icons.home_outlined,
            selectedIcon: Icons.home,
            label: '首頁',
          ),
          FloatingBarItem(
            icon: Icons.explore_outlined,
            selectedIcon: Icons.explore,
            label: '探索',
          ),
          FloatingBarItem(
            icon: Icons.person_outline,
            selectedIcon: Icons.person,
            label: '我的',
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              backgroundColor: const Color(0xFF102030),
              body: RepaintBoundary(
                key: boundaryKey,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: SizedBox(
                    width: 360,
                    child: FloatingBottomBar(
                      items: items3,
                      selectedIndex: 1,
                      liquidGlass: true,
                      onDestinationSelected: (_) {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // 在中央「探索」分頁起手按壓並拖曳超過 kTouchSlop (18px) 再維持於中央區域，使指示器放大突顯
        final centerPos = tester.getCenter(find.text('探索'));
        final gesture = await tester.startGesture(centerPos);
        await tester.pump();
        for (var i = 0; i < 6; i++) {
          await gesture.moveBy(const Offset(4, 0));
          await tester.pump(const Duration(milliseconds: 20));
        }
        for (var i = 0; i < 6; i++) {
          await gesture.moveBy(const Offset(-2, 0));
          await tester.pump(const Duration(milliseconds: 20));
        }

        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final ByteData bytes = (await tester.runAsync<ByteData?>(() async {
          final img = await boundary.toImage(pixelRatio: 1.0);
          try {
            return await img.toByteData(format: ui.ImageByteFormat.rawRgba);
          } finally {
            img.dispose();
          }
        }))!;

        final imgWidth = boundary.size.width.round();
        final imgHeight = boundary.size.height.round();

        double lumaAt(int x, int y) {
          final cx = x.clamp(0, imgWidth - 1);
          final cy = y.clamp(0, imgHeight - 1);
          final idx = (cy * imgWidth + cx) * 4;
          return (bytes.getUint8(idx) +
                  bytes.getUint8(idx + 1) +
                  bytes.getUint8(idx + 2)) /
              3.0;
        }

        final glassIndicatorFinder = find
            .descendant(
              of: find.byType(FloatingBottomBar),
              matching: find.byType(LiquidGlass),
            )
            .last;
        final indicatorRect = tester.getRect(glassIndicatorFinder);

        // 指示器應已放大突顯且仍在中央區域
        expect(indicatorRect.height, greaterThan(68.0));

        // 檢驗指示器頂緣（突出底欄上方區域）與左側空白區域對比：高光與外／內陰影應使上下緣明顯區分
        final sampleX = indicatorRect.center.dx.round();
        var maxRimLuma = 0.0;
        var minShadowLuma = 255.0;
        for (var y = (indicatorRect.top - 2).round();
            y <= (indicatorRect.top + 8).round();
            y++) {
          final l = lumaAt(sampleX, y);
          if (l > maxRimLuma) maxRimLuma = l;
          if (l < minShadowLuma) minShadowLuma = l;
        }
        expect(maxRimLuma - minShadowLuma, greaterThan(8.0));

        await gesture.up();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'FloatingBottomBar 按壓時建立 CombinedBackdrop 與共用 BackdropKey 層級，透出背後色彩且放開後清除',
      (WidgetTester tester) async {
        await tester.runAsync(LiquidGlassShader.load);
        final boundaryKey = GlobalKey();
        const items3 = [
          FloatingBarItem(
            icon: Icons.home_outlined,
            selectedIcon: Icons.home,
            label: '首頁',
          ),
          FloatingBarItem(
            icon: Icons.explore_outlined,
            selectedIcon: Icons.explore,
            label: '探索',
          ),
          FloatingBarItem(
            icon: Icons.person_outline,
            selectedIcon: Icons.person,
            label: '我的',
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: RepaintBoundary(
                key: boundaryKey,
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              Color(0xFFFF6D00),
                              Color(0xFFFFAB00),
                              Color(0xFFFF6D00),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: SizedBox(
                        width: 360,
                        child: FloatingBottomBar(
                          items: items3,
                          selectedIndex: 0,
                          liquidGlass: true,
                          debugForceCombinedBackdrop: true,
                          onDestinationSelected: (_) {},
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final gesture =
            await tester.startGesture(tester.getCenter(find.text('首頁')));
        await tester.pump();
        for (var i = 0; i < 6; i++) {
          await gesture.moveBy(const Offset(12, 0));
          await tester.pump(const Duration(milliseconds: 20));
        }

        final layers = tester.layers.whereType<BackdropFilterLayer>().toList();
        final keyedLayers = layers.where((l) => l.backdropKey != null).toList();
        expect(keyedLayers.length, 3);
        expect(keyedLayers[0].backdropKey, equals(keyedLayers[1].backdropKey));
        expect(keyedLayers[1].backdropKey, equals(keyedLayers[2].backdropKey));
        expect(keyedLayers[2].blendMode, ui.BlendMode.srcOver);

        for (final layer in layers) {
          Layer? p = layer.parent;
          var hasClipRRectAncestor = false;
          while (p != null) {
            if (p is ClipRRectLayer) {
              hasClipRRectAncestor = true;
              break;
            }
            p = p.parent;
          }
          expect(hasClipRRectAncestor, isTrue);
        }

        expect(find.text('首頁'), findsOneWidget);
        expect(find.text('探索'), findsOneWidget);
        expect(find.text('我的'), findsOneWidget);

        // 像素讀回驗證：CombinedBackdrop 指示器內部與上緣不得變黑，必須透出後方亮橘色背景
        final glassIndicatorFinder = find
            .descendant(
              of: find.byType(FloatingBottomBar),
              matching: find.byType(LiquidGlass),
            )
            .last;
        final indicatorRect = tester.getRect(glassIndicatorFinder);
        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final ByteData bytes = (await tester.runAsync<ByteData?>(() async {
          final img = await boundary.toImage(pixelRatio: 1.0);
          try {
            return await img.toByteData(format: ui.ImageByteFormat.rawRgba);
          } finally {
            img.dispose();
          }
        }))!;

        final imgWidth = boundary.size.width.round();
        final imgHeight = boundary.size.height.round();

        ({int r, int g, int b, double luma}) pixelAt(double lx, double ly) {
          final px = lx.round().clamp(0, imgWidth - 1);
          final py = ly.round().clamp(0, imgHeight - 1);
          final idx = (py * imgWidth + px) * 4;
          final r = bytes.getUint8(idx);
          final g = bytes.getUint8(idx + 1);
          final b = bytes.getUint8(idx + 2);
          return (r: r, g: g, b: b, luma: (r + g + b) / 3.0);
        }

        final sampleX = indicatorRect.center.dx;
        final topOverhang = pixelAt(sampleX, indicatorRect.top + 3.0);
        final bodySample = pixelAt(sampleX, indicatorRect.top + 18.0);
        expect(topOverhang.r, greaterThan(150));
        expect(topOverhang.luma, greaterThan(80.0));
        expect(bodySample.r, greaterThan(150));
        expect(bodySample.luma, greaterThan(80.0));

        await gesture.up();
        await tester.pumpAndSettle();

        final settledKeyedLayers = tester.layers
            .whereType<BackdropFilterLayer>()
            .where((l) => l.backdropKey != null)
            .toList();
        expect(settledKeyedLayers, isEmpty);
      },
    );

    testWidgets(
      '液態玻璃底部欄拖動至左右兩側邊界時，膠囊內外與按鈕底欄周圍不出現溢白白邊',
      (WidgetTester tester) async {
        final boundaryKey = GlobalKey();
        const items3 = [
          FloatingBarItem(
            icon: Icons.home_outlined,
            selectedIcon: Icons.home,
            label: '首頁',
          ),
          FloatingBarItem(
            icon: Icons.explore_outlined,
            selectedIcon: Icons.explore,
            label: '探索',
          ),
          FloatingBarItem(
            icon: Icons.person_outline,
            selectedIcon: Icons.person,
            label: '我的',
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: Scaffold(
              backgroundColor: const Color(0xFF0A101D),
              body: RepaintBoundary(
                key: boundaryKey,
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: ColoredBox(color: Color(0xFF0A101D)),
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: SizedBox(
                        width: 360,
                        child: FloatingBottomBar(
                          items: items3,
                          selectedIndex: 0,
                          liquidGlass: true,
                          debugForceCombinedBackdrop: true,
                          onDestinationSelected: (_) {},
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        // 向左側邊界外拖曳（觸發左側半圓膠囊端點與指示器重疊）
        final gesture =
            await tester.startGesture(tester.getCenter(find.text('首頁')));
        await tester.pump();
        for (var i = 0; i < 6; i++) {
          await gesture.moveBy(const Offset(-14, 0));
          await tester.pump(const Duration(milliseconds: 20));
        }

        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final ByteData bytes = (await tester.runAsync<ByteData?>(() async {
          final img = await boundary.toImage(pixelRatio: 1.0);
          try {
            return await img.toByteData(format: ui.ImageByteFormat.rawRgba);
          } finally {
            img.dispose();
          }
        }))!;

        final imgWidth = boundary.size.width.round();
        final imgHeight = boundary.size.height.round();
        double lumaAt(double lx, double ly) {
          final px = lx.round().clamp(0, imgWidth - 1);
          final py = ly.round().clamp(0, imgHeight - 1);
          final idx = (py * imgWidth + px) * 4;
          return (bytes.getUint8(idx) +
                  bytes.getUint8(idx + 1) +
                  bytes.getUint8(idx + 2)) /
              3.0;
        }

        final barRect = tester.getRect(find.byType(FloatingBottomBar));
        // 指示器內部 tabsBackdrop 左端半圓邊緣（padding 左側 28dp 處）不得出現高光疊加白圈
        final tabsLeftCapX = barRect.left + 28.0 + 1.0;
        final barCenterY = barRect.top + 12.0 + 32.0;
        expect(lumaAt(tabsLeftCapX, barCenterY), lessThan(135.0));
        // 膠囊外部左上角矩形角落不得有任何 InteractiveHighlight / Highlight 溢白
        expect(lumaAt(barRect.left + 22.0, barRect.top + 8.0), lessThan(45.0));

        await gesture.up();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      '淺色模式拖曳至左右兩端時指示器嚴格限制於端點內，且不將底欄外陰影寫入 _rawBackdropKey 形成白邊斷層',
      (WidgetTester tester) async {
        final boundaryKey = GlobalKey();
        const items4 = [
          FloatingBarItem(
            icon: Icons.home_outlined,
            selectedIcon: Icons.home,
            label: '首頁',
          ),
          FloatingBarItem(
            icon: Icons.category_outlined,
            selectedIcon: Icons.category,
            label: '分類',
          ),
          FloatingBarItem(
            icon: Icons.search_outlined,
            selectedIcon: Icons.search,
            label: '搜尋',
          ),
          FloatingBarItem(
            icon: Icons.person_outline,
            selectedIcon: Icons.person,
            label: '個人',
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(useMaterial3: true),
            home: Scaffold(
              backgroundColor: const Color(0xFFFAF2FB),
              body: RepaintBoundary(
                key: boundaryKey,
                child: SizedBox(
                  width: 392,
                  height: 220,
                  child: Stack(
                    children: [
                      const Positioned.fill(
                        child: ColoredBox(color: Color(0xFFFAF2FB)),
                      ),
                      // 模擬個人頁底部紫色按鈕位於底欄後方
                      Positioned(
                        left: 32,
                        right: 32,
                        bottom: 20,
                        height: 48,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xFF6750A4),
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: FloatingBottomBar(
                          items: items4,
                          selectedIndex: 3,
                          liquidGlass: true,
                          debugForceCombinedBackdrop: true,
                          onDestinationSelected: (_) {},
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        // 在最右側「個人」分頁繼續大幅往右拖曳 160px
        final gesture =
            await tester.startGesture(tester.getCenter(find.text('個人')));
        await tester.pump();
        for (var i = 0; i < 8; i++) {
          await gesture.moveBy(const Offset(20, 0));
          await tester.pump(const Duration(milliseconds: 20));
        }

        final glassWidgets = find.descendant(
          of: find.byType(FloatingBottomBar),
          matching: find.byType(LiquidGlass),
        );
        final panelRect = tester.getRect(glassWidgets.first);
        final indicatorRect = tester.getRect(glassWidgets.last);

        // 1. 驗證指示器未越界滑出底欄（右側突出不超過緊湊透鏡倒角範圍）
        expect(
          indicatorRect.right - panelRect.right,
          lessThanOrEqualTo(5.0),
        );

        // 2. 像素讀回驗證：panelRect.right 處不得存在被寫入 _rawBackdropKey 的外陰影灰黑斷層
        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final ByteData bytes = (await tester.runAsync<ByteData?>(() async {
          final img = await boundary.toImage(pixelRatio: 1.0);
          try {
            return await img.toByteData(format: ui.ImageByteFormat.rawRgba);
          } finally {
            img.dispose();
          }
        }))!;

        final imgWidth = boundary.size.width.round();
        final imgHeight = boundary.size.height.round();
        double lumaAt(double lx, double ly) {
          final px = lx.round().clamp(0, imgWidth - 1);
          final py = ly.round().clamp(0, imgHeight - 1);
          final idx = (py * imgWidth + px) * 4;
          return (bytes.getUint8(idx) +
                  bytes.getUint8(idx + 1) +
                  bytes.getUint8(idx + 2)) /
              3.0;
        }

        final centerY = indicatorRect.center.dy;
        // 驗證指示器內側從 tabsBackdrop 外側過渡區 (panelRect.right - 6 .. panelRect.right - 2) 平滑無外陰影斷層
        final innerOverhangA = lumaAt(panelRect.right - 6.0, centerY);
        final innerOverhangB = lumaAt(panelRect.right - 2.0, centerY);
        expect(
          (innerOverhangA - innerOverhangB).abs(),
          lessThan(4.0),
        );
        expect(innerOverhangB, greaterThan(238.0));

        await gesture.up();
        await tester.pumpAndSettle();
      },
    );
  });
}
