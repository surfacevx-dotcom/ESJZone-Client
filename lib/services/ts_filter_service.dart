import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/novel.dart';
import 'app_settings.dart';
import 'esjzone_service.dart';

/// TS 標籤作品索引與過濾服務：
/// ESJZone 的首頁、分類列表、收藏與搜尋卡片 HTML 不含 Tag，
/// 因此透過抓取 `/tags-01/TS/` 索引與瀏覽小說詳情時記錄的標籤建立本機快取。
class TsFilterService {
  static const String _keyTsIds = 'ts_filter_novel_ids';
  static const String _keyLastSync = 'ts_filter_last_sync_ms';
  static const String _keySyncedLoggedIn = 'ts_filter_synced_logged_in';
  static const Duration _syncTtl = Duration(hours: 12);
  static const int _maxSyncPages = 60;

  static final Set<String> _tsNovelIds = <String>{};
  static final ValueNotifier<int> versionNotifier = ValueNotifier<int>(0);
  static final ValueNotifier<bool> isSyncingNotifier = ValueNotifier<bool>(false);
  static final ValueNotifier<int> indexedCountNotifier = ValueNotifier<int>(0);
  static Future<void>? _syncInFlight;

  /// 初始化時載入本機快取的 TS 作品 ID 集合；若已啟用隱藏 TS 則於背景同步。
  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList(_keyTsIds) ?? const <String>[];
    _tsNovelIds
      ..clear()
      ..addAll(stored.where((e) => e.trim().isNotEmpty));
    indexedCountNotifier.value = _tsNovelIds.length;
    versionNotifier.value++;

    if (AppSettings.hideTsNotifier.value) {
      unawaited(ensureSynced());
    }
  }

  static bool isTsNovel(Novel novel) {
    if (novel.hasTsTag) return true;
    final id = EsjzoneService.extractNovelId(novel.url);
    return id != null && _tsNovelIds.contains(id);
  }

  /// 依使用者偏好（R18 顯示與 TS 標籤隱藏）統一過濾小說列表。
  static List<Novel> filterVisibleNovels(
    List<Novel> list, {
    required bool showAdult,
    required bool hideTs,
  }) {
    if (showAdult && !hideTs) return list;
    return list.where((n) {
      if (!showAdult && n.hasR18Tag) return false;
      if (hideTs && isTsNovel(n)) return false;
      return true;
    }).toList();
  }

  /// 瀏覽小說詳情時動態補充／修正該作品的 TS 標籤索引。
  static Future<void> recordNovelTags(String novelUrl, List<String> tags) async {
    final id = EsjzoneService.extractNovelId(novelUrl);
    if (id == null || id.isEmpty) return;

    final hasTs = tags.any((t) => t.trim().toUpperCase() == 'TS');
    bool changed = false;
    if (hasTs) {
      changed = _tsNovelIds.add(id);
    } else if (tags.isNotEmpty && _tsNovelIds.contains(id)) {
      changed = _tsNovelIds.remove(id);
    }

    if (changed) {
      indexedCountNotifier.value = _tsNovelIds.length;
      versionNotifier.value++;
      await _persistIds();
    }
  }

  static Future<void> _persistIds({
    int? lastSyncMs,
    bool? syncedLoggedIn,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_keyTsIds, _tsNovelIds.toList());
      if (lastSyncMs != null) {
        await prefs.setInt(_keyLastSync, lastSyncMs);
      }
      if (syncedLoggedIn != null) {
        await prefs.setBool(_keySyncedLoggedIn, syncedLoggedIn);
      }
    } catch (_) {}
  }

  /// 同步 `/tags-01/TS/` 全部頁數的小說 ID。
  /// 循序抓取每頁並於中間增量通知 UI 更新，避免同時發出大量請求被伺服器限流。
  static Future<void> ensureSynced({bool force = false}) {
    if (_syncInFlight != null) return _syncInFlight!;
    _syncInFlight = _runSync(force: force).whenComplete(() {
      _syncInFlight = null;
    });
    return _syncInFlight!;
  }

  static Future<void> _runSync({required bool force}) async {
    isSyncingNotifier.value = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastSyncMs = prefs.getInt(_keyLastSync) ?? 0;
      final prevLoggedIn = prefs.getBool(_keySyncedLoggedIn) ?? false;
      final nowLoggedIn = await EsjzoneService.isLoggedIn();
      final isFresh = lastSyncMs > 0 &&
          DateTime.now().millisecondsSinceEpoch - lastSyncMs <
              _syncTtl.inMilliseconds &&
          prevLoggedIn == nowLoggedIn &&
          _tsNovelIds.isNotEmpty;

      final firstPage = await _fetchTsTagPage(1);
      if (firstPage == null) return;

      bool changed = _mergeNovels(firstPage.novels);
      if (changed) {
        indexedCountNotifier.value = _tsNovelIds.length;
        versionNotifier.value++;
      }

      if (isFresh && !force) {
        await _persistIds(
          lastSyncMs: DateTime.now().millisecondsSinceEpoch,
          syncedLoggedIn: nowLoggedIn,
        );
        return;
      }

      final totalPages = firstPage.totalPages.clamp(1, _maxSyncPages);
      for (int page = 2; page <= totalPages; page++) {
        await Future.delayed(const Duration(milliseconds: 150));
        final pageData = await _fetchTsTagPage(
          page,
          hrefTemplate: firstPage.pageHrefTemplate,
        );
        if (pageData == null || pageData.novels.isEmpty) continue;

        if (_mergeNovels(pageData.novels)) {
          changed = true;
        }
        if (page % 3 == 0 && changed) {
          indexedCountNotifier.value = _tsNovelIds.length;
          versionNotifier.value++;
        }
      }

      indexedCountNotifier.value = _tsNovelIds.length;
      if (changed) {
        versionNotifier.value++;
      }
      await _persistIds(
        lastSyncMs: DateTime.now().millisecondsSinceEpoch,
        syncedLoggedIn: nowLoggedIn,
      );
    } catch (_) {
      // 背景同步失敗時保留既有快取
    } finally {
      isSyncingNotifier.value = false;
    }
  }

  static bool _mergeNovels(List<Novel> novels) {
    bool changed = false;
    for (final novel in novels) {
      final id = EsjzoneService.extractNovelId(novel.url);
      if (id != null && id.isNotEmpty && _tsNovelIds.add(id)) {
        changed = true;
      }
    }
    return changed;
  }

  static Future<PaginatedNovels?> _fetchTsTagPage(
    int page, {
    String? hrefTemplate,
  }) async {
    try {
      final url = (page > 1 &&
              hrefTemplate != null &&
              hrefTemplate.contains('{{number}}'))
          ? AppSettings.normalizeUrl(
              hrefTemplate.replaceAll('{{number}}', '$page'),
            )
          : EsjzoneService.buildListUrl(
              pageKey: 'tags',
              categoryCode: '0',
              sortCode: '1',
              tag: 'TS',
              page: page,
            );
      final headers = await EsjzoneService.getHeaders();
      final response = await http
          .get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 20));
      if (response.statusCode >= 400) return null;

      final novels = EsjzoneService.parseCategoryNovels(response.body);
      final info = EsjzoneService.parseBootpagInfo(response.body);
      return PaginatedNovels(
        novels: novels,
        currentPage: info.currentPage,
        totalPages: info.totalPages,
        pageHrefTemplate: info.hrefTemplate,
      );
    } catch (_) {
      return null;
    }
  }

  @visibleForTesting
  static void setTsNovelIdsForTest(Set<String> ids) {
    _tsNovelIds
      ..clear()
      ..addAll(ids);
    indexedCountNotifier.value = _tsNovelIds.length;
    versionNotifier.value++;
  }

  @visibleForTesting
  static void resetForTest() {
    _tsNovelIds.clear();
    isSyncingNotifier.value = false;
    indexedCountNotifier.value = 0;
    versionNotifier.value++;
  }
}
