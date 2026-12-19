import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material3_expressive_loading_indicator/material3_expressive_loading_indicator.dart'
    as m3;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:esjdev/models/novel.dart';
import 'package:esjdev/screens/category_screen.dart';
import 'package:esjdev/screens/chapter_screen.dart';
import 'package:esjdev/screens/home_screen.dart';
import 'package:esjdev/screens/profile_screen.dart';
import 'package:esjdev/services/app_settings.dart';
import 'package:esjdev/widgets/comment_section.dart';
import 'package:esjdev/widgets/expressive_loading.dart';
import 'package:esjdev/widgets/liquid_glass.dart';
import 'package:esjdev/widgets/liquid_glass_floating_window.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });

  tearDown(() async {
    await AppSettings.setBottomBarStyle(AppSettings.bottomBarClassic);
  });

  group('可全方位拖動液態玻璃懸浮窗與設定聯動', () {
    testWidgets(
      'ExpressiveLoadingView 與 ExpressiveErrorView 與底部欄液態玻璃設定即時聯動',
      (WidgetTester tester) async {
        await AppSettings.setBottomBarStyle(AppSettings.bottomBarClassic);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  const Expanded(
                    child: ExpressiveLoadingView(message: '測試載入懸浮窗'),
                  ),
                  Expanded(
                    child: ExpressiveErrorView(
                      error: Exception('HTTP 503'),
                      onRetry: () {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(find.byType(InteractiveGlassFloatingWindow), findsNWidgets(2));
        expect(find.byType(LiquidGlass), findsNothing);

        await AppSettings.setBottomBarStyle(AppSettings.bottomBarLiquidGlass);
        await tester.pump();

        expect(find.byType(LiquidGlass), findsNWidgets(2));

        await AppSettings.setBottomBarStyle(AppSettings.bottomBarFloating);
        await tester.pump();

        expect(find.byType(LiquidGlass), findsNothing);
      },
    );

    testWidgets(
      'InteractiveGlassFloatingWindow 支援 360° 全方位拖動並在放開後自動彈回原位 (0, 0)',
      (WidgetTester tester) async {
        await AppSettings.setBottomBarStyle(AppSettings.bottomBarLiquidGlass);
        final windowKey = GlobalKey<InteractiveGlassFloatingWindowState>();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: InteractiveGlassFloatingWindow(
                  key: windowKey,
                  child: const Text('可拖動懸浮窗'),
                ),
              ),
            ),
          ),
        );

        final state = windowKey.currentState!;
        expect(state.currentOffset, Offset.zero);

        // 朝右上方斜向拖動
        final g1 = await tester.startGesture(
          tester.getCenter(find.text('可拖動懸浮窗')),
        );
        await tester.pump();
        for (var i = 0; i < 5; i++) {
          await g1.moveBy(const Offset(18, -15));
          await tester.pump(const Duration(milliseconds: 16));
        }

        expect(state.currentOffset.dx, greaterThan(30.0));
        expect(state.currentOffset.dy, lessThan(-25.0));

        // 再朝左下方拖動（全方位轉向）
        for (var i = 0; i < 8; i++) {
          await g1.moveBy(const Offset(-22, 20));
          await tester.pump(const Duration(milliseconds: 16));
        }

        expect(state.currentOffset.dx, lessThan(-20.0));
        expect(state.currentOffset.dy, greaterThan(20.0));

        // 放開手指後以彈簧動畫回到原點 (0, 0)
        await g1.up();
        await tester.pumpAndSettle();

        expect(state.currentOffset.distance, lessThan(0.5));
      },
    );
  });

  group('報錯懸浮窗與載入成功延遲一秒消失驗證', () {
    testWidgets(
      'ExpressiveErrorView 已完全刪除中文 Tips 提示，僅保留報錯資訊與複製／重試選項',
      (WidgetTester tester) async {
        var retried = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ExpressiveErrorView(
                error: Exception('SocketException: Connection timed out'),
                onRetry: () => retried = true,
              ),
            ),
          ),
        );

        expect(
          find.text('SocketException: Connection timed out'),
          findsOneWidget,
        );
        expect(find.text('複製'), findsOneWidget);
        expect(find.text('重試'), findsOneWidget);

        // 確認所有冗餘中文說明與 Tips 已徹底刪除
        expect(find.textContaining('Tips'), findsNothing);
        expect(find.textContaining('中國大陸'), findsNothing);
        expect(find.textContaining('切換域名'), findsNothing);
        expect(find.textContaining('伺服器訪問量過高'), findsNothing);
        expect(find.textContaining('連線或加載失敗'), findsNothing);

        await tester.tap(find.text('重試'));
        await tester.pump();
        expect(retried, isTrue);
      },
    );

    testWidgets(
      'DelayedLoadingOverlay 在成功載入後保留正在載入懸浮窗滿 1 秒再平滑消失，報錯時則立即消失',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: DelayedLoadingOverlay(
                isLoading: true,
                message: '正在載入測試頁面...',
                child: SizedBox.shrink(),
              ),
            ),
          ),
        );

        expect(find.byType(ExpressiveLoadingView), findsOneWidget);
        expect(find.text('正在載入測試頁面...'), findsOneWidget);

        // 載入成功完成：底層內容立即渲染，但懸浮窗保持顯示滿 1 秒
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: DelayedLoadingOverlay(
                isLoading: false,
                hasError: false,
                message: '正在載入測試頁面...',
                child: Center(child: Text('頁面內容已載入')),
              ),
            ),
          ),
        );

        expect(find.text('頁面內容已載入'), findsOneWidget);
        expect(find.byType(ExpressiveLoadingView), findsOneWidget);

        // 經過 500ms 與 950ms 時仍在顯示（尚未滿 1 秒）
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(ExpressiveLoadingView), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 450));
        expect(find.byType(ExpressiveLoadingView), findsOneWidget);

        // 滿 1000ms 並完成 220ms 退場動畫後消失
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(ExpressiveLoadingView), findsNothing);
        expect(find.text('頁面內容已載入'), findsOneWidget);

        // 重新載入並發生錯誤時，不延遲、立即切換顯示報錯懸浮窗
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: DelayedLoadingOverlay(
                isLoading: true,
                message: '正在重新載入...',
                child: SizedBox.shrink(),
              ),
            ),
          ),
        );
        expect(find.byType(ExpressiveLoadingView), findsOneWidget);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: DelayedLoadingOverlay(
                isLoading: false,
                hasError: true,
                message: '正在重新載入...',
                child: ExpressiveErrorView(error: 'HTTP 500'),
              ),
            ),
          ),
        );
        expect(find.byType(ExpressiveLoadingView), findsNothing);
        expect(find.text('HTTP 500'), findsOneWidget);
      },
    );
  });

  group('章節閱讀器 Material Expressive 可收合懸浮選單與完整標題懸浮窗', () {
    testWidgets(
      '簡繁原切換、字體縮放與評論收進彈出式懸浮選單，點擊章節名稱彈出同款完整標題懸浮窗',
      (WidgetTester tester) async {
        await AppSettings.setBottomBarStyle(AppSettings.bottomBarLiquidGlass);
        const fullTitle =
            '第十七話 在無盡星海彼端折射出的液態玻璃光芒與超長章節完整名稱顯示驗證';

        await tester.pumpWidget(
          const MaterialApp(
            home: ChapterScreen(
              novelTitle: '測試作品名稱',
              chapter: NovelChapter(
                title: fullTitle,
                content: '這是一段章節正文內容：時間、戰鬥、勝利、歸來。',
                url: '',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 預設收合狀態下，簡繁切換與字體按鈕皆不在畫面頂欄直接裸露
        expect(find.byKey(const ValueKey('chapter_tools_floating_window')), findsNothing);
        expect(find.byKey(const ValueKey('chapter_title_floating_window')), findsNothing);

        // 1. 點擊右上角工具選單按鈕展開懸浮窗
        await tester.tap(find.byKey(const ValueKey('chapter_tools_trigger')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('chapter_tools_floating_window')),
          findsOneWidget,
        );
        expect(find.byType(LiquidGlass), findsOneWidget);
        expect(find.text('17'), findsOneWidget);

        // 切換為簡體並放大字體
        await tester.tap(find.text('简'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('这是一段章节正文内容：时间、战斗、胜利、归来。'),
          findsOneWidget,
        );

        await tester.tap(find.byIcon(Icons.text_increase_rounded));
        await tester.pumpAndSettle();
        expect(find.text('18'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.text_decrease_rounded));
        await tester.pumpAndSettle();
        expect(find.text('17'), findsOneWidget);

        // 2. 點擊頂欄章節名稱：自動收合工具選單並彈出同款完整標題懸浮窗
        await tester.tap(find.byKey(const ValueKey('chapter_title_trigger')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('chapter_tools_floating_window')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('chapter_title_floating_window')),
          findsOneWidget,
        );

        final fullTitleText = tester.widget<Text>(
          find.byKey(const ValueKey('chapter_full_title_text')),
        );
        expect(fullTitleText.maxLines, isNull);
        expect(fullTitleText.overflow, isNull);
        expect(
          fullTitleText.data,
          equals('第十七话 在无尽星海彼端折射出的液态玻璃光芒与超长章节完整名称显示验证'),
        );

        // 點擊收合按鈕關閉完整標題懸浮窗
        await tester.tap(find.byIcon(Icons.keyboard_arrow_up_rounded));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('chapter_title_floating_window')),
          findsNothing,
        );
      },
    );

    testWidgets(
      '點擊收合懸浮工具選單時正確觸發漸變縮放收合動畫，不會因 Stack 重建失去狀態關聯',
      (WidgetTester tester) async {
        await AppSettings.setBottomBarStyle(AppSettings.bottomBarLiquidGlass);

        await tester.pumpWidget(
          const MaterialApp(
            home: ChapterScreen(
              novelTitle: '測試作品',
              chapter: NovelChapter(
                title: '收合動畫驗證章節',
                content: '正文內容測試。',
                url: '',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 展開工具選單
        await tester.tap(find.byKey(const ValueKey('chapter_tools_trigger')));
        await tester.pumpAndSettle();

        final toolsFinder = find.byKey(
          const ValueKey('chapter_tools_floating_window'),
        );
        expect(toolsFinder, findsOneWidget);

        // 點擊選單內收合按鈕
        await tester.tap(find.byIcon(Icons.keyboard_arrow_up_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));

        // 收合動畫進行中（80ms）：視窗必須仍在樹上以漸變淡出與縮放，不可瞬間消失
        expect(toolsFinder, findsOneWidget);
        final opacityWidget = tester.widget<Opacity>(
          find.ancestor(of: toolsFinder, matching: find.byType(Opacity)).first,
        );
        expect(opacityWidget.opacity, greaterThan(0.1));
        expect(opacityWidget.opacity, lessThan(0.95));

        // 動畫結束後完全收合卸載
        await tester.pumpAndSettle();
        expect(toolsFinder, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '懸浮工具選單中的向上與向下圖示按鈕可快速拉到底部或回到頂部',
      (WidgetTester tester) async {
        final longContent = List.generate(
          60,
          (i) => '第 ${i + 1} 段章節正文內容，用於驗證快速回到頂部與快速拉到底部功能。',
        ).join('\n\n');

        await tester.pumpWidget(
          MaterialApp(
            home: ChapterScreen(
              novelTitle: '測試作品',
              chapter: NovelChapter(
                title: '長章節捲動測試',
                content: longContent,
                url: '',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final scrollableState = tester.state<ScrollableState>(
          find.descendant(
            of: find.byType(ChapterScreen),
            matching: find.byType(Scrollable),
          ).first,
        );
        expect(scrollableState.position.pixels, equals(0.0));
        expect(scrollableState.position.maxScrollExtent, greaterThan(200.0));

        // 展開懸浮工具選單並點擊向下圖示按鈕 -> 快速捲動到底部
        await tester.tap(find.byKey(const ValueKey('chapter_tools_trigger')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('chapter_scroll_bottom_button')));
        await tester.pumpAndSettle();

        expect(
          scrollableState.position.pixels,
          closeTo(scrollableState.position.maxScrollExtent, 1.0),
        );

        // 再次展開懸浮工具選單並點擊向上圖示按鈕 -> 快速回到頂部
        await tester.tap(find.byKey(const ValueKey('chapter_tools_trigger')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('chapter_scroll_top_button')));
        await tester.pumpAndSettle();

        expect(scrollableState.position.pixels, closeTo(0.0, 1.0));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('全站下拉重新載入與移除重新載入圖示驗證', () {
    testWidgets(
      'ExpressiveRefreshIndicator 閒置時不掛載動畫，下拉觸發時顯示同款 Material Expressive 指示器並聯動液態玻璃',
      (WidgetTester tester) async {
        await AppSettings.setBottomBarStyle(AppSettings.bottomBarLiquidGlass);
        var refreshCount = 0;
        Completer<void>? completer;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ExpressiveRefreshIndicator(
                onRefresh: () {
                  refreshCount++;
                  completer = Completer<void>();
                  return completer!.future;
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 120, child: Center(child: Text('列表首項'))),
                  ],
                ),
              ),
            ),
          ),
        );

        // 閒置時未掛載多邊形指示器，無背景計時器
        expect(find.byType(m3.ExpressiveLoadingIndicator), findsNothing);

        // 向下拖曳超過觸發距離後放開
        await tester.drag(find.byType(ListView), const Offset(0, 220));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(refreshCount, equals(1));
        expect(find.byType(m3.ExpressiveLoadingIndicator), findsOneWidget);
        expect(find.byType(LiquidGlass), findsOneWidget);

        // 切換為經典樣式後指示器同步退回實心膠囊
        await AppSettings.setBottomBarStyle(AppSettings.bottomBarClassic);
        await tester.pump();
        expect(find.byType(LiquidGlass), findsNothing);
        expect(find.byType(m3.ExpressiveLoadingIndicator), findsOneWidget);

        // 刷新完成並退場後完全卸載指示器
        completer!.complete();
        await tester.pump();
        await tester.pumpAndSettle();
        expect(find.byType(m3.ExpressiveLoadingIndicator), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '各頁面皆已移除頂欄／評論區重新載入圖示按鈕並改用 ExpressiveRefreshIndicator',
      (WidgetTester tester) async {
        // 1. 首頁
        await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
        await tester.pump();
        expect(find.byIcon(Icons.refresh), findsNothing);
        expect(find.byType(ExpressiveRefreshIndicator), findsOneWidget);
        await tester.pumpAndSettle();

        // 2. 已下載小說頁
        await tester.pumpWidget(
          const MaterialApp(home: DownloadedNovelsScreen()),
        );
        await tester.pump();
        expect(find.byIcon(Icons.refresh), findsNothing);
        expect(find.byType(ExpressiveRefreshIndicator), findsOneWidget);

        // 3. 個人專區
        const testProfile = UserProfile(
          name: '測試會員',
          uid: '12345',
          level: 'A級 Lv10',
          exp: '1000 exp',
          regDate: '2024-01-01',
        );
        await tester.pumpWidget(
          const MaterialApp(
            home: ProfileTab(initialProfile: testProfile),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.refresh), findsNothing);
        expect(find.byType(ExpressiveRefreshIndicator), findsOneWidget);

        // 4. 我的回覆列表頁
        await tester.pumpWidget(
          const MaterialApp(
            home: UserListScreen(
              title: '我的回覆',
              path: '/my/reply',
              emptyMessage: '尚無回覆',
              initialItems: [
                UserListItem(
                  title: '逆天',
                  url: 'https://www.esjzone.cc/forum/1/2.html',
                  subtitle: '主旨: 測試主旨',
                  date: '2026-12-05 10:28:06',
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.refresh), findsNothing);
        expect(find.byType(ExpressiveRefreshIndicator), findsOneWidget);

        // 5. 評論區元件不再顯示獨立重新整理圖示按鈕
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CommentSection(
                  pageUrl: 'https://www.esjzone.cc/detail/1.html',
                  dataType: 'books',
                  forumId: '1',
                  comments: const [],
                  onRefreshComments: () async {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byIcon(Icons.refresh), findsNothing);
        expect(find.byTooltip('重新整理評論'), findsNothing);
      },
    );
  });
}
