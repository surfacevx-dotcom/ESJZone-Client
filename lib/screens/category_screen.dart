import 'package:flutter/material.dart';

import '../models/novel.dart';
import '../services/app_settings.dart';
import '../services/download_service.dart';
import '../services/esjzone_service.dart';
import '../services/ts_filter_service.dart';
import '../widgets/expressive_loading.dart';
import '../widgets/novel_cover.dart';
import 'novel_detail_screen.dart';

class CategoryTab extends StatelessWidget {
  const CategoryTab({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categories = EsjzoneService.getAvailableCategories();

    final categoryIcons = <String, IconData>{
      '全部': Icons.menu_book_rounded,
      '日輕': Icons.translate_rounded,
      '原創': Icons.brush_rounded,
      '韓輕': Icons.language_rounded,
      '一週更新': Icons.update_rounded,
    };

    final categoryColors = <String, Color>{
      '全部': Colors.deepPurple,
      '日輕': Colors.indigo,
      '原創': Colors.teal,
      '韓輕': Colors.blueGrey,
      '一週更新': Colors.orange[800]!,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(AppSettings.tr('分類')),
      ),
      body: ExpressiveRefreshIndicator(
        onRefresh: () => DownloadService.refreshDownloadedNovels(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom),
        children: [
          // 0. 正在下載小說列表/任務卡片
          ValueListenableBuilder<DownloadTask?>(
            valueListenable: DownloadService.currentTaskNotifier,
            builder: (context, activeTask, _) {
              if (activeTask == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _buildDownloadingSection(context, activeTask, theme),
              );
            },
          ),

          // 1. 已下載小說專屬醒目卡片 (離線閱讀專區)
          ValueListenableBuilder<List<Novel>>(
            valueListenable: DownloadService.downloadedNovelsNotifier,
            builder: (context, downloadedList, _) {
              return Card(
                elevation: 3,
                color: theme.colorScheme.primaryContainer,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: theme.colorScheme.primary.withAlpha(80)),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const DownloadedNovelsScreen(),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.download_done_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    AppSettings.tr('已下載小說'),
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.onPrimaryContainer,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.primary,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '${downloadedList.length} 本',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                AppSettings.tr('快取全文離線閱讀，無網路狀態下隨時打開瀏覽'),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.onPrimaryContainer.withAlpha(200),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 20),

          Text(
            AppSettings.tr('輕小說專區'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.4,
            ),
            itemCount: categories.length,
            itemBuilder: (context, index) {
              final cat = categories[index];
              final icon = categoryIcons[cat.name] ?? Icons.category_rounded;
              final color = categoryColors[cat.name] ?? Colors.deepPurple;

              return Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CategoryNovelsScreen(category: cat),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: color.withAlpha(40),
                          child: Icon(icon, color: color, size: 20),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppSettings.tr(cat.name),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppSettings.tr(cat.description),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      ),
    );
  }

  static Widget _buildDownloadingSection(BuildContext context, DownloadTask activeTask, ThemeData theme) {
    final isDownloading = activeTask.status == DownloadStatus.downloading;
    final isPaused = activeTask.status == DownloadStatus.paused;
    final isCompleted = activeTask.status == DownloadStatus.completed;
    final isError = activeTask.status == DownloadStatus.error;

    return Card(
      elevation: 3,
      color: isCompleted
          ? Colors.green.withAlpha(25)
          : (isError
              ? theme.colorScheme.errorContainer.withAlpha(90)
              : theme.colorScheme.secondaryContainer.withAlpha(90)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isCompleted
              ? Colors.green.withAlpha(120)
              : (isError
                  ? theme.colorScheme.error.withAlpha(100)
                  : theme.colorScheme.secondary.withAlpha(100)),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isCompleted
                      ? Icons.check_circle_rounded
                      : (isDownloading
                          ? Icons.downloading_rounded
                          : (isPaused ? Icons.pause_circle_outline : Icons.error_outline)),
                  color: isCompleted
                      ? Colors.green.shade700
                      : (isError ? theme.colorScheme.error : theme.colorScheme.secondary),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  isCompleted
                      ? AppSettings.tr('小說已成功下載完成')
                      : (isDownloading
                          ? AppSettings.tr('正在下載小說')
                          : (isPaused ? AppSettings.tr('下載已暫停') : AppSettings.tr('下載失敗'))),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: isCompleted
                        ? Colors.green.shade800
                        : (isError ? theme.colorScheme.error : theme.colorScheme.onSecondaryContainer),
                  ),
                ),
                const Spacer(),
                Text(
                  '${activeTask.downloadedChapters}/${activeTask.totalChapters} (${activeTask.progressPercent}%)',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: isCompleted ? Colors.green.shade800 : theme.colorScheme.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: NovelCover(
                    coverUrl: activeTask.coverUrl,
                    title: activeTask.novelTitle,
                    width: 44,
                    height: 58,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activeTask.novelTitle,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isCompleted
                            ? AppSettings.tr('已全本下載')
                            : (isDownloading
                                ? '${AppSettings.tr("正在下載")}: ${activeTask.currentChapterTitle}'
                                : (isPaused
                                    ? AppSettings.tr('點擊繼續按鈕以續傳')
                                    : (activeTask.errorMessage ?? ''))),
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: activeTask.progress,
                        borderRadius: BorderRadius.circular(4),
                        minHeight: 5,
                        color: isCompleted ? Colors.green : (isError ? theme.colorScheme.error : null),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!isCompleted && !isError) ...[
                  TextButton.icon(
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    onPressed: isDownloading
                        ? () => DownloadService.pauseDownload()
                        : () => DownloadService.resumeDownload(),
                    icon: Icon(isDownloading ? Icons.pause : Icons.play_arrow, size: 16),
                    label: Text(AppSettings.tr(isDownloading ? '暫停' : '繼續'), style: const TextStyle(fontSize: 12)),
                  ),
                  const SizedBox(width: 8),
                ],
                if (isCompleted)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: Colors.green.shade800,
                    ),
                    onPressed: () => DownloadService.clearCurrentTask(),
                    icon: const Icon(Icons.check, size: 16),
                    label: Text(AppSettings.tr('清除標記'), style: const TextStyle(fontSize: 12)),
                  )
                else
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: theme.colorScheme.error,
                    ),
                    onPressed: () => DownloadService.cancelDownload(),
                    icon: const Icon(Icons.close, size: 16),
                    label: Text(AppSettings.tr('取消'), style: const TextStyle(fontSize: 12)),
                  ),
                const SizedBox(width: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  ),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => NovelDetailScreen(
                          novel: Novel(
                            title: activeTask.novelTitle,
                            url: activeTask.novelUrl,
                            coverUrl: activeTask.coverUrl,
                            views: 0,
                            likes: 0,
                            isAdult: false,
                          ),
                        ),
                      ),
                    );
                  },
                  child: Text(AppSettings.tr('詳情'), style: const TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 已下載小說管理與離線閱讀清單
class DownloadedNovelsScreen extends StatelessWidget {
  const DownloadedNovelsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppSettings.tr('已下載小說')),
      ),
      body: ExpressiveRefreshIndicator(
        onRefresh: () => DownloadService.refreshDownloadedNovels(),
        child: ValueListenableBuilder<DownloadTask?>(
        valueListenable: DownloadService.currentTaskNotifier,
        builder: (context, activeTask, _) {
          return ValueListenableBuilder<List<Novel>>(
            valueListenable: DownloadService.downloadedNovelsNotifier,
            builder: (context, list, _) {
              if (list.isEmpty && activeTask == null) {
                return ExpressiveScrollablePlaceholder(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.cloud_download_outlined,
                          size: 64,
                          color: theme.colorScheme.outline,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          AppSettings.tr('尚無已下載的小說'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          AppSettings.tr('可在小說詳情頁面中，點擊「下載小說」將全文快取至本機進行離線閱讀。'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  if (activeTask != null) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: CategoryTab._buildDownloadingSection(context, activeTask, theme),
                    ),
                    const Divider(),
                  ],
                  for (int index = 0; index < list.length; index++) ...[
                    if (index > 0) const Divider(height: 1),
                    _buildDownloadedNovelTile(context, list[index]),
                  ],
                ],
              );
            },
          );
        },
        ),
      ),
    );
  }

  Widget _buildDownloadedNovelTile(BuildContext context, Novel novel) {
    final theme = Theme.of(context);
    final novelId = EsjzoneService.extractNovelId(novel.url) ?? '';

    return ListTile(
      leading: NovelCover(
        coverUrl: novel.coverUrl,
        title: novel.title,
        width: 50,
        height: 70,
      ),
      title: Text(
        novel.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${AppSettings.tr("已快取章節")}: ${novel.chapters.length} ${AppSettings.tr("話")}',
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (novel.author.isNotEmpty)
            Text(
              '${AppSettings.tr("作者")}: ${novel.author}',
              style: const TextStyle(fontSize: 11),
            ),
        ],
      ),
      trailing: PopupMenuButton<String>(
        icon: const Icon(Icons.more_vert),
        onSelected: (val) async {
          if (val == 'txt') {
            final file = await DownloadService.getEbookFile(
              novelId,
              novel.title,
              'txt',
            );
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('${AppSettings.tr("TXT 檔案位置")}: ${file.path}')),
            );
          } else if (val == 'html') {
            final file = await DownloadService.getEbookFile(
              novelId,
              novel.title,
              'html',
            );
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('${AppSettings.tr("HTML 檔案位置")}: ${file.path}')),
            );
          } else if (val == 'delete') {
            await DownloadService.deleteDownloadedNovel(novelId);
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(AppSettings.tr('已刪除下載快取'))),
            );
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem(
            value: 'txt',
            child: Row(
              children: [
                const Icon(Icons.description_outlined, size: 18),
                const SizedBox(width: 8),
                Text(AppSettings.tr('查看 TXT 檔案')),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'html',
            child: Row(
              children: [
                const Icon(Icons.html_outlined, size: 18),
                const SizedBox(width: 8),
                Text(AppSettings.tr('查看 HTML 檔案')),
              ],
            ),
          ),
          const PopupMenuDivider(),
          PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                const SizedBox(width: 8),
                Text(AppSettings.tr('刪除快取'), style: const TextStyle(color: Colors.red)),
              ],
            ),
          ),
        ],
      ),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => NovelDetailScreen(novel: novel),
          ),
        );
      },
    );
  }
}

class CategoryNovelsScreen extends StatefulWidget {
  const CategoryNovelsScreen({
    super.key,
    required this.category,
    this.initialNovels,
    this.pageFetcher,
  });

  final CategoryItem category;
  final List<Novel>? initialNovels;
  final Future<PaginatedNovels> Function(
    String url, {
    int page,
    String? hrefTemplate,
  })? pageFetcher;

  @override
  State<CategoryNovelsScreen> createState() => _CategoryNovelsScreenState();
}

class _CategoryNovelsScreenState extends State<CategoryNovelsScreen> {
  int _currentPage = 1;
  int _totalPages = 1;
  String? _pageHrefTemplate;
  final List<Novel> _novels = [];
  bool _isLoading = false;
  bool _isRefreshing = false;
  bool _hasMore = true;
  Object? _error;
  int _requestId = 0;

  late final bool _supportsFilterAndSort;
  late final String _pageKey;
  late String _selectedCategoryCode;
  late String _selectedSortCode;
  late final String _tag;
  late String _activeUrl;

  @override
  void initState() {
    super.initState();
    final config = EsjzoneService.parseListUrlConfig(widget.category.url);
    _supportsFilterAndSort = config.supportsFilterAndSort;
    _pageKey = config.pageKey;
    _selectedCategoryCode = config.categoryCode;
    _selectedSortCode = config.sortCode;
    _tag = config.tag;
    _activeUrl = _supportsFilterAndSort
        ? EsjzoneService.buildListUrl(
            pageKey: _pageKey,
            categoryCode: _selectedCategoryCode,
            sortCode: _selectedSortCode,
            tag: _tag,
            page: 1,
          )
        : widget.category.url;

    if (widget.initialNovels != null) {
      _novels.addAll(widget.initialNovels!);
      _hasMore = false;
    } else {
      _loadPage(1);
    }
  }

  void _applyFilterOrSort({String? categoryCode, String? sortCode}) {
    final nextCat = categoryCode ?? _selectedCategoryCode;
    final nextSort = sortCode ?? _selectedSortCode;
    if (nextCat == _selectedCategoryCode && nextSort == _selectedSortCode) {
      return;
    }
    setState(() {
      _selectedCategoryCode = nextCat;
      _selectedSortCode = nextSort;
      _activeUrl = EsjzoneService.buildListUrl(
        pageKey: _pageKey,
        categoryCode: _selectedCategoryCode,
        sortCode: _selectedSortCode,
        tag: _tag,
        page: 1,
      );
      _novels.clear();
      _currentPage = 1;
      _totalPages = 1;
      _pageHrefTemplate = null;
      _hasMore = true;
      _error = null;
      _isLoading = false;
      _isRefreshing = false;
    });
    _loadPage(1);
  }

  Future<void> _loadPage(int page, {bool isRefresh = false}) async {
    final reqId = ++_requestId;
    final targetUrl = _activeUrl;

    setState(() {
      if (isRefresh && _novels.isNotEmpty) {
        _isRefreshing = true;
      } else {
        _isLoading = true;
      }
      _error = null;
    });

    try {
      final fetcher = widget.pageFetcher ?? EsjzoneService.fetchCategoryPage;
      final pageData = await fetcher(
        targetUrl,
        page: page,
        hrefTemplate: page == 1 ? null : _pageHrefTemplate,
      );

      if (!mounted || reqId != _requestId) return;

      setState(() {
        if (page == 1) {
          _novels.clear();
        }
        final existingUrls = _novels.map((e) => e.url).toSet();
        for (final novel in pageData.novels) {
          if (existingUrls.add(novel.url)) {
            _novels.add(novel);
          }
        }
        _currentPage = pageData.currentPage;
        _totalPages = pageData.totalPages;
        _pageHrefTemplate = pageData.pageHrefTemplate;
        _hasMore =
            pageData.novels.isNotEmpty && _currentPage < _totalPages;
      });
    } catch (e) {
      if (!mounted || reqId != _requestId) return;
      setState(() {
        _error = e;
      });
    } finally {
      if (mounted && reqId == _requestId) {
        setState(() {
          _isLoading = false;
          _isRefreshing = false;
        });
      }
    }
  }

  Widget _buildFilterSortToolbar(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outlineVariant.withAlpha(80),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: EsjzoneService.categoryTypeOptions.map((opt) {
                  final selected = _selectedCategoryCode == opt.key;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      key: ValueKey('category_filter_${opt.key}'),
                      label: Text(AppSettings.tr(opt.value)),
                      selected: selected,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onSelected: (val) {
                        if (val) {
                          _applyFilterOrSort(categoryCode: opt.key);
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withAlpha(140),
              borderRadius: BorderRadius.circular(18),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: const ValueKey('category_sort_dropdown'),
                value: _selectedSortCode,
                isDense: true,
                icon: const Icon(Icons.sort_rounded, size: 18),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                items: EsjzoneService.sortOptions
                    .map(
                      (opt) => DropdownMenuItem<String>(
                        value: opt.key,
                        child: Text(AppSettings.tr(opt.value)),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    _applyFilterOrSort(sortCode: val);
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([
        AppSettings.showAdultNotifier,
        AppSettings.hideTsNotifier,
        TsFilterService.versionNotifier,
      ]),
      builder: (context, _) {
        final displayNovels = TsFilterService.filterVisibleNovels(
          _novels,
          showAdult: AppSettings.showAdultNotifier.value,
          hideTs: AppSettings.hideTsNotifier.value,
        );

        return Scaffold(
          appBar: AppBar(
            title: Text(AppSettings.tr(widget.category.name)),
          ),
          body: Column(
            children: [
              if (_supportsFilterAndSort) _buildFilterSortToolbar(theme),
              Expanded(
                child: ExpressiveRefreshIndicator(
                  onRefresh: () => _loadPage(1, isRefresh: true),
                  child: DelayedLoadingOverlay(
                    isLoading:
                        displayNovels.isEmpty && _isLoading && !_isRefreshing,
                    hasError: _error != null && displayNovels.isEmpty,
                    message: AppSettings.tr('正在載入作品列表...'),
                    child: displayNovels.isEmpty && _isLoading
                        ? const SizedBox.expand()
                        : _error != null && displayNovels.isEmpty
                            ? ExpressiveScrollablePlaceholder(
                                child: ExpressiveErrorView(
                                  error: _error,
                                  onRetry: () => _loadPage(1),
                                ),
                              )
                            : displayNovels.isEmpty
                                ? ExpressiveScrollablePlaceholder(
                                    child: Padding(
                                      padding: const EdgeInsets.all(24),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            _novels.isNotEmpty
                                                ? AppSettings.tr(
                                                    '此頁作品皆被篩選規則隱藏',
                                                  )
                                                : AppSettings.tr(
                                                    '此分類目前沒有可顯示的小說',
                                                  ),
                                          ),
                                          if (_hasMore) ...[
                                            const SizedBox(height: 12),
                                            OutlinedButton(
                                              onPressed: () =>
                                                  _loadPage(_currentPage + 1),
                                              child: Text(
                                                AppSettings.tr('載入下一頁'),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  )
                                : ListView.separated(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    padding: EdgeInsets.only(
                                      top: 8,
                                      bottom: 8 +
                                          MediaQuery.paddingOf(context).bottom,
                                    ),
                                    itemCount: displayNovels.length +
                                        (_hasMore ? 1 : 0),
                                    separatorBuilder: (context, index) =>
                                        const Divider(height: 1),
                                    itemBuilder: (context, index) {
                                      if (index == displayNovels.length) {
                                        return Padding(
                                          padding: const EdgeInsets.all(16.0),
                                          child: Center(
                                            child: _isLoading
                                                ? const ExpressiveLoadingIndicator(
                                                    size: 28,
                                                  )
                                                : OutlinedButton(
                                                    onPressed: () => _loadPage(
                                                        _currentPage + 1),
                                                    child: Text(
                                                      _totalPages > 1
                                                          ? AppSettings.tr(
                                                              '載入下一頁（第 $_currentPage / $_totalPages 頁）',
                                                            )
                                                          : AppSettings.tr(
                                                              '載入下一頁',
                                                            ),
                                                    ),
                                                  ),
                                          ),
                                        );
                                      }

                                      final novel = displayNovels[index];
                                      return ListTile(
                                        leading: NovelCover(
                                          coverUrl: novel.coverUrl,
                                          title: novel.title,
                                          width: 50,
                                          height: 70,
                                        ),
                                        title: Text(
                                          novel.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        subtitle: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            if (novel.lastChapter.isNotEmpty)
                                              Text(
                                                novel.lastChapter,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      theme.colorScheme.primary,
                                                ),
                                              ),
                                            Row(
                                              children: [
                                                if (novel.author.isNotEmpty) ...[
                                                  Text(
                                                    novel.author,
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                ],
                                                if (novel.views > 0) ...[
                                                  const Icon(
                                                    Icons.visibility,
                                                    size: 12,
                                                  ),
                                                  const SizedBox(width: 2),
                                                  Text(
                                                    '${novel.views}',
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ],
                                        ),
                                        onTap: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  NovelDetailScreen(
                                                    novel: novel,
                                                  ),
                                            ),
                                          );
                                        },
                                      );
                                    },
                                  ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
