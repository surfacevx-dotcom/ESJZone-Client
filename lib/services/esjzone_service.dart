import 'dart:async';
import 'dart:convert';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/home_data.dart';
import '../models/novel.dart';
import 'app_settings.dart';
import 'ts_filter_service.dart';

class EsjzoneService {
  static String get baseUrl => AppSettings.baseUrl;
  static const String _cookieKey = 'esjzone_session_cookies';
  static const String _isLoggedInKey = 'esj_user_is_logged_in';
  static const String _userUidKey = 'esj_user_uid';

  static Map<String, String> _memoryCookies = {};
  static String _currentUserUid = '';
  static String get currentUserUid => _currentUserUid;

  static Future<Map<String, String>> loadStoredSessionCookies() async {
    final prefs = await SharedPreferences.getInstance();
    if (_currentUserUid.isEmpty) {
      _currentUserUid = prefs.getString(_userUidKey) ?? '';
      if (_currentUserUid.isEmpty && _memoryCookies.containsKey('last_uid')) {
        _currentUserUid = _memoryCookies['last_uid'] ?? '';
      }
    }
    if (_memoryCookies.isNotEmpty) return _memoryCookies;
    final raw = prefs.getString(_cookieKey);
    if (raw == null || raw.isEmpty) return {};

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final result = <String, String>{};
        decoded.forEach((key, value) {
          result[key.toString()] = value.toString();
        });
        _memoryCookies = result;
        if (_currentUserUid.isEmpty && result.containsKey('last_uid')) {
          _currentUserUid = result['last_uid'] ?? '';
        }
        return result;
      }
    } catch (_) {}

    return {};
  }

  static Future<void> saveSessionCookies(Map<String, String> cookies) async {
    _memoryCookies = Map.from(cookies);
    final prefs = await SharedPreferences.getInstance();
    if (cookies.containsKey('last_uid') &&
        cookies['last_uid'] != null &&
        cookies['last_uid']!.isNotEmpty &&
        cookies['last_uid']!.toLowerCase() != 'deleted') {
      _currentUserUid = cookies['last_uid']!;
      await prefs.setString(_userUidKey, _currentUserUid);
    }
    await prefs.setString(_cookieKey, jsonEncode(cookies));
  }

  /// 從 HTTP Response 的 set-cookie 標頭解析並合併持久化 Session Cookies
  static Future<void> updateCookiesFromResponse(http.Response response) async {
    final rawCookies = response.headers['set-cookie'];
    if (rawCookies == null || rawCookies.isEmpty) return;
    final parsed = parseSessionCookies(rawCookies);
    if (parsed.isEmpty) return;

    final cur = await loadStoredSessionCookies();
    final userLoggedIn = await isLoggedIn();
    for (final entry in parsed.entries) {
      if (userLoggedIn &&
          (entry.key == 'e_key' ||
              entry.key == 'e_token' ||
              entry.key == 'last_uid')) {
        if (entry.value.isEmpty || entry.value.toLowerCase() == 'deleted') {
          continue;
        }
      }
      cur[entry.key] = entry.value;
    }
    await saveSessionCookies(cur);
  }

  static Future<void> clearSessionCookies() async {
    _memoryCookies.clear();
    _currentUserUid = '';
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cookieKey);
    await prefs.remove(_userUidKey);
    await prefs.setBool(_isLoggedInKey, false);
  }

  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    final flagged = prefs.getBool(_isLoggedInKey) ?? false;
    final cookies = await loadStoredSessionCookies();
    return flagged && cookies.isNotEmpty;
  }

  static Map<String, String> parseSessionCookies(String cookieHeader) {
    final result = <String, String>{};
    if (cookieHeader.trim().isEmpty) return result;

    // Set-Cookie 內的日期 (例如 expires=Wed, 21-Oct-2026 ...) 含有逗號，
    // 因此使用正則表達式只在下一個 cookie 鍵值對前的逗號進行分割
    final entries = cookieHeader.split(RegExp(r',(?=\s*[\w\-]+=)'));
    for (final entry in entries) {
      final trimmed = entry.trim();
      if (trimmed.isEmpty) continue;
      final parts = trimmed.split(';').first.trim();
      final idx = parts.indexOf('=');
      if (idx <= 0) continue;
      final key = parts.substring(0, idx).trim();
      final value = parts.substring(idx + 1).trim();
      // 避免將被伺服器清除的 cookie ('deleted') 當作有效值保存
      if (key.isNotEmpty && value.isNotEmpty && value.toLowerCase() != 'deleted') {
        result[key] = value;
      }
    }

    return result;
  }

  static Future<Map<String, String>> getHeaders({
    bool withCookies = true,
    Map<String, String>? extra,
  }) async {
    final headers = <String, String>{
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
      'Referer': '$baseUrl/',
      'Accept':
          'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8',
      'Accept-Language': 'zh-TW,zh;q=0.9,en-US;q=0.8,en;q=0.7',
    };

    if (withCookies) {
      final cookies = await loadStoredSessionCookies();
      if (!cookies.containsKey('ews_adult')) {
        cookies['ews_adult'] = '1';
      }
      if (cookies.isNotEmpty) {
        headers['Cookie'] =
            cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
      }
    }

    if (extra != null) {
      headers.addAll(extra);
    }

    return headers;
  }

  /// 獲取 JinJing 授權 token (POST plxf=getAuthToken 到指定頁面)
  static Future<String> getAuthToken([String? targetUrl]) async {
    try {
      final effectiveTarget = (targetUrl == null || targetUrl.trim().isEmpty)
          ? '$baseUrl/my/login'
          : targetUrl.trim();
      final normalizedTarget = AppSettings.normalizeUrl(effectiveTarget);

      final headers = await getHeaders(
        extra: {
          'Referer': normalizedTarget,
          'Origin': baseUrl,
          'X-Requested-With': 'XMLHttpRequest',
          'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
          'Accept': 'text/javascript, text/html, application/xml, text/xml, */*',
        },
      );

      final response = await http
          .post(
            Uri.parse(normalizedTarget),
            headers: headers,
            body: 'plxf=getAuthToken',
          )
          .timeout(const Duration(seconds: 15));

      // 提取並儲存可能更新的 Session Cookies
      final rawCookies = response.headers['set-cookie'];
      if (rawCookies != null && rawCookies.isNotEmpty) {
        final parsed = parseSessionCookies(rawCookies);
        if (parsed.isNotEmpty) {
          final cur = await loadStoredSessionCookies();
          final userLoggedIn = await isLoggedIn();
          for (final entry in parsed.entries) {
            // 用戶登入狀態下，保留既有的會員登入身分憑證 (e_key, e_token, last_uid)，不被訪客或空值覆蓋
            if (userLoggedIn &&
                (entry.key == 'e_key' ||
                    entry.key == 'e_token' ||
                    entry.key == 'last_uid')) {
              if (entry.value.isEmpty || entry.value.toLowerCase() == 'deleted') {
                continue;
              }
            }
            // ews_key, ews_token 等 session 防偽與 CSRF 關聯 Cookie 正常隨請求更新
            cur[entry.key] = entry.value;
          }
          await saveSessionCookies(cur);
        }
      }

      final match = RegExp(r'<JinJing>(.*?)</JinJing>').firstMatch(response.body);
      if (match != null) {
        return match.group(1)?.trim() ?? '';
      }
    } catch (e) {
      // ignore
    }
    return '';
  }

  /// 登入功能
  static Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      // 1. 取得登入用的 JinJing Auth Token
      final token = await getAuthToken('$baseUrl/my/login');

      // 2. 發送登入請求
      final headers = await getHeaders(
        withCookies: true,
        extra: {
          'Authorization': token,
          'Referer': '$baseUrl/my/login',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
      );

      final response = await http
          .post(
            Uri.parse('$baseUrl/inc/mem_login.php'),
            headers: headers,
            body: {
              'email': email,
              'pwd': password,
              'remember_me': 'on',
            },
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode >= 400) {
        return {'success': false, 'message': '伺服器錯誤 (${response.statusCode})'};
      }

      // 3. 解析並儲存 Cookies
      final rawCookies = response.headers['set-cookie'] ?? '';
      final parsedCookies = parseSessionCookies(rawCookies);
      
      final currentCookies = await loadStoredSessionCookies();
      currentCookies.addAll(parsedCookies);
      await saveSessionCookies(currentCookies);

      final prefs = await SharedPreferences.getInstance();
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          final int? status = decoded['status'] as int?;
          final String? msg = decoded['msg'] as String?;
          if (status == 200 || decoded['status'] == '200') {
            await prefs.setBool(_isLoggedInKey, true);
            try {
              final profile = await fetchUserProfile();
              if (profile.uid.isNotEmpty) {
                _currentUserUid = profile.uid;
                await prefs.setString(_userUidKey, profile.uid);
              }
            } catch (_) {}
            if (AppSettings.hideTsNotifier.value) {
              unawaited(TsFilterService.ensureSynced(force: true));
            }
            return {'success': true, 'message': msg ?? '登入成功'};
          } else {
            await prefs.setBool(_isLoggedInKey, false);
            return {'success': false, 'message': msg ?? '登入失敗，請檢查帳號密碼'};
          }
        }
      } catch (_) {}

      // 如果有返回 session cookies 或成功重定向
      if (rawCookies.contains('ews_key') || rawCookies.contains('ws_last_visit_code')) {
        await prefs.setBool(_isLoggedInKey, true);
        try {
          final profile = await fetchUserProfile();
          if (profile.uid.isNotEmpty) {
            _currentUserUid = profile.uid;
            await prefs.setString(_userUidKey, profile.uid);
          }
        } catch (_) {}
        if (AppSettings.hideTsNotifier.value) {
          unawaited(TsFilterService.ensureSynced(force: true));
        }
        return {'success': true, 'message': '登入成功'};
      }

      await prefs.setBool(_isLoggedInKey, false);
      return {'success': false, 'message': '登入失敗，請檢查帳號密碼'};
    } catch (e) {
      return {'success': false, 'message': '登入發生錯誤: $e'};
    }
  }

  /// 登出功能
  static Future<void> logout() async {
    try {
      final headers = await getHeaders();
      await http.get(Uri.parse('$baseUrl/my/logout'), headers: headers).timeout(
            const Duration(seconds: 10),
          );
    } catch (_) {}
    await clearSessionCookies();
  }

  /// 首頁小說資料
  static Future<HomeData> fetchHomeData() async {
    try {
      final headers = await getHeaders();
      final urlsToTry = <String>[baseUrl, '$baseUrl/update/', '$baseUrl/list-01/'];

      HomeData? bestData;
      for (final url in urlsToTry) {
        try {
          final response = await http
              .get(Uri.parse(url), headers: headers)
              .timeout(const Duration(seconds: 25));

          if (response.statusCode < 400) {
            final parsed = parseHomeData(response.body);
            if (parsed.combined.isNotEmpty) {
              bestData = parsed;
              break;
            }
          }
        } catch (_) {}
      }

      if (bestData == null) {
        return HomeData.empty();
      }

      // 若首頁未直接獨立出「翻譯小說（R18）」或「原創小說（R18）」區塊，
      // 主動從日輕/韓輕與原創分類補充 R18 作品列表，確保開啟 R18 開關時能完整顯示這兩個分類
      List<Novel> transR18 = List.from(bestData.recentlyUpdateTranslatedR18);
      List<Novel> origR18 = List.from(bestData.recentlyUpdateOriginalR18);

      if (transR18.isEmpty) {
        try {
          final res11 = await http
              .get(Uri.parse('$baseUrl/list-11/'), headers: headers)
              .timeout(const Duration(seconds: 15));
          if (res11.statusCode < 400) {
            final books11 = parseHomeBooks(res11.body);
            transR18.addAll(books11.where((b) => b.isAdult));
          }
        } catch (_) {}
        if (transR18.isEmpty) {
          transR18.addAll(
            bestData.recentlyUpdateTranslated.where((b) => b.isAdult),
          );
        }
      }

      if (origR18.isEmpty) {
        try {
          final res21 = await http
              .get(Uri.parse('$baseUrl/list-21/'), headers: headers)
              .timeout(const Duration(seconds: 15));
          if (res21.statusCode < 400) {
            final books21 = parseHomeBooks(res21.body);
            origR18.addAll(books21.where((b) => b.isAdult));
          }
        } catch (_) {}
        if (origR18.isEmpty) {
          origR18.addAll(
            bestData.recentlyUpdateOriginal.where((b) => b.isAdult),
          );
        }
      }

      return HomeData(
        recentlyUpdateTranslated: bestData.recentlyUpdateTranslated,
        recentlyUpdateOriginal: bestData.recentlyUpdateOriginal,
        recentlyUpdateTranslatedR18: transR18,
        recentlyUpdateOriginalR18: origR18,
        recommendations: bestData.recommendations,
      );
    } catch (e) {
      throw Exception('無法載入首頁內容: $e');
    }
  }

  /// 網站現有的分類列表（日輕、韓輕、原創、全部、一週更新）
  static List<CategoryItem> getAvailableCategories() {
    return const [
      CategoryItem(
        name: '全部',
        url: '/list-01/',
        isAdult: false,
        description: '全站所有輕小說作品',
      ),
      CategoryItem(
        name: '日輕',
        url: '/list-11/',
        isAdult: false,
        description: '日本翻譯輕小說專區',
      ),
      CategoryItem(
        name: '原創',
        url: '/list-21/',
        isAdult: false,
        description: '華文原創作者輕小說專區',
      ),
      CategoryItem(
        name: '韓輕',
        url: '/list-31/',
        isAdult: false,
        description: '韓國翻譯輕小說專區',
      ),
      CategoryItem(
        name: '一週更新',
        url: '/update/',
        isAdult: false,
        description: '最近一週更新的作品一覽',
      ),
    ];
  }

  /// 獲取分類列表
  static Future<List<CategoryItem>> fetchCategories() async {
    return getAvailableCategories();
  }

  static const List<MapEntry<String, String>> categoryTypeOptions = [
    MapEntry('0', '全部'),
    MapEntry('1', '日輕'),
    MapEntry('2', '原創'),
    MapEntry('3', '韓輕'),
  ];

  static const List<MapEntry<String, String>> sortOptions = [
    MapEntry('1', '最新更新'),
    MapEntry('2', '最新上架'),
    MapEntry('3', '最高評分'),
    MapEntry('4', '最多觀看'),
    MapEntry('5', '最多文章'),
    MapEntry('6', '最多討論'),
    MapEntry('7', '最多收藏'),
    MapEntry('8', '最多字數'),
  ];

  static const List<MapEntry<String, String>> favoriteSortOptions = [
    MapEntry('new', '最新收藏'),
    MapEntry('udate', '最新更新'),
  ];

  /// 依 ESJZone 原站規則建構列表或標籤頁網址
  static String buildListUrl({
    required String pageKey,
    required String categoryCode,
    required String sortCode,
    String? tag,
    int page = 1,
  }) {
    final cleanCat = categoryCode.trim().isEmpty ? '0' : categoryCode.trim();
    final cleanSort = sortCode.trim().isEmpty ? '1' : sortCode.trim();
    final cleanTag = tag?.trim() ?? '';

    if (pageKey == 'tags' && cleanTag.isNotEmpty) {
      final encodedTag = Uri.encodeComponent(cleanTag);
      if (page > 1) {
        return '$baseUrl/tags-$cleanCat$cleanSort/$encodedTag/$page.html';
      }
      return '$baseUrl/tags-$cleanCat$cleanSort/$encodedTag/';
    }

    if (page > 1) {
      return '$baseUrl/list-$cleanCat$cleanSort/$page.html';
    }
    return '$baseUrl/list-$cleanCat$cleanSort/';
  }

  /// 解析網址對應的類型篩選與排序設定（對應 /list-XX/、/tags-XX/tag/、/tags/tag/）
  static ListUrlConfig parseListUrlConfig(String url) {
    final trimmed = url.trim();

    final listMatch = RegExp(r'/list-(\d)(\d)(?:/|$)').firstMatch(trimmed);
    if (listMatch != null) {
      return ListUrlConfig(
        supportsFilterAndSort: true,
        pageKey: 'list',
        categoryCode: listMatch.group(1)!,
        sortCode: listMatch.group(2)!,
      );
    }

    final tagsCodeMatch =
        RegExp(r'/tags-(\d)(\d)/([^/?#]+)').firstMatch(trimmed);
    if (tagsCodeMatch != null) {
      String decodedTag = tagsCodeMatch.group(3)!;
      try {
        decodedTag = Uri.decodeComponent(decodedTag);
      } catch (_) {}
      return ListUrlConfig(
        supportsFilterAndSort: true,
        pageKey: 'tags',
        categoryCode: tagsCodeMatch.group(1)!,
        sortCode: tagsCodeMatch.group(2)!,
        tag: decodedTag,
      );
    }

    final tagsPlainMatch = RegExp(r'/tags/([^/?#]+)').firstMatch(trimmed);
    if (tagsPlainMatch != null) {
      String decodedTag = tagsPlainMatch.group(1)!;
      try {
        decodedTag = Uri.decodeComponent(decodedTag);
      } catch (_) {}
      return ListUrlConfig(
        supportsFilterAndSort: true,
        pageKey: 'tags',
        categoryCode: '0',
        sortCode: '1',
        tag: decodedTag,
      );
    }

    return const ListUrlConfig(supportsFilterAndSort: false);
  }

  /// 解析頁面內 bootpag 與 pagination 分頁資訊
  static ({int currentPage, int totalPages, String? hrefTemplate})
      parseBootpagInfo(String html) {
    int currentPage = 1;
    int totalPages = 1;
    String? hrefTemplate;

    final bootpagMatch = RegExp(
      r'bootpag\(\s*\{([\s\S]*?)\}\s*\)',
    ).firstMatch(html);
    if (bootpagMatch != null) {
      final body = bootpagMatch.group(1) ?? '';
      final totalMatch = RegExp(r'\btotal\s*:\s*(\d+)').firstMatch(body);
      final pageMatch = RegExp(r'\bpage\s*:\s*(\d+)').firstMatch(body);
      final hrefMatch =
          RegExp(r'''\bhref\s*:\s*['"]([^'"]+)['"]''').firstMatch(body);

      if (totalMatch != null) {
        totalPages = int.tryParse(totalMatch.group(1) ?? '') ?? 1;
      }
      if (pageMatch != null) {
        currentPage = int.tryParse(pageMatch.group(1) ?? '') ?? 1;
      }
      if (hrefMatch != null) {
        final rawHref = hrefMatch.group(1)?.trim();
        if (rawHref != null && rawHref.isNotEmpty) {
          hrefTemplate = rawHref;
        }
      }
    }

    if (totalPages <= 1) {
      final document = html_parser.parse(html);
      final lps = document.querySelectorAll('.pagination li[data-lp]');
      int maxLp = 1;
      for (final li in lps) {
        final lp = int.tryParse(li.attributes['data-lp'] ?? '');
        if (lp != null && lp > maxLp) {
          maxLp = lp;
        }
        if (li.classes.contains('active') && lp != null && lp > 0) {
          currentPage = lp;
        }
      }
      if (maxLp > totalPages) {
        totalPages = maxLp;
      }
    }

    if (currentPage < 1) currentPage = 1;
    if (totalPages < currentPage) totalPages = currentPage;

    return (
      currentPage: currentPage,
      totalPages: totalPages,
      hrefTemplate: hrefTemplate,
    );
  }

  /// 獲取分類頁完整分頁資料（修正 /list-* 與 /tags* 第 2 頁起必須為 {page}.html）
  static Future<PaginatedNovels> fetchCategoryPage(
    String categoryUrl, {
    int page = 1,
    String? hrefTemplate,
  }) async {
    try {
      String targetUrl;
      if (page > 1 &&
          hrefTemplate != null &&
          hrefTemplate.contains('{{number}}')) {
        targetUrl = AppSettings.normalizeUrl(
          hrefTemplate.replaceAll('{{number}}', '$page'),
        );
      } else {
        targetUrl = AppSettings.normalizeUrl(categoryUrl)
            .replaceFirst(RegExp(r'/\d+\.html$'), '/');
        final isListOrTag =
            targetUrl.contains('/list-') || targetUrl.contains('/tags');
        if (isListOrTag) {
          if (!targetUrl.endsWith('/')) {
            targetUrl = '$targetUrl/';
          }
          if (page > 1) {
            targetUrl = '$targetUrl$page.html';
          }
        } else {
          if (!targetUrl.endsWith('/')) {
            targetUrl = '$targetUrl/';
          }
          if (page > 1) {
            targetUrl = '$targetUrl$page/';
          }
        }
      }

      final headers = await getHeaders();
      final response = await http
          .get(Uri.parse(targetUrl), headers: headers)
          .timeout(const Duration(seconds: 25));

      if (response.statusCode >= 400) {
        throw Exception('狀態碼 ${response.statusCode}');
      }

      await updateCookiesFromResponse(response);

      final novels = parseCategoryNovels(response.body);
      final info = parseBootpagInfo(response.body);
      return PaginatedNovels(
        novels: novels,
        currentPage: page > info.currentPage ? page : info.currentPage,
        totalPages: info.totalPages,
        pageHrefTemplate: info.hrefTemplate,
      );
    } catch (e) {
      throw Exception('分類內容載入失敗: $e');
    }
  }

  /// 獲取特定分類的小說列表（相容舊呼叫端）
  static Future<List<Novel>> fetchCategoryNovels(
    String categoryUrl, {
    int page = 1,
  }) async {
    final result = await fetchCategoryPage(categoryUrl, page: page);
    return result.novels;
  }

  /// 搜尋小說 (利用 tags 端點並帶有 Cookie 進行搜尋)
  static Future<List<Novel>> searchBooks(String keyword) async {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) return const [];

    try {
      final headers = await getHeaders();
      final searchUrl = '$baseUrl/tags/${Uri.encodeComponent(trimmed)}/';

      final response = await http
          .get(Uri.parse(searchUrl), headers: headers)
          .timeout(const Duration(seconds: 25));

      if (response.statusCode < 400) {
        final results = parseHomeBooks(response.body);
        if (results.isNotEmpty) {
          return results;
        }
      }

      // 如果 tags 端點未搜到，再嘗試首頁參數或列表過濾
      final fallbackUrls = [
        '$baseUrl/tags/$trimmed/',
        '$baseUrl/list-01/',
      ];

      for (final url in fallbackUrls) {
        try {
          final res = await http.get(Uri.parse(url), headers: headers).timeout(
                const Duration(seconds: 15),
              );
          if (res.statusCode < 400) {
            final books = parseHomeBooks(res.body);
            final filtered = books.where((b) =>
                b.title.toLowerCase().contains(trimmed.toLowerCase()) ||
                b.author.toLowerCase().contains(trimmed.toLowerCase())).toList();
            if (filtered.isNotEmpty) return filtered;
          }
        } catch (_) {}
      }

      return const [];
    } catch (e) {
      throw Exception('搜尋失敗: $e');
    }
  }

  /// 小說詳細內容 (正確解析封面：不存在封面的小說絕對不隨意關聯到其他頭像或圖示)
  static Future<Novel> fetchNovelDetail(String url) async {
    try {
      final novelId = extractNovelId(url);
      final targetUrl = novelId != null
          ? '$baseUrl/detail/$novelId.html'
          : (url.startsWith('http')
              ? url
              : (url.startsWith('/') ? '$baseUrl$url' : '$baseUrl/$url'));

      final headers = await getHeaders();
      final response = await http
          .get(Uri.parse(targetUrl), headers: headers)
          .timeout(const Duration(seconds: 25));

      if (response.statusCode >= 400) {
        throw Exception('狀態碼 ${response.statusCode}');
      }

      await updateCookiesFromResponse(response);

      final novel = parseNovelDetail(response.body, fallbackUrl: targetUrl);
      unawaited(TsFilterService.recordNovelTags(novel.url, novel.tags));
      return novel;
    } catch (e) {
      throw Exception('小說詳細資訊載入失敗: $e');
    }
  }

  /// 收藏 / 取消收藏小說 (對應原站 .btn-favorite -> POST /inc/mem_favorite.php)
  static Future<Map<String, dynamic>> toggleFavorite(
    String novelUrl, {
    required bool currentlyFavorited,
  }) async {
    try {
      final novelId = extractNovelId(novelUrl);
      final targetUrl = novelId != null
          ? '$baseUrl/detail/$novelId.html'
          : (novelUrl.startsWith('http')
              ? novelUrl
              : (novelUrl.startsWith('/') ? '$baseUrl$novelUrl' : '$baseUrl/$novelUrl'));

      final token = await getAuthToken(targetUrl);
      final headers = await getHeaders(
        extra: {
          if (token.isNotEmpty) 'Authorization': token,
          'Referer': targetUrl,
          'Origin': baseUrl,
          'X-Requested-With': 'XMLHttpRequest',
          'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
          'Accept': 'application/json, text/javascript, */*; q=0.01',
        },
      );

      final response = await http
          .post(
            Uri.parse('$baseUrl/inc/mem_favorite.php'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode >= 400) {
        return {
          'success': false,
          'isFavorited': currentlyFavorited,
          'message': '伺服器回應錯誤 (${response.statusCode})',
        };
      }

      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          final status = decoded['status'];
          final msg = (decoded['msg'] ?? decoded['swal'] ?? '').toString().trim();
          final favCountRaw = decoded['favorite']?.toString() ?? '';
          final favCount = int.tryParse(favCountRaw.replaceAll(',', ''));

          final isSuccess = status == 200 || status == '200' || favCount != null;
          if (isSuccess) {
            final nextFav = !currentlyFavorited;
            return {
              'success': true,
              'isFavorited': nextFav,
              'favoriteCount': favCount,
              'message': msg.isNotEmpty
                  ? msg
                  : (nextFav ? '已成功收藏' : '已取消收藏'),
            };
          } else {
            return {
              'success': false,
              'isFavorited': currentlyFavorited,
              'message': msg.isNotEmpty ? msg : '收藏操作失敗，請先登入帳號',
            };
          }
        }
      } catch (_) {}

      return {
        'success': false,
        'isFavorited': currentlyFavorited,
        'message': '收藏操作失敗，請確認是否已登入帳號',
      };
    } catch (e) {
      return {
        'success': false,
        'isFavorited': currentlyFavorited,
        'message': '收藏操作發生錯誤: $e',
      };
    }
  }

  /// 章節內容獲取
  static Future<String> fetchChapterContent(String url) async {
    try {
      if (url.isEmpty) return '暫無章節內容。';
      final targetUrl = url.startsWith('http')
          ? url
          : (url.startsWith('/') ? '$baseUrl$url' : '$baseUrl/$url');

      final headers = await getHeaders();
      final response = await http
          .get(Uri.parse(targetUrl), headers: headers)
          .timeout(const Duration(seconds: 25));

      if (response.statusCode >= 400) {
        throw Exception('狀態碼 ${response.statusCode}');
      }

      final document = html_parser.parse(response.body);

      var contentElement = document.querySelector('.forum-content') ??
          document.querySelector('.post-content') ??
          document.querySelector('.article-content') ??
          document.querySelector('#chapter-content') ??
          document.querySelector('.tab-content');

      if (contentElement == null) {
        return '暫無章節內容。';
      }

      final pNodes = contentElement.querySelectorAll('p');
      if (pNodes.isNotEmpty) {
        final text = pNodes
            .map((p) => p.text.trim())
            .where((text) => text.isNotEmpty)
            .join('\n\n');
        if (text.isNotEmpty) return text;
      }

      return contentElement.text.trim().replaceAll(RegExp(r'\n+'), '\n\n');
    } catch (e) {
      throw Exception('章節載入失敗: $e');
    }
  }

  /// 獲取章節完整資料（包含章節內文、插圖、forum_id 與評論列表）
  static Future<ChapterDetail> fetchChapterDetail(String url) async {
    try {
      if (url.isEmpty) {
        return const ChapterDetail(content: '暫無章節內容。');
      }
      final targetUrl = url.startsWith('http')
          ? url
          : (url.startsWith('/') ? '$baseUrl$url' : '$baseUrl/$url');

      final headers = await getHeaders();
      final response = await http
          .get(Uri.parse(targetUrl), headers: headers)
          .timeout(const Duration(seconds: 25));

      // 提取並儲存章節瀏覽帶來的 Session Cookies (例如 ws_last_visit_post, ews_key 等防偽憑證)
      await updateCookiesFromResponse(response);

      if (response.statusCode >= 400) {
        throw Exception('狀態碼 ${response.statusCode}');
      }

      return parseChapterDetail(response.body, fallbackUrl: targetUrl);
    } catch (e) {
      throw Exception('章節載入失敗: $e');
    }
  }

  /// 發送評論或回覆評論 (POST /inc/forum_reply.php)
  /// 對應原站機制：
  /// 1. 先向當前頁面 (detail/{id}.html 或 forum/{id}/{fid}.html) POST plxf=getAuthToken 取得 JinJing token
  /// 2. 帶上 Authorization header 與 Referer POST 到 /inc/forum_reply.php
  /// 3. 表單參數：content (HTML), data ('books' 或 'forum'), forum_id, reply (回覆特定樓層時如 '121143-27709'), nickname (選填)
  static Future<Map<String, dynamic>> postComment({
    required String pageUrl,
    required String contentHtml,
    String data = 'books',
    String forumId = '0',
    String? replyTo,
    String? nickname,
  }) async {
    try {
      final targetUrl = AppSettings.normalizeUrl(pageUrl);

      final trimmed = contentHtml.trim();
      final effectiveContent = trimmed.startsWith('<p') ? trimmed : '<p>$trimmed</p>';

      // 自動依網址類型校正 data 與 forum_id
      String effectiveData = data;
      if (targetUrl.contains('/forum/') || targetUrl.contains('/read/')) {
        effectiveData = 'forum';
      } else if (targetUrl.contains('/detail/')) {
        effectiveData = 'books';
      }

      // 若為章節論壇回覆，先行 GET 章節頁面建立/更新當前論壇章節的防偽 Session Cookies (ws_last_visit_post 等)
      if (effectiveData == 'forum') {
        try {
          final visitHeaders = await getHeaders();
          final visitRes = await http
              .get(Uri.parse(targetUrl), headers: visitHeaders)
              .timeout(const Duration(seconds: 15));
          await updateCookiesFromResponse(visitRes);
        } catch (_) {}
      }

      String token = await getAuthToken(targetUrl);
      if (token.isEmpty) {
        token = await getAuthToken('$baseUrl/my/login');
      }

      final headers = await getHeaders(
        extra: {
          if (token.isNotEmpty) 'Authorization': token,
          'Referer': targetUrl,
          'Origin': baseUrl,
          'X-Requested-With': 'XMLHttpRequest',
          'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
          'Accept': 'application/json, text/javascript, */*; q=0.01',
        },
      );

      String effectiveFid = forumId.trim();
      if (effectiveData == 'forum' || (replyTo != null && replyTo.isNotEmpty)) {
        if (effectiveFid.isEmpty || effectiveFid == '0') {
          // 若章節頁面傳入 forumId 為 0 或空，從 pageUrl 中自動補齊章節 forum_id (例如 /forum/1767013674/461310.html -> 461310)
          final fidMatch = RegExp(r'/(?:forum|read)/\d+/(\d+)').firstMatch(targetUrl);
          if (fidMatch != null) {
            effectiveFid = fidMatch.group(1) ?? '0';
          }
        }
      }

      final body = <String, String>{
        'content': effectiveContent,
        'data': effectiveData,
      };

      if (effectiveData == 'forum' || (replyTo != null && replyTo.isNotEmpty)) {
        body['forum_id'] = effectiveFid.isNotEmpty ? effectiveFid : '0';
      } else if (effectiveFid.isNotEmpty && effectiveFid != '0') {
        body['forum_id'] = effectiveFid;
      }

      if (replyTo != null && replyTo.trim().isNotEmpty) {
        body['reply'] = replyTo.trim();
      }

      // 只有在明確提供非空暱稱時才附帶 nickname 參數，避免傳遞空值阻礙後端對已登入會員的判定
      if (nickname != null && nickname.trim().isNotEmpty) {
        body['nickname'] = nickname.trim();
      }

      final response = await http
          .post(
            Uri.parse('$baseUrl/inc/forum_reply.php'),
            headers: headers,
            body: body,
          )
          .timeout(const Duration(seconds: 25));

      await updateCookiesFromResponse(response);

      if (response.statusCode >= 400) {
        return {
          'success': false,
          'message': '伺服器回應錯誤 (${response.statusCode})',
        };
      }

      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          final rawStatus = decoded['status'];
          final status = rawStatus is int
              ? rawStatus
              : int.tryParse(rawStatus?.toString() ?? '');
          final msg = (decoded['msg'] ?? decoded['swal'] ?? '').toString().trim();
          final reload = decoded['reload'];
          final isReload = reload == 1 ||
              reload == '1' ||
              reload == true ||
              reload == 'true';
          final id = (decoded['id'] ?? '').toString().trim();
          final url = (decoded['url'] ?? '').toString().trim();
          final anchor = (decoded['anchor'] ?? '').toString().trim();
          final hasComments = decoded['comments'] is String &&
              (decoded['comments'] as String).trim().isNotEmpty;

          // 原站邏輯：
          // 明確錯誤情況：狀態碼 303/403/重定向到登入頁，或 msg 包含「請先登入/未登入/無權限/失敗」等字樣
          final bool isExplicitError = status == 303 ||
              status == 403 ||
              url.contains('login') ||
              msg.contains('請先登入') ||
              msg.contains('請先註冊') ||
              msg.contains('未登入') ||
              msg.contains('登入會員') ||
              msg.contains('失敗') ||
              msg.contains('禁止') ||
              msg.contains('權限不足') ||
              msg.contains('已被刪除');

          // 成功情況（完全依據原站 showResponse 行為嚴格判定）：
          // 1. 章節論壇回覆成功時，原站回傳 reload: 1 (或 true) 以及 anchor 樓層錨點
          // 2. 書籍詳情頁回覆成功時，原站回傳 comments HTML 片段
          // 3. 回傳明確成功的訊息或 swal 提示
          // 4. 回傳有效的 id 或 anchor (且不為空字串或 '#')
          // 注意：切勿依賴 decoded.containsKey('id') 或 decoded.containsKey('anchor')，
          // 因為原站無論成功或失敗的 JSON 預設結構皆含有這兩個 key (值為空字串)！
          final bool isSuccess = !isExplicitError &&
              (isReload ||
                  hasComments ||
                  (anchor.isNotEmpty && anchor != '#') ||
                  id.isNotEmpty ||
                  msg.contains('成功') ||
                  msg.contains('已送出') ||
                  msg.contains('感謝') ||
                  msg.contains('發表') ||
                  msg.contains('發布'));

          final String finalMsg;
          if (isSuccess) {
            final swal = (decoded['swal'] ?? '').toString().trim();
            if (swal.isNotEmpty) {
              finalMsg = swal;
            } else if (msg.isNotEmpty) {
              finalMsg = msg;
            } else {
              finalMsg = '回應已送出！';
            }
          } else if (msg.isNotEmpty) {
            finalMsg = msg;
          } else if (status == 303 || url.contains('login') || msg.contains('登入')) {
            finalMsg = '送出失敗，請確認是否已登入會員';
          } else if (isExplicitError) {
            finalMsg = '送出失敗，伺服器拒絕回應';
          } else {
            finalMsg = '伺服器未接受回應 (reload=0)，請確認登入狀態或稍後再試';
          }

          return {
            'success': isSuccess,
            'message': finalMsg,
            'anchor': anchor,
          };
        }
      } catch (e) {
        if (response.body.contains('login') || response.body.contains('登入')) {
          return {
            'success': false,
            'message': '送出失敗，請確認是否已登入',
          };
        }
        return {
          'success': false,
          'message': '伺服器未正確回應，請確認網路與登入狀態',
        };
      }

      return {
        'success': false,
        'message': '送出失敗，請確認是否已登入',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '發送評論失敗: $e',
      };
    }
  }

  /// 檢舉回應 (POST /inc/forum_report.php)
  /// category: '1'=劇透, '2'=辱罵攻擊, '3'=垃圾廣告, '4'=其他
  static Future<Map<String, dynamic>> reportComment({
    required String pageUrl,
    required String commentId,
    required String category,
    String memo = '',
    String data = 'books',
  }) async {
    try {
      final targetUrl = AppSettings.normalizeUrl(pageUrl);

      final token = await getAuthToken(targetUrl);
      final headers = await getHeaders(
        extra: {
          if (token.isNotEmpty) 'Authorization': token,
          'Referer': targetUrl,
          'Origin': baseUrl,
          'X-Requested-With': 'XMLHttpRequest',
          'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
        },
      );

      final response = await http
          .post(
            Uri.parse('$baseUrl/inc/forum_report.php'),
            headers: headers,
            body: {
              'category': category,
              'rid': commentId.split('-').first,
              'data': data,
              'memo': memo,
            },
          )
          .timeout(const Duration(seconds: 20));

      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          final msg = (decoded['msg'] ?? decoded['swal'] ?? '').toString().trim();
          final isSuccess = decoded['status'] == 200 ||
              decoded['status'] == '200' ||
              decoded['swal'] != null ||
              msg.contains('成功') ||
              msg.contains('感謝') ||
              msg.contains('已');
          return {
            'success': isSuccess || response.statusCode < 400,
            'message': msg.isNotEmpty ? msg : '檢舉已送出',
          };
        }
      } catch (_) {}

      return {
        'success': response.statusCode < 400,
        'message': response.statusCode < 400 ? '檢舉已送出' : '檢舉失敗',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '檢舉失敗: $e',
      };
    }
  }

  /// 刪除自己的回應 (POST /inc/forum_del.php 或 /inc/ga_del.php)
  static Future<Map<String, dynamic>> deleteComment({
    required String pageUrl,
    required String commentId,
    String data = 'books',
    String type = 'reply',
  }) async {
    try {
      final targetUrl = AppSettings.normalizeUrl(pageUrl);

      // 自動依網址類型校正 data
      String effectiveData = data.trim();
      if (targetUrl.contains('/forum/') || targetUrl.contains('/read/')) {
        effectiveData = 'forum';
      } else if (targetUrl.contains('/detail/')) {
        effectiveData = 'books';
      }
      if (effectiveData.isEmpty) {
        effectiveData = 'books';
      }

      // 先行 GET 目標頁面建立/更新當前論壇/書籍頁面防偽 Session 狀態 (如 ws_last_visit_post, ws_last_visit_code 等)
      try {
        final visitHeaders = await getHeaders();
        final visitRes = await http
            .get(Uri.parse(targetUrl), headers: visitHeaders)
            .timeout(const Duration(seconds: 15));
        await updateCookiesFromResponse(visitRes);
      } catch (_) {}

      String token = await getAuthToken(targetUrl);
      if (token.isEmpty) {
        token = await getAuthToken('$baseUrl/my/login');
      }

      final headers = await getHeaders(
        extra: {
          if (token.isNotEmpty) ...{
            'Authorization': token,
            'authorization': token,
          },
          'Referer': targetUrl,
          'Origin': baseUrl,
          'X-Requested-With': 'XMLHttpRequest',
          'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
          'Accept': 'application/json, text/javascript, */*; q=0.01',
        },
      );

      final cleanRid = commentId.contains('-') ? commentId.split('-').first.trim() : commentId.trim();

      // 原站 customizer.js 中刪除回應時：
      // let t = $(this).data("type"), e = $(this).data("comment");
      // 回應按鈕無 data-type 屬性，在 JS 為 undefined，jQuery 序列化為 type=&data=...&rid=...
      // 主貼文按鈕有 data-type="post"，序列化為 type=post&data=...&rid=...
      final primaryBody = <String, String>{
        'type': (type == 'post') ? 'post' : '',
        'data': effectiveData,
        'rid': cleanRid,
      };

      final endpoint = targetUrl.contains('guestbook') ? 'ga_del.php' : 'forum_del.php';
      final delUri = Uri.parse('$baseUrl/inc/$endpoint');

      http.Response response = await http
          .post(
            delUri,
            headers: headers,
            body: primaryBody,
          )
          .timeout(const Duration(seconds: 20));

      await updateCookiesFromResponse(response);

      Map<String, dynamic>? decodedJson;
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          decodedJson = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}

      int? status = decodedJson != null
          ? (decodedJson['status'] is int
              ? decodedJson['status'] as int
              : int.tryParse(decodedJson['status']?.toString() ?? ''))
          : null;

      // 若首次送出未回傳成功 200，且非主貼文刪除，嘗試相容 fallback 序列化變體
      if (status != 200 && type != 'post') {
        // Fallback 1: type = 'reply'
        try {
          final fallbackBody1 = <String, String>{
            'type': 'reply',
            'data': effectiveData,
            'rid': cleanRid,
          };
          final retryRes1 = await http
              .post(delUri, headers: headers, body: fallbackBody1)
              .timeout(const Duration(seconds: 15));
          await updateCookiesFromResponse(retryRes1);
          final decoded1 = jsonDecode(retryRes1.body);
          if (decoded1 is Map) {
            final s1 = decoded1['status'] is int
                ? decoded1['status'] as int
                : int.tryParse(decoded1['status']?.toString() ?? '');
            if (s1 == 200) {
              response = retryRes1;
              decodedJson = Map<String, dynamic>.from(decoded1);
              status = 200;
            }
          }
        } catch (_) {}

        // Fallback 2: 省略 type 欄位
        if (status != 200) {
          try {
            final fallbackBody2 = <String, String>{
              'data': effectiveData,
              'rid': cleanRid,
            };
            final retryRes2 = await http
                .post(delUri, headers: headers, body: fallbackBody2)
                .timeout(const Duration(seconds: 15));
            await updateCookiesFromResponse(retryRes2);
            final decoded2 = jsonDecode(retryRes2.body);
            if (decoded2 is Map) {
              final s2 = decoded2['status'] is int
                  ? decoded2['status'] as int
                  : int.tryParse(decoded2['status']?.toString() ?? '');
              if (s2 == 200) {
                response = retryRes2;
                decodedJson = Map<String, dynamic>.from(decoded2);
                status = 200;
              }
            }
          } catch (_) {}
        }
      }

      if (response.statusCode >= 400) {
        return {
          'success': false,
          'message': '伺服器回應錯誤 (${response.statusCode})',
        };
      }

      if (decodedJson != null) {
        final msg = (decodedJson['msg'] ?? decodedJson['swal'] ?? '').toString().trim();
        final url = (decodedJson['url'] ?? '').toString().trim();

        // 原站 customizer.js 嚴格判定：200 == o.status 始為刪除成功
        final bool isSuccess = status == 200;

        final String finalMsg;
        if (isSuccess) {
          finalMsg = msg.isNotEmpty ? msg : '已刪除回應';
        } else if (status == 301 || status == 303 || status == 403 || url == '/' || url.contains('login')) {
          finalMsg = '刪除失敗，請確認是否為本人發表或已登入會員';
        } else if (msg.isNotEmpty) {
          finalMsg = msg;
        } else {
          finalMsg = '刪除失敗 (狀態碼 $status)';
        }

        return {
          'success': isSuccess,
          'message': finalMsg,
        };
      }

      return {
        'success': false,
        'message': '刪除失敗，請確認登入狀態',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '刪除失敗: $e',
      };
    }
  }

  /// 會員完整資料獲取 (對應 https://www.esjzone.cc/my/profile)
  static Future<UserProfile> fetchUserProfile() async {
    try {
      final headers = await getHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/my/profile'), headers: headers)
          .timeout(const Duration(seconds: 25));

      if (response.statusCode >= 400) {
        throw Exception('狀態碼 ${response.statusCode}');
      }

      final profile = parseUserProfile(response.body);
      if (profile.uid.isNotEmpty) {
        _currentUserUid = profile.uid;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_userUidKey, profile.uid);
        await prefs.setBool(_isLoggedInKey, true);
      }
      return profile;
    } catch (e) {
      throw Exception('個人資料載入失敗: $e');
    }
  }

  /// 更新個人資料 (POST /inc/mem_edit.php)
  static Future<Map<String, dynamic>> updateUserProfile({
    required String nickname,
    required String oldNick,
    String? password,
    String? confirmPassword,
    required String age,
    required String openMsg,
    required String displayPost,
    String blacklist = '',
    String rmlist = '',
    required String bio,
  }) async {
    try {
      final token = await getAuthToken('$baseUrl/my/profile');
      final headers = await getHeaders(
        extra: {
          'Authorization': token,
          'Referer': '$baseUrl/my/profile',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
      );

      final body = <String, String>{
        'nickname': nickname,
        'old_nick': oldNick,
        'age': age,
        'open_msg': openMsg,
        'display_post': displayPost,
        'blacklist': blacklist,
        'rmlist': rmlist,
        'content': bio,
      };

      if (password != null && password.trim().isNotEmpty) {
        body['pwd'] = password.trim();
        body['pwd2'] = confirmPassword?.trim() ?? '';
      }

      final response = await http
          .post(
            Uri.parse('$baseUrl/inc/mem_edit.php'),
            headers: headers,
            body: body,
          )
          .timeout(const Duration(seconds: 25));

      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) {
          final msg = decoded['msg'] as String? ??
              (decoded['swal'] as String? ?? '資料儲存成功！');
          final bool success =
              decoded['status'] == 200 || decoded['status'] == '200' || decoded['swal'] != null;
          return {
            'success': success,
            'message': msg,
          };
        }
      } catch (_) {}

      if (response.statusCode < 400) {
        return {'success': true, 'message': '個人資料已儲存'};
      }

      return {'success': false, 'message': '儲存失敗，請稍後再試'};
    } catch (e) {
      return {'success': false, 'message': '更新錯誤: $e'};
    }
  }

  /// 獲取單頁「我的收藏」(/my/favorite)
  static Future<PaginatedNovels> fetchFavoritesPage({
    int page = 1,
    String sort = 'new',
    String? hrefTemplate,
  }) async {
    final String targetUrl;
    if (page > 1 &&
        hrefTemplate != null &&
        hrefTemplate.contains('{{number}}')) {
      targetUrl = AppSettings.normalizeUrl(
        hrefTemplate.replaceAll('{{number}}', '$page'),
      );
    } else if (sort == 'udate') {
      targetUrl =
          page <= 1 ? '$baseUrl/my/favorite/udate/' : '$baseUrl/my/favorite/udate/$page';
    } else {
      targetUrl = page <= 1 ? '$baseUrl/my/favorite' : '$baseUrl/my/favorite/$page';
    }

    final headers = await getHeaders();
    final response = await http
        .get(Uri.parse(targetUrl), headers: headers)
        .timeout(const Duration(seconds: 25));

    if (response.statusCode >= 400) {
      throw Exception('狀態碼 ${response.statusCode}');
    }

    await updateCookiesFromResponse(response);

    final novels = parseTableNovels(response.body);
    final info = parseBootpagInfo(response.body);
    return PaginatedNovels(
      novels: novels,
      currentPage: page > info.currentPage ? page : info.currentPage,
      totalPages: info.totalPages,
      pageHrefTemplate: info.hrefTemplate,
    );
  }

  /// 完整獲取全部「我的收藏」分頁清單（依序抓齊第 1..N 頁並合併去重）
  static Future<List<Novel>> fetchFavorites({
    String sort = 'new',
    void Function(List<Novel> items, int loadedPages, int totalPages)?
        onProgress,
  }) async {
    final first = await fetchFavoritesPage(page: 1, sort: sort);
    final result = <Novel>[];
    final seenIds = <String>{};

    void appendUnique(List<Novel> items) {
      for (final item in items) {
        final key = extractNovelId(item.url) ?? item.url;
        if (seenIds.add(key)) {
          result.add(item);
        }
      }
    }

    appendUnique(first.novels);
    final totalPages = first.totalPages;
    onProgress?.call(List<Novel>.unmodifiable(result), 1, totalPages);

    for (int page = 2; page <= totalPages; page++) {
      await Future.delayed(const Duration(milliseconds: 100));
      PaginatedNovels? pageData;
      for (int attempt = 0; attempt < 2; attempt++) {
        try {
          pageData = await fetchFavoritesPage(
            page: page,
            sort: sort,
            hrefTemplate: first.pageHrefTemplate,
          );
          break;
        } catch (_) {
          if (attempt == 0) {
            await Future.delayed(const Duration(milliseconds: 250));
          }
        }
      }
      if (pageData != null) {
        appendUnique(pageData.novels);
      }
      onProgress?.call(List<Novel>.unmodifiable(result), page, totalPages);
    }

    return result;
  }

  /// 獲取「觀看記錄」(/my/view)
  static Future<List<Novel>> fetchHistory() async {
    try {
      final headers = await getHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/my/view'), headers: headers)
          .timeout(const Duration(seconds: 25));

      if (response.statusCode < 400) {
        return parseTableNovels(response.body);
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// 獲取「管理的小說」(/my/book)
  static Future<List<UserListItem>> fetchMyBooks() async {
    try {
      final headers = await getHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/my/book'), headers: headers)
          .timeout(const Duration(seconds: 25));

      if (response.statusCode < 400) {
        return parseUserListItems(response.body);
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// 獲取「我的貼文」(/my/post)
  static Future<List<UserListItem>> fetchMyPosts() async {
    try {
      final headers = await getHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/my/post'), headers: headers)
          .timeout(const Duration(seconds: 25));

      if (response.statusCode < 400) {
        return parseUserListItems(response.body);
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// 獲取「我的回覆」(/my/reply)
  static Future<List<UserListItem>> fetchMyReplies() async {
    try {
      final headers = await getHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/my/reply'), headers: headers)
          .timeout(const Duration(seconds: 25));

      if (response.statusCode < 400) {
        return parseMyReplies(response.body);
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// 獲取「我的訊息」(/my/message)
  static Future<List<UserListItem>> fetchMyMessages() async {
    final headers = await getHeaders();
    final response = await http
        .get(Uri.parse('$baseUrl/my/message'), headers: headers)
        .timeout(const Duration(seconds: 25));

    await updateCookiesFromResponse(response);

    if (response.statusCode >= 400) {
      throw Exception('無法載入我的訊息 (${response.statusCode})');
    }

    return parseMyMessages(response.body);
  }

  /// 獲取私訊對話詳情 (對應 /my/message 點擊 .chat-list-box -> POST /inc/load_msg.php)
  static Future<MessageThreadDetail> fetchPrivateMessageThread({
    required String chatDataId,
    String targetName = '',
    String? pageUrl,
  }) async {
    try {
      final effectivePageUrl = (pageUrl != null && pageUrl.isNotEmpty)
          ? pageUrl
          : '$baseUrl/my/message';
      final token = await getAuthToken(effectivePageUrl);
      final headers = await getHeaders(
        extra: {
          if (token.isNotEmpty) 'Authorization': token,
          'Referer': effectivePageUrl,
          'Origin': baseUrl,
          'X-Requested-With': 'XMLHttpRequest',
          'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
          'Accept': 'application/json, text/javascript, */*; q=0.01',
        },
      );

      final response = await http
          .post(
            Uri.parse('$baseUrl/inc/load_msg.php'),
            headers: headers,
            body: {'uid': chatDataId},
          )
          .timeout(const Duration(seconds: 20));

      await updateCookiesFromResponse(response);

      if (response.statusCode >= 400) {
        throw Exception('伺服器回應錯誤 (${response.statusCode})');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final status = decoded['status'];
        if (status == 200 || status == '200') {
          return parsePrivateMessageThreadJson(
            decoded,
            targetName: targetName,
          );
        }
        final msg = (decoded['msg'] ?? decoded['swal'] ?? '').toString().trim();
        throw Exception(msg.isNotEmpty ? msg : '登入狀態已失效或無法載入私訊對話');
      }
      throw Exception('訊息資料格式不正確');
    } catch (e) {
      throw Exception('載入私訊對話失敗: $e');
    }
  }

  /// 解析 /inc/load_msg.php 回傳的私訊對話 JSON
  static MessageThreadDetail parsePrivateMessageThreadJson(
    Map<String, dynamic> decoded, {
    String targetName = '',
    String sendEndpoint = 'mem_msg',
  }) {
    final room = (decoded['room'] ?? '').toString().trim();
    final uid = (decoded['uid'] ?? '').toString().trim();
    final html = (decoded['html'] ?? '').toString();
    final messages = parseChatMessagesHtml(html);

    return MessageThreadDetail(
      title: targetName.isNotEmpty ? '正在與 $targetName 聊天中' : '私訊對話',
      targetName: targetName,
      room: room,
      uid: uid,
      id: uid,
      canReply: room.isNotEmpty || uid.isNotEmpty,
      sendEndpoint: sendEndpoint,
      messages: messages,
      rawHtml: html,
    );
  }

  /// 將純文字私訊轉為原站 #msgEditor 相容的 HTML 格式 (ENTER_BR, 僅允許 <br>)
  static String formatPrivateMessageContent(String plainText) {
    final escaped = plainText
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');
    return escaped.replaceAll('\n', '<br>');
  }

  /// 傳送私訊 (對應原站 #newMessage .btn-send[data-form="msgEditor"][data-send="mem_msg"])
  static Future<Map<String, dynamic>> sendPrivateMessage({
    required String room,
    required String uid,
    required String content,
    String sendEndpoint = 'mem_msg',
    String? pageUrl,
  }) async {
    try {
      final trimmed = content.trim();
      if (trimmed.isEmpty) {
        return {
          'success': false,
          'message': '請輸入私訊內容',
          'appendedMessages': const <ChatMessageItem>[],
        };
      }
      if (trimmed.length > 500) {
        return {
          'success': false,
          'message': '私訊內容不可超過 500 字',
          'appendedMessages': const <ChatMessageItem>[],
        };
      }

      final formatted = formatPrivateMessageContent(trimmed);
      final effectivePageUrl = (pageUrl != null && pageUrl.isNotEmpty)
          ? pageUrl
          : '$baseUrl/my/message';
      final token = await getAuthToken(effectivePageUrl);
      final headers = await getHeaders(
        extra: {
          if (token.isNotEmpty) 'Authorization': token,
          'Referer': effectivePageUrl,
          'Origin': baseUrl,
          'X-Requested-With': 'XMLHttpRequest',
          'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
          'Accept': 'application/json, text/javascript, */*; q=0.01',
        },
      );

      final cleanEndpoint = sendEndpoint.trim().replaceAll('.php', '');
      final targetEndpoint = cleanEndpoint.isEmpty ? 'mem_msg' : cleanEndpoint;

      final response = await http
          .post(
            Uri.parse('$baseUrl/inc/$targetEndpoint.php'),
            headers: headers,
            body: {
              'room': room,
              'uid': uid,
              'content': formatted,
            },
          )
          .timeout(const Duration(seconds: 20));

      await updateCookiesFromResponse(response);

      if (response.statusCode >= 400) {
        return {
          'success': false,
          'message': '伺服器回應錯誤 (${response.statusCode})',
          'appendedMessages': const <ChatMessageItem>[],
        };
      }

      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final messageHtml =
            decoded['message'] is String ? decoded['message'] as String : '';
        final msg = (decoded['msg'] ?? '').toString().trim();
        final swal = (decoded['swal'] ?? '').toString().trim();
        final status = decoded['status'];
        final isSuccess = messageHtml.isNotEmpty ||
            ((status == 200 || status == '200') && msg.isEmpty);

        List<ChatMessageItem> appendedMessages = const [];
        if (messageHtml.isNotEmpty) {
          appendedMessages = parseChatMessagesHtml(messageHtml);
        }

        return {
          'success': isSuccess,
          'message': msg.isNotEmpty
              ? msg
              : (swal.isNotEmpty
                  ? swal
                  : (isSuccess ? '訊息已送出' : '私訊送出失敗')),
          'appendedMessages': appendedMessages,
        };
      }

      return {
        'success': false,
        'message': '伺服器回應格式不正確',
        'appendedMessages': const <ChatMessageItem>[],
      };
    } catch (e) {
      return {
        'success': false,
        'message': '發送私訊失敗: $e',
        'appendedMessages': const <ChatMessageItem>[],
      };
    }
  }

  /// 獲取訊息對話詳情 (對應原站 .btn-load-modal-data -> POST /inc/{data-path}.php)
  static Future<MessageThreadDetail> fetchMessageDetail({
    required String modalPath,
    required String modalId,
    String? pageUrl,
    String sendEndpoint = '',
  }) async {
    final cleanPath = modalPath.trim().replaceAll('.php', '');
    if (cleanPath == 'load_msg') {
      return fetchPrivateMessageThread(
        chatDataId: modalId,
        pageUrl: pageUrl,
      );
    }
    try {
      final effectivePageUrl = (pageUrl != null && pageUrl.isNotEmpty)
          ? pageUrl
          : '$baseUrl/my/message';
      final targetEndpoint = cleanPath.isEmpty ? 'mem_msg' : cleanPath;
      final token = await getAuthToken(effectivePageUrl);
      final headers = await getHeaders(
        extra: {
          if (token.isNotEmpty) 'Authorization': token,
          'Referer': effectivePageUrl,
          'Origin': baseUrl,
          'X-Requested-With': 'XMLHttpRequest',
          'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
          'Accept': 'application/json, text/javascript, */*; q=0.01',
        },
      );

      final response = await http
          .post(
            Uri.parse('$baseUrl/inc/$targetEndpoint.php'),
            headers: headers,
            body: {'id': modalId},
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode >= 400) {
        throw Exception('伺服器回應錯誤 (${response.statusCode})');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final status = decoded['status'];
        if (status == 200 || status == '200' || decoded['html'] != null) {
          return parseMessageDetailJson(
            decoded,
            defaultSendEndpoint: sendEndpoint.isNotEmpty ? sendEndpoint : '${targetEndpoint}_send',
          );
        }
        final msg = (decoded['msg'] ?? decoded['swal'] ?? '無法載入訊息詳情').toString();
        throw Exception(msg);
      }
      throw Exception('訊息資料格式不正確');
    } catch (e) {
      throw Exception('載入訊息對話失敗: $e');
    }
  }

  /// 回覆私訊 / 訊息對話 (對應原站 .btn-send[data-form="msgEditor"] -> POST /inc/{data-send}.php)
  static Future<Map<String, dynamic>> sendMessageReply({
    required String sendEndpoint,
    required String code,
    required String id,
    required String contentHtml,
    String? pageUrl,
  }) async {
    try {
      final effectivePageUrl = (pageUrl != null && pageUrl.isNotEmpty)
          ? pageUrl
          : '$baseUrl/my/message';
      final cleanSend = sendEndpoint.trim().replaceAll('.php', '');
      final candidates = <String>[
        if (cleanSend.isNotEmpty) cleanSend,
        'mem_msg_send',
        'mem_message_send',
        'mem_msg_reply',
        'mem_msg',
      ];

      final token = await getAuthToken(effectivePageUrl);
      final headers = await getHeaders(
        extra: {
          if (token.isNotEmpty) 'Authorization': token,
          'Referer': effectivePageUrl,
          'Origin': baseUrl,
          'X-Requested-With': 'XMLHttpRequest',
          'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
          'Accept': 'application/json, text/javascript, */*; q=0.01',
        },
      );

      for (final endpoint in candidates.toSet()) {
        try {
          final response = await http
              .post(
                Uri.parse('$baseUrl/inc/$endpoint.php'),
                headers: headers,
                body: {
                  'code': code,
                  'id': id,
                  'content': contentHtml,
                },
              )
              .timeout(const Duration(seconds: 20));

          if (response.statusCode == 404) continue;
          if (response.statusCode >= 400) {
            return {
              'success': false,
              'message': '伺服器回應錯誤 (${response.statusCode})',
            };
          }

          final decoded = jsonDecode(response.body);
          if (decoded is Map) {
            final status = decoded['status'];
            final msg = (decoded['msg'] ?? decoded['swal'] ?? '').toString().trim();
            final messageHtml = decoded['message']?.toString() ?? '';
            final isSuccess = status == 200 || status == '200' || messageHtml.isNotEmpty;

            List<ChatMessageItem> appendedMessages = const [];
            if (messageHtml.isNotEmpty) {
              appendedMessages = parseChatMessagesHtml(messageHtml);
            }

            return {
              'success': isSuccess,
              'message': msg.isNotEmpty ? msg : (isSuccess ? '訊息已送出' : '訊息送出失敗'),
              'appendedMessages': appendedMessages,
            };
          }
        } catch (_) {}
      }

      return {
        'success': false,
        'message': '訊息送出失敗，請稍後再試',
      };
    } catch (e) {
      return {
        'success': false,
        'message': '發送訊息失敗: $e',
      };
    }
  }

  /// 獲取「經驗值記錄」(/my/record)
  static Future<List<UserListItem>> fetchMyRecords() async {
    try {
      final headers = await getHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/my/record'), headers: headers)
          .timeout(const Duration(seconds: 25));

      if (response.statusCode < 400) {
        return parseUserListItems(response.body);
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// 獲取「系統訊息」(/my/sys)
  static Future<List<UserListItem>> fetchMySys() async {
    try {
      final headers = await getHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/my/sys'), headers: headers)
          .timeout(const Duration(seconds: 25));

      if (response.statusCode < 400) {
        return parseUserListItems(response.body);
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// 獲取「問題與建議」(/my/ticket)
  static Future<List<UserListItem>> fetchMyTickets() async {
    try {
      final headers = await getHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/my/ticket'), headers: headers)
          .timeout(const Duration(seconds: 25));

      if (response.statusCode < 400) {
        return parseUserListItems(response.body);
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// 獲取「錯漏字回報」(/my/fixed)
  static Future<List<UserListItem>> fetchMyFixed() async {
    try {
      final headers = await getHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl/my/fixed'), headers: headers)
          .timeout(const Duration(seconds: 25));

      if (response.statusCode < 400) {
        return parseUserListItems(response.body);
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  // ===================== 解析方法 =====================

  /// 解析 UserProfile（包含全部資訊及表單預設值）
  static UserProfile parseUserProfile(String html) {
    final document = html_parser.parse(html);

    // 1. 暱稱
    final nicknameInput = document.querySelector('input[name="nickname"]')?.attributes['value'];
    final oldNickInput = document.querySelector('input[name="old_nick"]')?.attributes['value'];
    final name = _cleanText(nicknameInput) ??
        _cleanText(document.querySelector('meta[property="og:title"]')?.attributes['content']) ??
        _cleanText(document.querySelector('.user-info h4')?.text) ??
        '會員';

    // 2. Email
    final emailInput = document.querySelector('#reg-email')?.attributes['value'] ??
        document.querySelector('input[type="email"]')?.attributes['value'] ??
        '';

    // 3. 頭像 (只從會員資訊區塊中抓取，絕不隨意抓取其他圖片)
    String avatarUrl = '';
    final avatarImg = document.querySelector('.user-info .user-avatar img, .user-avatar img, .edit-avatar + img');
    if (avatarImg != null) {
      final src = avatarImg.attributes['src'] ?? '';
      if (src.isNotEmpty && !src.contains('nophoto') && !src.contains('empty.jpg')) {
        avatarUrl = src.startsWith('http') ? src : (src.startsWith('/') ? '$baseUrl$src' : '$baseUrl/$src');
      }
    }

    // 4. 個人 URL
    final urlEl = document.querySelector('a.url, label a[href*="profile?uid="]');
    final profileUrl = urlEl?.attributes['href'] ?? '';
    final uidMatch = RegExp(r'uid=(\d+)').firstMatch(profileUrl);
    final uid = uidMatch?.group(1) ?? '';

    // 5. 經驗值, 等級, 註冊日期
    String exp = '';
    String regDate = '';
    String level = '';

    final expEl = document.querySelector('.user-card, [class*="exp"]');
    if (expEl != null) {
      final match = RegExp(r'(\d+)\s*exp', caseSensitive: false).firstMatch(expEl.text);
      if (match != null) exp = '${match.group(1)} exp';
    }

    final allText = document.body?.text ?? '';
    final regMatch = RegExp(r'註冊日期\s*[:：]?\s*(\d{4}-\d{2}-\d{2})').firstMatch(allText);
    if (regMatch != null) regDate = regMatch.group(1) ?? '';

    final levelMatch = RegExp(r'([A-Z]級\s*Lv\d+|\d+級|\bLv\d+\b)').firstMatch(allText);
    if (levelMatch != null) level = levelMatch.group(1) ?? '';

    // 6. 年齡、私訊、小說資訊設定
    final ageSelect = document.querySelector('select[name="age"] option[selected]')?.attributes['value'] ??
        document.querySelector('select[name="age"]')?.attributes['value'] ??
        '0';
    final openMsgSelect = document.querySelector('select[name="open_msg"] option[selected]')?.attributes['value'] ??
        document.querySelector('select[name="open_msg"]')?.attributes['value'] ??
        '1';
    final displayPostSelect = document.querySelector('select[name="display_post"] option[selected]')?.attributes['value'] ??
        document.querySelector('select[name="display_post"]')?.attributes['value'] ??
        '1';

    // 7. 黑名單
    final blacklist = document.querySelector('input[name="blacklist"]')?.attributes['value'] ?? '';

    // 8. 個人簡介 (從 Froala 編輯器或 input[name="content"] 抓取)
    String bio = document.querySelector('input[name="content"]')?.attributes['value'] ??
        document.querySelector('#form-edit')?.text ??
        document.querySelector('.fr-view')?.text ??
        '';
    bio = _cleanText(bio) ?? '';

    // 9. 回覆數與訊息數徽章
    int replyCount = 0;
    int messageCount = 0;
    final replyLink = document.querySelector('a[href*="/my/reply"]');
    if (replyLink != null) {
      final m = RegExp(r'(\d+)').firstMatch(replyLink.text);
      if (m != null) replyCount = int.tryParse(m.group(1)!) ?? 0;
    }
    final msgLink = document.querySelector('a[href*="/my/message"]');
    if (msgLink != null) {
      final m = RegExp(r'(\d+)').firstMatch(msgLink.text);
      if (m != null) messageCount = int.tryParse(m.group(1)!) ?? 0;
    }

    return UserProfile(
      name: name,
      oldNick: oldNickInput ?? name,
      avatarUrl: avatarUrl,
      email: emailInput,
      profileUrl: profileUrl,
      uid: uid,
      exp: exp,
      regDate: regDate,
      level: level,
      age: ageSelect,
      openMsg: openMsgSelect,
      displayPost: displayPostSelect,
      blacklist: blacklist,
      bio: bio,
      replyCount: replyCount,
      messageCount: messageCount,
    );
  }

  /// 解析首頁資料（支援解析翻譯、原創、翻譯 R18、原創 R18 與推薦）
  static HomeData parseHomeData(String html) {
    final document = html_parser.parse(html);
    final allBooks = parseHomeBooks(html);

    if (allBooks.isEmpty) {
      return HomeData.empty();
    }

    List<Novel> translated = [];
    List<Novel> original = [];
    List<Novel> translatedR18 = [];
    List<Novel> originalR18 = [];
    List<Novel> recommendations = [];

    final h3s = document.querySelectorAll('h3, h4, h2, .widget-title');
    for (final h in h3s) {
      final title = h.text.trim();
      if (title.isEmpty) continue;

      dom.Element? container = h;
      while (container != null &&
          container.nextElementSibling == null &&
          container != document.body) {
        container = container.parent;
      }
      dom.Element? nextRow = container?.nextElementSibling;
      List<dom.Element> cards = nextRow != null
          ? nextRow.querySelectorAll('.card.mb-30')
          : <dom.Element>[];
      if (cards.isEmpty && container?.parent != null) {
        final parentNext = container!.parent!.nextElementSibling;
        if (parentNext != null) {
          cards = parentNext.querySelectorAll('.card.mb-30');
        }
      }
      if (cards.isEmpty) continue;

      final books = _collectBooks(cards);

      final isR18Section = title.toUpperCase().contains('R18') ||
          title.contains('18+') ||
          title.contains('18禁') ||
          title.contains('成人');

      if ((title.contains('翻譯') || title.contains('日輕') || title.contains('韓輕')) && isR18Section) {
        translatedR18 = books.map((b) => Novel(
          title: b.title,
          coverUrl: b.coverUrl,
          url: b.url,
          views: b.views,
          likes: b.likes,
          isAdult: true,
          author: b.author,
          tags: b.tags.contains('R18') ? b.tags : [...b.tags, 'R18'],
          lastChapter: b.lastChapter,
          description: b.description,
        )).toList();
      } else if (title.contains('原創') && isR18Section) {
        originalR18 = books.map((b) => Novel(
          title: b.title,
          coverUrl: b.coverUrl,
          url: b.url,
          views: b.views,
          likes: b.likes,
          isAdult: true,
          author: b.author,
          tags: b.tags.contains('R18') ? b.tags : [...b.tags, 'R18'],
          lastChapter: b.lastChapter,
          description: b.description,
        )).toList();
      } else if ((title.contains('翻譯') || title.contains('日輕') || title.contains('韓輕')) && !isR18Section) {
        if (translated.isEmpty) {
          translated = books;
        } else {
          translated = [...translated, ...books];
        }
      } else if (title.contains('原創') && !isR18Section) {
        if (original.isEmpty) {
          original = books;
        } else {
          original = [...original, ...books];
        }
      } else if (title.contains('推薦') || title.contains('熱門') || title.contains('排行')) {
        if (recommendations.isEmpty) {
          recommendations = books;
        }
      }
    }

    if (translated.isEmpty) {
      translated = allBooks.take(8).toList();
    }
    if (original.isEmpty) {
      original = allBooks.skip(8).take(8).toList();
    }
    if (recommendations.isEmpty) {
      recommendations = allBooks.skip(16).take(8).toList();
    }

    if (translatedR18.isEmpty) {
      translatedR18 = translated.where((b) => b.isAdult).toList();
    }
    if (originalR18.isEmpty) {
      originalR18 = original.where((b) => b.isAdult).toList();
    }

    return HomeData(
      recentlyUpdateTranslated: translated,
      recentlyUpdateOriginal: original,
      recentlyUpdateTranslatedR18: translatedR18,
      recentlyUpdateOriginalR18: originalR18,
      recommendations: recommendations,
    );
  }

  /// 解析頁面上的所有卡片小說
  static List<Novel> parseHomeBooks(String html) {
    final document = html_parser.parse(html);
    final cards = document.querySelectorAll('.card.mb-30');
    if (cards.isNotEmpty) {
      return _collectBooks(cards);
    }
    return _collectBooks(document.querySelectorAll('a[href*="/detail/"]'));
  }

  /// 解析分類小說
  static List<Novel> parseCategoryNovels(String html) {
    return parseHomeBooks(html);
  }

  /// 解析表格形式的小說清單（例如 /my/favorite, /my/view）
  static List<Novel> parseTableNovels(String html) {
    final document = html_parser.parse(html);
    final result = <Novel>[];
    final seen = <String>{};

    final rows = document.querySelectorAll('table tbody tr, table tr');
    for (final row in rows) {
      final link = row.querySelector('h5.product-title a[href*="/detail/"]') ??
          row.querySelector('.product-title a[href*="/detail/"]') ??
          row.querySelector('a[href*="/detail/"], a[href*="/forum/"]');
      if (link == null) continue;

      final href = link.attributes['href'] ?? '';
      final novelId = extractNovelId(href);
      if (novelId == null) continue;

      final detailUrl = '$baseUrl/detail/$novelId.html';
      if (!seen.add(detailUrl)) continue;

      final title = _cleanText(link.text) ?? '未知小說';
      if (title == '詳情' || title == '閱讀' || title == '刪除') continue;

      // 嚴格解析封面，不關聯無關圖標
      final cover = _findCoverFromCardOrRow(row);

      // 解析最新章節、最後觀看與更新日期
      String lastChapter = '';
      String lastViewed = '';
      String updateDate = '';

      final epDivs = row.querySelectorAll('.book-ep > div');
      for (final div in epDivs) {
        final t = _cleanText(div.text) ?? '';
        if (t.isEmpty) continue;
        if (t.startsWith('最新：') || t.startsWith('最新:')) {
          lastChapter = t.replaceFirst(RegExp(r'^最新[:：]\s*'), '').trim();
        } else if (t.startsWith('最後觀看：') ||
            t.startsWith('最後觀看:') ||
            t.startsWith('最后观看：') ||
            t.startsWith('最后观看:')) {
          lastViewed =
              t.replaceFirst(RegExp(r'^(?:最後觀看|最后观看)[:：]\s*'), '').trim();
        }
      }

      final updateEl = row.querySelector('.book-update');
      if (updateEl != null) {
        final ut = _cleanText(updateEl.text) ?? '';
        updateDate =
            ut.replaceFirst(RegExp(r'^(?:更新日期|更新時間)[:：]\s*'), '').trim();
      }

      final allText = row.text;
      if (lastChapter.isEmpty) {
        final epMatch =
            RegExp(r'(?:最新|最後觀看|最后观看)[:：]\s*([^\n\r]+)').firstMatch(allText);
        if (epMatch != null) {
          lastChapter = _cleanText(epMatch.group(1)) ?? '';
        }
      }
      if (updateDate.isEmpty) {
        final dateMatch = RegExp(r'(\d{4}-\d{2}-\d{2}(?:\s+\d{2}:\d{2})?)')
            .firstMatch(allText);
        if (dateMatch != null) updateDate = dateMatch.group(1) ?? '';
      }

      final hasAdultBadge = row.querySelector('.product-badge') != null ||
          allText.toUpperCase().contains('R18') ||
          allText.contains('18+') ||
          allText.contains('18禁');

      result.add(Novel(
        title: title,
        coverUrl: cover,
        url: detailUrl,
        views: 0,
        likes: 0,
        isAdult: hasAdultBadge,
        tags: hasAdultBadge ? const ['R18'] : const [],
        lastChapter: lastChapter,
        updateDate: updateDate,
        description: lastViewed.isNotEmpty ? lastViewed : updateDate,
      ));
    }

    if (result.isEmpty) {
      return parseHomeBooks(html);
    }

    return result;
  }

  /// 專門解析「我的訊息」(/my/message) 頁面與各種會員列表項目
  static List<UserListItem> parseMyMessages(String html) {
    final document = html_parser.parse(html);

    String defaultSendEndpoint = '';
    final newMsgBtn =
        document.querySelector('#newMessage .btn-send[data-send]') ??
            document.querySelector('.btn-send[data-form="msgEditor"]');
    if (newMsgBtn != null) {
      final sendAttr = (newMsgBtn.attributes['data-send'] ?? '').trim();
      if (sendAttr.isNotEmpty) {
        defaultSendEndpoint = sendAttr;
      }
    }

    bool isInsideSidebarOrNav(dom.Element el) {
      dom.Element? p = el;
      while (p != null) {
        final tag = p.localName?.toLowerCase() ?? '';
        final cls = p.attributes['class'] ?? '';
        final id = p.attributes['id'] ?? '';
        if (tag == 'nav' ||
            tag == 'header' ||
            tag == 'footer' ||
            tag == 'aside' ||
            cls.contains('user-info-wrapper') ||
            cls.contains('offcanvas-container') ||
            cls.contains('site-menu') ||
            (cls.contains('list-group') && tag == 'nav') ||
            id == 'mobile-menu') {
          return true;
        }
        p = p.parent;
      }
      return false;
    }

    dom.Element? mainContainer;
    for (final col in document.querySelectorAll('.col-lg-8, .col-xl-9, #comments')) {
      if (col.querySelector('nav.list-group, .user-info-wrapper') == null) {
        mainContainer = col;
        break;
      }
    }
    final searchRoot = mainContainer ?? document.body ?? document.documentElement;

    final chatBoxes = searchRoot
            ?.querySelectorAll('.comment.chat-list-box, .chat-list-box')
            .where((el) => !isInsideSidebarOrNav(el))
            .toList() ??
        const <dom.Element>[];

    if (chatBoxes.isNotEmpty) {
      final result = <UserListItem>[];
      final seenKeys = <String>{};

      for (final el in chatBoxes) {
        final chatDataId = (el.attributes['data-id'] ?? '').trim();
        final targetName =
            _cleanText(el.querySelector('#target')?.text) ??
                _cleanText(el.querySelector('.comment-title a')?.text) ??
                '';
        final titleText =
            _cleanText(el.querySelector('.comment-title')?.text) ?? targetName;
        final isSentBySelf = titleText.contains('你對');

        final profileHref = (el
                    .querySelector('.comment-title a, .comment-author-ava a')
                    ?.attributes['href'] ??
                '')
            .trim();
        final uidMatch = RegExp(r'uid=(\d+)').firstMatch(profileHref);
        final targetUid = uidMatch?.group(1) ??
            (chatDataId.contains('-') ? chatDataId.split('-').last : '');

        final date = _cleanText(el.querySelector('.comment-meta')?.text) ?? '';
        final subtitle = _cleanText(
              el.querySelector('p.comment-text, .comment-text')?.text,
            ) ??
            '';

        String avatarUrl = '';
        final avaEl = el.querySelector('.lazyload-author-ava, .comment-author-ava img');
        if (avaEl != null) {
          final dataSrc = (avaEl.attributes['data-src'] ?? '').trim();
          final styleBg =
              (_extractStyleBackgroundUrl(avaEl.attributes['style']) ?? '')
                  .trim();
          final imgSrc = (avaEl.attributes['src'] ?? '').trim();
          final rawSrc = dataSrc.isNotEmpty
              ? dataSrc
              : (styleBg.isNotEmpty ? styleBg : imgSrc);
          final normalized = _normalizeCoverUrl(rawSrc);
          if (normalized.isNotEmpty && !normalized.contains('empty.jpg')) {
            avatarUrl = normalized;
          }
        }

        final isUnread = el.classes.contains('unread') ||
            el.querySelector('.badge-danger, .badge-primary, .unread') != null;

        final dedupKey = '$chatDataId|$date|$subtitle';
        if (!seenKeys.add(dedupKey)) continue;

        final fullUrl = profileHref.isNotEmpty
            ? _normalizeCoverUrl(profileHref)
            : '$baseUrl/my/message';

        result.add(UserListItem(
          title: titleText.isNotEmpty ? titleText : targetName,
          url: fullUrl,
          subtitle: subtitle,
          date: date,
          coverUrl: avatarUrl,
          modalPath: 'load_msg',
          modalTarget: 'newMessage',
          modalId: chatDataId,
          sendEndpoint:
              defaultSendEndpoint.isNotEmpty ? defaultSendEndpoint : 'mem_msg',
          isUnread: isUnread,
          targetName: targetName,
          targetUid: targetUid,
          chatDataId: chatDataId,
          isSentBySelf: isSentBySelf,
        ));
      }

      if (result.isNotEmpty) {
        return result;
      }
    }

    return parseUserListItems(html, isMessagePage: true);
  }

  /// 解析通用會員清單項目（/my/book, /my/post, /my/message, etc.）
  /// 嚴格限定在右側主內容區塊 (.col-lg-8, .col-xl-9)，排除左側 nav.list-group 選單！
  static List<UserListItem> parseUserListItems(String html, {bool isMessagePage = false}) {
    final document = html_parser.parse(html);
    final result = <UserListItem>[];
    final seenKeys = <String>{};

    // 找出頁面 modal 中對應 msgEditor 的發送端點 data-send（例如 mem_msg_send）
    String defaultSendEndpoint = '';
    for (final btn in document.querySelectorAll('.btn-send[data-send]')) {
      final sendAttr = (btn.attributes['data-send'] ?? '').trim();
      final formAttr = (btn.attributes['data-form'] ?? '').trim();
      if (sendAttr.isNotEmpty && sendAttr != 'forum_report') {
        if (formAttr == 'msgEditor' || defaultSendEndpoint.isEmpty) {
          defaultSendEndpoint = sendAttr;
        }
      }
    }

    // 判斷節點是否位於左側導覽列、頁首、頁尾或側邊欄
    bool isInsideSidebarOrNav(dom.Element el) {
      dom.Element? p = el;
      while (p != null) {
        final tag = p.localName?.toLowerCase() ?? '';
        final cls = p.attributes['class'] ?? '';
        final id = p.attributes['id'] ?? '';
        if (tag == 'nav' ||
            tag == 'header' ||
            tag == 'footer' ||
            tag == 'aside' ||
            cls.contains('user-info-wrapper') ||
            cls.contains('offcanvas-container') ||
            cls.contains('site-menu') ||
            (cls.contains('list-group') && tag == 'nav') ||
            id == 'mobile-menu') {
          return true;
        }
        p = p.parent;
      }
      return false;
    }

    // 優先鎖定右側主內容欄 (.col-lg-8, .col-xl-9)
    dom.Element? mainContainer;
    for (final col in document.querySelectorAll('.col-lg-8, .col-xl-9, .col-md-8, .col-md-9')) {
      if (col.querySelector('nav.list-group, .user-info-wrapper') == null) {
        mainContainer = col;
        break;
      }
    }
    final searchRoot = mainContainer ?? document.body ?? document.documentElement;
    if (searchRoot == null) return result;

    // 1. 解析表格列 (table tbody tr, table tr)
    final tableRows = searchRoot.querySelectorAll('table tbody tr, table tr');
    for (final row in tableRows) {
      if (isInsideSidebarOrNav(row)) continue;
      if (row.querySelector('th') != null) continue; // 跳過表頭列

      final tds = row.querySelectorAll('td');
      final modalBtn = row.querySelector('.btn-load-modal-data') ??
          (row.classes.contains('btn-load-modal-data') ? row : null);
      final modalPath = (modalBtn?.attributes['data-path'] ?? '').trim();
      final modalTarget = (modalBtn?.attributes['data-target'] ?? '').trim();
      final modalId = (modalBtn?.attributes['data-id'] ?? '').trim();

      // 寻找最合適的連結或文字標題
      dom.Element? primaryLink;
      for (final a in row.querySelectorAll('a')) {
        final href = (a.attributes['href'] ?? '').trim();
        final aText = _cleanText(a.text) ?? '';
        if (aText.isEmpty || aText == '刪除' || aText == '檢舉') continue;
        if (href.contains('/detail/') ||
            href.contains('/forum/') ||
            a.classes.contains('btn-load-modal-data') ||
            primaryLink == null) {
          primaryLink = a;
          if (href.contains('/detail/') ||
              href.contains('/forum/') ||
              a.classes.contains('btn-load-modal-data')) {
            break;
          }
        }
      }

      final cellTexts = <String>[];
      for (final td in tds) {
        final t = _cleanText(td.text);
        if (t != null && t.isNotEmpty) {
          cellTexts.add(t);
        }
      }

      String title = '';
      if (primaryLink != null) {
        title = _cleanText(primaryLink.text) ?? '';
      } else if (cellTexts.isNotEmpty) {
        title = cellTexts.first;
      } else if (modalBtn != null && modalBtn != row) {
        title = _cleanText(modalBtn.text) ?? '';
      } else {
        title = _cleanText(row.querySelector('h5, h6, strong, b')?.text) ?? '';
      }

      final dateRegex = RegExp(r'(\d{4}-\d{2}-\d{2}(?:\s+\d{2}:\d{2}(?::\d{2})?)?)');
      String date = '';
      final fullRowText = _cleanText(row.text) ?? '';
      final dateMatch = dateRegex.firstMatch(fullRowText);
      if (dateMatch != null) {
        date = dateMatch.group(1) ?? '';
      }

      if (title.isEmpty || title == '查看' || title == '檢視' || title == '讀取' || title == '回覆') {
        for (final ct in cellTexts) {
          if (ct == date || ct == '查看' || ct == '檢視' || ct == '刪除') continue;
          title = ct;
          break;
        }
      }

      if (title.isEmpty) continue;
      if (title.contains('標題') && (title.contains('狀態') || title.contains('時間') || title.contains('日期'))) {
        continue;
      }

      String subtitle = '';
      for (final ct in cellTexts) {
        if (ct == title || ct == date || ct == '查看' || ct == '檢視' || ct == '刪除') continue;
        final cleanedCt = ct.replaceAll(date, '').trim();
        if (cleanedCt.isNotEmpty && cleanedCt != title) {
          subtitle = subtitle.isEmpty ? cleanedCt : '$subtitle · $cleanedCt';
        }
      }

      String href = (primaryLink?.attributes['href'] ?? '').trim();
      if (href.startsWith('javascript:') || href == '#') {
        href = '';
      }
      final fullUrl = href.isEmpty
          ? (isMessagePage || modalPath.isNotEmpty ? '$baseUrl/my/message' : '')
          : (href.startsWith('http')
              ? href
              : (href.startsWith('/') ? '$baseUrl$href' : '$baseUrl/$href'));

      // 檢查是否有頭像或封面
      String coverOrAvatar = _findCoverFromCardOrRow(row);
      if (coverOrAvatar.isEmpty) {
        final avaEl = row.querySelector('.lazyload-author-ava, .comment-author-ava img, img');
        if (avaEl != null) {
          final src = avaEl.attributes['data-src'] ??
              _extractStyleBackgroundUrl(avaEl.attributes['style']) ??
              avaEl.attributes['src'] ??
              '';
          final normalized = _normalizeCoverUrl(src);
          if (normalized.isNotEmpty && !normalized.contains('empty.jpg')) {
            coverOrAvatar = normalized;
          }
        }
      }

      String extra = '';
      if (fullRowText.contains('已審核上線')) {
        extra = '已審核上線';
      } else if (fullRowText.contains('審核中')) {
        extra = '審核中';
      } else if (fullRowText.contains('未讀') || row.querySelector('.badge-danger, .text-danger, .unread') != null) {
        extra = '未讀';
      } else if (modalPath.isNotEmpty) {
        extra = '點擊查看對話';
      }

      final isUnread = extra == '未讀' ||
          row.classes.contains('unread') ||
          row.querySelector('.badge-danger, .badge-primary, .unread') != null;

      final dedupKey = '$title|$modalId|$date|$fullUrl';
      if (!seenKeys.add(dedupKey)) continue;

      result.add(UserListItem(
        title: title,
        url: fullUrl,
        subtitle: subtitle,
        extraInfo: extra,
        date: date,
        coverUrl: coverOrAvatar,
        modalPath: modalPath,
        modalTarget: modalTarget,
        modalId: modalId,
        sendEndpoint: defaultSendEndpoint,
        isUnread: isUnread,
      ));
    }

    // 2. 若頁面使用非表格的 .btn-load-modal-data、.comment 或 .media 卡片列表（例如 /my/message 對話列表）
    if (result.isEmpty) {
      final candidates = searchRoot.querySelectorAll(
        '.btn-load-modal-data, .comment, .media, .list-group-item',
      );
      for (final item in candidates) {
        if (isInsideSidebarOrNav(item)) continue;
        // 避免抓到側邊欄連結
        final itemHref = (item.attributes['href'] ?? '').trim();
        if (item.classes.contains('list-group-item') &&
            (itemHref.contains('/my/profile') ||
                itemHref.contains('/my/favorite') ||
                itemHref.contains('/my/view') ||
                itemHref.contains('/my/book') ||
                itemHref.contains('/my/post') ||
                itemHref.contains('/my/reply') ||
                itemHref.contains('/my/message') ||
                itemHref.contains('/my/record') ||
                itemHref.contains('/my/sys') ||
                itemHref.contains('/my/ticket') ||
                itemHref.contains('/my/fixed'))) {
          continue;
        }

        final modalBtn = item.classes.contains('btn-load-modal-data')
            ? item
            : item.querySelector('.btn-load-modal-data');
        final modalPath = (modalBtn?.attributes['data-path'] ?? '').trim();
        final modalTarget = (modalBtn?.attributes['data-target'] ?? '').trim();
        final modalId = (modalBtn?.attributes['data-id'] ?? '').trim();

        final link = item.localName == 'a' ? item : item.querySelector('a');
        String href = (link?.attributes['href'] ?? '').trim();
        if (href.startsWith('javascript:') || href == '#') {
          href = '';
        }

        final dateRegex = RegExp(r'(\d{4}-\d{2}-\d{2}(?:\s+\d{2}:\d{2}(?::\d{2})?)?)');
        final rawText = _cleanText(item.text) ?? '';
        if (rawText.isEmpty) continue;

        final dateMatch = dateRegex.firstMatch(rawText);
        final date = dateMatch?.group(1) ?? '';

        String title = _cleanText(
              item.querySelector('.comment-title, .media-heading, h5, h6, strong, b')?.text,
            ) ??
            _cleanText(link?.text) ??
            rawText.replaceAll(date, '').trim();
        if (title.isEmpty) continue;

        String subtitle = _cleanText(
              item.querySelector('.comment-body p, .comment-text, p')?.text,
            ) ??
            '';
        if (subtitle == title) subtitle = '';

        String avatarUrl = '';
        final avaEl = item.querySelector('.lazyload-author-ava, .comment-author-ava img, img');
        if (avaEl != null) {
          final src = avaEl.attributes['data-src'] ??
              _extractStyleBackgroundUrl(avaEl.attributes['style']) ??
              avaEl.attributes['src'] ??
              '';
          avatarUrl = _normalizeCoverUrl(src);
        }

        final fullUrl = href.isEmpty
            ? (isMessagePage || modalPath.isNotEmpty ? '$baseUrl/my/message' : '')
            : (href.startsWith('http')
                ? href
                : (href.startsWith('/') ? '$baseUrl$href' : '$baseUrl/$href'));

        final isUnread = item.classes.contains('unread') ||
            item.querySelector('.badge-danger, .badge-primary, .unread') != null;

        final dedupKey = '$title|$modalId|$date|$fullUrl';
        if (!seenKeys.add(dedupKey)) continue;

        result.add(UserListItem(
          title: title,
          url: fullUrl,
          subtitle: subtitle,
          extraInfo: modalPath.isNotEmpty ? '點擊查看對話' : '',
          date: date,
          coverUrl: avatarUrl,
          modalPath: modalPath,
          modalTarget: modalTarget,
          modalId: modalId,
          sendEndpoint: defaultSendEndpoint,
          isUnread: isUnread,
        ));
      }
    }

    return result;
  }

  /// 從「我的回覆」原始文字中提取純淨「主旨」內容，移除重複標題、回覆人與殘留日期標籤
  static String extractMyReplySubject(String rawText, {String title = ''}) {
    var cleaned = _cleanText(rawText) ?? '';
    if (cleaned.isEmpty) return '';

    final subjectMatch = RegExp(
      r'主旨\s*[:：]\s*(.+?)(?=\s*(?:回覆人|回复人|回覆日期|回复日期|回覆時間|回复时间|作者|發表人|发表人)\s*[:：]|$)',
    ).firstMatch(cleaned);
    if (subjectMatch != null) {
      final extracted = subjectMatch.group(1)?.trim() ?? '';
      return extracted == title.trim() ? '' : extracted;
    }

    final trimmedTitle = title.trim();
    if (trimmedTitle.isNotEmpty && cleaned.startsWith(trimmedTitle)) {
      cleaned = cleaned.substring(trimmedTitle.length).trim();
    }
    cleaned = cleaned
        .replaceFirst(
          RegExp(
            r'\s*(?:回覆人|回复人|回覆日期|回复日期|回覆時間|回复时间|作者|發表人|发表人)\s*[:：].*$',
          ),
          '',
        )
        .trim();

    if (cleaned.isEmpty || cleaned == trimmedTitle) return '';
    return cleaned;
  }

  /// 解析「我的回覆」(/my/reply) HTML，將每筆條目副標題精簡為純淨主旨
  static List<UserListItem> parseMyReplies(String htmlContent) {
    final items = parseUserListItems(htmlContent);
    return items
        .map(
          (item) => UserListItem(
            title: item.title,
            url: item.url,
            subtitle: extractMyReplySubject(item.subtitle, title: item.title),
            extraInfo: item.extraInfo,
            date: item.date,
            coverUrl: item.coverUrl,
            modalPath: item.modalPath,
            modalTarget: item.modalTarget,
            modalId: item.modalId,
            sendEndpoint: item.sendEndpoint,
            isUnread: item.isUnread,
            targetName: item.targetName,
            targetUid: item.targetUid,
            chatDataId: item.chatDataId,
            isSentBySelf: item.isSentBySelf,
          ),
        )
        .toList();
  }

  /// 解析 /inc/{data-path}.php 回傳的訊息對話 JSON
  static MessageThreadDetail parseMessageDetailJson(
    Map<String, dynamic> decoded, {
    String defaultSendEndpoint = 'mem_msg_send',
  }) {
    final title = _cleanText(decoded['title']?.toString()) ?? '訊息對話';
    final code = (decoded['code'] ?? '').toString().trim();
    final id = (decoded['id'] ?? '').toString().trim();
    final closeVal = decoded['close'];
    final canReply = !(closeVal == 1 || closeVal == '1' || closeVal == true);
    final html = (decoded['html'] ?? '').toString();

    final messages = parseChatMessagesHtml(html);

    return MessageThreadDetail(
      title: title,
      code: code,
      id: id,
      canReply: canReply,
      sendEndpoint: defaultSendEndpoint,
      messages: messages,
      rawHtml: html,
    );
  }

  /// 解析訊息 Modal 內的 .chat-box 訊息列表 HTML
  static List<ChatMessageItem> parseChatMessagesHtml(String html) {
    if (html.trim().isEmpty) return const [];
    final fragment = html_parser.parseFragment(html);
    final result = <ChatMessageItem>[];

    // 1. 優先解析原站 /inc/load_msg.php 與 /inc/mem_msg.php 回傳的 li.chat-left / li.chat-right 結構
    final chatLis = fragment.querySelectorAll('li.chat-left, li.chat-right, li');
    if (chatLis.isNotEmpty) {
      for (final el in chatLis) {
        final hasChatMarkers = el.classes.contains('chat-left') ||
            el.classes.contains('chat-right') ||
            el.querySelector('.chat-text, .chat-avatar, .chat-body') != null;
        if (!hasChatMarkers) continue;

        final isSelf = el.classes.contains('chat-right') ||
            el.querySelector('.chat-text.right') != null;

        String avatarUrl = '';
        final avaEl = el.querySelector('.chat-avatar img, .chat-avatar .lazyload-author-ava');
        if (avaEl != null) {
          final imgSrc = (avaEl.attributes['src'] ?? '').trim();
          final dataSrc = (avaEl.attributes['data-src'] ?? '').trim();
          final styleBg =
              (_extractStyleBackgroundUrl(avaEl.attributes['style']) ?? '')
                  .trim();
          final rawSrc = imgSrc.isNotEmpty
              ? imgSrc
              : (dataSrc.isNotEmpty ? dataSrc : styleBg);
          final normalized = _normalizeCoverUrl(rawSrc);
          if (normalized.isNotEmpty && !normalized.contains('empty.jpg')) {
            avatarUrl = normalized;
          }
        }

        final authorName = _cleanText(el.querySelector('.chat-name')?.text) ?? '';
        final hourEl = el.querySelector('.chat-hour');
        final isRead = hourEl?.querySelector('span') != null;
        String date = '';
        if (hourEl != null) {
          final clonedHour = html_parser.parseFragment(hourEl.innerHtml);
          for (final sp in clonedHour.querySelectorAll('span')) {
            sp.remove();
          }
          date = _cleanText(clonedHour.text) ?? _cleanText(hourEl.text) ?? '';
        }

        final textEl = el.querySelector('.chat-text') ??
            el.querySelector('.chat-body') ??
            el;
        final contentHtml = textEl.innerHtml.trim();

        final imageUrls = <String>[];
        for (final img in textEl.querySelectorAll('img')) {
          final src = (img.attributes['src'] ?? img.attributes['data-src'] ?? '').trim();
          final normalized = _normalizeCoverUrl(src);
          if (normalized.isNotEmpty && !imageUrls.contains(normalized)) {
            imageUrls.add(normalized);
          }
        }

        final processedHtml = contentHtml
            .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
            .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n');
        final plainText = html_parser
                .parseFragment(processedHtml)
                .text
                ?.replaceAll('\u00A0', ' ')
                .replaceAll(RegExp(r'\n{3,}'), '\n\n')
                .trim() ??
            '';

        if (plainText.isNotEmpty || imageUrls.isNotEmpty) {
          result.add(ChatMessageItem(
            authorName: authorName,
            avatarUrl: avatarUrl,
            date: date,
            contentHtml: contentHtml,
            text: plainText,
            imageUrls: imageUrls,
            isSelf: isSelf,
            isRead: isRead,
          ));
        }
      }

      if (result.isNotEmpty) {
        return result;
      }
    }

    // 2. Fallback：解析舊版 .comment / .chat-item / .media 結構
    final commentEls = fragment.querySelectorAll('.comment, .chat-item, .media');
    if (commentEls.isNotEmpty) {
      for (final el in commentEls) {
        final cls = el.attributes['class'] ?? '';
        final isSelf = cls.contains('right') ||
            cls.contains('self') ||
            cls.contains('me') ||
            cls.contains('comment-reply');

        String avatarUrl = '';
        final avaEl = el.querySelector('.lazyload-author-ava, .comment-author-ava img, img');
        if (avaEl != null) {
          final src = avaEl.attributes['data-src'] ??
              _extractStyleBackgroundUrl(avaEl.attributes['style']) ??
              avaEl.attributes['src'] ??
              '';
          avatarUrl = _normalizeCoverUrl(src);
        }

        final authorName = _cleanText(
              el.querySelector('.comment-title, .media-heading, h5, h6, strong')?.text,
            ) ??
            '';
        String date = '';
        for (final meta in el.querySelectorAll('.comment-meta, .text-muted, small, time')) {
          final t = _cleanText(meta.text);
          if (t != null && t.isNotEmpty) {
            date = t;
            break;
          }
        }
        if (date.isEmpty) {
          final m = RegExp(r'(\d{4}-\d{2}-\d{2}(?:\s+\d{2}:\d{2}(?::\d{2})?)?)').firstMatch(el.text);
          if (m != null) date = m.group(1) ?? '';
        }

        final bodyEl = el.querySelector('.comment-body, .media-body, .chat-content') ?? el;
        final htmlBuffer = StringBuffer();
        for (final node in bodyEl.nodes) {
          if (node is dom.Element) {
            final c = node.attributes['class'] ?? '';
            if (c.contains('comment-header') || c.contains('comment-footer')) continue;
            htmlBuffer.write(node.outerHtml);
          } else if (node is dom.Text) {
            if (node.text.trim().isNotEmpty) {
              htmlBuffer.write(node.text);
            }
          }
        }

        final contentHtml = htmlBuffer.toString().trim();
        final contentFrag = html_parser.parseFragment(contentHtml);
        final imageUrls = <String>[];
        for (final img in contentFrag.querySelectorAll('img')) {
          final src = img.attributes['src'] ?? img.attributes['data-src'] ?? '';
          final normalized = _normalizeCoverUrl(src);
          if (normalized.isNotEmpty && !imageUrls.contains(normalized)) {
            imageUrls.add(normalized);
          }
        }

        final processedHtml = contentFrag.outerHtml
            .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
            .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n');
        final plainText = html_parser
                .parseFragment(processedHtml)
                .text
                ?.replaceAll('\u00A0', ' ')
                .replaceAll(RegExp(r'\n{3,}'), '\n\n')
                .trim() ??
            '';

        if (plainText.isNotEmpty || imageUrls.isNotEmpty) {
          result.add(ChatMessageItem(
            authorName: authorName,
            avatarUrl: avatarUrl,
            date: date,
            contentHtml: contentHtml,
            text: plainText,
            imageUrls: imageUrls,
            isSelf: isSelf,
          ));
        }
      }
    }

    if (result.isEmpty) {
      final processed = html
          .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
          .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n\n');
      final text = html_parser.parseFragment(processed).text?.trim() ?? '';
      if (text.isNotEmpty) {
        result.add(ChatMessageItem(
          contentHtml: html,
          text: text,
        ));
      }
    }

    return result;
  }

  /// 解析小說詳細內容
  static Novel parseNovelDetail(String html, {String? fallbackUrl, String? fallbackTitle}) {
    final document = html_parser.parse(html);

    // 1. 小說標題
    String? title;
    final h2Element = document.querySelector('h2.p-t-10') ??
        document.querySelector('.book-detail h2') ??
        document.querySelector('h2') ??
        document.querySelector('h1') ??
        document.querySelector('.book-title');
    if (h2Element != null) {
      title = _cleanText(h2Element.text);
    }

    if (title == null || title.isEmpty || title == '輕小說' || title == '論壇') {
      final ogTitle = document.querySelector('meta[property="og:title"]')?.attributes['content'];
      if (ogTitle != null) {
        title = ogTitle.split('-').first.split('||').first.trim();
      }
    }
    title = (title != null && title.isNotEmpty && title != '輕小說' && title != '論壇')
        ? title
        : (fallbackTitle ?? '未知小說');

    // 2. 嚴格解析封面 (CRITICAL FIX FOR REQUIREMENT 2)
    // 對於不存在封面的小說，只在 .product-gallery 內尋找封面，絕不隨意抓取整個頁面的頭像、Discord圖標等
    String coverUrl = '';
    final galleryImg = document.querySelector('.product-gallery img, .col-md-3 .product-gallery img, .col-lg-3 .product-gallery img');
    if (galleryImg != null) {
      final src = galleryImg.attributes['src'] ?? galleryImg.attributes['data-src'] ?? '';
      final normalized = _normalizeCoverUrl(src);
      if (_isValidCover(normalized)) {
        coverUrl = normalized;
      }
    }

    // 3. 觀看數、點讚數（收藏數）與字數、是否已收藏
    final viewsText = document.querySelector('#vtimes')?.text ??
        _extractNumericValue(document.querySelector('.icon-eye')?.parent) ??
        '0';
    final likesText = document.querySelector('#favorite')?.text ??
        _extractNumericValue(document.querySelector('.icon-heart')?.parent) ??
        '0';
    final wordCount = document.querySelector('#txt')?.text.trim() ??
        _extractNumericValue(document.querySelector('.icon-file-text')?.parent) ??
        '';
    final favBtn = document.querySelector('.btn-favorite');
    final favBtnText = _cleanText(favBtn?.querySelector('span')?.text ?? favBtn?.text) ?? '';
    final isFavorited = favBtnText.contains('已收藏');

    // 4. 小說分區、作者、Web生肉地址、更新日期、譯者、原作名稱等詳細資訊
    String category = '';
    String author = '';
    String rawUrl = '';
    String updateDate = '';
    String translator = '';
    String originalTitle = '';

    final detailLis = document.querySelectorAll('ul.book-detail li, .book-detail li');
    for (final li in detailLis) {
      final text = li.text;
      final strong = li.querySelector('strong')?.text ?? '';
      final link = li.querySelector('a');

      if (strong.contains('類型') || text.contains('類型:') || text.contains('分區:')) {
        category = _cleanText(text.replaceFirst(RegExp(r'.*類型[:：]'), '').replaceFirst(RegExp(r'.*分區[:：]'), '')) ?? '';
      } else if (strong.contains('作者') || text.contains('作者:')) {
        author = _cleanText(link?.text) ?? _cleanText(text.replaceFirst(RegExp(r'.*作者[:：]'), '')) ?? '';
      } else if (strong.contains('生肉') || text.contains('生肉:')) {
        rawUrl = link?.attributes['href'] ?? _cleanText(text.replaceFirst(RegExp(r'.*生肉[:：]'), '')) ?? '';
      } else if (strong.contains('更新') || text.contains('更新日期:')) {
        updateDate = _cleanText(text.replaceFirst(RegExp(r'.*更新日期[:：]'), '')) ?? '';
      } else if (strong.contains('譯者') || strong.contains('翻譯') || text.contains('譯者:')) {
        translator = _cleanText(link?.text) ?? _cleanText(text.replaceFirst(RegExp(r'.*(?:譯者|翻譯)[:：]'), '')) ?? '';
      } else if (strong.contains('原作名稱') || strong.contains('原名') || text.contains('原作名稱:')) {
        originalTitle = _cleanText(text.replaceFirst(RegExp(r'.*(?:原作名稱|原名)[:：]'), '')) ?? '';
      }
    }

    if (author.isEmpty) {
      final authorEl = document.querySelector('.icon-pen-tool')?.parent ??
          document.querySelector('.book-author');
      author = _cleanText(authorEl?.text) ?? '';
    }

    // 5. 內容標籤 (Tags) — 僅從小說專屬標籤區域抓取，不抓取側邊欄「熱門搜尋」的標籤
    final tags = <String>[];
    final tagContainers = document.querySelectorAll('section.widget-tags, .book-detail');
    for (final section in tagContainers) {
      final widgetTitle = section.querySelector('.widget-title')?.text ?? '';
      if (widgetTitle.contains('熱門搜尋')) continue;
      final tagAnchors = section.querySelectorAll('a.tag, a[href*="/tags/"]');
      for (final a in tagAnchors) {
        final tagName = _cleanText(a.text);
        if (tagName != null &&
            tagName.isNotEmpty &&
            tagName != author &&
            tagName != translator &&
            tagName != '詳情' &&
            tagName != '閱讀' &&
            tagName != '簡介' &&
            !tags.contains(tagName)) {
          tags.add(tagName);
        }
      }
    }

    final hasAdultBadge = document.querySelector('.product-badge') != null;
    final isAdult = hasAdultBadge ||
        tags.any((t) =>
            t.toUpperCase().contains('R18') ||
            t.contains('18+') ||
            t.contains('成人') ||
            t.contains('18禁')) ||
        title.toUpperCase().contains('R18') ||
        category.toUpperCase().contains('R18');
    if (isAdult && !tags.any((t) => t.toUpperCase().contains('R18'))) {
      tags.add('R18');
    }

    // 6. 簡介（保留原站 #details .description 完整排版與 HTML）
    final descriptionHtml = _extractDescriptionHtml(document);
    final description = _extractDescription(document) ?? '暫無簡介。';

    // 7. 章節列表
    final novelId = extractNovelId(fallbackUrl ?? '');
    final chapters = _parseChapters(document, description, novelId: novelId);

    // 8. 評論區與表單參數
    final comments = parseComments(document);
    final dataInput = document.querySelector('input[name="data"]')?.attributes['value'];
    final forumIdInput = document.querySelector('input[name="forum_id"]')?.attributes['value'];

    final normalizedUrl = (fallbackUrl ?? baseUrl).startsWith('http')
        ? (fallbackUrl ?? baseUrl)
        : '$baseUrl$fallbackUrl';

    return Novel(
      title: title,
      coverUrl: coverUrl,
      url: normalizedUrl,
      views: int.tryParse(viewsText.replaceAll(',', '')) ?? 0,
      likes: int.tryParse(likesText.replaceAll(',', '')) ?? 0,
      isFavorited: isFavorited,
      isAdult: isAdult,
      author: author,
      category: category,
      rawUrl: rawUrl,
      wordCount: wordCount,
      updateDate: updateDate,
      translator: translator,
      originalTitle: originalTitle,
      tags: tags,
      description: description,
      descriptionHtml: descriptionHtml,
      chapters: chapters,
      comments: comments,
      forumId: (forumIdInput != null && forumIdInput.trim().isNotEmpty)
          ? forumIdInput.trim()
          : '0',
      commentDataType: (dataInput != null && dataInput.trim().isNotEmpty)
          ? dataInput.trim()
          : 'books',
    );
  }

  /// 解析章節內文與章節下方評論區
  static ChapterDetail parseChapterDetail(String html, {String? fallbackUrl}) {
    final document = html_parser.parse(html);
    final normalizedUrl = (fallbackUrl ?? baseUrl).startsWith('http')
        ? (fallbackUrl ?? baseUrl)
        : '$baseUrl$fallbackUrl';

    final titleEl = document.querySelector('.entry-meta')?.parent?.querySelector('h2') ??
        document.querySelector('.col-xl-9 h2') ??
        document.querySelector('h2');
    final title = _cleanText(titleEl?.text) ?? '未命名章節';

    String author = '';
    String postDate = '';
    final metaColumns = document.querySelectorAll('.single-post-meta .column');
    for (final col in metaColumns) {
      final colText = col.text.trim();
      final dateMatch = RegExp(r'(\d{4}-\d{2}-\d{2}\s+\d{2}:\d{2})').firstMatch(colText);
      if (dateMatch != null && postDate.isEmpty) {
        postDate = dateMatch.group(1) ?? '';
      }
      final authorLink = col.querySelector('a[href*="/my/profile"]');
      if (authorLink != null && author.isEmpty) {
        author = _cleanText(authorLink.text) ?? '';
      } else if (colText.startsWith('by ') && author.isEmpty) {
        author = _cleanText(colText.replaceFirst('by ', '')) ?? '';
      } else if (col.querySelector('.icon-pen-tool, .icon-feather') != null && author.isEmpty && dateMatch == null) {
        author = _cleanText(col.text) ?? '';
      }
    }

    String wordCount = _cleanText(document.querySelector('#file-text')?.text) ?? '';
    if (wordCount.isEmpty) {
      final fileTextEl = document.querySelector('.file-text span') ?? document.querySelector('.file-text');
      wordCount = _cleanText(fileTextEl?.text) ?? '';
    }

    final likesText = _extractNumericValue(document.querySelector('#likes')) ?? '0';
    final likes = int.tryParse(likesText) ?? 0;

    // 解析 forum_id 與 novelId
    String forumId = document.querySelector('.commentEditor input[name="forum_id"]')?.attributes['value']?.trim() ??
        document.querySelector('input[name="forum_id"]')?.attributes['value']?.trim() ?? '';
    String dataType = document.querySelector('.commentEditor input[name="data"]')?.attributes['value']?.trim() ??
        document.querySelector('input[name="data"]')?.attributes['value']?.trim() ?? 'forum';
    String novelId = extractNovelId(normalizedUrl) ?? '';

    if (forumId.isEmpty) {
      final scriptMatch = RegExp(r'forum_id\s*=\s*(\d+)').firstMatch(html);
      if (scriptMatch != null) {
        forumId = scriptMatch.group(1) ?? '';
      }
    }
    if (forumId.isEmpty) {
      final likeBtnId = document.querySelector('.btn-likes')?.attributes['data-id']?.trim();
      if (likeBtnId != null && likeBtnId.isNotEmpty) {
        forumId = likeBtnId;
      }
    }
    if (forumId.isEmpty) {
      final urlMatch = RegExp(r'/(?:forum|read)/\d+/(\d+)').firstMatch(normalizedUrl);
      if (urlMatch != null) {
        forumId = urlMatch.group(1) ?? '';
      }
    }
    if (novelId.isEmpty) {
      final scriptSiteMatch = RegExp(r'site_id\s*=\s*(\d+)').firstMatch(html);
      if (scriptSiteMatch != null) {
        novelId = scriptSiteMatch.group(1) ?? '';
      }
    }

    // 解析章節正文與插圖
    final contentContainer = document.querySelector('.forum-content') ??
        document.querySelector('.novel-content') ??
        document.querySelector('.entry-content') ??
        document.querySelector('#content');

    final contentImages = <String>[];
    String contentText = '';

    if (contentContainer != null) {
      for (final img in contentContainer.querySelectorAll('img')) {
        final src = img.attributes['src'] ?? img.attributes['data-src'] ?? '';
        final normalizedImg = _normalizeCoverUrl(src);
        if (normalizedImg.isNotEmpty && !contentImages.contains(normalizedImg)) {
          contentImages.add(normalizedImg);
        }
      }

      final paragraphs = <String>[];
      final pElements = contentContainer.querySelectorAll('p');
      if (pElements.isNotEmpty) {
        for (final p in pElements) {
          final pHtml = p.innerHtml.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
          final parsedP = html_parser.parseFragment(pHtml).text?.trim() ?? '';
          if (parsedP.isNotEmpty) {
            paragraphs.add(parsedP);
          }
        }
        contentText = paragraphs.join('\n\n');
      } else {
        final rawHtml = contentContainer.innerHtml
            .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
            .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n\n');
        contentText = html_parser.parseFragment(rawHtml).text?.trim() ?? '';
      }
    }

    if (contentText.isEmpty && contentImages.isEmpty) {
      contentText = '未能解析出該章節的正文內容。';
    }

    final comments = parseComments(document);

    // 解析上一話 / 下一話 / 回整合導覽按鈕 (.entry-navigation)
    String prevChapterUrl = '';
    String prevChapterTitle = '';
    String nextChapterUrl = '';
    String nextChapterTitle = '';
    String detailUrl = novelId.isNotEmpty ? '$baseUrl/detail/$novelId.html' : '';

    final prevBtn = document.querySelector('.entry-navigation a.btn-prev, a.btn-prev');
    if (prevBtn != null) {
      final rawHref = (prevBtn.attributes['href'] ?? '').trim();
      if (rawHref.isNotEmpty && !rawHref.startsWith('javascript:') && rawHref != '#') {
        prevChapterUrl = rawHref.startsWith('http')
            ? rawHref
            : (rawHref.startsWith('/') ? '$baseUrl$rawHref' : '$baseUrl/$rawHref');
        prevChapterTitle = _cleanText(prevBtn.attributes['data-title']) ??
            _cleanText(prevBtn.attributes['data-original-title']) ??
            _cleanText(prevBtn.text) ??
            '上一話';
      }
    }

    final nextBtn = document.querySelector('.entry-navigation a.btn-next, a.btn-next');
    if (nextBtn != null) {
      final rawHref = (nextBtn.attributes['href'] ?? '').trim();
      if (rawHref.isNotEmpty && !rawHref.startsWith('javascript:') && rawHref != '#') {
        nextChapterUrl = rawHref.startsWith('http')
            ? rawHref
            : (rawHref.startsWith('/') ? '$baseUrl$rawHref' : '$baseUrl/$rawHref');
        nextChapterTitle = _cleanText(nextBtn.attributes['data-title']) ??
            _cleanText(nextBtn.attributes['data-original-title']) ??
            _cleanText(nextBtn.text) ??
            '下一話';
      }
    }

    final viewAllBtn = document.querySelector('.entry-navigation a.view-all, a.view-all');
    if (viewAllBtn != null) {
      final rawHref = (viewAllBtn.attributes['href'] ?? '').trim();
      if (rawHref.isNotEmpty && !rawHref.startsWith('javascript:') && rawHref != '#') {
        detailUrl = rawHref.startsWith('http')
            ? rawHref
            : (rawHref.startsWith('/') ? '$baseUrl$rawHref' : '$baseUrl/$rawHref');
      }
    }

    return ChapterDetail(
      title: title,
      content: contentText,
      contentImages: contentImages,
      author: author,
      postDate: postDate,
      wordCount: wordCount,
      likes: likes,
      novelId: novelId,
      forumId: forumId.isEmpty ? '0' : forumId,
      dataType: dataType.isEmpty ? 'forum' : dataType,
      url: normalizedUrl,
      prevChapterUrl: prevChapterUrl,
      prevChapterTitle: prevChapterTitle,
      nextChapterUrl: nextChapterUrl,
      nextChapterTitle: nextChapterTitle,
      detailUrl: detailUrl,
      comments: comments,
    );
  }

  /// 解析頁面（小說詳情頁或章節頁）中的所有評論
  static List<NovelComment> parseComments(dom.Document document) {
    final result = <NovelComment>[];
    final seenIds = <String>{};

    final commentEls = document.querySelectorAll('.comments-section .comment, #comments .comment');
    for (final commentEl in commentEls) {
      final cls = commentEl.attributes['class'] ?? '';
      if (cls.contains('comment-reply')) continue;

      final rawIdAttr = commentEl.attributes['id'] ?? '';

      final delBtn = commentEl.querySelector('.forum_del, a[class*="forum_del"]');
      final reportBtn = commentEl.querySelector('.forum_report, a[class*="forum_report"]');
      final replyBtn = commentEl.querySelector('.forum_reply, a[class*="forum_reply"]');

      final replyParam = replyBtn?.attributes['data-comment']?.trim() ?? '';
      String commentId = delBtn?.attributes['data-comment']?.trim() ?? '';
      if (commentId.isEmpty && rawIdAttr.startsWith('comment-')) {
        commentId = rawIdAttr.substring('comment-'.length).trim();
      }
      if (commentId.isEmpty) {
        commentId = reportBtn?.attributes['data-comment']?.trim() ??
            replyParam.split('-').first.trim();
      }
      final deleteType = delBtn?.attributes['data-type']?.trim() ?? '';
      if (commentId.isNotEmpty) {
        if (!seenIds.add(commentId)) continue;
      }

      // 頭像與 UID
      final avaEl = commentEl.querySelector('.comment-author-ava');
      final profileAnchor = avaEl?.querySelector('a[href*="/my/profile"]');
      String authorUid = '';
      final profileHref = profileAnchor?.attributes['href'] ?? '';
      final uidMatch = RegExp(r'uid=(\d+)').firstMatch(profileHref);
      if (uidMatch != null) {
        authorUid = uidMatch.group(1) ?? '';
      } else if (replyParam.contains('-')) {
        authorUid = replyParam.split('-').last.trim();
      }

      String avatarUrl = '';
      final lazyAva = avaEl?.querySelector('.lazyload-author-ava, .lazyload');
      if (lazyAva != null) {
        final dataSrc = lazyAva.attributes['data-src'] ??
            _extractStyleBackgroundUrl(lazyAva.attributes['style']);
        avatarUrl = _normalizeCoverUrl(dataSrc);
      }
      if (avatarUrl.isEmpty) {
        final imgSrc = avaEl?.querySelector('img')?.attributes['src'];
        avatarUrl = _normalizeCoverUrl(imgSrc);
      }

      // 作者名稱、身分圖示、樓層、時間
      final headerEl = commentEl.querySelector('.comment-header');
      final authorName = _cleanText(headerEl?.querySelector('.comment-title')?.text) ?? '匿名讀者';

      String roleIcon = '';
      if (headerEl != null) {
        if (headerEl.querySelector('.icon-pen-tool') != null) {
          roleIcon = 'author';
        } else if (headerEl.querySelector('.icon-feather') != null) {
          roleIcon = 'translator';
        } else if (headerEl.querySelector('.icon-star') != null) {
          roleIcon = 'admin';
        }
      }

      final floor = _cleanText(headerEl?.querySelector('.comment-floor')?.text) ?? '';
      String date = '';
      if (headerEl != null) {
        for (final meta in headerEl.querySelectorAll('.comment-meta')) {
          final metaClass = meta.attributes['class'] ?? '';
          if (!metaClass.contains('comment-floor')) {
            final text = _cleanText(meta.text);
            if (text != null && text.isNotEmpty) {
              date = text;
              break;
            }
          }
        }
      }

      // 評論主體（引用區塊 + 評論文字 + 圖片 + 表情符號）
      final bodyEl = commentEl.querySelector('.comment-body');
      String? quotedText;
      String contentHtml = '';
      String plainText = '';
      final imageUrls = <String>[];

      if (bodyEl != null) {
        final blockquoteEl = bodyEl.querySelector('blockquote');
        if (blockquoteEl != null) {
          final qHtml = blockquoteEl.innerHtml
              .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
          quotedText = html_parser.parseFragment(qHtml).text?.trim();
        }

        // 收集評論主體中非 header、非 blockquote、非 footer、非 show-more 的內容節點
        final htmlBuffer = StringBuffer();
        for (final node in bodyEl.nodes) {
          if (node is dom.Element) {
            final c = node.attributes['class'] ?? '';
            final tag = node.localName?.toLowerCase() ?? '';
            if (c.contains('comment-header') ||
                c.contains('comment-footer') ||
                c.contains('show-more') ||
                tag == 'blockquote') {
              continue;
            }
            htmlBuffer.write(node.outerHtml);
          } else if (node is dom.Text) {
            if (node.text.trim().isNotEmpty) {
              htmlBuffer.write(node.text);
            }
          }
        }

        contentHtml = htmlBuffer.toString().trim();
        final contentFrag = html_parser.parseFragment(contentHtml);

        // 提取評論中的圖片（排除 emojione 圖示）
        for (final img in contentFrag.querySelectorAll('img')) {
          final imgClass = img.attributes['class'] ?? '';
          final src = img.attributes['src'] ?? img.attributes['data-src'] ?? '';
          if (imgClass.contains('emojione') || src.contains('emojione')) {
            final alt = img.attributes['alt'] ?? '';
            img.replaceWith(dom.Text(alt));
            continue;
          }
          final normalizedImg = _normalizeCoverUrl(src);
          if (normalizedImg.isNotEmpty && !imageUrls.contains(normalizedImg)) {
            imageUrls.add(normalizedImg);
          }
        }

        // 提取貼吧表情符號 span.fr-emoticon-img 的背景圖片作為特殊標記或圖片
        for (final emoSpan in contentFrag.querySelectorAll('.fr-emoticon-img, .fr-emoticon')) {
          final style = emoSpan.attributes['style'] ?? '';
          final bgUrl = _extractStyleBackgroundUrl(style);
          if (bgUrl != null && bgUrl.isNotEmpty) {
            final normalizedEmo = _normalizeCoverUrl(bgUrl);
            final tbMatch = RegExp(r'(tb\d+)\.png').firstMatch(normalizedEmo);
            if (tbMatch != null) {
              emoSpan.replaceWith(dom.Text('[${tbMatch.group(1)}]'));
            }
          }
        }

        final processedHtml = contentFrag.outerHtml
            .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
            .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n');
        plainText = html_parser
                .parseFragment(processedHtml)
                .text
                ?.replaceAll('\u00A0', ' ')
                .replaceAll(RegExp(r'\n{3,}'), '\n\n')
                .trim() ??
            '';
      }

      result.add(NovelComment(
        id: commentId,
        replyParam: replyParam,
        authorName: authorName,
        authorUid: authorUid,
        avatarUrl: avatarUrl,
        roleIcon: roleIcon,
        floor: floor,
        date: date,
        quotedText: quotedText ?? '',
        contentHtml: contentHtml,
        text: plainText,
        imageUrls: imageUrls,
        canDelete: delBtn != null || (_currentUserUid.isNotEmpty && _currentUserUid == authorUid),
        canReply: replyBtn != null || replyParam.isNotEmpty,
        deleteType: deleteType,
      ));
    }

    return result;
  }

  // ===================== 輔助解析方法 =====================

  static List<Novel> _collectBooks(Iterable<dom.Element> elements) {
    final result = <Novel>[];
    final seenUrls = <String>{};

    for (final element in elements) {
      final novel = _parseNovel(element);
      if (novel == null) continue;
      if (seenUrls.contains(novel.url)) continue;
      seenUrls.add(novel.url);
      result.add(novel);
    }

    return result;
  }

  static Novel? _parseNovel(dom.Element element) {
    final className = element.attributes['class'] ?? '';
    if (className.contains('card') && className.contains('mb-30')) {
      return _parseCardElement(element);
    }

    final href = element.attributes['href'] ?? '';
    if (!href.contains('/detail/')) return null;

    final title = _cleanText(element.attributes['title']) ??
        _cleanText(element.querySelector('.title')?.text) ??
        _cleanText(element.text);
    if (title == null || title.isEmpty || title == '詳情' || title == '閱讀') return null;

    final cover = _findCoverFromCardOrRow(element);
    final fullUrl = href.startsWith('http') ? href : (href.startsWith('/') ? '$baseUrl$href' : '$baseUrl/$href');

    final isR18 = title.toUpperCase().contains('R18') ||
        title.contains('18+') ||
        title.contains('18禁');

    return Novel(
      title: title,
      coverUrl: cover,
      url: fullUrl,
      views: 0,
      likes: 0,
      isAdult: isR18,
      tags: isR18 ? const ['R18'] : const [],
    );
  }

  static Novel? _parseCardElement(dom.Element card) {
    final titleAnchor = card.querySelector('h5.card-title a[href*="/detail/"]') ??
        card.querySelector('a[href*="/detail/"]');
    final href = titleAnchor?.attributes['href'] ?? '';
    if (href.isEmpty) return null;

    final rawTitle = card.attributes['title'] ?? titleAnchor?.text ?? '未知小說';
    final title = _cleanText(rawTitle);
    if (title == null || title.isEmpty) return null;

    final cover = _findCoverFromCardOrRow(card);

    // 解析觀看數與喜歡數（精確對應 icon-eye 與 icon-heart，避免將字數誤當觀看數）
    final eyeEl = card.querySelector('.icon-eye')?.parent;
    final heartEl = card.querySelector('.icon-heart')?.parent;
    final allColumns = card.querySelectorAll('.column');
    final viewsText = _extractNumericValue(eyeEl) ??
        (allColumns.isNotEmpty ? _extractNumericValue(allColumns.first) ?? '0' : '0');
    final likesText = _extractNumericValue(heartEl) ??
        (allColumns.length > 1 ? _extractNumericValue(allColumns[1]) ?? '0' : '0');

    final authorEl = card.querySelector('.card-author');
    final author = _cleanText(authorEl?.text) ?? '';

    final epEl = card.querySelector('.card-ep');
    final lastChapter = _cleanText(epEl?.text) ?? '';

    final fullUrl = href.startsWith('http') ? href : (href.startsWith('/') ? '$baseUrl$href' : '$baseUrl/$href');

    // 判斷卡片是否標記為 R18 / 18+ (如 <div class="product-badge top">18+</div> 或含有 R18 標籤)
    final badgeText = card.querySelector('.product-badge')?.text.trim() ?? '';
    final cardTags = <String>[];
    for (final tagEl in card.querySelectorAll('a.tag, .tag')) {
      final t = _cleanText(tagEl.text);
      if (t != null && t.isNotEmpty && !cardTags.contains(t)) {
        cardTags.add(t);
      }
    }

    final isAdult = badgeText.contains('18') ||
        badgeText.toUpperCase().contains('R18') ||
        title.toUpperCase().contains('R18') ||
        title.contains('18+') ||
        title.contains('18禁') ||
        cardTags.any((t) =>
            t.toUpperCase().contains('R18') ||
            t.contains('18+') ||
            t.contains('18禁') ||
            t.contains('成人'));

    if (isAdult && !cardTags.any((t) => t.toUpperCase().contains('R18'))) {
      cardTags.add('R18');
    }

    return Novel(
      title: title,
      coverUrl: cover,
      url: fullUrl,
      views: int.tryParse(viewsText) ?? 0,
      likes: int.tryParse(likesText) ?? 0,
      isAdult: isAdult,
      tags: cardTags,
      author: author,
      lastChapter: lastChapter,
    );
  }

  /// 嚴格提取卡片或列表列的封面
  /// 只有在確認為有效小說封面時才返回，絕不關聯到其他頭像或圖示
  static String _findCoverFromCardOrRow(dom.Element element) {
    // 1. 檢查 .main-img .lazyload 的 background-image 或 data-src
    final lazyload = element.querySelector('.main-img .lazyload, .card-img-tiles .lazyload, .lazyload');
    if (lazyload != null) {
      final style = lazyload.attributes['style'] ?? '';
      final bgUrl = _extractStyleBackgroundUrl(style);
      if (bgUrl != null) {
        final normalized = _normalizeCoverUrl(bgUrl);
        if (_isValidCover(normalized)) return normalized;
      }

      final dataSrc = lazyload.attributes['data-src'] ?? lazyload.attributes['data-original'];
      if (dataSrc != null) {
        final normalized = _normalizeCoverUrl(dataSrc);
        if (_isValidCover(normalized)) return normalized;
      }
    }

    // 2. 檢查卡片內的專屬封面 img (必須在 card-img-tiles 或 cover 容器內)
    final coverImg = element.querySelector('.card-img-tiles img, .main-img img, .cover img');
    if (coverImg != null) {
      final src = coverImg.attributes['src'] ?? coverImg.attributes['data-src'];
      final normalized = _normalizeCoverUrl(src);
      if (_isValidCover(normalized)) return normalized;
    }

    // 沒有專屬封面，返回空字串，由 UI 渲染書籍佔位組件
    return '';
  }

  static bool _isValidCover(String url) {
    if (url.isEmpty) return false;
    final lowered = url.toLowerCase();
    if (lowered.contains('empty.jpg') ||
        lowered.contains('nophoto') ||
        lowered.contains('discord') ||
        lowered.contains('/uploads/avatar/') ||
        lowered.contains('kookapp') ||
        lowered.contains('logo') ||
        lowered.contains('icon')) {
      return false;
    }
    return url.startsWith('http://') || url.startsWith('https://');
  }

  static String _normalizeCoverUrl(String? rawUrl) {
    if (rawUrl == null) return '';
    final cleaned = rawUrl.replaceAll('"', '').replaceAll("'", '').trim();
    if (cleaned.isEmpty) return '';
    if (cleaned.startsWith('//')) return 'https:$cleaned';
    if (cleaned.startsWith('http://') || cleaned.startsWith('https://')) return cleaned;
    if (cleaned.startsWith('/')) return '$baseUrl$cleaned';
    if (cleaned.startsWith('data:')) return '';
    return '$baseUrl/$cleaned';
  }

  static String? _extractStyleBackgroundUrl(String? style) {
    if (style == null || style.isEmpty) return null;
    final start = style.indexOf('url(');
    if (start < 0) return null;
    final inner = style.substring(start + 4).trim();
    final end = inner.indexOf(')');
    if (end < 0) return null;
    final value = inner.substring(0, end).replaceAll("'", '').replaceAll('"', '').trim();
    return value.isEmpty ? null : value;
  }

  static String? _cleanText(String? value) {
    if (value == null) return null;
    final cleaned = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  static String? _extractNumericValue(dom.Element? element) {
    if (element == null) return null;
    final text = element.text.replaceAll(RegExp(r'[^0-9]'), '');
    return text.isEmpty ? null : text;
  }

  static String? extractNovelId(String url) {
    var match = RegExp(r'/detail/(\d+)\.html').firstMatch(url);
    if (match != null) return match.group(1);
    match = RegExp(r'/detail/(\d+)').firstMatch(url);
    if (match != null) return match.group(1);
    match = RegExp(r'/(?:forum|read)/(\d+)/\d+').firstMatch(url);
    if (match != null) return match.group(1);
    match = RegExp(r'/(?:forum|read)/(\d+)').firstMatch(url);
    if (match != null) return match.group(1);
    return null;
  }

  /// 提取原站 #details .description 內的原始 HTML，供詳情頁完整還原排版
  static String _extractDescriptionHtml(dom.Document document) {
    final el = document.querySelector('#details .description') ??
        document.querySelector('.description') ??
        document.querySelector('.book-intro') ??
        document.querySelector('#bookIntro');
    if (el == null) return '';
    return el.innerHtml.trim();
  }

  /// 提取小說簡介文字（完整保留原站段落換行、<br> 與 <p><br></p> 空行排版）
  static String? _extractDescription(dom.Document document) {
    final el = document.querySelector('#details .description') ??
        document.querySelector('.description') ??
        document.querySelector('.book-intro') ??
        document.querySelector('.novel-intro') ??
        document.querySelector('#bookIntro');

    if (el != null) {
      final pNodes = el.querySelectorAll('p');
      if (pNodes.isNotEmpty) {
        final lines = <String>[];
        for (final p in pNodes) {
          final pHtml = p.innerHtml
              .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
          final text = html_parser
                  .parseFragment(pHtml)
                  .text
                  ?.replaceAll('\u00A0', ' ')
                  .replaceAll('\r', '') ??
              '';
          final trimmedRight = text
              .split('\n')
              .map((line) => line.trimRight())
              .join('\n')
              .trim();
          // 原站以 <p><br></p> 表示空行，此處保留空字串元素使 join('\n') 產生與原站一致的空行
          lines.add(trimmedRight);
        }
        // 去除頭尾多餘空白行
        while (lines.isNotEmpty && lines.first.isEmpty) {
          lines.removeAt(0);
        }
        while (lines.isNotEmpty && lines.last.isEmpty) {
          lines.removeLast();
        }
        final formatted = lines.join('\n');
        if (formatted.trim().isNotEmpty) {
          return formatted;
        }
      }

      final rawHtml = el.innerHtml
          .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
          .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n');
      final text = html_parser
              .parseFragment(rawHtml)
              .text
              ?.replaceAll('\u00A0', ' ')
              .trim() ??
          '';
      if (text.isNotEmpty) {
        return text;
      }
    }

    final metaSelectors = [
      'meta[property="og:description"]',
      'meta[name="description"]',
    ];
    for (final s in metaSelectors) {
      final meta = document.querySelector(s)?.attributes['content'];
      if (meta != null && meta.trim().isNotEmpty) {
        return meta.trim();
      }
    }

    return '暫無簡介。';
  }

  static bool _isValidChapterAnchor(
    dom.Element anchor, {
    String? novelId,
    bool insideChapterContainer = false,
  }) {
    final href = (anchor.attributes['href'] ?? '').trim();
    if (href.isEmpty || href.startsWith('javascript:') || href.startsWith('#')) {
      return false;
    }

    // 排除導覽列、側邊欄、頁首、留言區或「前往論壇」按鈕中的連結
    dom.Element? p = anchor;
    while (p != null) {
      final tag = p.localName?.toLowerCase() ?? '';
      final cls = p.attributes['class'] ?? '';
      final id = p.attributes['id'] ?? '';
      if (tag == 'header' ||
          tag == 'nav' ||
          tag == 'aside' ||
          tag == 'footer' ||
          cls.contains('site-menu') ||
          cls.contains('offcanvas-menu') ||
          cls.contains('offcanvas-container') ||
          cls.contains('sidebar') ||
          cls.contains('widget-categories') ||
          cls.contains('btn-forum') ||
          cls.contains('breadcrumbs') ||
          cls.contains('comments-section') ||
          cls.contains('comment') ||
          id == 'mobile-menu' ||
          id == 'comments') {
        return false;
      }
      p = p.parent;
    }

    // 排除常見非章節標題（如：論壇、站方公告、前往論壇）
    final rawTitle = _cleanText(anchor.attributes['data-title']) ??
        _cleanText(anchor.text) ??
        '';
    if (rawTitle.isEmpty ||
        rawTitle == '論壇' ||
        rawTitle == '站方公告' ||
        rawTitle == '前往論壇' ||
        rawTitle == '留言板' ||
        rawTitle == '問與答') {
      return false;
    }

    // 排除站方公告與論壇討論區首頁或列表頁連結
    if (href == '/forum/' ||
        href == '$baseUrl/forum/' ||
        href.contains('/1584622376/') ||
        href.contains('/1585970655')) {
      return false;
    }

    // 若連結位於 #chapterList 或 #integration 專屬章節容器內，只要是有效連結皆接受（包含日輕外站連結、短連結、各種 forum 連結）
    if (insideChapterContainer) {
      return true;
    }

    // 若在容器外（Fallback 模式），要求必須符合 /forum/{id}/{ep} 或 /read/ 格式，且不可為版塊列表頁
    final chapterRegex = RegExp(r'/forum/(\d+)/(\d+)');
    final match = chapterRegex.firstMatch(href);
    if (match != null) {
      // 排除「前往論壇」版塊目錄連結（如 /forum/1584622325/1793449185/ 結尾為斜線且無 .html）
      if (href.endsWith('/') && !href.contains('.html')) {
        return false;
      }
      final linkNovelId = match.group(1);
      if (novelId != null && novelId.isNotEmpty && linkNovelId != novelId) {
        return false;
      }
      return true;
    }

    if (href.contains('/read/')) {
      return true;
    }

    return false;
  }

  static List<NovelChapter> _parseChapters(
    dom.Document document,
    String description, {
    String? novelId,
  }) {
    final chapters = <NovelChapter>[];
    final seen = <String>{};

    // 優先限定在專門的章節列表容器 (#chapterList 或 #integration) 內解析
    final chapterContainer = document.querySelector('#chapterList') ??
        document.querySelector('#integration');

    if (chapterContainer != null) {
      String currentVolume = '正文';

      void processNode(dom.Node node) {
        if (node is dom.Element) {
          final tag = node.localName?.toLowerCase() ?? '';
          if (tag == 'details') {
            final summaryText = _cleanText(node.querySelector('summary')?.text);
            final vol = (summaryText != null && summaryText.isNotEmpty) ? summaryText : currentVolume;
            for (final anchor in node.querySelectorAll('a[href]')) {
              _addChapterFromAnchor(
                anchor,
                vol,
                chapters,
                seen,
                novelId: novelId,
                insideChapterContainer: true,
              );
            }
            return;
          } else if (tag == 'p' || tag == 'h4' || tag == 'h5' || tag == 'strong' || tag == 'summary') {
            // 若段落本身不包含有效連結，且有文字內容，視為分卷標題
            if (node.querySelector('a[href]') == null) {
              final volText = _cleanText(node.text);
              if (volText != null && volText.isNotEmpty) {
                currentVolume = volText;
              }
              return;
            }
          } else if (tag == 'a') {
            _addChapterFromAnchor(
              node,
              currentVolume,
              chapters,
              seen,
              novelId: novelId,
              insideChapterContainer: true,
            );
            return;
          }

          for (final child in node.nodes) {
            processNode(child);
          }
        }
      }

      for (final child in chapterContainer.nodes) {
        processNode(child);
      }

      // 保底：若遞迴未抓到但容器內有 a[href]，直接遍歷容器內所有 a[href]
      if (chapters.isEmpty) {
        for (final anchor in chapterContainer.querySelectorAll('a[href]')) {
          _addChapterFromAnchor(
            anchor,
            '正文',
            chapters,
            seen,
            novelId: novelId,
            insideChapterContainer: true,
          );
        }
      }
    }

    // Fallback 1: 從頁面上所有 details 標籤內抓取
    if (chapters.isEmpty) {
      final detailsElements = document.querySelectorAll('details');
      for (final details in detailsElements) {
        final volume = _cleanText(details.querySelector('summary')?.text) ?? '正文';
        for (final anchor in details.querySelectorAll('a[href]')) {
          _addChapterFromAnchor(
            anchor,
            volume,
            chapters,
            seen,
            novelId: novelId,
            insideChapterContainer: true,
          );
        }
      }
    }

    // Fallback 2: 從主內容區域抓取符合條件的章節連結（已自動過濾導覽列、論壇、站方公告、側邊欄最新討論）
    if (chapters.isEmpty) {
      final anchors = document.querySelectorAll('a[href*="/forum/"], a[href*="/read/"]');
      for (final anchor in anchors) {
        _addChapterFromAnchor(
          anchor,
          '正文',
          chapters,
          seen,
          novelId: novelId,
          insideChapterContainer: false,
        );
      }
    }

    return chapters;
  }

  static void _addChapterFromAnchor(
    dom.Element anchor,
    String volume,
    List<NovelChapter> chapters,
    Set<String> seen, {
    String? novelId,
    bool insideChapterContainer = false,
  }) {
    if (!_isValidChapterAnchor(
      anchor,
      novelId: novelId,
      insideChapterContainer: insideChapterContainer,
    )) {
      return;
    }

    final href = (anchor.attributes['href'] ?? '').trim();
    final title = _cleanText(anchor.attributes['data-title']) ??
        _cleanText(anchor.text) ??
        '未命名章節';
    if (title.isEmpty) return;

    final key = '$href|$title';
    if (!seen.add(key)) return;

    final fullHref = href.startsWith('http')
        ? href
        : (href.startsWith('/') ? '$baseUrl$href' : '$baseUrl/$href');

    chapters.add(NovelChapter(
      title: title,
      content: '',
      volume: volume,
      url: fullHref,
    ));
  }
}
