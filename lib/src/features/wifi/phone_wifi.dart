import 'package:flutter/foundation.dart';

import '../../native_device_api.dart';

/// 手机当前连接的 WiFi（2026-11-30，同小程序 `utils/phone-wifi.js`）：「选择WiFi」页把它置顶并标「当前连接」，
/// 名称不自动填进账号密码页（产品要求）。
///
///   · WiFi 名称是系统定义的位置敏感信息：先申请定位（安卓精确 + 粗略、iOS 使用期间；系统只在没问过 / 可再问时弹窗），
///     授权了才读名称（原生 `getCurrentWifiSsid`：安卓 `WifiManager.connectionInfo`，iOS `NEHotspotNetwork.fetchCurrent`，
///     iOS 还要「Access WiFi Information」能力）；
///   · 拒绝授权、只给「大致位置」、定位开关关着、没连 WiFi、通道异常：一律返回空串，不弹「去设置」，列表照常。
abstract final class PhoneWifi {
  /// 安卓拿不到名称时系统给的占位值。
  static const List<String> _unknown = ['<unknown ssid>', '0x'];

  static Future<String> currentSsid() async {
    try {
      final status = await NativeDeviceApi.requestLocationPermission();
      if (!status.locationPermissionGranted) {
        debugPrint('[手机WiFi] 未授权定位，不读当前 WiFi');
        return '';
      }
      final ssid = normalizeSsid(await NativeDeviceApi.getCurrentWifiSsid());
      debugPrint('[手机WiFi] 当前连接 ${ssid.isEmpty ? '(无)' : ssid}');
      return ssid;
    } catch (error) {
      debugPrint('[手机WiFi] 读取失败 $error');
      return '';
    }
  }

  /// 去首尾空白与包着的双引号；系统占位值算取不到。
  static String normalizeSsid(String value) {
    var ssid = value.trim();
    if (ssid.length > 1 && ssid.startsWith('"') && ssid.endsWith('"')) {
      ssid = ssid.substring(1, ssid.length - 1);
    }
    return _unknown.contains(ssid.toLowerCase()) ? '' : ssid;
  }
}
