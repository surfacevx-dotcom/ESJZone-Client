import 'dart:convert';

import 'package:esjdev/services/update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('UpdateService.isNewerVersion', () {
    test('正確比較標準語意化版本', () {
      expect(UpdateService.isNewerVersion('v1.0.1', '1.0.0'), isTrue);
      expect(UpdateService.isNewerVersion('1.1.0', '1.0.9'), isTrue);
      expect(UpdateService.isNewerVersion('2.0.0', '1.9.9'), isTrue);
      expect(UpdateService.isNewerVersion('v1.0.0', '1.0.0'), isFalse);
      expect(UpdateService.isNewerVersion('0.9.9', '1.0.0'), isFalse);
      expect(UpdateService.isNewerVersion('1.0.0', '1.0.0-beta'), isTrue);
      expect(UpdateService.isNewerVersion('1.0.0-beta', '1.0.0'), isFalse);
    });
  });

  group('UpdateService.checkForUpdate', () {
    test('當 GitHub 有較新版本時回傳 hasUpdate = true 與 html_url', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.toString(), UpdateService.latestReleaseApiUrl);
        return http.Response(
          jsonEncode({
            'tag_name': 'v1.2.0',
            'name': 'v1.2.0',
            'html_url':
                'https://github.com/surfacevx-dotcom/ESJZone-Client/releases/tag/v1.2.0',
            'body': '- 新增檢查更新功能',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final result = await UpdateService.checkForUpdate(client: mockClient);
      expect(result.hasUpdate, isTrue);
      expect(result.latestVersion, '1.2.0');
      expect(
        result.releaseUrl,
        'https://github.com/surfacevx-dotcom/ESJZone-Client/releases/tag/v1.2.0',
      );
      expect(result.releaseNotes, '- 新增檢查更新功能');
    });

    test('當 GitHub 尚無 Release (404) 時視為已是最新版本', () async {
      final mockClient = MockClient((_) async => http.Response('Not Found', 404));
      final result = await UpdateService.checkForUpdate(client: mockClient);
      expect(result.hasUpdate, isFalse);
      expect(result.latestVersion, UpdateService.currentVersion);
    });
  });
}
