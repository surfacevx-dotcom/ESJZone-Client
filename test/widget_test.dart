import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:esjdev/models/novel.dart';
import 'package:esjdev/screens/login_screen.dart';
import 'package:esjdev/services/app_settings.dart';
import 'package:esjdev/services/esjzone_service.dart';
import 'package:esjdev/widgets/comment_section.dart';
import 'package:esjdev/widgets/novel_cover.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Requirement 1: 登入介面調整', () {
    testWidgets('LoginScreen 顯示簡潔登入表單，已移除冗餘提示文字與直接瀏覽按鈕', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: LoginScreen(),
        ),
      );

      // 驗證有顯示 ESJZone 標題
      expect(find.text('ESJZone'), findsOneWidget);
      // 驗證已刪除冗餘說明文字
      expect(find.textContaining('解鎖全部內容'), findsNothing);
      // 驗證有 Email 與密碼輸入框
      expect(find.byType(TextField), findsNWidgets(2));
      // 驗證有登入按鈕
      expect(find.text('立即登入'), findsOneWidget);
      // 驗證已刪除暫不登入直接瀏覽按鈕
      expect(find.text('暫不登入，直接瀏覽'), findsNothing);
    });
  });

  group('Requirement 2: 封面驗證與無封面小說佔位組件無溢出', () {
    test('無效或非小說封面應返回 false，絕不關聯其他頭像或圖示', () {
      expect(NovelCover.isValidCoverUrl(''), isFalse);
      expect(NovelCover.isValidCoverUrl(null), isFalse);
      expect(NovelCover.isValidCoverUrl('https://www.esjzone.cc/assets/img/empty.jpg'), isFalse);
      expect(NovelCover.isValidCoverUrl('https://www.esjzone.cc/uploads/avatar/141/140123.jpg'), isFalse);
      expect(NovelCover.isValidCoverUrl('https://www.esjzone.cc/assets/img/discord_logo.png'), isFalse);
      expect(NovelCover.isValidCoverUrl('https://img.kookapp.cn/assets/2023-01/rhv1ugUjQw0dd0ef.png'), isFalse);
      expect(NovelCover.isValidCoverUrl('https://images.novelpia.com/cover/123.jpg'), isTrue);
    });

    testWidgets('在小尺寸 (50x70) 下正確渲染佔位組件且絕不發生 RenderFlex overflow', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 50,
                height: 70,
                child: NovelCover(
                  coverUrl: '',
                  title: '超長小說標題測試用來檢測是否有RenderFlex溢出',
                  width: 50,
                  height: 70,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.auto_stories_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('低流量模式開啟時停止載入網路圖片', (WidgetTester tester) async {
      AppSettings.dataSaverNotifier.value = true;

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: NovelCover(
              coverUrl: 'https://images.novelpia.com/cover/123.jpg',
              title: '低流量模式測試',
              width: 100,
              height: 140,
            ),
          ),
        ),
      );

      // 低流量模式下應直接顯示佔位圖示，而不建立 Image.network
      expect(find.byIcon(Icons.auto_stories_rounded), findsOneWidget);

      AppSettings.dataSaverNotifier.value = false;
    });
  });

  group('小說詳細資料模型包含分區、作者、生肉地址、標籤', () {
    test('Novel 支援 category, rawUrl, tags, wordCount, updateDate 等全部詳細元資料', () {
      const novel = Novel(
        title: '只有我上过魔法学院所以去爬塔',
        coverUrl: 'https://images.novelpia.com/cover/123.jpg',
        url: 'https://www.esjzone.cc/detail/1792987261.html',
        views: 3288,
        likes: 140,
        isAdult: false,
        author: '코로야고',
        category: '韓輕',
        rawUrl: 'https://novelpia.com/novel/423314',
        wordCount: '140,904',
        updateDate: '2026-11-01',
        tags: ['现代奇幻', '爬塔', 'TS', '猎人', '学院'],
      );

      expect(novel.category, equals('韓輕'));
      expect(novel.author, equals('코로야고'));
      expect(novel.rawUrl, equals('https://novelpia.com/novel/423314'));
      expect(novel.tags, contains('爬塔'));
      expect(novel.tags.length, equals(5));
      expect(novel.wordCount, equals('140,904'));
      expect(novel.updateDate, equals('2026-11-01'));
    });
  });

  group('設定與偏好管理', () {
    test('AppSettings 支援深色/淺色/跟隨系統，成人內容與低流量模式', () {
      AppSettings.themeModeNotifier.value = ThemeMode.dark;
      expect(AppSettings.themeModeNotifier.value, equals(ThemeMode.dark));

      AppSettings.showAdultNotifier.value = true;
      expect(AppSettings.showAdultNotifier.value, isTrue);

      AppSettings.dataSaverNotifier.value = true;
      expect(AppSettings.dataSaverNotifier.value, isTrue);

      // 復原
      AppSettings.themeModeNotifier.value = ThemeMode.system;
      AppSettings.showAdultNotifier.value = false;
      AppSettings.dataSaverNotifier.value = false;
    });
  });

  group('R18 標籤識別與首頁 R18 分類解析', () {
    test('正確識別卡片上的 18+ 徽章與 R18 標籤，並在關閉時屏蔽、開啟時分類為 翻譯小說（R18） 與 原創小說（R18）', () {
      const mockHomeHtml = '''
      <html>
      <body>
        <h3 class="widget-title">最新更新（翻譯小說）</h3>
        <div class="row">
          <div class="card mb-30" title="一般翻譯作品">
            <a class="card-img-tiles" href="/detail/1001.html"></a>
            <div class="card-body">
              <h5 class="card-title"><a href="/detail/1001.html">一般翻譯作品</a></h5>
            </div>
          </div>
        </div>
        <h3 class="widget-title">翻譯小說（R18）</h3>
        <div class="row">
          <div class="card mb-30" title="成人翻譯作品">
            <div class="product-badge top">18+</div>
            <a class="card-img-tiles" href="/detail/1002.html"></a>
            <div class="card-body">
              <h5 class="card-title"><a href="/detail/1002.html">成人翻譯作品</a></h5>
            </div>
          </div>
        </div>
        <h3 class="widget-title">最新更新（原創小說）</h3>
        <div class="row">
          <div class="card mb-30" title="一般原創作品">
            <a class="card-img-tiles" href="/detail/2001.html"></a>
            <div class="card-body">
              <h5 class="card-title"><a href="/detail/2001.html">一般原創作品</a></h5>
            </div>
          </div>
          <div class="card mb-30" title="帶徽章原創作品">
            <div class="product-badge top">18+</div>
            <a class="card-img-tiles" href="/detail/2002.html"></a>
            <div class="card-body">
              <h5 class="card-title"><a href="/detail/2002.html">帶徽章原創作品</a></h5>
            </div>
          </div>
        </div>
      </body>
      </html>
      ''';

      final homeData = EsjzoneService.parseHomeData(mockHomeHtml);
      expect(homeData.recentlyUpdateTranslated.first.hasR18Tag, isFalse);
      expect(homeData.recentlyUpdateTranslatedR18.length, equals(1));
      expect(homeData.recentlyUpdateTranslatedR18.first.title, equals('成人翻譯作品'));
      expect(homeData.recentlyUpdateTranslatedR18.first.hasR18Tag, isTrue);

      // 帶 18+ 徽章的原創作品應被標記為 hasR18Tag = true，且自動補充至 recentlyUpdateOriginalR18
      final filteredOrig = homeData.recentlyUpdateOriginal.where((b) => !b.hasR18Tag).toList();
      expect(filteredOrig.length, equals(1));
      expect(filteredOrig.first.title, equals('一般原創作品'));
      expect(homeData.recentlyUpdateOriginalR18.length, equals(1));
      expect(homeData.recentlyUpdateOriginalR18.first.title, equals('帶徽章原創作品'));
    });
  });

  group('小說詳細頁面章節列表過濾論壇與站方公告', () {
    test('parseNovelDetail 在 #offcanvas-wrapper 內正確提取 #chapterList 的真實章節，排除導覽列論壇、站方公告、側邊欄最新討論', () {
      const mockDetailHtml = '''
      <html>
      <body>
        <div class="offcanvas-container" id="mobile-menu">
          <nav class="offcanvas-menu">
            <ul class="menu">
              <li><span><a href="/forum/">論壇</a></span></li>
              <li><span><a href="/forum/1584622376/1585970655/">站方公告</a></span></li>
            </ul>
          </nav>
        </div>
        <header class="navbar navbar-sticky">
          <nav class="site-menu">
            <ul>
              <li><a href="/forum/"><span>論壇</span></a></li>
              <li><a href="/forum/1584622376/1585970655/"><span>站方公告</span></a></li>
            </ul>
          </nav>
        </header>
        <div class="offcanvas-wrapper" id="">
          <section class="container">
            <div class="row">
              <div class="col-xl-9 col-lg-8 p-r-30">
                <div class="col-md-9 book-detail">
                  <h2 class="p-t-10 text-normal">測試小說標題</h2>
                  <div class="sp-buttons">
                    <a href="/forum/1584622325/1793449185/" class="btn btn-info btn-forum">前往論壇</a>
                  </div>
                </div>
                <section class="widget widget-tags">
                  <h3 class="widget-title">內容標籤</h3>
                  <a class="tag" href="/tags/奇幻/">奇幻</a>
                  <a class="tag" href="/tags/R18/">R18</a>
                </section>
                <div class="tab-content">
                  <div class="tab-pane fade active show" id="integration" role="tabpanel">
                    <div id="chapterList">
                      <a href="https://www.esjzone.cc/forum/1793449185/608295.html" data-title="第一章 啟程"><p>第一章 啟程</p></a>
                      <a href="https://www.esjzone.cc/forum/1793449185/608296.html" data-title="第二章 冒險"><p>第二章 冒險</p></a>
                    </div>
                  </div>
                </div>
              </div>
              <div class="col-xl-3 col-lg-4">
                <aside class="sidebar sidebar-offcanvas">
                  <section class="widget widget-categories">
                    <ul>
                      <li><a href="/forum/9999999999/111111.html">其他小說的最新討論</a></li>
                    </ul>
                  </section>
                </aside>
              </div>
            </div>
          </section>
        </div>
      </body>
      </html>
      ''';

      final novel = EsjzoneService.parseNovelDetail(
        mockDetailHtml,
        fallbackUrl: 'https://www.esjzone.cc/detail/1793449185.html',
      );

      expect(novel.title, equals('測試小說標題'));
      expect(novel.hasR18Tag, isTrue);
      expect(novel.chapters.length, equals(2));
      expect(novel.chapters[0].title, equals('第一章 啟程'));
      expect(novel.chapters[1].title, equals('第二章 冒險'));
      expect(novel.chapters.any((c) => c.title.contains('論壇')), isFalse);
      expect(novel.chapters.any((c) => c.title.contains('站方公告')), isFalse);
      expect(novel.chapters.any((c) => c.title.contains('最新討論')), isFalse);
    });
  });

  group('小說詳細頁面與每一話下方評論解析及「你的回應」插入圖片功能', () {
    test('parseChapterDetail 與 parseComments 正確解析評論、引用回覆、貼吧表情與圖床圖片', () {
      const mockChapterHtml = '''
      <html>
      <body>
        <div class="col-xl-9 col-lg-8 p-r-30">
          <h2>第01話 測試章節</h2>
          <div class="single-post-meta">
            <div class="column"><i class="icon-feather"></i> 測試譯者 2026-11-02 12:30</div>
            <div class="column"><span id="likes">15</span> <span id="file-text">3,500</span></div>
          </div>
          <div class="forum-content">
            <p>這是第一段正文。</p>
            <p>這是第二段正文。</p>
          </div>
          <section class="comments-section comments-page-1" id="comments">
            <div class="comment" id="comment-8801">
              <div class="comment-author-ava">
                <a href="/my/profile?uid=27709">
                  <div class="lazyload-author-ava" data-src="/uploads/avatar/28/27709.jpg"></div>
                </a>
              </div>
              <div class="comment-body">
                <div class="comment-header">
                  <i class="icon-feather"></i>
                  <h4 class="comment-title">測試讀者A</h4>
                  <div class="column">
                    <span class="comment-meta comment-floor">#1</span>
                    <span class="comment-meta">2026-11-02 13:00</span>
                  </div>
                </div>
                <blockquote>測試引用內容 #0</blockquote>
                <p class="comment-text">
                  感謝翻譯！<span class="fr-emoticon fr-deletable fr-emoticon-img" style="background: url(/assets/img/teiba/tb25.png);background-repeat: no-repeat;">&nbsp;&nbsp;&nbsp;&nbsp;</span>
                  <img src="https://i.imgur.com/test123.jpg" class="fr-fic fr-dib">
                </p>
                <div class="comment-footer">
                  <div class="column">
                    <a href="javascript:void(0);" class="reply-link m-r-10 forum_del" data-comment="8801">刪除</a>
                    <a href="javascript:void(0);" class="reply-link m-r-10 forum_report" data-comment="8801">檢舉</a>
                    <a href="javascript:void(0);" class="reply-link forum_reply" data-comment="8801-27709">回覆</a>
                  </div>
                </div>
              </div>
            </div>
          </section>
          <input type="hidden" name="data" value="forum">
          <input type="hidden" name="forum_id" value="608295">
        </div>
      </body>
      </html>
      ''';

      final detail = EsjzoneService.parseChapterDetail(
        mockChapterHtml,
        fallbackUrl: 'https://www.esjzone.cc/forum/1767013674/608295.html',
      );

      expect(detail.title, equals('第01話 測試章節'));
      expect(detail.forumId, equals('608295'));
      expect(detail.dataType, equals('forum'));
      expect(detail.content, contains('這是第一段正文。'));
      expect(detail.comments.length, equals(1));

      final c = detail.comments.first;
      expect(c.id, equals('8801'));
      expect(c.replyParam, equals('8801-27709'));
      expect(c.authorName, equals('測試讀者A'));
      expect(c.authorUid, equals('27709'));
      expect(c.roleIcon, equals('translator'));
      expect(c.floor, equals('#1'));
      expect(c.quotedText, equals('測試引用內容 #0'));
      expect(c.text, contains('[tb25]'));
      expect(c.imageUrls, contains('https://i.imgur.com/test123.jpg'));
      expect(c.canDelete, isTrue);
      expect(c.canReply, isTrue);
    });

    testWidgets('CommentSection 顯示「你的回應」工具列，點擊「插入圖片」彈出圖床鏈接輸入框並可加入圖片', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CommentSection(
                pageUrl: 'https://www.esjzone.cc/detail/1767013674.html',
                dataType: 'books',
                forumId: '0',
                comments: [],
              ),
            ),
          ),
        ),
      );

      // 驗證顯示「你的回應」標題與四個原站回應功能按鈕
      expect(find.text('你的回應'), findsOneWidget);
      expect(find.text('刪除線'), findsOneWidget);
      expect(find.text('插入連結'), findsOneWidget);
      expect(find.text('插入圖片'), findsOneWidget);
      expect(find.text('表情符號'), findsOneWidget);

      // 點擊「插入圖片」按鈕，驗證彈出要求輸入圖床鏈接的對話框
      await tester.tap(find.text('插入圖片'));
      await tester.pumpAndSettle();

      expect(find.text('插入圖片 (圖床鏈接)'), findsOneWidget);
      expect(find.text('圖床圖片鏈接 (URL)'), findsOneWidget);

      // 輸入圖床鏈接並確認
      await tester.enterText(
        find.widgetWithText(TextField, '圖床圖片鏈接 (URL)'),
        'https://i.imgur.com/demo_pic.png',
      );
      await tester.tap(find.widgetWithText(FilledButton, '插入圖片'));
      await tester.pumpAndSettle();

      // 驗證已插入圖片預覽區塊顯示數量 (1)
      expect(find.text('已插入圖片 (1)：'), findsOneWidget);
    });

    test('小說詳情解析支援收藏狀態 (isFavorited) 與原站 #details .description 段落及空行排版', () {
      const mockDetailHtml = '''
      <html>
      <body>
        <div class="book-detail">
          <h2 class="p-t-10">測試小說標題</h2>
          <button class="btn btn-danger m-b-10 btn-favorite"><i class="icon-heart"></i> <span>已收藏</span></button>
          <span id="favorite">186</span>
        </div>
        <div class="bg-secondary p-20 margin-top-1x" id="details">
          <div class="description">
            <p>第一段簡介文字</p>
            <p><br></p>
            <p style="text-align: center;"><strong>第二段置中粗體</strong></p>
          </div>
        </div>
      </body>
      </html>
      ''';

      final novel = EsjzoneService.parseNovelDetail(
        mockDetailHtml,
        fallbackUrl: 'https://www.esjzone.cc/detail/1767013674.html',
      );

      expect(novel.isFavorited, isTrue);
      expect(novel.likes, equals(186));
      expect(novel.descriptionHtml, contains('text-align: center;'));
      expect(novel.description, equals('第一段簡介文字\n\n第二段置中粗體'));
    });

    test('章節解析正確提取 .entry-navigation 上一話與下一話連結，且我的訊息排除左側導覽列', () {
      const mockChapterNavHtml = '''
      <html>
      <body>
        <h2>第02話</h2>
        <div class="entry-navigation">
          <div class="column text-left">
            <a class="btn btn-outline-secondary btn-sm btn-prev" href="/forum/1767013674/1001.html" data-title="第01話"><i class="icon-arrow-left"></i> 上一篇</a>
          </div>
          <div class="column">
            <a class="btn btn-outline-secondary view-all" href="/detail/1767013674.html"><i class="icon-menu"></i></a>
          </div>
          <div class="column text-right">
            <a class="btn btn-outline-secondary btn-sm btn-next" href="/forum/1767013674/1003.html" data-title="第03話"><i class="icon-arrow-right"></i> 下一篇</a>
          </div>
        </div>
        <div class="forum-content"><p>第二話內容</p></div>
      </body>
      </html>
      ''';

      final detail = EsjzoneService.parseChapterDetail(
        mockChapterNavHtml,
        fallbackUrl: 'https://www.esjzone.cc/forum/1767013674/1002.html',
      );
      expect(detail.prevChapterUrl, equals('https://www.esjzone.cc/forum/1767013674/1001.html'));
      expect(detail.prevChapterTitle, equals('第01話'));
      expect(detail.nextChapterUrl, equals('https://www.esjzone.cc/forum/1767013674/1003.html'));
      expect(detail.nextChapterTitle, equals('第03話'));

      const mockMessagePageHtml = '''
      <html>
      <body>
        <div class="row">
          <div class="col-lg-4">
            <nav class="list-group">
              <a class="list-group-item" href="/my/profile">個人資料</a>
              <a class="list-group-item" href="/my/favorite">我的收藏</a>
              <a class="list-group-item active" href="/my/message">我的訊息</a>
            </nav>
          </div>
          <div class="col-lg-8">
            <table class="table">
              <thead><tr><th>寄件人</th><th>主旨</th><th>時間</th></tr></thead>
              <tbody>
                <tr class="btn-load-modal-data unread" data-path="mem_msg" data-target="msgModal" data-id="9527">
                  <td>測試書友</td>
                  <td>請問這本小說會繼續更新嗎？</td>
                  <td>2026-11-02 18:30</td>
                </tr>
              </tbody>
            </table>
          </div>
        </div>
        <button class="btn-send" data-form="msgEditor" data-send="mem_msg_send">送出</button>
      </body>
      </html>
      ''';

      final messages = EsjzoneService.parseMyMessages(mockMessagePageHtml);
      expect(messages.length, equals(1));
      expect(messages.first.title, equals('測試書友'));
      expect(messages.first.subtitle, contains('請問這本小說會繼續更新嗎？'));
      expect(messages.first.modalPath, equals('mem_msg'));
      expect(messages.first.modalId, equals('9527'));
      expect(messages.first.sendEndpoint, equals('mem_msg_send'));
      expect(messages.first.isUnread, isTrue);
    });
  });
}
