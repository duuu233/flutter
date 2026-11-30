import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 记住 WiFi 密码（2026-11-30，同小程序 `utils/wifi-passwords.js`）。
///
/// iOS、安卓都不开放读取手机系统里保存的 WiFi 密码，所以由 App 自己记：配网成功（设备连上云端，说明密码对）后
/// 按 WiFi 名称存一份，下次在账号密码页选到 / 填到同名 WiFi 时自动带出密码。
///   · 存本机 `shared_preferences`（只在这台手机的本 App 里，不上传、不进日志）；
///   · 最多 [maxEntries] 个，最近配网成功的在前，同名覆盖；
///   · 配网成功时密码为空（开放网络）就删掉该名称原来记的密码。
abstract final class WifiPasswords {
  static const String storageKey = 'wifi_passwords';
  static const int maxEntries = 10;

  /// 该名称记住的密码；没记过 / 读失败返回空串。
  static Future<String> recall(String ssid) async {
    final name = ssid.trim();
    if (name.isEmpty) {
      return '';
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final entry in decode(prefs.getString(storageKey))) {
        if (entry.ssid == name) {
          return entry.password;
        }
      }
    } catch (error) {
      debugPrint('[WiFi密码] 读取失败 $error');
    }
    return '';
  }

  /// 配网成功后调用。名称为空不记；读写失败只记日志，不影响配网结果。
  static Future<void> remember(String ssid, String password) async {
    final name = ssid.trim();
    if (name.isEmpty) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = merge(decode(prefs.getString(storageKey)), name, password);
      await prefs.setString(
        storageKey,
        jsonEncode([for (final e in list) {'ssid': e.ssid, 'password': e.password}]),
      );
    } catch (error) {
      debugPrint('[WiFi密码] 保存失败 $error');
    }
  }

  /// 存储内容 → 记录列表；格式不对的整条 / 单项丢弃。
  @visibleForTesting
  static List<({String ssid, String password})> decode(String? raw) {
    if (raw == null || raw.isEmpty) {
      return const [];
    }
    try {
      final value = jsonDecode(raw);
      if (value is! List) {
        return const [];
      }
      return [
        for (final item in value)
          if (item is Map && item['ssid'] is String)
            (ssid: item['ssid'] as String, password: (item['password'] ?? '').toString()),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// 新的一条放最前、去掉同名旧记录、截到 [maxEntries]；密码为空只删不加。
  @visibleForTesting
  static List<({String ssid, String password})> merge(
    List<({String ssid, String password})> list,
    String ssid,
    String password,
  ) {
    final rest = list.where((e) => e.ssid != ssid);
    final merged = [if (password.isNotEmpty) (ssid: ssid, password: password), ...rest];
    return merged.length > maxEntries ? merged.sublist(0, maxEntries) : merged;
  }
}
