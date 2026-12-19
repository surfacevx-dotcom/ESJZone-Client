import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/novel.dart';
import 'app_settings.dart';
import 'esjzone_service.dart';

enum DownloadStatus {
  idle,
  downloading,
  paused,
  completed,
  error,
}

class DownloadTask {
  final String novelId;
  final String novelTitle;
  final String novelUrl;
  final String coverUrl;
  DownloadStatus status;
  int totalChapters;
  int downloadedChapters;
  String currentChapterTitle;
  String? errorMessage;

  DownloadTask({
    required this.novelId,
    required this.novelTitle,
    required this.novelUrl,
    required this.coverUrl,
    this.status = DownloadStatus.idle,
    this.totalChapters = 0,
    this.downloadedChapters = 0,
    this.currentChapterTitle = '',
    this.errorMessage,
  });

  double get progress =>
      totalChapters > 0 ? (downloadedChapters / totalChapters).clamp(0.0, 1.0) : 0.0;

  int get progressPercent => (progress * 100).toInt();

  Map<String, dynamic> toJson() => {
        'novelId': novelId,
        'novelTitle': novelTitle,
        'novelUrl': novelUrl,
        'coverUrl': coverUrl,
        'status': status.name,
        'totalChapters': totalChapters,
        'downloadedChapters': downloadedChapters,
        'currentChapterTitle': currentChapterTitle,
        'errorMessage': errorMessage,
      };

  factory DownloadTask.fromJson(Map<String, dynamic> json) => DownloadTask(
        novelId: json['novelId'] ?? '',
        novelTitle: json['novelTitle'] ?? '',
        novelUrl: json['novelUrl'] ?? '',
        coverUrl: json['coverUrl'] ?? '',
        status: DownloadStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => DownloadStatus.idle,
        ),
        totalChapters: json['totalChapters'] ?? 0,
        downloadedChapters: json['downloadedChapters'] ?? 0,
        currentChapterTitle: json['currentChapterTitle'] ?? '',
        errorMessage: json['errorMessage'],
      );
}

class DownloadService {
  static const MethodChannel _nativeChannel =
      MethodChannel('com.esjzone.reader/native');

  static final ValueNotifier<DownloadTask?> currentTaskNotifier =
      ValueNotifier<DownloadTask?>(null);
  static final ValueNotifier<List<Novel>> downloadedNovelsNotifier =
      ValueNotifier<List<Novel>>([]);

  /// 已開始下載但尚未完成（例如程式被關閉而中斷）的小說，可於清單中續傳
  static final ValueNotifier<List<Novel>> partialNovelsNotifier =
      ValueNotifier<List<Novel>>([]);

  /// 下載完成標記檔名稱（寫入於全部章節快取完成後）
  static const String _completedMarker = '.completed';

  static bool _isPaused = false;
  static bool _isCancelled = false;
  static bool _initialized = false;
  static Directory? _cachedBaseDir;

  static Future<Directory> getStorageDir() async {
    if (_cachedBaseDir != null && await _cachedBaseDir!.exists()) {
      return _cachedBaseDir!;
    }

    try {
      if (Platform.isAndroid) {
        final path = await _nativeChannel.invokeMethod<String>('getStorageDir');
        if (path != null && path.isNotEmpty) {
          final dir = Directory('$path/novel_downloads');
          if (!await dir.exists()) {
            await dir.create(recursive: true);
          }
          _cachedBaseDir = dir;
          return dir;
        }
      }
    } catch (_) {}

    String basePath;
    if (Platform.isWindows) {
      final appData = Platform.environment['APPDATA'] ?? Platform.environment['LOCALAPPDATA'];
      if (appData != null && appData.isNotEmpty) {
        basePath = '$appData/esjdev/novel_downloads';
      } else {
        basePath = '${Directory.systemTemp.path}/esj_novel_downloads';
      }
    } else {
      basePath = '${Directory.systemTemp.path}/esj_novel_downloads';
    }

    final fallback = Directory(basePath);
    if (!await fallback.exists()) {
      await fallback.create(recursive: true);
    }
    _cachedBaseDir = fallback;
    return fallback;
  }

  /// 程式啟動時呼叫：從本機儲存空間重新掃描已下載的小說
  /// （通知權限改為在實際開始下載時才請求，避免一打開程式就跳出權限視窗）
  static Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      await refreshDownloadedNovels();
    } catch (e) {
      debugPrint('掃描已下載小說失敗: $e');
    }
  }

  /// 獲取所有已下載完成的小說列表（同時更新未完成的下載清單）
  static Future<List<Novel>> refreshDownloadedNovels() async {
    final baseDir = await getStorageDir();
    final completed = <_LocalNovelEntry>[];
    final partial = <_LocalNovelEntry>[];

    if (await baseDir.exists()) {
      await for (final entity in baseDir.list()) {
        if (entity is! Directory) continue;
        final metaFile = File('${entity.path}/novel.json');
        if (!await metaFile.exists()) continue;
        try {
          final map = jsonDecode(await metaFile.readAsString());
          if (map is! Map<String, dynamic>) continue;
          final novel = Novel.fromJson(map);
          final modified = await metaFile.lastModified();
          final entry = _LocalNovelEntry(novel, modified);
          if (await _isDirCompleted(entity, novel)) {
            completed.add(entry);
          } else {
            partial.add(entry);
          }
        } catch (_) {}
      }
    }

    // 最近下載的排在最前面
    completed.sort((a, b) => b.modified.compareTo(a.modified));
    partial.sort((a, b) => b.modified.compareTo(a.modified));

    final list = completed.map((e) => e.novel).toList();
    downloadedNovelsNotifier.value = list;
    partialNovelsNotifier.value = partial.map((e) => e.novel).toList();
    return list;
  }

  /// 判斷某下載資料夾是否已完整下載：
  /// 1. 新版：存在 `.completed` 標記檔
  /// 2. 舊版相容：已生成 TXT 電子書（舊版本只會在全部下載完成後才生成）
  static Future<bool> _isDirCompleted(Directory dir, Novel novel) async {
    if (await File('${dir.path}/$_completedMarker').exists()) return true;
    final legacyTxt = File('${dir.path}/${_sanitizeFilename(novel.title)}.txt');
    return legacyTxt.exists();
  }

  /// 讀取本機已下載的小說資料（離線時可用於顯示小說詳情與目錄）
  static Future<Novel?> getLocalNovel(String novelId) async {
    if (novelId.isEmpty) return null;
    try {
      final baseDir = await getStorageDir();
      final metaFile = File('${baseDir.path}/$novelId/novel.json');
      if (!await metaFile.exists()) return null;
      final map = jsonDecode(await metaFile.readAsString());
      if (map is Map<String, dynamic>) return Novel.fromJson(map);
    } catch (_) {}
    return null;
  }

  /// 取得已生成的電子書檔案（ext 為 'txt' 或 'html'）
  static Future<File> getEbookFile(String novelId, String title, String ext) async {
    final baseDir = await getStorageDir();
    return File('${baseDir.path}/$novelId/${_sanitizeFilename(title)}.$ext');
  }

  /// 計算所有離線下載佔用的儲存空間（位元組）
  static Future<int> getTotalStorageBytes() async {
    int total = 0;
    try {
      final baseDir = await getStorageDir();
      await for (final entity in baseDir.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
    } catch (_) {}
    return total;
  }

  /// 檢查特定小說是否已全部下載完成
  static bool isNovelDownloaded(String novelId) {
    if (novelId.isEmpty) return false;
    return downloadedNovelsNotifier.value.any(
      (n) => EsjzoneService.extractNovelId(n.url) == novelId,
    );
  }

  /// 獲取某小說已下載的章節數量
  static Future<int> getDownloadedChapterCount(String novelId) async {
    final baseDir = await getStorageDir();
    final chapDir = Directory('${baseDir.path}/$novelId/chapters');
    if (!await chapDir.exists()) return 0;
    return chapDir.listSync().whereType<File>().length;
  }

  /// 讀取本地已快取的章節詳情
  static Future<ChapterDetail?> getCachedChapterDetail(
    String novelId,
    String chapterUrl,
  ) async {
    final baseDir = await getStorageDir();
    final chapDir = Directory('${baseDir.path}/$novelId/chapters');
    if (!await chapDir.exists()) return null;

    final sanitized = _sanitizeUrlFilename(chapterUrl);
    final file = File('${chapDir.path}/$sanitized.json');
    if (await file.exists()) {
      try {
        final content = await file.readAsString();
        final map = jsonDecode(content);
        if (map is Map<String, dynamic>) {
          return ChapterDetail.fromJson(map);
        }
      } catch (_) {}
    }
    return null;
  }

  /// 將更新後的章節詳情（例如最新評論或正文）回寫至已下載快取
  static Future<void> saveCachedChapterDetail(
    String novelId,
    String chapterUrl,
    ChapterDetail detail,
  ) async {
    try {
      final baseDir = await getStorageDir();
      final chapDir = Directory('${baseDir.path}/$novelId/chapters');
      if (!await chapDir.exists()) return;
      final sanitized = _sanitizeUrlFilename(chapterUrl);
      final file = File('${chapDir.path}/$sanitized.json');
      await file.writeAsString(jsonEncode(detail.toJson()));
    } catch (_) {}
  }

  /// 開始下載小說
  /// 規範限制：
  /// 1. 同時最多下載一本小說
  /// 2. 一天最多下載三本（開發者模式可解鎖無限）
  static Future<Map<String, dynamic>> startDownload(Novel novel) async {
    // 初次或每次開始下載時，主動向系統請求通知權限以確保下載進度能正常顯示於通知欄
    try {
      if (Platform.isAndroid) {
        await _nativeChannel.invokeMethod('requestNotificationPermission');
      }
    } catch (_) {}

    final novelId = EsjzoneService.extractNovelId(novel.url);
    if (novelId == null || novelId.isEmpty) {
      return {'success': false, 'message': '無效的小說網址，無法下載'};
    }

    // 檢查是否有正在進行的下載任務（同時最多下載一本）
    final current = currentTaskNotifier.value;
    if (current != null && current.status == DownloadStatus.downloading) {
      if (current.novelId == novelId) {
        return {'success': false, 'message': '此小說正在下載中'};
      }
      return {
        'success': false,
        'message': '同時最多只能下載一本小說！請等待「${current.novelTitle}」下載完成或先暫停現有下載。',
      };
    }

    // 檢查每天下載上限（最多 3 本）
    final canDownload = await AppSettings.canDownloadNovel();
    if (!canDownload) {
      final todayCount = await AppSettings.getTodayDownloadCount();
      return {
        'success': false,
        'message': '今日下載已達上限（$todayCount/3 本）。此限制是為了減少伺服器負載壓力，請明日再試。',
        'isLimitReached': true,
      };
    }

    _isPaused = false;
    _isCancelled = false;

    final task = DownloadTask(
      novelId: novelId,
      novelTitle: novel.title,
      novelUrl: novel.url,
      coverUrl: novel.coverUrl,
      status: DownloadStatus.downloading,
      totalChapters: novel.chapters.length,
      downloadedChapters: 0,
      currentChapterTitle: '正在取得章節清單...',
    );

    currentTaskNotifier.value = task;
    _runDownloadLoop(novel, task);

    return {'success': true, 'message': '已開始下載「${novel.title}」'};
  }

  static void pauseDownload() {
    _isPaused = true;
    final task = currentTaskNotifier.value;
    if (task != null) {
      task.status = DownloadStatus.paused;
      currentTaskNotifier.value = task;
      _updateNotification(
        title: '已暫停下載: ${task.novelTitle}',
        message: '進度 ${task.downloadedChapters}/${task.totalChapters} (${task.progressPercent}%)',
        progress: task.progressPercent,
      );
    }
  }

  static void resumeDownload() {
    final task = currentTaskNotifier.value;
    if (task != null && task.status == DownloadStatus.paused) {
      _isPaused = false;
      task.status = DownloadStatus.downloading;
      currentTaskNotifier.value = task;
      // 重新觸發下載續傳
      EsjzoneService.fetchNovelDetail(task.novelUrl).then((novel) {
        _runDownloadLoop(novel, task);
      }).catchError((e) {
        task.status = DownloadStatus.error;
        task.errorMessage = e.toString();
        currentTaskNotifier.value = task;
      });
    }
  }

  static void cancelDownload() {
    _isCancelled = true;
    _isPaused = false;
    final task = currentTaskNotifier.value;
    if (task != null) {
      task.status = DownloadStatus.idle;
      currentTaskNotifier.value = null;
      _cancelNotification();
    }
  }

  /// 清除當前已完成或已結束的下載任務狀態
  static void clearCurrentTask() {
    currentTaskNotifier.value = null;
  }

  static Future<void> deleteDownloadedNovel(String novelId) async {
    final baseDir = await getStorageDir();
    final novelDir = Directory('${baseDir.path}/$novelId');
    if (await novelDir.exists()) {
      await novelDir.delete(recursive: true);
    }
    await refreshDownloadedNovels();
  }

  static Future<void> _runDownloadLoop(Novel initialNovel, DownloadTask task) async {
    try {
      final baseDir = await getStorageDir();
      final novelDir = Directory('${baseDir.path}/${task.novelId}');
      final chapDir = Directory('${novelDir.path}/chapters');

      if (!await chapDir.exists()) {
        await chapDir.create(recursive: true);
      }

      // 1. 若傳入章節列表為空，先獲取完整詳細資訊
      Novel novel = initialNovel;
      if (novel.chapters.isEmpty) {
        novel = await EsjzoneService.fetchNovelDetail(task.novelUrl);
      }

      task.totalChapters = novel.chapters.length;
      currentTaskNotifier.value = task;

      // 儲存小說 metadata
      final metaFile = File('${novelDir.path}/novel.json');
      await metaFile.writeAsString(jsonEncode(novel.toJson()));

      // 2. 逐一快取每一話章節
      for (int i = 0; i < novel.chapters.length; i++) {
        if (_isCancelled) {
          _cancelNotification();
          return;
        }

        while (_isPaused) {
          await Future.delayed(const Duration(milliseconds: 500));
          if (_isCancelled) {
            _cancelNotification();
            return;
          }
        }

        final chapter = novel.chapters[i];
        final sanitized = _sanitizeUrlFilename(chapter.url);
        final chapFile = File('${chapDir.path}/$sanitized.json');

        task.currentChapterTitle = chapter.title;
        task.downloadedChapters = i;
        currentTaskNotifier.value = task;

        _updateNotification(
          title: '正在下載: ${novel.title}',
          message: '(${i + 1}/${novel.chapters.length}) ${chapter.title}',
          progress: ((i + 1) / novel.chapters.length * 100).toInt(),
        );

        if (!await chapFile.exists()) {
          try {
            final detail = await EsjzoneService.fetchChapterDetail(chapter.url);
            await chapFile.writeAsString(jsonEncode(detail.toJson()));
          } catch (e) {
            // 若為外站/無效網址，寫入保底資料
            final fallback = ChapterDetail(
              title: chapter.title,
              content: chapter.content.isNotEmpty ? chapter.content : '（此章節為外部連結或未能解析）',
              url: chapter.url,
            );
            await chapFile.writeAsString(jsonEncode(fallback.toJson()));
          }
          // 降低請求頻率，保護原站伺服器
          await Future.delayed(const Duration(milliseconds: 300));
        }
      }

      // 3. 全數下載完成，生成 .txt 與 .html 電子書檔案
      await _generateEbookFiles(novel, novelDir);
      // 寫入完成標記檔，確保重啟程式後能準確辨識為已完成下載
      await File('${novelDir.path}/$_completedMarker').writeAsString('ok');

      task.status = DownloadStatus.completed;
      task.downloadedChapters = novel.chapters.length;
      task.currentChapterTitle = '下載完成';
      currentTaskNotifier.value = task;

      // 記錄今日下載計數
      await AppSettings.recordDownloadNovel();
      await refreshDownloadedNovels();

      _updateNotification(
        title: '下載完成: ${novel.title}',
        message: '共 ${novel.chapters.length} 章，已成功快取至本機。',
        progress: 100,
        ongoing: false,
      );
    } catch (e) {
      task.status = DownloadStatus.error;
      task.errorMessage = e.toString();
      currentTaskNotifier.value = task;
      _updateNotification(
        title: '下載中斷: ${task.novelTitle}',
        message: '錯誤: $e',
        progress: task.progressPercent,
        ongoing: false,
      );
    }
  }

  /// 自動生成 .txt 和 .html 電子書檔案以供讀者匯出與其他閱讀器使用
  static Future<void> _generateEbookFiles(Novel novel, Directory novelDir) async {
    final txtFile = File('${novelDir.path}/${_sanitizeFilename(novel.title)}.txt');
    final htmlFile = File('${novelDir.path}/${_sanitizeFilename(novel.title)}.html');

    final txtBuffer = StringBuffer();
    final htmlBuffer = StringBuffer();

    txtBuffer.writeln('========================================');
    txtBuffer.writeln(novel.title);
    if (novel.author.isNotEmpty) txtBuffer.writeln('作者: ${novel.author}');
    if (novel.translator.isNotEmpty) txtBuffer.writeln('譯者: ${novel.translator}');
    if (novel.updateDate.isNotEmpty) txtBuffer.writeln('更新日期: ${novel.updateDate}');
    txtBuffer.writeln('========================================\n');
    txtBuffer.writeln('【簡介】\n${novel.description}\n\n');

    htmlBuffer.writeln('<!DOCTYPE html>');
    htmlBuffer.writeln('<html><head><meta charset="utf-8">');
    htmlBuffer.writeln('<title>${novel.title}</title>');
    htmlBuffer.writeln(
        '<style>body{font-family:sans-serif;line-height:1.8;padding:24px;max-width:800px;margin:auto;color:#222;} h1,h2{color:#333;} hr{margin:30px 0;} .meta{color:#666;font-size:14px;}</style>');
    htmlBuffer.writeln('</head><body>');
    htmlBuffer.writeln('<h1>${novel.title}</h1>');
    htmlBuffer.writeln(
        '<p class="meta">作者: ${novel.author} | 譯者: ${novel.translator} | 來源: ESJZone</p>');
    htmlBuffer.writeln('<div class="desc">${novel.descriptionHtml.isNotEmpty ? novel.descriptionHtml : novel.description}</div><hr>');

    final chapDir = Directory('${novelDir.path}/chapters');
    for (final chapter in novel.chapters) {
      final sanitized = _sanitizeUrlFilename(chapter.url);
      final chapFile = File('${chapDir.path}/$sanitized.json');

      String chapTitle = chapter.title;
      String chapContent = '';
      if (await chapFile.exists()) {
        try {
          final jsonMap = jsonDecode(await chapFile.readAsString());
          chapTitle = jsonMap['title'] ?? chapter.title;
          chapContent = jsonMap['content'] ?? '';
        } catch (_) {}
      }

      txtBuffer.writeln('\n\n### $chapTitle ###\n');
      txtBuffer.writeln(chapContent);

      htmlBuffer.writeln('<h2>$chapTitle</h2>');
      final paragraphs = chapContent.split('\n');
      for (final p in paragraphs) {
        if (p.trim().isNotEmpty) {
          htmlBuffer.writeln('<p>$p</p>');
        }
      }
      htmlBuffer.writeln('<hr>');
    }

    htmlBuffer.writeln('</body></html>');

    await txtFile.writeAsString(txtBuffer.toString());
    await htmlFile.writeAsString(htmlBuffer.toString());
  }

  static String _sanitizeUrlFilename(String url) {
    return url.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
  }

  static String _sanitizeFilename(String name) {
    return name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  }

  static void _updateNotification({
    required String title,
    required String message,
    required int progress,
    bool ongoing = true,
  }) {
    if (!Platform.isAndroid) return;
    try {
      _nativeChannel.invokeMethod('showDownloadNotification', {
        'title': title,
        'body': message,
        'message': message,
        'progress': progress,
        'maxProgress': 100,
        'indeterminate': false,
        'ongoing': ongoing,
      });
    } catch (_) {}
  }

  static void _cancelNotification() {
    if (!Platform.isAndroid) return;
    try {
      _nativeChannel.invokeMethod('cancelDownloadNotification');
    } catch (_) {}
  }
}

class _LocalNovelEntry {
  final Novel novel;
  final DateTime modified;
  _LocalNovelEntry(this.novel, this.modified);
}


