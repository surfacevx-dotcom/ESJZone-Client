import 'package:flutter/material.dart';

import '../models/home_data.dart';
import '../models/novel.dart';
import '../services/app_settings.dart';
import '../services/esjzone_service.dart';
import '../services/ts_filter_service.dart';
import '../widgets/expressive_loading.dart';
import '../widgets/liquid_glass_bottom_bar.dart';
import '../widgets/novel_cover.dart';
import 'category_screen.dart';
import 'novel_detail_screen.dart';
import 'profile_screen.dart';
import 'search_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  final List<Widget> _tabs = const [
    _HomeFeedTab(),
    CategoryTab(),
    SearchTab(),
    ProfileTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppSettings.bottomBarStyleNotifier,
      builder: (context, barStyle, _) {
        final body = IndexedStack(
          index: _selectedIndex,
          children: _tabs,
        );

        // 原樣式：Material 3 NavigationBar
        if (barStyle == AppSettings.bottomBarClassic) {
          return Scaffold(
            body: body,
            bottomNavigationBar: NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) => setState(() => _selectedIndex = index),
              destinations: [
                for (final item in _barItems)
                  NavigationDestination(
                    icon: Icon(item.icon),
                    selectedIcon: Icon(item.selectedIcon),
                    label: item.label,
                  ),
              ],
            ),
          );
        }

        // 懸浮底部欄 / 液態玻璃懸浮底部欄：內容延伸至底部欄後方
        return Scaffold(
          extendBody: true,
          body: body,
          bottomNavigationBar: FloatingBottomBar(
            items: _barItems,
            selectedIndex: _selectedIndex,
            liquidGlass: barStyle == AppSettings.bottomBarLiquidGlass,
            onDestinationSelected: (index) => setState(() => _selectedIndex = index),
          ),
        );
      },
    );
  }

  List<FloatingBarItem> get _barItems => [
        FloatingBarItem(
          icon: Icons.home_outlined,
          selectedIcon: Icons.home,
          label: AppSettings.tr('首頁'),
        ),
        FloatingBarItem(
          icon: Icons.category_outlined,
          selectedIcon: Icons.category,
          label: AppSettings.tr('分類'),
        ),
        FloatingBarItem(
          icon: Icons.search_outlined,
          selectedIcon: Icons.search,
          label: AppSettings.tr('搜尋'),
        ),
        FloatingBarItem(
          icon: Icons.person_outline,
          selectedIcon: Icons.person,
          label: AppSettings.tr('個人'),
        ),
      ];
}

class _HomeFeedTab extends StatefulWidget {
  const _HomeFeedTab();

  @override
  State<_HomeFeedTab> createState() => _HomeFeedTabState();
}

class _HomeFeedTabState extends State<_HomeFeedTab> {
  late Future<HomeData> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = EsjzoneService.fetchHomeData();
    });
  }

  Future<void> _refresh() async {
    final future = EsjzoneService.fetchHomeData();
    try {
      await future;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _future = future;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/logo.png',
              height: 26,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 8),
            const Text('ESJZone'),
          ],
        ),
      ),
      body: ExpressiveRefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<HomeData>(
          future: _future,
          builder: (context, snapshot) {
            final isLoading =
                snapshot.connectionState == ConnectionState.waiting;
            final hasError = !isLoading && snapshot.hasError;

            Widget content;
            if (isLoading) {
              content = const SizedBox.expand();
            } else if (hasError) {
              content = ExpressiveErrorView(
                error: snapshot.error,
                onRetry: _load,
              );
            } else {
              final data = snapshot.data ?? HomeData.empty();
              if (data.combined.isEmpty) {
                content = ExpressiveScrollablePlaceholder(
                  child: Text(AppSettings.tr('目前沒有可顯示的內容')),
                );
              } else {
                content = ListenableBuilder(
                  listenable: Listenable.merge([
                    AppSettings.showAdultNotifier,
                    AppSettings.hideTsNotifier,
                    TsFilterService.versionNotifier,
                  ]),
                  builder: (context, _) {
                    final showAdult = AppSettings.showAdultNotifier.value;
                    final hideTs = AppSettings.hideTsNotifier.value;
                    final sections = <Map<String, dynamic>>[];

                    List<Novel> filterList(List<Novel> list) {
                      return TsFilterService.filterVisibleNovels(
                        list,
                        showAdult: showAdult,
                        hideTs: hideTs,
                      );
                    }

                    final rec = filterList(data.recommendations);
                    if (rec.isNotEmpty) {
                      sections.add({
                        'key': 'rec',
                        'title': AppSettings.tr('推薦作品'),
                        'books': rec,
                        'category': const CategoryItem(
                          name: '推薦作品',
                          url: '/list-07/',
                          isAdult: false,
                        ),
                      });
                    }

                    final trans = filterList(data.recentlyUpdateTranslated);
                    if (trans.isNotEmpty) {
                      sections.add({
                        'key': 'trans',
                        'title': AppSettings.tr('最新翻譯小說'),
                        'books': trans,
                        'category': const CategoryItem(
                          name: '翻譯小說',
                          url: '/list-11/',
                          isAdult: false,
                        ),
                      });
                    }

                    if (showAdult &&
                        data.recentlyUpdateTranslatedR18.isNotEmpty) {
                      final transR18 =
                          filterList(data.recentlyUpdateTranslatedR18);
                      if (transR18.isNotEmpty) {
                        sections.add({
                          'key': 'trans_r18',
                          'title': AppSettings.tr('翻譯小說（R18）'),
                          'books': transR18,
                          'category': const CategoryItem(
                            name: '翻譯小說（R18）',
                            url: '/tags-01/R18/',
                            isAdult: true,
                          ),
                        });
                      }
                    }

                    final orig = filterList(data.recentlyUpdateOriginal);
                    if (orig.isNotEmpty) {
                      sections.add({
                        'key': 'orig',
                        'title': AppSettings.tr('最新原創小說'),
                        'books': orig,
                        'category': const CategoryItem(
                          name: '原創小說',
                          url: '/list-21/',
                          isAdult: false,
                        ),
                      });
                    }

                    if (showAdult &&
                        data.recentlyUpdateOriginalR18.isNotEmpty) {
                      final origR18 = filterList(data.recentlyUpdateOriginalR18);
                      if (origR18.isNotEmpty) {
                        sections.add({
                          'key': 'orig_r18',
                          'title': AppSettings.tr('原創小說（R18）'),
                          'books': origR18,
                          'category': const CategoryItem(
                            name: '原創小說（R18）',
                            url: '/tags-21/R18/',
                            isAdult: true,
                          ),
                        });
                      }
                    }

                    if (sections.isEmpty) {
                      return ExpressiveScrollablePlaceholder(
                        child: Text(AppSettings.tr('目前沒有可顯示的內容')),
                      );
                    }

                    return ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.only(
                        top: 12,
                        // 懸浮底部欄時內容延伸至底部欄後方，預留可捲動空間
                        bottom: 12 + MediaQuery.paddingOf(context).bottom,
                      ),
                      children: sections.map((sec) {
                        final books = sec['books'] as List<Novel>;
                        if (books.isEmpty) return const SizedBox.shrink();
                        final targetCategory = sec['category'] as CategoryItem;
                        final sectionKey = sec['key'] as String;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              key: ValueKey('home_section_header_$sectionKey'),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => CategoryNovelsScreen(
                                      category: targetCategory,
                                    ),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        sec['title'] as String,
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      AppSettings.tr('查看更多'),
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        SizedBox(
                          height: 235,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: books.length,
                            separatorBuilder: (context, index) => const SizedBox(width: 12),
                            itemBuilder: (context, index) {
                              final book = books[index];
                              return SizedBox(
                                width: 120,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => NovelDetailScreen(novel: book),
                                      ),
                                    );
                                  },
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      NovelCover(
                                        coverUrl: book.coverUrl,
                                        title: book.title,
                                        width: 120,
                                        height: 160,
                                      ),
                                      const SizedBox(height: 6),
                                      Expanded(
                                        child: Text(
                                          book.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    );
                  }).toList(),
                );
                  },
                );
              }
            }

            return DelayedLoadingOverlay(
              isLoading: isLoading,
              hasError: hasError,
              message: '正在載入首頁內容...',
              child: content,
            );
          },
        ),
      ),
    );
  }
}
