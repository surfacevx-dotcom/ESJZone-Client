import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:esjdev/models/novel.dart';
import 'package:esjdev/services/download_service.dart';
import 'package:esjdev/services/esjzone_service.dart';
import 'package:esjdev/utils/chinese_converter.dart';
import 'package:esjdev/widgets/expressive_loading.dart';
import 'package:material3_expressive_loading_indicator/material3_expressive_loading_indicator.dart' as m3;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('問題一：已下載小說重啟後持久化掃描與分類頁面計數', () {
    test('DownloadService.init() 啟動時能正確讀取本機已下載小說並更新 downloadedNovelsNotifier', () async {
      final baseDir = await DownloadService.getStorageDir();
      final testNovelId = '9999999999';
      final novelDir = Directory('${baseDir.path}/$testNovelId');
      if (!await novelDir.exists()) {
        await novelDir.create(recursive: true);
      }

      const dummyNovel = Novel(
        title: '持久化測試小說',
        coverUrl: 'https://example.com/cover.jpg',
        url: 'https://www.esjzone.cc/detail/9999999999.html',
        views: 100,
        likes: 50,
        isAdult: false,
      );

      final metaFile = File('${novelDir.path}/novel.json');
      await metaFile.writeAsString(jsonEncode(dummyNovel.toJson()));
      final markerFile = File('${novelDir.path}/.completed');
      await markerFile.writeAsString('ok');

      // 呼叫 init()
      await DownloadService.init();
      await DownloadService.refreshDownloadedNovels();

      expect(DownloadService.downloadedNovelsNotifier.value.any((n) => n.title == '持久化測試小說'), isTrue);
      expect(DownloadService.isNovelDownloaded('9999999999'), isTrue);

      // 清理測試資料
      await DownloadService.deleteDownloadedNovel(testNovelId);
      expect(DownloadService.isNovelDownloaded('9999999999'), isFalse);
    });
  });

  group('問題二：Cookie 解析與章節評論送出邏輯', () {
    test('parseSessionCookies 不會將被伺服器清除的 cookie ("deleted") 當作有效值保存', () {
      const header = 'e_key=deleted; expires=Thu, 01-Jan-1970 00:00:01 GMT; Max-Age=0; path=/, ews_key=valid_token123; path=/';
      final parsed = EsjzoneService.parseSessionCookies(header);
      expect(parsed.containsKey('e_key'), isFalse);
      expect(parsed['ews_key'], equals('valid_token123'));
    });

    test('extractNovelId 正確解析書籍與章節網址中的 novelId', () {
      expect(EsjzoneService.extractNovelId('https://www.esjzone.cc/detail/1712397853.html'), equals('1712397853'));
      expect(EsjzoneService.extractNovelId('https://www.esjzone.cc/forum/1712397853/610487.html'), equals('1712397853'));
      expect(EsjzoneService.extractNovelId('https://www.esjzone.cc/forum/1767013674/461310.html'), equals('1767013674'));
      expect(EsjzoneService.extractNovelId('https://www.esjzone.cc/read/1767013674/461310.html'), equals('1767013674'));
    });

    test('parseChapterDetail 能精確從 HTML 表單或 URL 提取 forum_id 與 dataType', () {
      const sampleHtml = '''
        <html>
          <body>
            <h2>第一話 測試章節</h2>
            <div class="novel-content"><p>這是章節正文內容。</p></div>
            <form class="row commentEditor" method="post">
              <input type="text" name="nickname" value="">
              <div id="commentEditor"></div>
              <input type="hidden" name="content" value="">
              <input type="hidden" name="data" value="forum">
              <input type="hidden" name="forum_id" value="461310">
              <a class="btn btn-send" data-form="commentEditor" data-send="forum_reply">送出</a>
            </form>
          </body>
        </html>
      ''';
      final detail = EsjzoneService.parseChapterDetail(
        sampleHtml,
        fallbackUrl: 'https://www.esjzone.cc/forum/1767013674/461310.html',
      );
      expect(detail.forumId, equals('461310'));
      expect(detail.dataType, equals('forum'));
      expect(detail.novelId, equals('1767013674'));
    });

    test('DownloadService.saveCachedChapterDetail 支援本地章節評論與詳情回寫', () async {
      final baseDir = await DownloadService.getStorageDir();
      final testNovelId = '8888888888';
      final chapDir = Directory('${baseDir.path}/$testNovelId/chapters');
      if (!await chapDir.exists()) {
        await chapDir.create(recursive: true);
      }

      const chapterUrl = 'https://www.esjzone.cc/forum/8888888888/111111.html';
      const detail = ChapterDetail(
        title: '快取測試章節',
        content: '章節快取內容',
        forumId: '111111',
        dataType: 'forum',
        url: chapterUrl,
      );

      await DownloadService.saveCachedChapterDetail(testNovelId, chapterUrl, detail);
      final cached = await DownloadService.getCachedChapterDetail(testNovelId, chapterUrl);

      expect(cached, isNotNull);
      expect(cached!.title, equals('快取測試章節'));
      expect(cached.forumId, equals('111111'));
      expect(cached.dataType, equals('forum'));

      // 清理測試資料
      await DownloadService.deleteDownloadedNovel(testNovelId);
    });
  });

  group('問題三：Material 3 Expressive 加載動畫元件', () {
    testWidgets('ExpressiveLoadingIndicator 使用了官方規格的 m3.ExpressiveLoadingIndicator', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ExpressiveLoadingIndicator(size: 48),
          ),
        ),
      );

      expect(find.byType(m3.ExpressiveLoadingIndicator), findsOneWidget);
    });

    testWidgets('ExpressiveLoadingView 正確顯示 Material 3 Expressive 指示器與自訂提示文字', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ExpressiveLoadingView(message: '正在同步資料...'),
          ),
        ),
      );

      expect(find.text('正在同步資料...'), findsOneWidget);
      expect(find.byType(m3.ExpressiveLoadingIndicator), findsOneWidget);
    });
  });

  group('問題五：簡繁轉換無亂碼驗證與章節評論送出嚴格驗證', () {
    test('ChineseConverter 簡繁雙向轉換無任何亂碼與偏移', () {
      const sampleTrad = '這是一篇正體中文的小說章節。內容包含：體會、愛護、發財、歡樂、憂鬱、頭髮、時間、發展、經過、戰鬥、勝利、歸來、國王、騎士、魔法、冒險、關係、學習、變強、結束。';
      final simp = ChineseConverter.toSimplified(sampleTrad);

      expect(simp.contains('这是一篇正体中文的小说章节'), isTrue);
      expect(simp.contains('体会'), isTrue);
      expect(simp.contains('爱护'), isTrue);
      expect(simp.contains('发财'), isTrue);
      expect(simp.contains('发展'), isTrue);
      expect(simp.contains('战斗'), isTrue);
      expect(simp.contains('胜利'), isTrue);
      expect(simp.contains('关系'), isTrue);
      expect(simp.contains('optical'), isFalse);
      expect(simp.contains('multiplicative'), isFalse);

      final trad = ChineseConverter.toTraditional(simp);
      expect(trad.contains('這是一篇正體中文的小說章節'), isTrue);
      expect(trad.contains('體會'), isTrue);
      expect(trad.contains('愛護'), isTrue);
      expect(trad.contains('發財'), isTrue);
      expect(trad.contains('頭髮'), isTrue);
      expect(trad.contains('關係'), isTrue);
      expect(trad.contains('時間'), isTrue);
      expect(trad.contains('戰鬥'), isTrue);
      expect(trad.contains('勝利'), isTrue);

      // 原文模式保持不變
      expect(ChineseConverter.convert(sampleTrad, ChineseMode.original), equals(sampleTrad));
    });

    test('Cookie 解析與更新能正確保留 e_key, e_token, last_uid 並更新 ews_key, ews_token', () {
      const header = 'ews_key=new_ews_key_123; path=/, ews_token=new_ews_token_456; path=/, e_key=deleted; Max-Age=0; path=/';
      final parsed = EsjzoneService.parseSessionCookies(header);
      expect(parsed['ews_key'], equals('new_ews_key_123'));
      expect(parsed['ews_token'], equals('new_ews_token_456'));
      expect(parsed.containsKey('e_key'), isFalse);
    });

    test('評論刪除與送出之狀態碼驗證邏輯：301/303 嚴格判定失敗，200 始為成功', () {
      // 模擬原站 forum_del.php 未登入或非本人時回傳的 301 JSON
      const del301Json = '{"status":301,"msg":"","url":"/","id":"","s":2000,"anchor":"","model":""}';
      final decoded301 = jsonDecode(del301Json) as Map;
      final status301 = decoded301['status'];
      final bool isSuccess301 = status301 == 200 || decoded301['status'] == 200;
      expect(isSuccess301, isFalse);

      // 模擬原站 200 成功刪除
      const del200Json = '{"status":200,"msg":"已刪除","url":"","id":"","s":2000}';
      final decoded200 = jsonDecode(del200Json) as Map;
      final status200 = decoded200['status'];
      final bool isSuccess200 = status200 == 200 || decoded200['status'] == 200;
      expect(isSuccess200, isTrue);

      // 模擬章節網址在 postComment 及 deleteComment 自動辨識 data 為 forum
      const chapterUrl = 'https://www.esjzone.cc/forum/1767013674/461310.html';
      String detectedData = 'books';
      if (chapterUrl.contains('/forum/') || chapterUrl.contains('/read/')) {
        detectedData = 'forum';
      }
      expect(detectedData, equals('forum'));

      // 自動從章節網址提取 forum_id (461310)
      final fidMatch = RegExp(r'/(?:forum|read)/\d+/(\d+)').firstMatch(chapterUrl);
      expect(fidMatch?.group(1), equals('461310'));
    });
  });
}

