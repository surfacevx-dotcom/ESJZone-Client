import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:esjdev/models/novel.dart';
import 'package:esjdev/screens/profile_screen.dart';
import 'package:esjdev/services/esjzone_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('個人頁面項目調整與原網頁控件', () {
    testWidgets('已移除問題與建議、系統訊息、錯漏字回報、經驗值記錄，並新增原網頁控件', (
      WidgetTester tester,
    ) async {
      const testProfile = UserProfile(
        name: '測試會員',
        uid: '12345',
        level: 'A級 Lv10',
        exp: '1000 exp',
        regDate: '2024-01-01',
        replyCount: 2,
        messageCount: 3,
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: ProfileTab(initialProfile: testProfile),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('問題與建議'), findsNothing);
      expect(find.text('系統訊息'), findsNothing);
      expect(find.text('錯漏字回報'), findsNothing);
      expect(find.text('經驗值記錄'), findsNothing);

      expect(find.text('原網頁'), findsOneWidget);
      expect(find.text('我的收藏'), findsOneWidget);
      expect(find.text('觀看記錄'), findsOneWidget);
      expect(find.text('管理的小說'), findsOneWidget);
      expect(find.text('我的貼文'), findsOneWidget);
      expect(find.text('我的回覆'), findsOneWidget);
      expect(find.text('我的訊息'), findsOneWidget);
      expect(find.text('偏好設定'), findsOneWidget);
    });
  });

  group('我的訊息 (/my/message) 原網頁 DOM 與私訊 API 解析', () {
    test('parseMyMessages 正確解析 .comment.chat-list-box 列表與 #newMessage 送出端點', () {
      const sampleMessagePageHtml = '''
      <html>
      <body>
        <div class="col-lg-8">
          <section class="padding-top-1x" id="comments">
            <div class="comment chat-list-box" data-id="1777778046-301801">
              <div class="comment-author-ava">
                <a href="/my/profile.html?uid=301801" target="_blank">
                  <div class="lazyload-author-ava" style="display: block; background-image: url(&quot;https://i.pinimg.com/564x/ec/4b/c0/ec4bc0f9ec00d1454fc61de82b047c09.jpg&quot;);"></div>
                </a>
              </div>
              <div class="comment-body">
                <div class="comment-header">
                  <div class="column">
                    <span class="comment-title">
                      <a href="/my/profile.html?uid=301801" target="_blank"><span id="target">龢聲夙夜</span></a> 對你說
                    </span>
                  </div>
                  <div class="column text-right"><span class="comment-meta">2026-11-03 21:28:56</span></div>
                </div>
                <p class="comment-text">謝謝你的分享~</p>
              </div>
            </div>
            <div class="comment chat-list-box" data-id="1703606071-177816">
              <div class="comment-author-ava">
                <a href="/my/profile.html?uid=177816" target="_blank">
                  <div class="lazyload-author-ava" data-src="/uploads/avatar/178/177816.jpg"></div>
                </a>
              </div>
              <div class="comment-body">
                <div class="comment-header">
                  <div class="column">
                    <span class="comment-title">
                      你對 <a href="/my/profile.html?uid=177816" target="_blank"><span id="target">Wintermelonex</span></a> 說
                    </span>
                  </div>
                  <div class="column text-right"><span class="comment-meta">2026-11-02 20:03:27</span></div>
                </div>
                <p class="comment-text">我重新開始寫客戶端了</p>
              </div>
            </div>
          </section>
        </div>
        <form class="modal fade msgEditor" id="newMessage">
          <div class="modal-footer">
            <a class="btn btn-primary btn-send" data-form="msgEditor" data-send="mem_msg">送出</a>
          </div>
        </form>
      </body>
      </html>
      ''';

      final items = EsjzoneService.parseMyMessages(sampleMessagePageHtml);
      expect(items.length, equals(2));

      final first = items[0];
      expect(first.chatDataId, equals('1777778046-301801'));
      expect(first.targetName, equals('龢聲夙夜'));
      expect(first.targetUid, equals('301801'));
      expect(first.isSentBySelf, isFalse);
      expect(first.date, equals('2026-11-03 21:28:56'));
      expect(first.subtitle, equals('謝謝你的分享~'));
      expect(
        first.coverUrl,
        equals('https://i.pinimg.com/564x/ec/4b/c0/ec4bc0f9ec00d1454fc61de82b047c09.jpg'),
      );
      expect(first.modalPath, equals('load_msg'));
      expect(first.sendEndpoint, equals('mem_msg'));

      final second = items[1];
      expect(second.chatDataId, equals('1703606071-177816'));
      expect(second.targetName, equals('Wintermelonex'));
      expect(second.targetUid, equals('177816'));
      expect(second.isSentBySelf, isTrue);
      expect(second.coverUrl, equals('${EsjzoneService.baseUrl}/uploads/avatar/178/177816.jpg'));
    });

    test('parsePrivateMessageThreadJson 與 parseChatMessagesHtml 正確解析 li.chat-left / li.chat-right', () {
      const sampleChatHtml = '''
      <li class="chat-left">
        <div class="chat-avatar">
          <img src="/uploads/avatar/178/177816.jpg" alt="">
          <div class="chat-name">Wintermelonex</div>
        </div>
        <div class="chat-body">
          <div class="chat-text left">你好！<br>請問這部作品還有在翻譯嗎？</div>
        </div>
        <div class="chat-hour">2026-11-02 20:00</div>
      </li>
      <li class="chat-right">
        <div class="chat-hour">2026-11-02 20:03 <span class="icon-check"></span></div>
        <div class="chat-body">
          <div class="chat-text right">有的，預計明天更新！</div>
        </div>
        <div class="chat-avatar">
          <img src="/uploads/avatar/1/1.jpg" alt="">
          <div class="chat-name">我</div>
        </div>
      </li>
      ''';

      final thread = EsjzoneService.parsePrivateMessageThreadJson(
        {
          'status': 200,
          'room': 'room_9981',
          'uid': '177816',
          'html': sampleChatHtml,
        },
        targetName: 'Wintermelonex',
      );

      expect(thread.room, equals('room_9981'));
      expect(thread.uid, equals('177816'));
      expect(thread.targetName, equals('Wintermelonex'));
      expect(thread.canReply, isTrue);
      expect(thread.messages.length, equals(2));

      final left = thread.messages[0];
      expect(left.isSelf, isFalse);
      expect(left.authorName, equals('Wintermelonex'));
      expect(left.avatarUrl, equals('${EsjzoneService.baseUrl}/uploads/avatar/178/177816.jpg'));
      expect(left.text, equals('你好！\n請問這部作品還有在翻譯嗎？'));
      expect(left.date, equals('2026-11-02 20:00'));
      expect(left.isRead, isFalse);

      final right = thread.messages[1];
      expect(right.isSelf, isTrue);
      expect(right.authorName, equals('我'));
      expect(right.text, equals('有的，預計明天更新！'));
      expect(right.date, equals('2026-11-02 20:03'));
      expect(right.isRead, isTrue);
    });

    test('formatPrivateMessageContent 正確跳脫 HTML 並轉換換行為 <br>', () {
      final formatted = EsjzoneService.formatPrivateMessageContent('A & B <test>\n第二行');
      expect(formatted, equals('A &amp; B &lt;test&gt;<br>第二行'));
    });

    testWidgets('MessageChatView 正確渲染左右氣泡、字數計數器與送出按鈕', (
      WidgetTester tester,
    ) async {
      const item = UserListItem(
        title: 'Wintermelonex 對你說',
        url: 'https://www.esjzone.cc/my/message',
        targetName: 'Wintermelonex',
        targetUid: '177816',
        chatDataId: '1703606071-177816',
        modalPath: 'load_msg',
        modalId: '1703606071-177816',
        sendEndpoint: 'mem_msg',
      );

      const thread = MessageThreadDetail(
        title: '正在與 Wintermelonex 聊天中',
        targetName: 'Wintermelonex',
        room: 'room_1',
        uid: '177816',
        id: '177816',
        canReply: true,
        sendEndpoint: 'mem_msg',
        messages: [
          ChatMessageItem(
            authorName: 'Wintermelonex',
            date: '2026-11-02 20:00',
            text: '對方傳來的私訊測試',
            isSelf: false,
          ),
          ChatMessageItem(
            authorName: '我',
            date: '2026-11-02 20:03',
            text: '自己回覆的私訊測試',
            isSelf: true,
            isRead: true,
          ),
        ],
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MessageChatView(
              item: item,
              initialThread: thread,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('對方傳來的私訊測試'), findsOneWidget);
      expect(find.text('自己回覆的私訊測試'), findsOneWidget);
      expect(find.text('字數 : 0/500'), findsOneWidget);
      expect(find.text('送出'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Hello');
      await tester.pump();

      expect(find.text('字數 : 5/500'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('我的回覆 (/my/reply) 主旨與回覆日期精簡顯示', () {
    test('parseMyReplies 正確提取主旨與回覆日期，移除重複標題與回覆人資訊', () {
      const sampleReplyHtml = '''
      <html>
      <body>
        <div class="col-lg-8">
          <table class="table">
            <tbody>
              <tr>
                <td>
                  <a href="/forum/1/2.html">逆天</a>
                  主旨: 第19集 小学生与珍宝牛奶
                  回覆人: dasdasdx2
                  回覆日期: 2026-12-05 10:28:06
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </body>
      </html>
      ''';

      final items = EsjzoneService.parseMyReplies(sampleReplyHtml);
      expect(items.length, equals(1));

      final reply = items.first;
      expect(reply.title, equals('逆天'));
      expect(reply.subtitle, equals('第19集 小学生与珍宝牛奶'));
      expect(reply.date, equals('2026-12-05 10:28:06'));
      expect(reply.subtitle.contains('回覆人'), isFalse);
      expect(reply.subtitle.contains('逆天'), isFalse);
    });

    testWidgets('UserListScreen 我的回覆僅顯示主旨與回覆日期，不顯示回覆人與多餘內容', (
      WidgetTester tester,
    ) async {
      const items = [
        UserListItem(
          title: '逆天',
          url: 'https://www.esjzone.cc/forum/1/2.html',
          subtitle: '逆天 主旨: 第19集 小学生与珍宝牛奶 回覆人: dasdasdx2 回覆日期:',
          date: '2026-12-05 10:28:06',
        ),
      ];

      await tester.pumpWidget(
        const MaterialApp(
          home: UserListScreen(
            title: '我的回覆',
            path: '/my/reply',
            emptyMessage: '尚無回覆',
            initialItems: items,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('逆天'), findsOneWidget);
      expect(find.text('主旨: 第19集 小学生与珍宝牛奶'), findsOneWidget);
      expect(find.text('回覆日期: 2026-12-05 10:28:06'), findsOneWidget);
      expect(find.textContaining('回覆人'), findsNothing);
      expect(find.textContaining('dasdasdx2'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
