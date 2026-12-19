import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/chinese_converter.dart';

class AppSettings {
  static const String _keyThemeMode = 'app_theme_mode';
  static const String _keyShowAdult = 'app_show_adult';
  static const String _keyHideTs = 'app_hide_ts';
  static const String _keyDataSaver = 'app_data_saver';
  static const String _keyInitialSetupDone = 'app_initial_setup_done';
  static const String _keyLanguage = 'app_language'; // 'zh_TW' 或 'zh_CN'
  static const String _keyDomain = 'app_domain'; // 'cc' 或 'one'
  static const String _keyDeveloperMode = 'app_developer_mode'; // bool
  static const String _keyDailyDownloadCount = 'app_daily_download_count';
  static const String _keyDailyDownloadDate = 'app_daily_download_date';
  static const String _keyBottomBarStyle = 'app_bottom_bar_style';

  /// 底部導覽列樣式：原樣式
  static const String bottomBarClassic = 'classic';

  /// 底部導覽列樣式：僅懸浮底部欄
  static const String bottomBarFloating = 'floating';

  /// 底部導覽列樣式：懸浮 + 液態玻璃
  static const String bottomBarLiquidGlass = 'liquid_glass';

  static final ValueNotifier<ThemeMode> themeModeNotifier =
      ValueNotifier<ThemeMode>(ThemeMode.system);
  static final ValueNotifier<bool> showAdultNotifier =
      ValueNotifier<bool>(false);
  static final ValueNotifier<bool> hideTsNotifier =
      ValueNotifier<bool>(false);
  static final ValueNotifier<bool> dataSaverNotifier =
      ValueNotifier<bool>(false);
  static final ValueNotifier<bool> initialSetupDoneNotifier =
      ValueNotifier<bool>(false);
  static final ValueNotifier<String> languageNotifier =
      ValueNotifier<String>('zh_TW'); // 'zh_TW': 臺灣正體, 'zh_CN': 大陸簡體
  static final ValueNotifier<String> domainNotifier =
      ValueNotifier<String>('cc'); // 'cc': esjzone.cc, 'one': esjzone.one
  static final ValueNotifier<String> countryCodeNotifier =
      ValueNotifier<String>('');
  static final ValueNotifier<bool> developerModeNotifier =
      ValueNotifier<bool>(false);
  static final ValueNotifier<String> bottomBarStyleNotifier =
      ValueNotifier<String>(bottomBarClassic);

  static bool get isInitialSetupDone => initialSetupDoneNotifier.value;
  static bool get isSimplified => languageNotifier.value == 'zh_CN';

  /// 是否啟用液態玻璃樣式（與底部導覽列「液態玻璃」選項聯動）
  static bool get isLiquidGlassEnabled =>
      bottomBarStyleNotifier.value == bottomBarLiquidGlass;

  /// 當前使用的域名基礎網址
  static String get baseUrl =>
      domainNotifier.value == 'one' ? 'https://www.esjzone.one' : 'https://www.esjzone.cc';

  /// 全域字串翻譯 Helper：若語言為大陸簡體則自動翻譯為簡體
  static String tr(String text) {
    if (isSimplified) {
      return ChineseConverter.toSimplified(text);
    }
    return text;
  }

  /// 根據當前 IP 國別代碼獲取對應的國旗 Emoji
  static String get countryEmoji {
    final code = countryCodeNotifier.value.trim().toUpperCase();
    if (code.length == 2) {
      final first = code.codeUnitAt(0) - 0x41 + 0x1F1E6;
      final second = code.codeUnitAt(1) - 0x41 + 0x1F1E6;
      if (first >= 0x1F1E6 &&
          first <= 0x1F1FF &&
          second >= 0x1F1E6 &&
          second <= 0x1F1FF) {
        return String.fromCharCode(first) + String.fromCharCode(second);
      }
    }
    return '🌐';
  }

  /// 將任何 URL（無論是 .cc 還是 .one 或相對路徑）規範化為目前設定所選的網域
  static String normalizeUrl(String url) {
    if (url.trim().isEmpty) return baseUrl;
    String u = url.trim();
    if (u.startsWith('//')) {
      u = 'https:$u';
    }
    u = u
        .replaceAll('https://www.esjzone.cc', baseUrl)
        .replaceAll('http://www.esjzone.cc', baseUrl)
        .replaceAll('https://www.esjzone.one', baseUrl)
        .replaceAll('http://www.esjzone.one', baseUrl);

    if (!u.startsWith('http://') && !u.startsWith('https://')) {
      if (u.startsWith('/')) {
        u = '$baseUrl$u';
      } else {
        u = '$baseUrl/$u';
      }
    }
    return u;
  }

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();

    final themeStr = prefs.getString(_keyThemeMode) ?? 'system';
    switch (themeStr) {
      case 'light':
        themeModeNotifier.value = ThemeMode.light;
        break;
      case 'dark':
        themeModeNotifier.value = ThemeMode.dark;
        break;
      case 'system':
      default:
        themeModeNotifier.value = ThemeMode.system;
        break;
    }

    showAdultNotifier.value = prefs.getBool(_keyShowAdult) ?? false;
    hideTsNotifier.value = prefs.getBool(_keyHideTs) ?? false;
    dataSaverNotifier.value = prefs.getBool(_keyDataSaver) ?? false;
    initialSetupDoneNotifier.value = prefs.getBool(_keyInitialSetupDone) ?? false;
    languageNotifier.value = prefs.getString(_keyLanguage) ?? 'zh_TW';
    domainNotifier.value = prefs.getString(_keyDomain) ?? 'cc';
    developerModeNotifier.value = prefs.getBool(_keyDeveloperMode) ?? false;
    final barStyle = prefs.getString(_keyBottomBarStyle) ?? bottomBarClassic;
    bottomBarStyleNotifier.value = const [
      bottomBarClassic,
      bottomBarFloating,
      bottomBarLiquidGlass,
    ].contains(barStyle)
        ? barStyle
        : bottomBarClassic;
  }

  static Future<void> setBottomBarStyle(String style) async {
    bottomBarStyleNotifier.value = style;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyBottomBarStyle, style);
  }

  static void setCountryCode(String code) {
    countryCodeNotifier.value = code;
  }

  static Future<void> setInitialSetupDone(bool value) async {
    initialSetupDoneNotifier.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyInitialSetupDone, value);
  }

  static Future<void> setLanguage(String lang) async {
    languageNotifier.value = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLanguage, lang);
  }

  static Future<void> setDomain(String domain) async {
    domainNotifier.value = domain;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyDomain, domain);
  }

  static Future<void> setDeveloperMode(bool value) async {
    developerModeNotifier.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyDeveloperMode, value);
  }

  static Future<void> setThemeMode(ThemeMode mode) async {
    themeModeNotifier.value = mode;
    final prefs = await SharedPreferences.getInstance();
    String modeStr = 'system';
    if (mode == ThemeMode.light) modeStr = 'light';
    if (mode == ThemeMode.dark) modeStr = 'dark';
    await prefs.setString(_keyThemeMode, modeStr);
  }

  static Future<void> setShowAdult(bool value) async {
    showAdultNotifier.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyShowAdult, value);
  }

  static Future<void> setHideTs(bool value) async {
    hideTsNotifier.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyHideTs, value);
  }

  static Future<void> setDataSaver(bool value) async {
    dataSaverNotifier.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyDataSaver, value);
  }

  // ---------- 小說下載次數限制（每天最多 3 本，開發者密碼解鎖無限次） ----------
  static String _getTodayDateString() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static Future<int> getTodayDownloadCount() async {
    final prefs = await SharedPreferences.getInstance();
    final today = _getTodayDateString();
    final recordedDate = prefs.getString(_keyDailyDownloadDate) ?? '';
    if (recordedDate != today) {
      return 0;
    }
    return prefs.getInt(_keyDailyDownloadCount) ?? 0;
  }

  static Future<bool> canDownloadNovel() async {
    if (developerModeNotifier.value) {
      return true; // 開發者模式解鎖上限
    }
    final count = await getTodayDownloadCount();
    return count < 3;
  }

  static Future<void> recordDownloadNovel() async {
    if (developerModeNotifier.value) return;
    final prefs = await SharedPreferences.getInstance();
    final today = _getTodayDateString();
    final recordedDate = prefs.getString(_keyDailyDownloadDate) ?? '';
    int current = 0;
    if (recordedDate == today) {
      current = prefs.getInt(_keyDailyDownloadCount) ?? 0;
    }
    await prefs.setString(_keyDailyDownloadDate, today);
    await prefs.setInt(_keyDailyDownloadCount, current + 1);
  }
}
