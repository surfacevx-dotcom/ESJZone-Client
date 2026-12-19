import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:esjdev/main.dart';
import 'package:esjdev/screens/initial_setup_screen.dart';
import 'package:esjdev/screens/settings_screen.dart';
import 'package:esjdev/services/app_settings.dart';
import 'package:esjdev/services/ip_check_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
    AppSettings.setCountryCode('');
  });

  group('IpCheckService 定位解析與備援測試', () {
    test('parseCountryCode 正規化大小寫並支援 countryCode / country 與異常防護', () {
      expect(
        IpCheckService.parseCountryCode('{"countryCode": " jp "}'),
        equals('JP'),
      );
      expect(
        IpCheckService.parseCountryCode('{"country": "kr"}'),
        equals('KR'),
      );
      expect(
        IpCheckService.parseCountryCode('{"countryCode": "", "country": "tw"}'),
        equals('TW'),
      );
      expect(IpCheckService.parseCountryCode('["JP"]'), equals(''));
      expect(IpCheckService.parseCountryCode('invalid-json'), equals(''));
      expect(IpCheckService.parseCountryCode('{}'), equals(''));
    });

    test('isBlockedCountry 正確識別大小寫與空白的 JP / KR 國別碼', () {
      expect(IpCheckService.isBlockedCountry('JP'), isTrue);
      expect(IpCheckService.isBlockedCountry('jp'), isTrue);
      expect(IpCheckService.isBlockedCountry(' kr '), isTrue);
      expect(IpCheckService.isBlockedCountry('TW'), isFalse);
      expect(IpCheckService.isBlockedCountry('US'), isFalse);
      expect(IpCheckService.isBlockedCountry(''), isFalse);
    });

    test('fetchCountryCode 直連 free.freeipapi.com v1 端點並帶入 Accept 標頭', () async {
      final requestedUrls = <String>[];
      String? acceptHeader;
      final client = MockClient((req) async {
        requestedUrls.add(req.url.toString());
        acceptHeader = req.headers['Accept'];
        return http.Response('{"countryCode":"tw"}', 200);
      });

      final code = await IpCheckService.fetchCountryCode(client: client);
      expect(code, equals('TW'));
      expect(
        requestedUrls,
        equals(['https://free.freeipapi.com/api/v1/json']),
      );
      expect(acceptHeader, equals('application/json'));
    });

    test('fetchCountryCode 在主端點失敗（非 200 / 例外）時自動切換備援端點 ipinfo.io', () async {
      final requestedUrls = <String>[];
      final client = MockClient((req) async {
        requestedUrls.add(req.url.toString());
        if (req.url.host == 'free.freeipapi.com') {
          return http.Response('Too Many Requests', 429);
        }
        return http.Response('{"country":"jp"}', 200);
      });

      final code = await IpCheckService.fetchCountryCode(client: client);
      expect(code, equals('JP'));
      expect(
        requestedUrls,
        equals([
          'https://free.freeipapi.com/api/v1/json',
          'https://ipinfo.io/json',
        ]),
      );
    });

    test('fetchCountryCode 在所有端點失敗時安全回傳空字串', () async {
      final client = MockClient((_) async => http.Response('error', 503));
      final code = await IpCheckService.fetchCountryCode(client: client);
      expect(code, equals(''));
    });
  });

  group('IPCheckWrapper 與設定頁國旗即時聯動', () {
    testWidgets('偵測到 JP / KR 時觸發 onBlocked 且不進入主流程頁面', (tester) async {
      var blockedCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: IPCheckWrapper(
            countryCodeFetcher: () async => 'KR',
            onBlocked: () => blockedCount++,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(blockedCount, equals(1));
      expect(AppSettings.countryCodeNotifier.value, equals('KR'));
      expect(find.byType(InitialSetupScreen), findsNothing);
    });

    testWidgets('偵測到非 JP/KR（例如 TW）時正常進入初始設定頁', (tester) async {
      var blockedCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: IPCheckWrapper(
            countryCodeFetcher: () async => 'TW',
            onBlocked: () => blockedCount++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(blockedCount, equals(0));
      expect(AppSettings.countryCodeNotifier.value, equals('TW'));
      expect(find.byType(InitialSetupScreen), findsOneWidget);
    });

    testWidgets('SettingsScreen 國旗 Emoji 會隨 countryCodeNotifier 即時更新', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('關於 ESJZone 客戶端'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.textContaining('🌐'), findsOneWidget);

      AppSettings.setCountryCode('TW');
      await tester.pump();
      expect(find.textContaining('🇹🇼'), findsOneWidget);
    });
  });
}
