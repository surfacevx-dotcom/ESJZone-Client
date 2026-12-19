import 'dart:convert';

import 'package:http/http.dart' as http;

class UpdateCheckResult {
  final bool hasUpdate;
  final String currentVersion;
  final String latestVersion;
  final String releaseUrl;
  final String releaseName;
  final String releaseNotes;

  const UpdateCheckResult({
    required this.hasUpdate,
    required this.currentVersion,
    required this.latestVersion,
    required this.releaseUrl,
    this.releaseName = '',
    this.releaseNotes = '',
  });
}

class UpdateService {
  static const String currentVersion = '1.0.0';
  static const String latestReleaseApiUrl =
      'https://api.github.com/repos/surfacevx-dotcom/ESJZone-Client/releases/latest';
  static const String fallbackReleasesUrl =
      'https://github.com/surfacevx-dotcom/ESJZone-Client/releases/latest';

  /// 去除前綴 v/V 與空白，回傳標準化版本字串
  static String normalizeVersion(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('v') || trimmed.startsWith('V')) {
      return trimmed.substring(1).trim();
    }
    return trimmed;
  }

  /// 判斷 [latest] 是否大於 [current]
  static bool isNewerVersion(String latest, String current) {
    final cleanLatest = normalizeVersion(latest);
    final cleanCurrent = normalizeVersion(current);
    if (cleanLatest.isEmpty || cleanCurrent.isEmpty) return false;

    final latestNoBuild = cleanLatest.split('+').first;
    final currentNoBuild = cleanCurrent.split('+').first;

    final latestPreSplit = latestNoBuild.split('-');
    final currentPreSplit = currentNoBuild.split('-');

    final latestParts = latestPreSplit.first
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
    final currentParts = currentPreSplit.first
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();

    final maxLen = latestParts.length > currentParts.length
        ? latestParts.length
        : currentParts.length;

    for (var i = 0; i < maxLen; i++) {
      final l = i < latestParts.length ? latestParts[i] : 0;
      final c = i < currentParts.length ? currentParts[i] : 0;
      if (l > c) return true;
      if (l < c) return false;
    }

    // 數字部分相同時：正式版 > 預發行版 (例如 1.0.0 > 1.0.0-beta)
    final latestIsPre = latestPreSplit.length > 1;
    final currentIsPre = currentPreSplit.length > 1;
    if (!latestIsPre && currentIsPre) return true;
    return false;
  }

  /// 透過 GitHub Releases API 檢查是否有新版本
  static Future<UpdateCheckResult> checkForUpdate({http.Client? client}) async {
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      final response = await httpClient
          .get(
            Uri.parse(latestReleaseApiUrl),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'ESJZone-Client/$currentVersion',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 404) {
        // 尚無發布任何 Release，視為目前已是最新版本
        return const UpdateCheckResult(
          hasUpdate: false,
          currentVersion: currentVersion,
          latestVersion: currentVersion,
          releaseUrl: fallbackReleasesUrl,
        );
      }

      if (response.statusCode != 200) {
        throw Exception('GitHub API HTTP ${response.statusCode}');
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final rawTag = (data['tag_name'] as String?) ?? '';
      final latestVersion = normalizeVersion(rawTag);
      final htmlUrl = (data['html_url'] as String?)?.trim();
      final releaseUrl =
          (htmlUrl != null && htmlUrl.isNotEmpty) ? htmlUrl : fallbackReleasesUrl;
      final releaseName = ((data['name'] as String?) ?? '').trim();
      final releaseNotes = ((data['body'] as String?) ?? '').trim();

      final hasUpdate = isNewerVersion(latestVersion, currentVersion);

      return UpdateCheckResult(
        hasUpdate: hasUpdate,
        currentVersion: currentVersion,
        latestVersion: latestVersion.isNotEmpty ? latestVersion : currentVersion,
        releaseUrl: releaseUrl,
        releaseName: releaseName,
        releaseNotes: releaseNotes,
      );
    } finally {
      if (shouldClose) {
        httpClient.close();
      }
    }
  }
}
