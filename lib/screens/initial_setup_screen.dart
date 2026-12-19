import 'package:flutter/material.dart';
import '../services/app_settings.dart';
import 'login_screen.dart';

class InitialSetupScreen extends StatefulWidget {
  const InitialSetupScreen({super.key});

  @override
  State<InitialSetupScreen> createState() => _InitialSetupScreenState();
}

class _InitialSetupScreenState extends State<InitialSetupScreen> {
  String _selectedLanguage = AppSettings.languageNotifier.value;
  String _selectedDomain = AppSettings.domainNotifier.value;

  Future<void> _handleComplete() async {
    await AppSettings.setLanguage(_selectedLanguage);
    await AppSettings.setDomain(_selectedDomain);
    await AppSettings.setInitialSetupDone(true);

    if (!mounted) return;
    // 初次使用設定完成後，進入登入介面要求用戶登入
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen(isFirstLaunch: true)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSimplified = _selectedLanguage == 'zh_CN';

    final welcomeText = isSimplified ? '欢迎使用 ESJZone' : '歡迎使用 ESJZone';
    final descText = isSimplified
        ? '后续可随时在「偏好设置」中更改。'
        : '後續可隨時在「偏好設定」中更改。';
    final langTitle = isSimplified ? '界面语言' : '介面語言';
    final domainTitle = isSimplified ? '访问域名' : '訪問網域';
    final startBtnText = isSimplified ? '开始阅读' : '開始閱讀';

    return Scaffold(
      appBar: AppBar(
        title: Text(isSimplified ? '初始设置' : '初始設定'),
        elevation: 0,
        actions: [
          // 右上角根據 main.dart 呼叫的免費 IP 定位 API 顯示對應國家/地區 Emoji
          ValueListenableBuilder<String>(
            valueListenable: AppSettings.countryCodeNotifier,
            builder: (context, code, _) {
              final emoji = AppSettings.countryEmoji;
              return Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest.withAlpha(160),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant.withAlpha(90),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          emoji,
                          style: const TextStyle(fontSize: 18),
                        ),
                        if (code.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Text(
                            code,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo 與歡迎標題
                  Center(
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            theme.colorScheme.primary,
                            theme.colorScheme.tertiary,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: theme.colorScheme.primary.withAlpha(80),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.auto_stories_rounded,
                        color: Colors.white,
                        size: 42,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    welcomeText,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    descText,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 28),

                  // 第一個選項：語言切換（大陸簡體 / 臺灣正體）
                  Text(
                    langTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: theme.colorScheme.outlineVariant),
                    ),
                    child: RadioGroup<String>(
                      groupValue: _selectedLanguage,
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedLanguage = val);
                        }
                      },
                      child: Column(
                        children: [
                          RadioListTile<String>(
                            value: 'zh_TW',
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                            ),
                            title: const Text('臺灣正體'),
                            subtitle: const Text('Traditional Chinese (正體中文)'),
                          ),
                          const Divider(height: 1),
                          RadioListTile<String>(
                            value: 'zh_CN',
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
                            ),
                            title: const Text('大陸簡體'),
                            subtitle: const Text('Simplified Chinese (简体中文)'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 第二個選項：存取網站網域（.cc / .one 中國大陸專用）
                  Text(
                    domainTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: theme.colorScheme.outlineVariant),
                    ),
                    child: RadioGroup<String>(
                      groupValue: _selectedDomain,
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedDomain = val);
                        }
                      },
                      child: Column(
                        children: [
                          RadioListTile<String>(
                            value: 'cc',
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                            ),
                            title: const Text('.cc (esjzone.cc)'),
                            subtitle: Text(
                              isSimplified
                                  ? '主站'
                                  : '主站',
                            ),
                            secondary: const Icon(Icons.public),
                          ),
                          const Divider(height: 1),
                          RadioListTile<String>(
                            value: 'one',
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
                            ),
                            title: const Text('.one (esjzone.one)'),
                            subtitle: Text(
                              isSimplified
                                  ? '中国大陆读者使用'
                                  : '中國大陸讀者使用',
                            ),
                            secondary: const Icon(Icons.speed_rounded),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // 完成初始設定按鈕
                  FilledButton(
                    onPressed: _handleComplete,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      startBtnText,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
}

