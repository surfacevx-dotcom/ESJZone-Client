import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// 免費 IP 定位端點設定
class IpGeoEndpoint {
  const IpGeoEndpoint({
    required this.url,
    required this.countryKeys,
  });

  final String url;
  final List<String> countryKeys;
}

/// IP 國別定位與封鎖區域（JP / KR）檢測服務
class IpCheckService {
  IpCheckService._();

  /// 主端點直連 `free.freeipapi.com/api/v1/json`（避免舊網址 307 轉址逾時），
  /// 備援端點使用 `ipinfo.io/json`（欄位為 `country`）。
  static const List<IpGeoEndpoint> defaultEndpoints = <IpGeoEndpoint>[
    IpGeoEndpoint(
      url: 'https://free.freeipapi.com/api/v1/json',
      countryKeys: <String>['countryCode', 'country'],
    ),
    IpGeoEndpoint(
      url: 'https://ipinfo.io/json',
      countryKeys: <String>['country', 'countryCode'],
    ),
  ];

  static const Set<String> blockedCountries = <String>{'JP', 'KR'};

  static const Duration defaultTimeout = Duration(seconds: 5);

  /// 判斷國別代碼是否屬於封鎖地區（日本 JP / 南韓 KR）
  static bool isBlockedCountry(String countryCode) {
    final normalized = countryCode.trim().toUpperCase();
    return blockedCountries.contains(normalized);
  }

  /// 從 JSON 字串安全解析並正規化兩碼大寫國別代碼；異常時回傳空字串。
  static String parseCountryCode(
    String body, {
    List<String> keys = const <String>['countryCode', 'country'],
  }) {
    try {
      final decoded = json.decode(body);
      if (decoded is! Map) return '';
      for (final key in keys) {
        final raw = decoded[key];
        if (raw == null) continue;
        final normalized = raw.toString().trim().toUpperCase();
        if (normalized.isNotEmpty) {
          return normalized;
        }
      }
    } catch (e) {
      debugPrint('IP 定位 JSON 解析失敗: $e');
    }
    return '';
  }

  /// 依序嘗試多個免費 IP 定位端點，回傳大寫國別代碼；全部失敗時回傳空字串。
  static Future<String> fetchCountryCode({
    http.Client? client,
    List<IpGeoEndpoint> endpoints = defaultEndpoints,
    Duration timeout = defaultTimeout,
  }) async {
    final ownsClient = client == null;
    final activeClient = client ?? http.Client();
    try {
      for (final endpoint in endpoints) {
        try {
          final response = await activeClient
              .get(
                Uri.parse(endpoint.url),
                headers: const <String, String>{
                  'Accept': 'application/json',
                },
              )
              .timeout(timeout);

          if (response.statusCode != 200) {
            debugPrint(
              'IP 定位請求失敗 (${endpoint.url}): HTTP ${response.statusCode}',
            );
            continue;
          }

          final code = parseCountryCode(
            response.body,
            keys: endpoint.countryKeys,
          );
          if (code.isNotEmpty) {
            return code;
          }

          debugPrint('IP 定位回應缺少國別代碼欄位 (${endpoint.url})');
        } catch (e) {
          debugPrint('IP 定位請求異常 (${endpoint.url}): $e');
        }
      }
    } finally {
      if (ownsClient) {
        activeClient.close();
      }
    }
    return '';
  }
}
