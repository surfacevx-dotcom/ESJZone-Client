import 'package:flutter/material.dart';

import '../models/novel.dart';
import '../services/app_settings.dart';
import '../services/download_service.dart';
import '../services/esjzone_service.dart';
import '../utils/chinese_converter.dart';
import '../widgets/comment_section.dart';
import '../widgets/expressive_loading.dart';
import '../widgets/liquid_glass_floating_window.dart';

class ChapterScreen extends StatefulWidget {
  const ChapterScreen({
    super.key,
    required this.chapter,
    required this.novelTitle,
    this.chapters,
    this.initialIndex,
  });

  final NovelChapter chapter;
  final String novelTitle;
  final List<NovelChapter>? chapters;
  final int? initialIndex;

  @override
  State<ChapterScreen> createState() => _ChapterScreenState();
}

class _ChapterScreenState extends State<ChapterScreen> {
  late Future<ChapterDetail> _futureDetail;
  ChapterDetail? _loadedDetail;
  late NovelChapter _currentChapter;
  int? _currentIndex;
  double _fontSize = 17.0;
  ChineseMode _chineseMode = ChineseMode.original;
  bool _isToolsMenuOpen = false;
  bool _isTitleWindowOpen = false;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _commentSectionKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _currentChapter = widget.chapter;
    _currentIndex = widget.initialIndex;
    _syncCurrentIndexFromUrl(_currentChapter.url);

    // 若全域介面設定為簡體，內文轉換模式預設為簡體；否則預設為原站預設「原文」
    if (AppSettings.isSimplified) {
      _chineseMode = ChineseMode.simplified;
    }

    _loadChapterDetail();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _syncCurrentIndexFromUrl(String url) {
    final list = widget.chapters;
    if (list == null || list.isEmpty || url.isEmpty) return;
    final found = list.indexWhere((c) => c.url == url);
    if (found >= 0) {
      _currentIndex = found;
    }
  }

  void _loadChapterDetail() {
    if (_currentChapter.url.isEmpty && _currentChapter.content.isNotEmpty) {
      final fallback = ChapterDetail(
        title: _currentChapter.title,
        content: _currentChapter.content,
      );
      _loadedDetail = fallback;
      _futureDetail = Future.value(fallback);
      return;
    }

    _loadedDetail = null;
    final novelId = EsjzoneService.extractNovelId(_currentChapter.url) ?? '';

    // 優先嘗試從離線快取載入，確保離線狀態可順暢閱讀
    _futureDetail = DownloadService.getCachedChapterDetail(
      novelId,
      _currentChapter.url,
    ).then((cached) {
      if (cached != null) {
        if (mounted) {
          setState(() {
            _loadedDetail = cached;
            _syncCurrentIndexFromUrl(cached.url);
          });
        }
        return cached;
      }
      return EsjzoneService.fetchChapterDetail(_currentChapter.url).then((
        detail,
      ) {
        if (mounted) {
          setState(() {
            _loadedDetail = detail;
            _syncCurrentIndexFromUrl(detail.url);
          });
        }
        return detail;
      });
    });
  }

  Future<void> _refreshChapterDetail() async {
    if (_currentChapter.url.isEmpty) return;
    final updated = await EsjzoneService.fetchChapterDetail(
      _currentChapter.url,
    );
    final novelId = EsjzoneService.extractNovelId(_currentChapter.url) ?? '';
    if (novelId.isNotEmpty) {
      await DownloadService.saveCachedChapterDetail(
        novelId,
        _currentChapter.url,
        updated,
      );
    }
    if (mounted) {
      setState(() {
        _loadedDetail = updated;
      });
    }
  }

  void _navigateToChapter({
    required String url,
    required String title,
    int? targetIndex,
  }) {
    if (url.isEmpty) return;
    setState(() {
      _isToolsMenuOpen = false;
      _isTitleWindowOpen = false;
      if (targetIndex != null &&
          widget.chapters != null &&
          targetIndex >= 0 &&
          targetIndex < widget.chapters!.length) {
        _currentIndex = targetIndex;
        _currentChapter = widget.chapters![targetIndex];
      } else {
        _currentChapter = NovelChapter(
          title: title.isNotEmpty ? title : _currentChapter.title,
          content: '',
          url: url,
        );
        _syncCurrentIndexFromUrl(url);
      }
      _loadChapterDetail();
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  String _formatText(String raw) {
    return ChineseConverter.convert(raw, _chineseMode);
  }

  void _toggleTitleWindow() {
    setState(() {
      _isTitleWindowOpen = !_isTitleWindowOpen;
      if (_isTitleWindowOpen) {
        _isToolsMenuOpen = false;
      }
    });
  }

  void _toggleToolsMenu() {
    setState(() {
      _isToolsMenuOpen = !_isToolsMenuOpen;
      if (_isToolsMenuOpen) {
        _isTitleWindowOpen = false;
      }
    });
  }

  void _closeFloatingPopups() {
    if (_isToolsMenuOpen || _isTitleWindowOpen) {
      setState(() {
        _isToolsMenuOpen = false;
        _isTitleWindowOpen = false;
      });
    }
  }

  Widget _buildChapterNavigationBar(
    ThemeData theme,
    ChapterDetail activeDetail,
  ) {
    String prevUrl = activeDetail.prevChapterUrl;
    String prevTitle = activeDetail.prevChapterTitle;
    int? prevIndex;

    String nextUrl = activeDetail.nextChapterUrl;
    String nextTitle = activeDetail.nextChapterTitle;
    int? nextIndex;

    final list = widget.chapters;
    final idx = _currentIndex;
    if (list != null && idx != null) {
      if (idx > 0) {
        prevIndex = idx - 1;
        if (prevUrl.isEmpty) {
          prevUrl = list[prevIndex].url;
          prevTitle = list[prevIndex].title;
        }
      }
      if (idx + 1 < list.length) {
        nextIndex = idx + 1;
        if (nextUrl.isEmpty) {
          nextUrl = list[nextIndex].url;
          nextTitle = list[nextIndex].title;
        }
      }
    }

    final hasPrev = prevUrl.isNotEmpty;
    final hasNext = nextUrl.isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withAlpha(100),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: hasPrev
                  ? () => _navigateToChapter(
                        url: prevUrl,
                        title: prevTitle,
                        targetIndex: prevIndex,
                      )
                  : null,
              icon: const Icon(Icons.arrow_back_ios_new, size: 15),
              label: Text(
                hasPrev ? _formatText('上一話') : _formatText('無上一話'),
                overflow: TextOverflow.ellipsis,
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.outlined(
            tooltip: _formatText('返回小說目錄'),
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.menu_book_outlined, size: 18),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: OutlinedButton.icon(
                onPressed: hasNext
                    ? () => _navigateToChapter(
                          url: nextUrl,
                          title: nextTitle,
                          targetIndex: nextIndex,
                        )
                    : null,
                icon: const Icon(Icons.arrow_back_ios_new, size: 15),
                label: Text(
                  hasNext ? _formatText('下一話') : _formatText('無下一話'),
                  overflow: TextOverflow.ellipsis,
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _scrollToComments() {
    final ctx = _commentSectionKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// 點擊頂欄章節名稱彈出的完整章節名稱懸浮窗（同款液態玻璃／全方位拖動交互）。
  Widget _buildFullTitleFloatingWindow(
    ThemeData theme,
    String displayTitle,
  ) {
    final novelName = _formatText(widget.novelTitle);
    return Positioned(
      key: const ValueKey('chapter_title_popup_positioned'),
      top: 10,
      left: 16,
      right: 16,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: ExpressiveFloatingPopup(
            visible: _isTitleWindowOpen,
            scaleAlignment: Alignment.topLeft,
            child: InteractiveGlassFloatingWindow(
              key: const ValueKey('chapter_title_floating_window'),
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 18),
              borderRadius: 28,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.auto_stories_rounded,
                          size: 18,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          novelName.isNotEmpty
                              ? novelName
                              : _formatText('章節名稱'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton.filledTonal(
                        visualDensity: VisualDensity.compact,
                        tooltip: _formatText('收合'),
                        onPressed: () =>
                            setState(() => _isTitleWindowOpen = false),
                        icon: const Icon(
                          Icons.keyboard_arrow_up_rounded,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    displayTitle,
                    key: const ValueKey('chapter_full_title_text'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.45,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Material 3 Expressive 可收合閱讀工具懸浮選單（整合簡繁原切換、評論與字體放大／縮小）。
  Widget _buildToolsFloatingMenu(
    ThemeData theme, {
    required int commentCount,
    required bool canJumpComments,
  }) {
    final scheme = theme.colorScheme;
    return Positioned(
      key: const ValueKey('chapter_tools_popup_positioned'),
      top: 10,
      left: 16,
      right: 16,
      child: Align(
        alignment: Alignment.topRight,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: ExpressiveFloatingPopup(
            visible: _isToolsMenuOpen,
            scaleAlignment: Alignment.topRight,
            child: InteractiveGlassFloatingWindow(
              key: const ValueKey('chapter_tools_floating_window'),
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              borderRadius: 28,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 頂部標題與收合按鈕
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: scheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.tune_rounded,
                          size: 18,
                          color: scheme.onSecondaryContainer,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _formatText('閱讀工具'),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton.filledTonal(
                        visualDensity: VisualDensity.compact,
                        tooltip: _formatText('收合選單'),
                        onPressed: () =>
                            setState(() => _isToolsMenuOpen = false),
                        icon: const Icon(
                          Icons.keyboard_arrow_up_rounded,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // 1. 簡 / 繁 / 原 切換（Material Expressive 分段膠囊）
                  SegmentedButton<ChineseMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment<ChineseMode>(
                        value: ChineseMode.original,
                        label: Text('原'),
                      ),
                      ButtonSegment<ChineseMode>(
                        value: ChineseMode.traditional,
                        label: Text('繁'),
                      ),
                      ButtonSegment<ChineseMode>(
                        value: ChineseMode.simplified,
                        label: Text('简'),
                      ),
                    ],
                    selected: {_chineseMode},
                    onSelectionChanged: (selection) {
                      if (selection.isNotEmpty) {
                        setState(() {
                          _chineseMode = selection.first;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),

                  // 2. 字體縮小 / 增大 控制列
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.48,
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.format_size_rounded,
                          size: 18,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _formatText('字體大小'),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton.filledTonal(
                          visualDensity: VisualDensity.compact,
                          tooltip: _formatText('縮小字體'),
                          onPressed: _fontSize > 12
                              ? () => setState(() => _fontSize -= 1)
                              : null,
                          icon: const Icon(Icons.text_decrease_rounded, size: 18),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            transitionBuilder: (child, anim) =>
                                ScaleTransition(scale: anim, child: child),
                            child: Text(
                              '${_fontSize.toInt()}',
                              key: ValueKey<int>(_fontSize.toInt()),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                        ),
                        IconButton.filledTonal(
                          visualDensity: VisualDensity.compact,
                          tooltip: _formatText('放大字體'),
                          onPressed: _fontSize < 32
                              ? () => setState(() => _fontSize += 1)
                              : null,
                          icon: const Icon(Icons.text_increase_rounded, size: 18),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 3. 跳至本章評論與快速回到頂部／拉到底部按鈕列
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: canJumpComments
                              ? () {
                                  setState(() => _isToolsMenuOpen = false);
                                  _scrollToComments();
                                }
                              : null,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          icon: Badge(
                            isLabelVisible: commentCount > 0,
                            label: Text('$commentCount'),
                            child: const Icon(Icons.forum_outlined, size: 19),
                          ),
                          label: Text(
                            commentCount > 0
                                ? '${_formatText("評論")} ($commentCount)'
                                : _formatText('評論'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        key: const ValueKey('chapter_scroll_top_button'),
                        tooltip: _formatText('回到頂部'),
                        onPressed: canJumpComments
                            ? () {
                                setState(() => _isToolsMenuOpen = false);
                                _scrollToTop();
                              }
                            : null,
                        icon: const Icon(Icons.arrow_upward_rounded, size: 20),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filledTonal(
                        key: const ValueKey('chapter_scroll_bottom_button'),
                        tooltip: _formatText('拉到底部'),
                        onPressed: canJumpComments
                            ? () {
                                setState(() => _isToolsMenuOpen = false);
                                _scrollToBottom();
                              }
                            : null,
                        icon: const Icon(Icons.arrow_downward_rounded, size: 20),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final commentCount = _loadedDetail?.comments.length ?? 0;
    final rawTitle = _loadedDetail?.title.isNotEmpty == true
        ? _loadedDetail!.title
        : _currentChapter.title;
    final displayTitle = _formatText(rawTitle);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const ValueKey('chapter_title_trigger'),
            borderRadius: BorderRadius.circular(14),
            onTap: _toggleTitleWindow,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: _isTitleWindowOpen ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutBack,
                    child: Icon(
                      Icons.expand_more_rounded,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton.filledTonal(
              key: const ValueKey('chapter_tools_trigger'),
              tooltip: _formatText('閱讀工具選單'),
              onPressed: _toggleToolsMenu,
              icon: Badge(
                isLabelVisible: !_isToolsMenuOpen && commentCount > 0,
                label: Text('$commentCount'),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, anim) => RotationTransition(
                    turns: Tween<double>(begin: 0.85, end: 1.0).animate(anim),
                    child: ScaleTransition(scale: anim, child: child),
                  ),
                  child: Icon(
                    _isToolsMenuOpen
                        ? Icons.close_rounded
                        : Icons.tune_rounded,
                    key: ValueKey<bool>(_isToolsMenuOpen),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: FutureBuilder<ChapterDetail>(
        future: _futureDetail,
        builder: (context, snapshot) {
          final detail = _loadedDetail ?? snapshot.data;
          final isLoading =
              snapshot.connectionState == ConnectionState.waiting &&
                  detail == null;
          final hasError = !isLoading && snapshot.hasError && detail == null;

          Widget pageBody;
          if (isLoading) {
            pageBody = const SizedBox.expand();
          } else if (hasError) {
            pageBody = ExpressiveErrorView(
              error: snapshot.error,
              onRetry: () => setState(_loadChapterDetail),
            );
          } else {
            final activeDetail = detail ??
                ChapterDetail(
                  title: _currentChapter.title,
                  content: _currentChapter.content.isNotEmpty
                      ? _currentChapter.content
                      : '無內容',
                  url: _currentChapter.url,
                );

            final authorDisplay = _formatText(activeDetail.author);
            final postDateDisplay = activeDetail.postDate;
            final wordCountDisplay = activeDetail.wordCount;
            final formattedContent = _formatText(activeDetail.content);

            pageBody = ExpressiveRefreshIndicator(
              onRefresh: _refreshChapterDetail,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 頂部章節資訊列（發佈用戶、發佈時間、章節字數）
                  if (authorDisplay.isNotEmpty ||
                      postDateDisplay.isNotEmpty ||
                      wordCountDisplay.isNotEmpty) ...[
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: [
                        if (authorDisplay.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.person_outline,
                                size: 14,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'by $authorDisplay',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        if (postDateDisplay.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.schedule,
                                size: 14,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                postDateDisplay,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        if (wordCountDisplay.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.notes,
                                size: 14,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '$wordCountDisplay ${_formatText("字")}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],

                  // 頂部上一話 / 下一話導覽列 (對應原站頂部 .entry-navigation)
                  _buildChapterNavigationBar(theme, activeDetail),
                  const Divider(height: 28),

                  // 章節正文
                  SelectableText(
                    formattedContent,
                    style: TextStyle(
                      fontSize: _fontSize,
                      height: 1.85,
                      letterSpacing: 0.5,
                    ),
                  ),

                  // 章節內插圖（若有）
                  if (activeDetail.contentImages.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    for (final imgUrl in activeDetail.contentImages)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            imgUrl,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                      ),
                  ],

                  const SizedBox(height: 24),

                  // ===== 文章底部資訊區塊（原站規格：顯示章節字數、發佈用戶和發佈時間） =====
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant.withAlpha(90),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.person_rounded,
                              size: 16,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              authorDisplay.isNotEmpty
                                  ? '${_formatText("發佈用戶")}: $authorDisplay'
                                  : '${_formatText("發佈用戶")}: ${_formatText("原作者")}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        if (postDateDisplay.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.access_time_rounded,
                                size: 15,
                                color: theme.colorScheme.secondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                postDateDisplay,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),
                  // 底部上一話 / 下一話導覽列 (對應原站底部 .entry-navigation)
                  _buildChapterNavigationBar(theme, activeDetail),

                  const SizedBox(height: 28),
                  const Divider(thickness: 1.5),
                  const SizedBox(height: 16),

                  // 每一話下方的評論區（含「你的回應」與插入圖床鏈接功能）
                  Container(
                    key: _commentSectionKey,
                    child: CommentSection(
                      pageUrl: activeDetail.url.isNotEmpty
                          ? activeDetail.url
                          : _currentChapter.url,
                      dataType: activeDetail.dataType,
                      forumId: activeDetail.forumId,
                      comments: activeDetail.comments,
                      onRefreshComments: _refreshChapterDetail,
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
              ),
            );
          }

          return Stack(
            fit: StackFit.expand,
            children: [
              DelayedLoadingOverlay(
                isLoading: isLoading,
                hasError: hasError,
                message: _formatText('正在載入...'),
                child: pageBody,
              ),
              if (_isToolsMenuOpen || _isTitleWindowOpen)
                Positioned.fill(
                  key: const ValueKey('chapter_dismiss_barrier'),
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _closeFloatingPopups,
                  ),
                ),
              _buildFullTitleFloatingWindow(theme, displayTitle),
              _buildToolsFloatingMenu(
                theme,
                commentCount: commentCount,
                canJumpComments: !isLoading && !hasError,
              ),
            ],
          );
        },
      ),
    );
  }
}
