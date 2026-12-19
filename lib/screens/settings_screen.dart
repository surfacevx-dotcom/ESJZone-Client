import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/app_settings.dart';
import '../services/ts_filter_service.dart';
import '../services/update_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _aboutTapCount = 0;
  DateTime? _lastTapTime;
  int _todayDownloaded = 0;
  bool _isCheckingUpdate = false;

  @override
  void initState() {
    super.initState();
    _loadDownloadCount();
  }

  Future<void> _loadDownloadCount() async {
    final count = await AppSettings.getTodayDownloadCount();
    if (mounted) {
      setState(() {
        _todayDownloaded = count;
      });
    }
  }

  void _handleAboutTap() {
    final now = DateTime.now();
    if (_lastTapTime == null || now.difference(_lastTapTime!).inSeconds > 3) {
      _aboutTapCount = 1;
    } else {
      _aboutTapCount++;
    }
    _lastTapTime = now;

    if (_aboutTapCount >= 10) {
      _aboutTapCount = 0;
      _showDeveloperPasswordDialog();
    } else if (_aboutTapCount >= 5) {
      final remaining = 10 - _aboutTapCount;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppSettings.tr('再連續點擊 $remaining 次開啟開發者密碼輸入框')),
          duration: const Duration(milliseconds: 700),
        ),
      );
    }
  }

  void _showDeveloperPasswordDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppSettings.tr('開發人員密碼驗證')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppSettings.tr('請輸入開發人員密碼以解除每日最多下載 3 本小說之限制：'),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              obscureText: true,
              decoration: InputDecoration(
                labelText: AppSettings.tr('開發人員密碼'),
                hintText: AppSettings.tr('輸入 4 位密碼'),
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (val) {
                Navigator.of(ctx).pop();
                _verifyDeveloperPassword(val.trim());
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(AppSettings.tr('取消')),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _verifyDeveloperPassword(controller.text.trim());
            },
            child: Text(AppSettings.tr('驗證解鎖')),
          ),
        ],
      ),
    );
  }

  Future<void> _verifyDeveloperPassword(String input) async {
    if (input == '0721') {
      await AppSettings.setDeveloperMode(true);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppSettings.tr('密碼正確！已成功解鎖「每日下載小說上限」（無限次）！')),
          backgroundColor: Colors.green.shade700,
        ),
      );
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppSettings.tr('密碼錯誤，解鎖失敗')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _checkForUpdate() async {
    if (_isCheckingUpdate) return;
    setState(() => _isCheckingUpdate = true);

    try {
      final result = await UpdateService.checkForUpdate();
      if (!mounted) return;

      if (result.hasUpdate) {
        _showUpdateDialog(result);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppSettings.tr('目前已是最新版本 (${result.currentVersion})'),
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppSettings.tr('檢查更新失敗，請稍後再試')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isCheckingUpdate = false);
      }
    }
  }

  void _showUpdateDialog(UpdateCheckResult result) {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppSettings.tr('發現新版本')),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${AppSettings.tr("目前版本")}：${result.currentVersion}\n'
                  '${AppSettings.tr("最新版本")}：${result.latestVersion}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (result.releaseNotes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    AppSettings.tr('更新內容：'),
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    result.releaseNotes,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(AppSettings.tr('稍後再說')),
          ),
          FilledButton.icon(
            onPressed: () async {
              Navigator.of(ctx).pop();
              final uri = Uri.tryParse(result.releaseUrl);
              if (uri != null) {
                final launched = await launchUrl(
                  uri,
                  mode: LaunchMode.externalApplication,
                );
                if (!launched && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(AppSettings.tr('無法開啟瀏覽器，請手動前往 GitHub')),
                    ),
                  );
                }
              }
            },
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: Text(AppSettings.tr('前往 GitHub')),
          ),
        ],
      ),
    );
  }

  void _showLanguageDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final current = AppSettings.languageNotifier.value;
            return SimpleDialog(
              title: Text(AppSettings.tr('選擇介面語言')),
              children: [
                RadioGroup<String>(
                  groupValue: current,
                  onChanged: (val) async {
                    if (val != null) {
                      await AppSettings.setLanguage(val);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      setState(() {});
                    }
                  },
                  child: const Column(
                    children: [
                      RadioListTile<String>(
                        title: Text('臺灣正體'),
                        subtitle: Text('繁體中文 (Traditional Chinese)'),
                        value: 'zh_TW',
                      ),
                      RadioListTile<String>(
                        title: Text('大陸簡體'),
                        subtitle: Text('简体中文 (Simplified Chinese)'),
                        value: 'zh_CN',
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDomainDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        final current = AppSettings.domainNotifier.value;
        return SimpleDialog(
          title: Text(AppSettings.tr('選擇存取網站域名')),
          children: [
            RadioGroup<String>(
              groupValue: current,
              onChanged: (val) async {
                if (val != null) {
                  await AppSettings.setDomain(val);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  setState(() {});
                }
              },
              child: Column(
                children: [
                  RadioListTile<String>(
                    title: const Text('.cc (esjzone.cc)'),
                    subtitle: Text(AppSettings.tr('全站主域名，全球推薦')),
                    value: 'cc',
                  ),
                  RadioListTile<String>(
                    title: Text('.one (${AppSettings.tr("中國大陸專用")})'),
                    subtitle: Text(AppSettings.tr('esjzone.one 中國大陸直連線路')),
                    value: 'one',
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppSettings.tr('偏好設定')),
      ),
      body: ListView(
        children: [
          // 1. 語言與網域設定
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              AppSettings.tr('語言與網路連線'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          ValueListenableBuilder<String>(
            valueListenable: AppSettings.languageNotifier,
            builder: (context, lang, _) {
              return ListTile(
                leading: const Icon(Icons.language_rounded),
                title: Text(AppSettings.tr('介面語言')),
                subtitle: Text(
                  lang == 'zh_CN' ? '大陸簡體' : '臺灣正體',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: _showLanguageDialog,
              );
            },
          ),
          ValueListenableBuilder<String>(
            valueListenable: AppSettings.domainNotifier,
            builder: (context, domain, _) {
              return ListTile(
                leading: const Icon(Icons.dns_rounded),
                title: Text(AppSettings.tr('存取網站網域')),
                subtitle: Text(
                  domain == 'one'
                      ? '.one (${AppSettings.tr("中國大陸專用")})'
                      : '.cc (https://www.esjzone.cc)',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: _showDomainDialog,
              );
            },
          ),
          const Divider(),

          // 2. 外觀偏好設定
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              AppSettings.tr('外觀偏好設定'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: AppSettings.themeModeNotifier,
            builder: (context, currentMode, _) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    segments: [
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.system,
                        label: Text(AppSettings.tr('跟隨系統')),
                        icon: const Icon(Icons.brightness_auto),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.light,
                        label: Text(AppSettings.tr('淺色')),
                        icon: const Icon(Icons.light_mode),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.dark,
                        label: Text(AppSettings.tr('深色')),
                        icon: const Icon(Icons.dark_mode),
                      ),
                    ],
                    selected: {currentMode},
                    onSelectionChanged: (newSelection) {
                      if (newSelection.isNotEmpty) {
                        AppSettings.setThemeMode(newSelection.first);
                      }
                    },
                  ),
                ),
              );
            },
          ),
          // 底部導覽列樣式：原樣式 / 僅懸浮底部欄 / 液態玻璃
          ValueListenableBuilder<String>(
            valueListenable: AppSettings.bottomBarStyleNotifier,
            builder: (context, barStyle, _) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.space_dashboard_outlined, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          AppSettings.tr('底部導覽列樣式'),
                          style: theme.textTheme.titleSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment<String>(
                            value: AppSettings.bottomBarClassic,
                            label: Text(AppSettings.tr('原樣式')),
                            icon: const Icon(Icons.call_to_action_outlined),
                          ),
                          ButtonSegment<String>(
                            value: AppSettings.bottomBarFloating,
                            label: Text(AppSettings.tr('懸浮')),
                            icon: const Icon(Icons.crop_7_5_rounded),
                          ),
                          ButtonSegment<String>(
                            value: AppSettings.bottomBarLiquidGlass,
                            label: Text(AppSettings.tr('液態玻璃')),
                            icon: const Icon(Icons.water_drop_outlined),
                          ),
                        ],
                        selected: {barStyle},
                        onSelectionChanged: (newSelection) {
                          if (newSelection.isNotEmpty) {
                            AppSettings.setBottomBarStyle(newSelection.first);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const Divider(),

          // 3. 內容與閱讀偏好設定
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              AppSettings.tr('內容與瀏覽設定'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: AppSettings.showAdultNotifier,
            builder: (context, showAdult, _) {
              return SwitchListTile(
                title: Text(AppSettings.tr('顯示成人內容 (R18)')),
                subtitle: Text(
                  AppSettings.tr(
                    '關閉後將屏蔽所有含有 R18 標籤的小說；開啟後於首頁新增「翻譯小說（R18）」和「原創小說（R18）」分類內容。',
                  ),
                ),
                value: showAdult,
                activeThumbColor: Colors.redAccent,
                onChanged: (val) => AppSettings.setShowAdult(val),
              );
            },
          ),
          ListenableBuilder(
            listenable: Listenable.merge([
              AppSettings.hideTsNotifier,
              TsFilterService.isSyncingNotifier,
              TsFilterService.indexedCountNotifier,
            ]),
            builder: (context, _) {
              final hideTs = AppSettings.hideTsNotifier.value;
              final isSyncing = TsFilterService.isSyncingNotifier.value;
              final count = TsFilterService.indexedCountNotifier.value;
              final String subtitle;
              if (!hideTs) {
                subtitle = AppSettings.tr(
                  '開啟後將隱藏所有含有 TS 標籤的小說，關閉後正常顯示。',
                );
              } else if (isSyncing) {
                subtitle = AppSettings.tr(
                  '開啟後將隱藏所有含有 TS 標籤的小說，正在同步 TS 標籤清單...',
                );
              } else if (count > 0) {
                subtitle = AppSettings.tr(
                  '開啟後將隱藏所有含有 TS 標籤的小說（已索引 $count 本），關閉後正常顯示。',
                );
              } else {
                subtitle = AppSettings.tr(
                  '開啟後將隱藏所有含有 TS 標籤的小說，關閉後正常顯示。',
                );
              }

              return SwitchListTile(
                key: const ValueKey('settings_hide_ts_switch'),
                title: Text(AppSettings.tr('隱藏含有 TS 標籤的小說')),
                subtitle: Text(subtitle),
                value: hideTs,
                onChanged: (val) async {
                  await AppSettings.setHideTs(val);
                  if (val) {
                    TsFilterService.ensureSynced();
                  }
                },
              );
            },
          ),
          ValueListenableBuilder<bool>(
            valueListenable: AppSettings.dataSaverNotifier,
            builder: (context, dataSaver, _) {
              return SwitchListTile(
                title: Text(AppSettings.tr('低流量模式')),
                subtitle: Text(
                  AppSettings.tr(
                    '開啟後停止載入所有小說封面與插圖，改以簡潔文字圖示顯示，大幅節省行動網路流量。',
                  ),
                ),
                value: dataSaver,
                onChanged: (val) => AppSettings.setDataSaver(val),
              );
            },
          ),

          // 小說下載配額狀態
          ValueListenableBuilder<bool>(
            valueListenable: AppSettings.developerModeNotifier,
            builder: (context, isDev, _) {
              return ListTile(
                leading: Icon(
                  isDev ? Icons.all_inclusive_rounded : Icons.downloading_rounded,
                  color: isDev ? Colors.green : null,
                ),
                title: Text(
                  isDev
                      ? AppSettings.tr('小說下載上限：已解鎖無限次 (開發者模式)')
                      : '${AppSettings.tr("今日下載配額")}: $_todayDownloaded / 3 ${AppSettings.tr("本")}',
                ),
                subtitle: Text(
                  isDev
                      ? AppSettings.tr('點擊可重新鎖定每日 3 本限制')
                      : AppSettings.tr('同時最多下載 1 本小說，每日上限 3 本'),
                ),
                trailing: isDev
                    ? IconButton(
                        icon: const Icon(Icons.lock_open, color: Colors.green),
                        tooltip: AppSettings.tr('重新鎖定'),
                        onPressed: () async {
                          await AppSettings.setDeveloperMode(false);
                          setState(() {});
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(AppSettings.tr('已還原為每日 3 本下載限制'))),
                            );
                          }
                        },
                      )
                    : null,
              );
            },
          ),
          const Divider(),

          // 4. 更新與關於資訊（連續點擊 10 次彈出開發人員密碼輸入框 0721）
          ListTile(
            key: const ValueKey('settings_check_update_tile'),
            leading: const Icon(Icons.system_update_rounded),
            title: Text(AppSettings.tr('檢查更新')),
            subtitle: Text(
              _isCheckingUpdate
                  ? AppSettings.tr('正在檢查最新版本...')
                  : '${AppSettings.tr("目前版本")} ${UpdateService.currentVersion}',
            ),
            trailing: _isCheckingUpdate
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.chevron_right),
            onTap: _isCheckingUpdate ? null : _checkForUpdate,
          ),
          ListTile(
            leading: Image.asset(
              'assets/images/logo.png',
              width: 32,
              height: 32,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
                  const Icon(Icons.menu_book, size: 28),
            ),
            title: Text(AppSettings.tr('關於 ESJZone 客戶端')),
            subtitle: ValueListenableBuilder<String>(
              valueListenable: AppSettings.countryCodeNotifier,
              builder: (context, _, _) {
                return Text(
                  '版本 ${UpdateService.currentVersion}  ${AppSettings.countryEmoji}',
                );
              },
            ),
            onTap: _handleAboutTap,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
