/// 设备图：与小程序 `utils/device-thumb.js` 同口径，改一端必须同步另一端。
///
/// WiFi 版先于机型判断，按后台产品的屏幕尺寸 `sizeModel` 分三档；蓝牙版按产品的 broadcastId（蓝牙广播名）区分：
///
/// | 设备 | 设备图 |
/// | --- | --- |
/// | WiFi 版，≥ 12 寸 / ≥ 9 寸 / 其余；没配尺寸用大图 | `home-device-wifi-large / medium / small-thumb.png` |
/// | EB-169（圆屏） | `home-device-circle-thumb.png` |
/// | EC-370 | `home-device-rectangle-thumb.png` |
/// | 其余（EF6-370 / EF6-589 等）与认不出的 | `icon-device.png` |
///
/// 这些图都是透明底线稿，由小程序仓库的 `tools/device-thumbs/gen_device_thumbs.py` 生成，直接复制过来用。
///
/// 首页设备卡 / 我的设备 / 设备详情 / 搜索设备 / 命名弹窗 / 投屏选设备共用这里，
/// 别在页面里再写死某一张图——漏改一处只会安静地显示成别的机型。
abstract final class DeviceThumb {
  static const String defaultAsset = 'assets/images/icon-device.png';
  static const String roundAsset = 'assets/images/home-device-circle-thumb.png';
  static const String rectangleAsset =
      'assets/images/home-device-rectangle-thumb.png';
  static const String wifiLargeAsset =
      'assets/images/home-device-wifi-large-thumb.png';
  static const String wifiMediumAsset =
      'assets/images/home-device-wifi-medium-thumb.png';
  static const String wifiSmallAsset =
      'assets/images/home-device-wifi-small-thumb.png';

  static const Map<String, String> _byBroadcastId = {
    'EB-169': roundAsset,
    'EC-370': rectangleAsset,
  };

  /// 文本里命中哪个机型的广播ID就返回那张图；大小写不敏感的包含匹配（与扫描白名单同口径）。
  static String? _ofText(String text) {
    final upper = text.toUpperCase();
    if (upper.trim().isEmpty) return null;
    for (final entry in _byBroadcastId.entries) {
      if (upper.contains(entry.key)) return entry.value;
    }
    return null;
  }

  /// 已绑定设备：WiFi 版按 [sizeModel] 取档；蓝牙版看设备列表接口下发的 `broadcastId`，取不到时后台「形状类型」
  /// `shapeType == 1`（圆形）按 EB-169 圆屏处理；其余默认图。
  /// ⚠️ 设备名是用户起的，不参与判断，否则改个名图就变了。
  static String ofRecord({
    required String broadcastId,
    int? shapeType,
    bool isWifi = false,
    String sizeModel = '',
  }) {
    if (isWifi) return ofWifi(sizeModel);
    return _ofText(broadcastId) ?? (shapeType == 1 ? roundAsset : defaultAsset);
  }

  /// WiFi 版：取 [sizeModel] 里的第一个数字（「13.3寸」→ 13.3）分档；没配或读不出数字用大图。
  static String ofWifi(String sizeModel) {
    final match = RegExp(r'\d+(?:\.\d+)?').firstMatch(sizeModel);
    final inches = match == null ? 0.0 : double.parse(match.group(0)!);
    if (inches <= 0 || inches >= 12) return wifiLargeAsset;
    return inches >= 9 ? wifiMediumAsset : wifiSmallAsset;
  }

  /// 搜索结果（蓝牙版）：按本次扫描的蓝牙广播名判断。
  static String ofScanName(String name) => _ofText(name) ?? defaultAsset;
}
