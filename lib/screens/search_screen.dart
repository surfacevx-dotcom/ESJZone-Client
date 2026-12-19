import 'package:flutter/material.dart';

import '../models/novel.dart';
import '../services/app_settings.dart';
import '../services/esjzone_service.dart';
import '../services/ts_filter_service.dart';
import '../widgets/expressive_loading.dart';
import '../widgets/novel_cover.dart';
import 'login_screen.dart';
import 'novel_detail_screen.dart';

class SearchTab extends StatefulWidget {
  const SearchTab({super.key});

  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  final _searchController = TextEditingController();
  List<Novel> _results = [];
  bool _isLoading = false;
  bool _hasSearched = false;
  String? _errorMessage;
  bool _isLoggedIn = true;

  final List<String> _popularTags = const [
    '魔法',
    '轉生',
    '異世界',
    '冒險',
    '戀愛',
    '日常',
    '後宮',
    '無敵',
    '喜劇',
    '科幻',
  ];

  @override
  void initState() {
    super.initState();
    _checkLogin();
  }

  Future<void> _checkLogin() async {
    final loggedIn = await EsjzoneService.isLoggedIn();
    if (mounted) {
      setState(() => _isLoggedIn = loggedIn);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performSearch(String query, {bool isRefresh = false}) async {
    final keyword = query.trim();
    if (keyword.isEmpty) return;

    _searchController.text = keyword;
    FocusScope.of(context).unfocus();

    setState(() {
      if (!isRefresh) {
        _isLoading = true;
      }
      _hasSearched = true;
      _errorMessage = null;
    });

    try {
      final results = await EsjzoneService.searchBooks(keyword);
      if (!mounted) return;
      setState(() {
        _results = results;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppSettings.tr('搜尋小說')),
      ),
      body: Column(
        children: [
          // 搜尋輸入框
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: _performSearch,
              decoration: InputDecoration(
                hintText: AppSettings.tr('輸入標題或標籤搜尋（如 魔法、轉生、冒險）'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _hasSearched = false;
                            _results.clear();
                          });
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),

          // 未登入提示
          if (!_isLoggedIn)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amber.withAlpha(40),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.withAlpha(100)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: Colors.orange, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AppSettings.tr('提示：ESJZone 的日輕及韓輕需登入後方可搜尋與瀏覽。'),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                      ).then((_) => _checkLogin());
                    },
                    child: Text(AppSettings.tr('登入')),
                  ),
                ],
              ),
            ),

          // 搜尋推薦標籤
          if (!_hasSearched)
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom),
                children: [
                  Text(
                    AppSettings.tr('常用推薦標籤'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _popularTags.map((tag) {
                      return ActionChip(
                        label: Text(tag),
                        onPressed: () => _performSearch(tag),
                      );
                    }).toList(),
                  ),
                ],
              ),
            )
          else
            Expanded(
              child: ExpressiveRefreshIndicator(
                onRefresh: () =>
                    _performSearch(_searchController.text, isRefresh: true),
                child: DelayedLoadingOverlay(
                  isLoading: _isLoading,
                  hasError: !_isLoading && _errorMessage != null,
                  message: '正在搜尋小說...',
                  child: _isLoading
                      ? const SizedBox.expand()
                      : _errorMessage != null
                          ? ExpressiveScrollablePlaceholder(
                              child: ExpressiveErrorView(
                                error: _errorMessage,
                                onRetry: () =>
                                    _performSearch(_searchController.text),
                              ),
                            )
                          : _results.isEmpty
                              ? ExpressiveScrollablePlaceholder(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24.0),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.search_off,
                                          size: 48,
                                          color: Colors.grey,
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          AppSettings.tr(
                                            '未找到相符的小說，請嘗試更換關鍵字或標籤',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : ListenableBuilder(
                                  listenable: Listenable.merge([
                                    AppSettings.showAdultNotifier,
                                    AppSettings.hideTsNotifier,
                                    TsFilterService.versionNotifier,
                                  ]),
                                  builder: (context, _) {
                                    final showAdult =
                                        AppSettings.showAdultNotifier.value;
                                    final hideTs =
                                        AppSettings.hideTsNotifier.value;
                                    final displayList =
                                        TsFilterService.filterVisibleNovels(
                                      _results,
                                      showAdult: showAdult,
                                      hideTs: hideTs,
                                    );

                                    if (displayList.isEmpty) {
                                      return ExpressiveScrollablePlaceholder(
                                        child: Padding(
                                          padding: const EdgeInsets.all(24.0),
                                          child: Text(
                                            AppSettings.tr(
                                              hideTs
                                                  ? '未找到相符的可顯示小說（可能已依設定隱藏 R18 或 TS 標籤作品）'
                                                  : '未找到相符的小說（如為成人作品請至設定開啟成人內容）',
                                            ),
                                          ),
                                        ),
                                      );
                                    }

                                    return ListView.separated(
                                      physics:
                                          const AlwaysScrollableScrollPhysics(),
                                      padding: EdgeInsets.only(
                                        top: 8,
                                        bottom: 8 +
                                            MediaQuery.paddingOf(context).bottom,
                                      ),
                    itemCount: displayList.length,
                    separatorBuilder: (context, index) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final novel = displayList[index];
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
                            if (novel.lastChapter.isNotEmpty)
                              Text(
                                novel.lastChapter,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            Row(
                              children: [
                                if (novel.author.isNotEmpty) ...[
                                  Text(
                                    novel.author,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                if (novel.views > 0) ...[
                                  const Icon(Icons.visibility, size: 12),
                                  const SizedBox(width: 2),
                                  Text(
                                    '${novel.views}',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ],
                              ],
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
  }
}
