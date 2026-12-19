import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:url_launcher/url_launcher.dart';

import '../models/novel.dart';
import '../services/app_settings.dart';
import '../services/download_service.dart';
import '../services/esjzone_service.dart';
import '../widgets/comment_section.dart';
import '../widgets/expressive_loading.dart';
import '../widgets/novel_cover.dart';
import 'category_screen.dart';
import 'chapter_screen.dart';

class NovelDetailScreen extends StatefulWidget {
  const NovelDetailScreen({super.key, required this.novel});

  final Novel novel;

  @override
  State<NovelDetailScreen> createState() => _NovelDetailScreenState();
}

class _NovelDetailScreenState extends State<NovelDetailScreen> {
  late Future<Novel> _futureDetail;
  Novel? _loadedNovel;
  bool _isFavorited = false;
  int? _favoriteCountOverride;
  bool _isTogglingFavorite = false;

  @override
  void initState() {
    super.initState();
    _isFavorited = widget.novel.isFavorited;
    _loadDetail();
  }

  void _loadDetail() {
    final novelId = EsjzoneService.extractNovelId(widget.novel.url) ?? '';
    _futureDetail = DownloadService.getLocalNovel(novelId).then((cached) {
      if (cached != null && cached.chapters.isNotEmpty && mounted) {
        setState(() {
          _loadedNovel = cached;
          _isFavorited = cached.isFavorited;
          _favoriteCountOverride = cached.likes;
        });
      }
      return EsjzoneService.fetchNovelDetail(widget.novel.url).then((novel) {
        if (mounted) {
          setState(() {
            _loadedNovel = novel;
            _isFavorited = novel.isFavorited;
            _favoriteCountOverride = novel.likes;
          });
        }
        return novel;
      }).catchError((e) {
        if (cached != null) return cached;
        if (widget.novel.chapters.isNotEmpty) return widget.novel;
        throw e;
      });
    });
  }

  Future<void> _refreshDetail() async {
    final updated = await EsjzoneService.fetchNovelDetail(widget.novel.url);
    if (mounted) {
      setState(() {
        _loadedNovel = updated;
        _isFavorited = updated.isFavorited;
        _favoriteCountOverride = updated.likes;
      });
    }
  }

  Future<void> _handleToggleFavorite(Novel novel) async {
    if (_isTogglingFavorite) return;
    final loggedIn = await EsjzoneService.isLoggedIn();
    if (!loggedIn) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('請先至「個人」頁面登入帳號後再收藏小說')),
        );
      }
      return;
    }

    setState(() {
      _isTogglingFavorite = true;
    });

    final res = await EsjzoneService.toggleFavorite(
      novel.url,
      currentlyFavorited: _isFavorited,
    );

    if (!mounted) return;
    setState(() {
      _isTogglingFavorite = false;
      if (res['success'] == true) {
        _isFavorited = res['isFavorited'] == true;
        final newCount = res['favoriteCount'];
        if (newCount is int) {
          _favoriteCountOverride = newCount;
        } else {
          final currentLikes = _favoriteCountOverride ?? novel.likes;
          _favoriteCountOverride = _isFavorited
              ? currentLikes + 1
              : (currentLikes > 0 ? currentLikes - 1 : 0);
        }
      }
    });

    final msg = (res['message'] ?? '').toString();
    if (msg.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    }
  }

  void _openRawUrl(String url) async {
    final normalized = url.startsWith('http')
        ? url
        : (url.startsWith('/') ? '${EsjzoneService.baseUrl}$url' : 'https://$url');
    final uri = Uri.tryParse(normalized);
    if (uri != null) {
      launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _handleDownload(Novel novel) async {
    final res = await DownloadService.startDownload(novel);
    if (!mounted) return;
    if (res['isLimitReached'] == true) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(AppSettings.tr('達到每日下載上限')),
          content: Text(
            AppSettings.tr(
              '今日下載已達上限（每天最多下載 3 本小說）。此限制是為了減少伺服器負載壓力，請明日再試。',
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(AppSettings.tr('知道了')),
            ),
          ],
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppSettings.tr(res['message']?.toString() ?? ''))),
    );
  }

  Future<void> _showDownloadActions(Novel novel) async {
    final novelId = EsjzoneService.extractNovelId(novel.url) ?? '';
    final txtFile = await DownloadService.getEbookFile(novelId, novel.title, 'txt');
    final htmlFile = await DownloadService.getEbookFile(novelId, novel.title, 'html');

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.description_outlined, color: Colors.blue),
                title: Text(AppSettings.tr('匯出為 TXT 電子書')),
                subtitle: Text(txtFile.path),
                onTap: () {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(AppSettings.tr('TXT 檔案已儲存於本機下載目錄')),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.html_outlined, color: Colors.orange),
                title: Text(AppSettings.tr('匯出為 HTML 網頁電子書')),
                subtitle: Text(htmlFile.path),
                onTap: () {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(AppSettings.tr('HTML 檔案已儲存於本機下載目錄')),
                    ),
                  );
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: Text(
                  AppSettings.tr('刪除已下載的離線快取'),
                  style: const TextStyle(color: Colors.red),
                ),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await DownloadService.deleteDownloadedNovel(novelId);
                  if (mounted) {
                    setState(() {});
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(AppSettings.tr('已清除離線下載快取'))),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDownloadButton(BuildContext context, Novel novel) {
    final theme = Theme.of(context);
    final novelId = EsjzoneService.extractNovelId(novel.url) ?? '';

    return ValueListenableBuilder<DownloadTask?>(
      valueListenable: DownloadService.currentTaskNotifier,
      builder: (context, activeTask, _) {
        final isDownloadingThis = activeTask != null &&
            activeTask.novelId == novelId &&
            activeTask.status == DownloadStatus.downloading;
        final isPausedThis = activeTask != null &&
            activeTask.novelId == novelId &&
            activeTask.status == DownloadStatus.paused;
        final isCompletedThis = activeTask != null &&
            activeTask.novelId == novelId &&
            activeTask.status == DownloadStatus.completed;

        return ValueListenableBuilder<List<Novel>>(
          valueListenable: DownloadService.downloadedNovelsNotifier,
          builder: (context, downloadedList, _) {
            final isDownloaded = downloadedList.any(
                  (n) => EsjzoneService.extractNovelId(n.url) == novelId,
                ) ||
                isCompletedThis;

            if (isDownloaded) {
              return SizedBox(
                height: 36,
                child: FilledButton.tonalIcon(
                  onPressed: () => _showDownloadActions(novel),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.green.withAlpha(40),
                    foregroundColor: Colors.green.shade700,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  icon: const Icon(Icons.check_circle_outline, size: 16),
                  label: Text(
                    AppSettings.tr('已下載'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
              );
            }

            if (isDownloadingThis || isPausedThis) {
              return SizedBox(
                height: 36,
                child: FilledButton.icon(
                  onPressed: isDownloadingThis
                      ? () => DownloadService.pauseDownload()
                      : () => DownloadService.resumeDownload(),
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.primaryContainer,
                    foregroundColor: theme.colorScheme.onPrimaryContainer,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  icon: Icon(
                    isDownloadingThis ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 16,
                  ),
                  label: Text(
                    isDownloadingThis
                        ? '${activeTask.progressPercent}%'
                        : AppSettings.tr('已暫停'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
              );
            }

            return SizedBox(
              height: 36,
              child: OutlinedButton.icon(
                onPressed: () => _handleDownload(novel),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                icon: const Icon(Icons.download_rounded, size: 16),
                label: Text(
                  AppSettings.tr('下載小說'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDownloadProgressCard(BuildContext context, Novel novel) {
    final theme = Theme.of(context);
    final novelId = EsjzoneService.extractNovelId(novel.url) ?? '';

    return ValueListenableBuilder<DownloadTask?>(
      valueListenable: DownloadService.currentTaskNotifier,
      builder: (context, activeTask, _) {
        if (activeTask == null || activeTask.novelId != novelId) {
          return const SizedBox.shrink();
        }

        final isCompleted = activeTask.status == DownloadStatus.completed;
        final isDownloading = activeTask.status == DownloadStatus.downloading;
        final isPaused = activeTask.status == DownloadStatus.paused;
        final isError = activeTask.status == DownloadStatus.error;

        if (isCompleted) {
          return Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.withAlpha(35),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.green.withAlpha(120),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: Colors.green,
                  size: 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppSettings.tr('已成功下載全本小說！'),
                        style: TextStyle(
                          color: Colors.green.shade900,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${AppSettings.tr("共")} ${activeTask.totalChapters} ${AppSettings.tr("章節已快取，可在離線時閱讀")}',
                        style: TextStyle(
                          color: Colors.green.shade800,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonal(
                  onPressed: () => DownloadService.clearCurrentTask(),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
                  child: Text(AppSettings.tr('確定')),
                ),
              ],
            ),
          );
        }

        return Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isError
                ? theme.colorScheme.errorContainer.withAlpha(90)
                : theme.colorScheme.primaryContainer.withAlpha(90),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isError
                  ? theme.colorScheme.error.withAlpha(100)
                  : theme.colorScheme.primary.withAlpha(80),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isDownloading
                        ? Icons.cloud_download_outlined
                        : (isError ? Icons.error_outline : Icons.pause_circle_outline),
                    size: 18,
                    color: isError ? theme.colorScheme.error : theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isDownloading
                          ? '${AppSettings.tr("正在下載")}: ${activeTask.currentChapterTitle}'
                          : (isError
                              ? '${AppSettings.tr("下載發生錯誤")}: ${activeTask.errorMessage ?? ""}'
                              : (isPaused ? AppSettings.tr('下載已暫停') : '')),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: isError ? theme.colorScheme.error : null,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '${activeTask.downloadedChapters}/${activeTask.totalChapters} (${activeTask.progressPercent}%)',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isError ? theme.colorScheme.error : theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: activeTask.progress,
                borderRadius: BorderRadius.circular(4),
                minHeight: 6,
                color: isError ? theme.colorScheme.error : null,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (!isError) ...[
                    TextButton.icon(
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      onPressed: isDownloading
                          ? () => DownloadService.pauseDownload()
                          : () => DownloadService.resumeDownload(),
                      icon: Icon(isDownloading ? Icons.pause : Icons.play_arrow, size: 16),
                      label: Text(
                        AppSettings.tr(isDownloading ? '暫停' : '繼續'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: theme.colorScheme.error,
                    ),
                    onPressed: () => DownloadService.cancelDownload(),
                    icon: const Icon(Icons.close, size: 16),
                    label: Text(
                      AppSettings.tr('取消'),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return FutureBuilder<Novel>(
      future: _futureDetail,
      builder: (context, snapshot) {
        final novel = _loadedNovel ?? snapshot.data ?? widget.novel;
        final displayLikes = _favoriteCountOverride ?? novel.likes;
        final isLoading =
            snapshot.connectionState == ConnectionState.waiting && _loadedNovel == null;

        return Scaffold(
          appBar: AppBar(
            title: Text(novel.title),
            actions: [
              IconButton(
                tooltip: _isFavorited ? '取消收藏' : '收藏小說',
                onPressed: isLoading ? null : () => _handleToggleFavorite(novel),
                icon: _isTogglingFavorite
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _isFavorited ? Icons.favorite : Icons.favorite_border,
                        color: _isFavorited ? Colors.redAccent : null,
                      ),
              ),
            ],
          ),
          body: DelayedLoadingOverlay(
            isLoading: isLoading,
            hasError: !isLoading && snapshot.hasError && _loadedNovel == null,
            message: AppSettings.tr('正在載入小說詳細資訊...'),
            child: isLoading
                ? const SizedBox.expand()
                : (snapshot.hasError && _loadedNovel == null)
                    ? ExpressiveErrorView(
                        error: snapshot.error,
                        onRetry: () => setState(_loadDetail),
                      )
                    : ExpressiveRefreshIndicator(
                        notificationPredicate: (n) =>
                            n.metrics.axis == Axis.vertical,
                        onRefresh: _refreshDetail,
                        child: DefaultTabController(
                          length: 3,
                          child: NestedScrollView(
                    headerSliverBuilder: (context, innerBoxIsScrolled) {
                      return [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    NovelCover(
                                      coverUrl: novel.coverUrl,
                                      title: novel.title,
                                      width: 105,
                                      height: 150,
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            novel.title,
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 6),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            children: [
                                              if (novel.category.isNotEmpty)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: theme.colorScheme.primaryContainer,
                                                    borderRadius: BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    novel.category,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.bold,
                                                      color: theme.colorScheme.onPrimaryContainer,
                                                    ),
                                                  ),
                                                ),
                                              if (novel.isAdult)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.red.withAlpha(40),
                                                    borderRadius: BorderRadius.circular(6),
                                                    border: Border.all(color: Colors.red),
                                                  ),
                                                  child: const Text(
                                                    'R18',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.bold,
                                                      color: Colors.red,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          if (novel.author.isNotEmpty)
                                            InkWell(
                                              onTap: () {
                                                Navigator.of(context).push(
                                                  MaterialPageRoute(
                                                    builder: (_) => CategoryNovelsScreen(
                                                      category: CategoryItem(
                                                        name: novel.author,
                                                        url: '/tags/${Uri.encodeComponent(novel.author)}/',
                                                        isAdult: novel.isAdult,
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              },
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(Icons.edit_outlined, size: 15),
                                                  const SizedBox(width: 4),
                                                  Flexible(
                                                    child: Text(
                                                      novel.author,
                                                      style: TextStyle(
                                                        fontSize: 13,
                                                        color: theme.colorScheme.primary,
                                                        decoration: TextDecoration.underline,
                                                      ),
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          if (novel.translator.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              '譯者: ${novel.translator}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: theme.colorScheme.onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                          if (novel.originalTitle.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              '原名: ${novel.originalTitle}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: theme.colorScheme.onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 10),
                                          // 收藏與下載按鈕
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 6,
                                            children: [
                                              SizedBox(
                                                height: 36,
                                                child: FilledButton.icon(
                                                  onPressed: _isTogglingFavorite
                                                      ? null
                                                      : () => _handleToggleFavorite(novel),
                                                  style: FilledButton.styleFrom(
                                                    backgroundColor: _isFavorited
                                                        ? Colors.redAccent
                                                        : theme.colorScheme.secondaryContainer,
                                                    foregroundColor: _isFavorited
                                                        ? Colors.white
                                                        : theme.colorScheme.onSecondaryContainer,
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                    ),
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius: BorderRadius.circular(20),
                                                    ),
                                                  ),
                                                  icon: _isTogglingFavorite
                                                      ? const SizedBox(
                                                          width: 14,
                                                          height: 14,
                                                          child: CircularProgressIndicator(
                                                            strokeWidth: 2,
                                                          ),
                                                        )
                                                      : Icon(
                                                          _isFavorited
                                                              ? Icons.favorite
                                                              : Icons.favorite_border,
                                                          size: 16,
                                                        ),
                                                  label: Text(
                                                    _isFavorited ? '已收藏' : '收藏',
                                                    style: const TextStyle(
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              _buildDownloadButton(context, novel),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                _buildDownloadProgressCard(context, novel),
                                const SizedBox(height: 12),

                                // 統計數據與生肉地址區塊
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.surfaceContainerHighest.withAlpha(80),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                                        children: [
                                          _MetaStat(
                                            icon: Icons.visibility_outlined,
                                            label: '${novel.views}',
                                            sublabel: '觀看',
                                          ),
                                          _MetaStat(
                                            icon: _isFavorited
                                                ? Icons.favorite
                                                : Icons.favorite_border,
                                            label: '$displayLikes',
                                            sublabel: '收藏',
                                          ),
                                          if (novel.wordCount.isNotEmpty)
                                            _MetaStat(
                                              icon: Icons.file_copy_outlined,
                                              label: novel.wordCount,
                                              sublabel: '字數',
                                            ),
                                          if (novel.updateDate.isNotEmpty)
                                            _MetaStat(
                                              icon: Icons.calendar_today_outlined,
                                              label: novel.updateDate,
                                              sublabel: '更新',
                                            ),
                                        ],
                                      ),
                                      if (novel.rawUrl.isNotEmpty) ...[
                                        const Divider(height: 16),
                                        InkWell(
                                          onTap: () => _openRawUrl(novel.rawUrl),
                                          child: Row(
                                            children: [
                                              const Icon(Icons.open_in_new, size: 16, color: Colors.blue),
                                              const SizedBox(width: 6),
                                              const Text(
                                                'Web 生肉地址: ',
                                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                              ),
                                              Expanded(
                                                child: Text(
                                                  novel.rawUrl,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.blue,
                                                    decoration: TextDecoration.underline,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),

                                // 內容標籤 (Tags)
                                if (novel.tags.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  Text(
                                    '內容標籤',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: novel.tags.map((tag) {
                                      return ActionChip(
                                        label: Text(tag, style: const TextStyle(fontSize: 11)),
                                        padding: const EdgeInsets.symmetric(horizontal: 2),
                                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        onPressed: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) => CategoryNovelsScreen(
                                                category: CategoryItem(
                                                  name: tag,
                                                  url: '/tags/${Uri.encodeComponent(tag)}/',
                                                  isAdult: tag.toUpperCase().contains('R18'),
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: _SliverAppBarDelegate(
                            TabBar(
                              labelColor: theme.colorScheme.primary,
                              unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
                              tabs: [
                                const Tab(text: '簡介'),
                                Tab(text: '章節列表 (${novel.chapters.length})'),
                                Tab(text: '評論 (${novel.comments.length})'),
                              ],
                            ),
                          ),
                        ),
                      ];
                    },
                    body: TabBarView(
                      children: [
                        // 1. 簡介與下方評論區（與原站 #details .description 排版一致）
                        SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _NovelDescriptionView(
                                descriptionHtml: novel.descriptionHtml,
                                fallbackText: novel.description,
                                onOpenLink: _openRawUrl,
                              ),
                              const SizedBox(height: 28),
                              const Divider(thickness: 1),
                              const SizedBox(height: 16),
                              CommentSection(
                                pageUrl: novel.url,
                                dataType: novel.commentDataType,
                                forumId: novel.forumId,
                                comments: novel.comments,
                                onRefreshComments: _refreshDetail,
                              ),
                            ],
                          ),
                        ),

                        // 2. 章節列表
                        novel.chapters.isEmpty
                            ? ExpressiveScrollablePlaceholder(
                                child: const Text('目前沒有章節'),
                              )
                            : ListView.builder(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                itemCount: novel.chapters.length,
                                itemBuilder: (context, index) {
                                  final chapter = novel.chapters[index];
                                  return ListTile(
                                    title: Text(chapter.title),
                                    subtitle: chapter.volume.isNotEmpty && chapter.volume != '正文'
                                        ? Text(chapter.volume)
                                        : null,
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        ValueListenableBuilder<List<Novel>>(
                                          valueListenable: DownloadService.downloadedNovelsNotifier,
                                          builder: (context, downloadedList, _) {
                                            final isDownloaded = downloadedList.any(
                                              (n) =>
                                                  EsjzoneService.extractNovelId(n.url) ==
                                                  EsjzoneService.extractNovelId(novel.url),
                                            );
                                            if (isDownloaded) {
                                              return const Padding(
                                                padding: EdgeInsets.only(right: 6),
                                                child: Icon(
                                                  Icons.offline_pin_outlined,
                                                  size: 16,
                                                  color: Colors.green,
                                                ),
                                              );
                                            }
                                            return const SizedBox.shrink();
                                          },
                                        ),
                                        const Icon(Icons.chevron_right),
                                      ],
                                    ),
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => ChapterScreen(
                                            chapter: chapter,
                                            novelTitle: novel.title,
                                            chapters: novel.chapters,
                                            initialIndex: index,
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                },
                              ),

                        // 3. 獨立評論分頁
                        SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          child: CommentSection(
                            pageUrl: novel.url,
                            dataType: novel.commentDataType,
                            forumId: novel.forumId,
                            comments: novel.comments,
                            onRefreshComments: _refreshDetail,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                ),
          ),
        );
      },
    );
  }
}

class _MetaStat extends StatelessWidget {
  const _MetaStat({
    required this.icon,
    required this.label,
    required this.sublabel,
  });

  final IconData icon;
  final String label;
  final String sublabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 3),
            Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
          ],
        ),
        Text(sublabel, style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar);

  final TabBar _tabBar;

  @override
  double get minExtent => _tabBar.preferredSize.height;
  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) {
    return true;
  }
}

/// 完整還原原站 `#details .description` 小說簡介排版組件
/// 支援 `<p>`, `<p><br></p>` 空行, `<br>`, `<hr>`, 置中/靠右對齊, 粗體/斜體/刪除線, 超連結與內嵌圖片
class _NovelDescriptionView extends StatelessWidget {
  const _NovelDescriptionView({
    required this.descriptionHtml,
    required this.fallbackText,
    required this.onOpenLink,
  });

  final String descriptionHtml;
  final String fallbackText;
  final void Function(String url) onOpenLink;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final widgets = _buildDescriptionBlocks(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withAlpha(90),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: widgets,
      ),
    );
  }

  List<Widget> _buildDescriptionBlocks(BuildContext context) {
    final theme = Theme.of(context);
    final baseStyle = TextStyle(
      fontSize: 15,
      height: 1.75,
      color: theme.colorScheme.onSurface,
    );

    if (descriptionHtml.trim().isEmpty) {
      final text = fallbackText.trim().isNotEmpty ? fallbackText : '暫無詳細簡介。';
      final lines = text.split('\n');
      return [
        for (final line in lines)
          if (line.trim().isEmpty)
            const SizedBox(height: 16)
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: SelectableText(line, style: baseStyle),
            ),
      ];
    }

    final fragment = html_parser.parseFragment(descriptionHtml);
    final blocks = <Widget>[];

    void processBlockNode(dom.Node node) {
      if (node is dom.Text) {
        final t = node.text.replaceAll('\u00A0', ' ').trim();
        if (t.isNotEmpty) {
          blocks.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: SelectableText(t, style: baseStyle),
            ),
          );
        }
        return;
      }

      if (node is! dom.Element) return;
      final tag = node.localName?.toLowerCase() ?? '';

      if (tag == 'hr') {
        blocks.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(
              thickness: 1,
              color: theme.colorScheme.outlineVariant,
            ),
          ),
        );
        return;
      }

      if (tag == 'br') {
        blocks.add(const SizedBox(height: 14));
        return;
      }

      if (tag == 'img') {
        final imgWidget = _buildImageWidget(node);
        if (imgWidget != null) {
          blocks.add(imgWidget);
        }
        return;
      }

      if (tag == 'div' || tag == 'section' || tag == 'article') {
        for (final child in node.nodes) {
          processBlockNode(child);
        }
        return;
      }

      // 處理 <p>, <blockquote>, <h1>..<h6>, <li> 等段落區塊
      for (final img in node.querySelectorAll('img')) {
        final imgClass = img.attributes['class'] ?? '';
        final src = img.attributes['src'] ?? '';
        if (!imgClass.contains('emojione') && !src.contains('emojione')) {
          final imgW = _buildImageWidget(img);
          if (imgW != null) {
            blocks.add(imgW);
          }
        }
      }

      final spans = <InlineSpan>[];
      _buildInlineSpans(context, node, baseStyle, spans);

      final plainCheck = node.text.replaceAll('\u00A0', ' ').trim();
      if (plainCheck.isEmpty && spans.isEmpty) {
        // 對應原站 <p><br></p> 空行段落
        blocks.add(const SizedBox(height: 16));
        return;
      }

      final styleAttr = (node.attributes['style'] ?? '').toLowerCase();
      final alignAttr = (node.attributes['align'] ?? '').toLowerCase();
      TextAlign textAlign = TextAlign.start;
      if (styleAttr.contains('text-align: center') ||
          styleAttr.contains('text-align:center') ||
          alignAttr == 'center') {
        textAlign = TextAlign.center;
      } else if (styleAttr.contains('text-align: right') ||
          styleAttr.contains('text-align:right') ||
          alignAttr == 'right') {
        textAlign = TextAlign.end;
      }

      Widget paragraphWidget = SelectableText.rich(
        TextSpan(style: baseStyle, children: spans),
        textAlign: textAlign,
      );

      if (tag == 'blockquote') {
        paragraphWidget = Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: theme.colorScheme.primary,
                width: 3,
              ),
            ),
            color: theme.colorScheme.surfaceContainerHighest.withAlpha(60),
          ),
          child: paragraphWidget,
        );
      }

      blocks.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: paragraphWidget,
        ),
      );
    }

    for (final node in fragment.nodes) {
      processBlockNode(node);
    }

    // 去除頭尾多餘空行 SizedBox
    while (blocks.isNotEmpty && blocks.first is SizedBox) {
      blocks.removeAt(0);
    }
    while (blocks.isNotEmpty && blocks.last is SizedBox) {
      blocks.removeLast();
    }

    if (blocks.isEmpty) {
      return [
        SelectableText(
          fallbackText.trim().isNotEmpty ? fallbackText : '暫無詳細簡介。',
          style: baseStyle,
        ),
      ];
    }

    return blocks;
  }

  void _buildInlineSpans(
    BuildContext context,
    dom.Node parentNode,
    TextStyle currentStyle,
    List<InlineSpan> outSpans,
  ) {
    final theme = Theme.of(context);
    for (final child in parentNode.nodes) {
      if (child is dom.Text) {
        final text = child.text
            .replaceAll('\r', '')
            .replaceAll('\n', '')
            .replaceAll('\u00A0', ' ');
        if (text.isNotEmpty) {
          outSpans.add(TextSpan(text: text, style: currentStyle));
        }
      } else if (child is dom.Element) {
        final tag = child.localName?.toLowerCase() ?? '';
        if (tag == 'br') {
          outSpans.add(const TextSpan(text: '\n'));
          continue;
        }
        if (tag == 'img') {
          final alt = child.attributes['alt'] ?? '';
          if (alt.isNotEmpty) {
            outSpans.add(TextSpan(text: alt, style: currentStyle));
          }
          continue;
        }

        TextStyle nextStyle = currentStyle;
        if (tag == 'strong' || tag == 'b') {
          nextStyle = nextStyle.copyWith(fontWeight: FontWeight.bold);
        } else if (tag == 'em' || tag == 'i') {
          nextStyle = nextStyle.copyWith(fontStyle: FontStyle.italic);
        } else if (tag == 's' || tag == 'del' || tag == 'strike') {
          nextStyle = nextStyle.copyWith(decoration: TextDecoration.lineThrough);
        } else if (tag == 'u' || tag == 'ins') {
          nextStyle = nextStyle.copyWith(decoration: TextDecoration.underline);
        } else if (tag == 'rt') {
          nextStyle = nextStyle.copyWith(
            fontSize: (currentStyle.fontSize ?? 15) * 0.78,
            color: theme.colorScheme.onSurfaceVariant,
          );
        }

        if (tag == 'a') {
          final href = (child.attributes['href'] ?? '').trim();
          final linkText = child.text.replaceAll('\u00A0', ' ').trim();
          if (linkText.isNotEmpty) {
            outSpans.add(
              TextSpan(
                text: linkText,
                style: nextStyle.copyWith(
                  color: theme.colorScheme.primary,
                  decoration: TextDecoration.underline,
                ),
                recognizer: href.isNotEmpty
                    ? (TapGestureRecognizer()..onTap = () => onOpenLink(href))
                    : null,
              ),
            );
          }
          continue;
        }

        _buildInlineSpans(context, child, nextStyle, outSpans);
      }
    }
  }

  Widget? _buildImageWidget(dom.Element img) {
    final rawSrc = (img.attributes['src'] ?? img.attributes['data-src'] ?? '').trim();
    if (rawSrc.isEmpty) return null;
    final url = rawSrc.startsWith('//')
        ? 'https:$rawSrc'
        : (rawSrc.startsWith('http')
            ? rawSrc
            : (rawSrc.startsWith('/')
                ? '${EsjzoneService.baseUrl}$rawSrc'
                : '${EsjzoneService.baseUrl}/$rawSrc'));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          url,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}
