import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material3_expressive_loading_indicator/material3_expressive_loading_indicator.dart'
    as m3;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:esjdev/models/novel.dart';
import 'package:esjdev/screens/category_screen.dart';
import 'package:esjdev/screens/profile_screen.dart';
import 'package:esjdev/screens/settings_screen.dart';
import 'package:esjdev/services/app_settings.dart';
import 'package:esjdev/services/esjzone_service.dart';
import 'package:esjdev/services/ts_filter_service.dart';
import 'package:esjdev/widgets/expressive_loading.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    TsFilterService.resetForTest();
  });

  tearDown(() async {
    await AppSettings.setHideTs(false);
    await AppSettings.setShowAdult(false);
    TsFilterService.resetForTest();
  });

  group('1. 下拉刷新可重複觸發多次不會卡死', () {
    testWidgets(
      '連續三次下拉刷新、滑動列表後再次下拉、以及未拉滿取消後再下拉皆可正常觸發',
      (WidgetTester tester) async {
        var refreshCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ExpressiveRefreshIndicator(
                onRefresh: () async {
                  refreshCount++;
                  await Future<void>.delayed(const Duration(milliseconds: 20));
                },
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: 30,
                  itemBuilder: (_, i) => ListTile(title: Text('項目 $i')),
                ),
              ),
            ),
          ),
        );

        // 第 1 次完整下拉刷新
        await tester.drag(find.byType(ListView), const Offset(0, 220));
        await tester.pumpAndSettle();
        expect(refreshCount, equals(1));
        expect(find.byType(m3.ExpressiveLoadingIndicator), findsNothing);

        // 先向下捲動列表 300px，再滑回頂部（僅超出頂部 20px，未達觸發門檻）
        await tester.drag(find.byType(ListView), const Offset(0, -300));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView), const Offset(0, 320));
        await tester.pumpAndSettle();
        expect(refreshCount, equals(1));

        // 第 2 次完整下拉刷新
        await tester.drag(find.byType(ListView), const Offset(0, 220));
        await tester.pumpAndSettle();
        expect(refreshCount, equals(2));
        expect(find.byType(m3.ExpressiveLoadingIndicator), findsNothing);

        // 短距離下拉未達門檻並放開（觸發 _cancelDrag），之後仍可第 3 次刷新
        await tester.drag(find.byType(ListView), const Offset(0, 30));
        await tester.pumpAndSettle();
        expect(refreshCount, equals(2));

        // 第 3 次完整下拉刷新
        await tester.drag(find.byType(ListView), const Offset(0, 220));
        await tester.pumpAndSettle();
        expect(refreshCount, equals(3));
        expect(find.byType(m3.ExpressiveLoadingIndicator), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('2. 我的收藏分頁與 HTML 解析', () {
    test('parseBootpagInfo 正確解析我的收藏、list-11 與 tags-01/TS 分頁資訊', () {
      const favScript = '''
      <ul class="pagination bootpag">
        <li data-lp="1" class="active"><a href="/my/favorite/1">1</a></li>
        <li data-lp="2"><a href="/my/favorite/2">2</a></li>
        <li data-lp="3"><a href="/my/favorite/3">3</a></li>
      </ul>
      <script>
      \$(document).ready(function() {
        \$('#page-selection').bootpag({ total: 3, page: 1, maxVisible: 10, href: "/my/favorite/{{number}}", leaps: false });
      });
      </script>
      ''';
      final favInfo = EsjzoneService.parseBootpagInfo(favScript);
      expect(favInfo.currentPage, equals(1));
      expect(favInfo.totalPages, equals(3));
      expect(favInfo.hrefTemplate, equals('/my/favorite/{{number}}'));

      const listScript = '''
      <script>
      var page_key = 'list';
      \$(document).ready(function() {
        \$('#page-selection').bootpag({ total: 72, page: 2, maxVisible: 10, href: "/list-11/{{number}}.html", leaps: false });
      });
      </script>
      ''';
      final listInfo = EsjzoneService.parseBootpagInfo(listScript);
      expect(listInfo.currentPage, equals(2));
      expect(listInfo.totalPages, equals(72));
      expect(listInfo.hrefTemplate, equals('/list-11/{{number}}.html'));
    });

    test('parseTableNovels 完整解析 /my/favorite 真實表格結構（最新、最後觀看、更新日期）', () {
      const sampleFavHtml = '''
      <table class="table">
        <tbody>
          <tr>
            <td>
              <div class="product-item">
                <div class="product-info">
                  <h5 class="product-title"><a href="/detail/1739364078.html">坏结局之后的世界</a></h5>
                  <div class="book-ep">
                    <div class="mr-3">最新：<a href="https://www.esjzone.cc/forum/1739364078/634957.html">【新译】第254话 心头的软肋</a></div>
                    <div>最後觀看：【新译】第204话 自私的国家</div>
                  </div>
                  <div class="book-update">更新日期：2026-12-12 18:21</div>
                </div>
              </div>
            </td>
          </tr>
          <tr>
            <td>
              <div class="product-item">
                <div class="product-info">
                  <div class="product-badge top">18+</div>
                  <h5 class="product-title"><a href="/detail/1790471516.html">測試成人收藏作品</a></h5>
                  <div class="book-ep">
                    <div class="mr-3">最新：<a href="https://www.esjzone.cc/forum/1790471516/626194.html">第81話 標題含空白</a></div>
                    <div></div>
                  </div>
                  <div class="book-update">更新日期：2026-11-28 20:58</div>
                </div>
              </div>
            </td>
          </tr>
        </tbody>
      </table>
      ''';

      final novels = EsjzoneService.parseTableNovels(sampleFavHtml);
      expect(novels.length, equals(2));

      expect(novels[0].title, equals('坏结局之后的世界'));
      expect(novels[0].lastChapter, equals('【新译】第254话 心头的软肋'));
      expect(novels[0].description, equals('【新译】第204话 自私的国家'));
      expect(novels[0].updateDate, equals('2026-12-12 18:21'));
      expect(novels[0].hasR18Tag, isFalse);

      expect(novels[1].title, equals('測試成人收藏作品'));
      expect(novels[1].lastChapter, equals('第81話 標題含空白'));
      expect(novels[1].updateDate, equals('2026-11-28 20:58'));
      expect(novels[1].hasR18Tag, isTrue);
    });

    testWidgets('FavoritesScreen 顯示原站排序選單與總數，並受 TS 隱藏設定即時過濾',
        (WidgetTester tester) async {
      TsFilterService.setTsNovelIdsForTest({'1002'});

      await tester.pumpWidget(
        const MaterialApp(
          home: FavoritesScreen(
            initialNovels: [
              Novel(
                title: '一般收藏小說',
                coverUrl: '',
                url: 'https://www.esjzone.cc/detail/1001.html',
                views: 0,
                likes: 0,
                isAdult: false,
                lastChapter: '第10話',
                updateDate: '2026-12-12 18:21',
              ),
              Novel(
                title: '含有TS標籤的收藏小說',
                coverUrl: '',
                url: 'https://www.esjzone.cc/detail/1002.html',
                views: 0,
                likes: 0,
                isAdult: false,
                lastChapter: '第20話',
                updateDate: '2026-12-13 10:00',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('最新收藏'), findsOneWidget);
      expect(find.text('共 2 本'), findsOneWidget);
      expect(find.text('一般收藏小說'), findsOneWidget);
      expect(find.text('含有TS標籤的收藏小說'), findsOneWidget);

      await AppSettings.setHideTs(true);
      await tester.pumpAndSettle();

      expect(find.text('共 1 本'), findsOneWidget);
      expect(find.text('一般收藏小說'), findsOneWidget);
      expect(find.text('含有TS標籤的收藏小說'), findsNothing);

      await AppSettings.setHideTs(false);
      await tester.pumpAndSettle();

      expect(find.text('共 2 本'), findsOneWidget);
      expect(find.text('含有TS標籤的收藏小說'), findsOneWidget);
    });
  });

  group('3. 首頁欄目二級頁面與原站類型篩選／排序規則', () {
    test('buildListUrl 與 parseListUrlConfig 完全對齊原站 URL 規則', () {
      expect(
        EsjzoneService.buildListUrl(
          pageKey: 'list',
          categoryCode: '1',
          sortCode: '1',
          page: 1,
        ),
        equals('https://www.esjzone.cc/list-11/'),
      );
      expect(
        EsjzoneService.buildListUrl(
          pageKey: 'list',
          categoryCode: '2',
          sortCode: '4',
          page: 3,
        ),
        equals('https://www.esjzone.cc/list-24/3.html'),
      );
      expect(
        EsjzoneService.buildListUrl(
          pageKey: 'tags',
          categoryCode: '1',
          sortCode: '7',
          tag: 'R18',
          page: 2,
        ),
        equals('https://www.esjzone.cc/tags-17/R18/2.html'),
      );

      final cfgList = EsjzoneService.parseListUrlConfig('/list-21/');
      expect(cfgList.supportsFilterAndSort, isTrue);
      expect(cfgList.pageKey, equals('list'));
      expect(cfgList.categoryCode, equals('2'));
      expect(cfgList.sortCode, equals('1'));

      final cfgTags = EsjzoneService.parseListUrlConfig('/tags-01/R18/');
      expect(cfgTags.supportsFilterAndSort, isTrue);
      expect(cfgTags.pageKey, equals('tags'));
      expect(cfgTags.categoryCode, equals('0'));
      expect(cfgTags.sortCode, equals('1'));
      expect(cfgTags.tag, equals('R18'));

      final cfgPlainTags = EsjzoneService.parseListUrlConfig('/tags/R18/');
      expect(cfgPlainTags.supportsFilterAndSort, isTrue);
      expect(cfgPlainTags.pageKey, equals('tags'));
      expect(cfgPlainTags.tag, equals('R18'));

      final cfgUpdate = EsjzoneService.parseListUrlConfig('/update/');
      expect(cfgUpdate.supportsFilterAndSort, isFalse);
    });

    testWidgets('CategoryNovelsScreen 支援類型篩選（全部/日輕/原創/韓輕）與 8 種原站排序切換',
        (WidgetTester tester) async {
      final fetchedUrls = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: CategoryNovelsScreen(
            category: const CategoryItem(
              name: '翻譯小說',
              url: '/list-11/',
              isAdult: false,
            ),
            pageFetcher: (url, {int page = 1, String? hrefTemplate}) async {
              fetchedUrls.add('$url?page=$page');
              return PaginatedNovels(
                novels: [
                  Novel(
                    title: '載入結果($url)',
                    coverUrl: '',
                    url: 'https://www.esjzone.cc/detail/3001.html',
                    views: 100,
                    likes: 10,
                    isAdult: false,
                  ),
                ],
                currentPage: page,
                totalPages: 2,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 初始應載入 /list-11/（日輕 + 最新更新）
      expect(fetchedUrls, contains('https://www.esjzone.cc/list-11/?page=1'));
      expect(find.byKey(const ValueKey('category_filter_0')), findsOneWidget);
      expect(find.byKey(const ValueKey('category_filter_1')), findsOneWidget);
      expect(find.byKey(const ValueKey('category_filter_2')), findsOneWidget);
      expect(find.byKey(const ValueKey('category_filter_3')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('category_sort_dropdown')),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.refresh), findsNothing);

      // 切換類型為「原創 (2)」-> 應請求 /list-21/
      await tester.tap(find.byKey(const ValueKey('category_filter_2')));
      await tester.pumpAndSettle();
      expect(fetchedUrls.last, equals('https://www.esjzone.cc/list-21/?page=1'));

      // 切換排序為「最多觀看 (4)」-> 應請求 /list-24/
      await tester.tap(find.byKey(const ValueKey('category_sort_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('最多觀看').last);
      await tester.pumpAndSettle();
      expect(fetchedUrls.last, equals('https://www.esjzone.cc/list-24/?page=1'));
    });
  });

  group('4. 偏好設定隱藏含有 TS 標籤的小說', () {
    test('Novel.hasTsTag 精確比對 TS 標籤且不誤判英文單字', () {
      const tsNovel = Novel(
        title: '異世界冒險',
        coverUrl: '',
        url: 'https://www.esjzone.cc/detail/1.html',
        views: 0,
        likes: 0,
        isAdult: false,
        tags: ['奇幻', 'ts'],
      );
      const artsNovel = Novel(
        title: 'Arts & Stats',
        coverUrl: '',
        url: 'https://www.esjzone.cc/detail/2.html',
        views: 0,
        likes: 0,
        isAdult: false,
        tags: ['Arts', 'Stats'],
      );

      expect(tsNovel.hasTsTag, isTrue);
      expect(artsNovel.hasTsTag, isFalse);
    });

    test('TsFilterService.filterVisibleNovels 開啟時隱藏含 TS 標籤與已索引作品，關閉後正常顯示',
        () {
      TsFilterService.setTsNovelIdsForTest({'5002'});

      const list = [
        Novel(
          title: '普通小說',
          coverUrl: '',
          url: 'https://www.esjzone.cc/detail/5001.html',
          views: 0,
          likes: 0,
          isAdult: false,
        ),
        Novel(
          title: '標題沒寫但索引有TS的作品',
          coverUrl: '',
          url: 'https://www.esjzone.cc/detail/5002.html',
          views: 0,
          likes: 0,
          isAdult: false,
        ),
        Novel(
          title: '詳情帶有TS標籤的作品',
          coverUrl: '',
          url: 'https://www.esjzone.cc/detail/5003.html',
          views: 0,
          likes: 0,
          isAdult: false,
          tags: ['TS', '轉生'],
        ),
      ];

      final hidden = TsFilterService.filterVisibleNovels(
        list,
        showAdult: true,
        hideTs: true,
      );
      expect(hidden.map((e) => e.title), equals(['普通小說']));

      final shown = TsFilterService.filterVisibleNovels(
        list,
        showAdult: true,
        hideTs: false,
      );
      expect(shown.length, equals(3));
    });

    testWidgets('SettingsScreen 提供「隱藏含有 TS 標籤的小說」開關並持久化狀態',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: SettingsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final switchFinder =
          find.byKey(const ValueKey('settings_hide_ts_switch'));
      await tester.scrollUntilVisible(
        switchFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(switchFinder, findsOneWidget);
      expect(AppSettings.hideTsNotifier.value, isFalse);

      await tester.tap(switchFinder);
      await tester.pump();
      expect(AppSettings.hideTsNotifier.value, isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('app_hide_ts'), isTrue);

      await tester.tap(switchFinder);
      await tester.pump();
      expect(AppSettings.hideTsNotifier.value, isFalse);
      expect(prefs.getBool('app_hide_ts'), isFalse);
    });
  });
}
