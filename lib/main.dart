import 'dart:io';
import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/initial_setup_screen.dart';
import 'screens/login_screen.dart';
import 'services/app_settings.dart';
import 'services/download_service.dart';
import 'services/esjzone_service.dart';
import 'services/ip_check_service.dart';
import 'services/ts_filter_service.dart';
import 'widgets/expressive_loading.dart';
import 'widgets/liquid_glass.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.init();
  await TsFilterService.init();
  await DownloadService.init();
  // 預先載入液態玻璃底部欄 Shader（不支援 Impeller 時自動略過）
  await LiquidGlassShader.load();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  bool _isCheckingResumeIp = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _recheckIpOnResume();
    }
  }

  Future<void> _recheckIpOnResume() async {
    if (_isCheckingResumeIp) return;
    _isCheckingResumeIp = true;
    try {
      final countryCode = await IpCheckService.fetchCountryCode();
      if (countryCode.isNotEmpty) {
        AppSettings.setCountryCode(countryCode);
      }
      if (IpCheckService.isBlockedCountry(countryCode)) {
        exit(0);
      }
    } finally {
      _isCheckingResumeIp = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppSettings.themeModeNotifier,
      builder: (context, mode, _) {
        return ValueListenableBuilder<String>(
          valueListenable: AppSettings.languageNotifier,
          builder: (context, lang, _) {
            return MaterialApp(
              title: 'ESJZone Client',
              debugShowCheckedModeBanner: false,
              themeMode: mode,
              theme: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                  seedColor: Colors.deepPurple,
                  brightness: Brightness.light,
                ),
                useMaterial3: true,
              ),
              darkTheme: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                  seedColor: Colors.deepPurple,
                  brightness: Brightness.dark,
                ),
                useMaterial3: true,
              ),
              home: const IPCheckWrapper(),
            );
          },
        );
      },
    );
  }
}

/// IP 檢測與初次設定檢查包裝層
class IPCheckWrapper extends StatefulWidget {
  const IPCheckWrapper({
    super.key,
    this.countryCodeFetcher,
    this.onBlocked,
    this.isLoggedInChecker,
  });

  final Future<String> Function()? countryCodeFetcher;
  final VoidCallback? onBlocked;
  final Future<bool> Function()? isLoggedInChecker;

  @override
  State<IPCheckWrapper> createState() => _IPCheckWrapperState();
}

class _IPCheckWrapperState extends State<IPCheckWrapper> {
  @override
  void initState() {
    super.initState();
    _checkIpAndNavigate();
  }

  Future<void> _checkIpAndNavigate() async {
    final countryCode = await (widget.countryCodeFetcher?.call() ??
        IpCheckService.fetchCountryCode());

    if (countryCode.isNotEmpty) {
      AppSettings.setCountryCode(countryCode);
    }

    // 若為日本 (JP) 或 南韓 (KR)，直接終止進程（閃退效果）
    if (IpCheckService.isBlockedCountry(countryCode)) {
      if (widget.onBlocked != null) {
        widget.onBlocked!();
      } else {
        exit(0);
      }
      return;
    }

    if (!mounted) return;

    // 1. 若為首次打開，進入初始載入設定頁面
    if (!AppSettings.isInitialSetupDone) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const InitialSetupScreen()),
      );
      return;
    }

    // 2. 若已完成初始設定，檢查是否已登入
    final isLoggedIn = await (widget.isLoggedInChecker?.call() ??
        EsjzoneService.isLoggedIn());

    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => isLoggedIn ? const HomeScreen() : const LoginScreen(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: ExpressiveLoadingView(message: '正在進行環境初始化...'),
    );
  }
}
