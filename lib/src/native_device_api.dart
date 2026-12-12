import 'package:flutter/services.dart';

/// 搜索 / 连接设备前「能不能搜」的分层结论（2026-12-12，同小程序 `utils/scan-guide.js` 的四层）。
///
/// 小程序的四层是：1 系统总开关 / 2 系统给「微信」的权限 / 3 微信给「这个小程序」的授权 /
/// 4 手机网络不通、已授权但查不到位置坐标。APP 不在微信里，第 2 层就是系统给「BoltStar」的权限；
/// 没有第 3 层；APP 从不取位置坐标（安卓 12+ 用「附近设备」权限扫，6~11 只要定位**权限**和定位开关），
/// 所以也没有第 4 层。剩下两层四种情况，各有各的提示（见 `shared/permission_gate.dart`）。
enum BleScanBlock {
  /// 第 1 层：手机蓝牙总开关没开。
  systemBluetoothOff,

  /// 第 1 层：手机定位服务总开关没开（只有安卓 6~11 扫蓝牙需要，关着时扫描静默返回空列表）。
  systemLocationOff,

  /// 第 2 层：系统没给 BoltStar 蓝牙权限（安卓 12+ 叫「附近设备」）。
  appBluetoothDenied,

  /// 第 2 层：系统没给 BoltStar 定位权限（只有安卓 6~11 扫蓝牙需要）。
  appLocationDenied,
}

class DevicePermissionStatus {
  const DevicePermissionStatus({
    required this.bluetoothAvailable,
    required this.bluetoothEnabled,
    required this.bluetoothPermissionGranted,
    required this.locationPermissionGranted,
    required this.cameraPermissionGranted,
    this.locationRequiredForScan = false,
    this.locationServiceEnabled = true,
  });

  final bool bluetoothAvailable;
  final bool bluetoothEnabled;
  final bool bluetoothPermissionGranted;
  final bool locationPermissionGranted;
  final bool cameraPermissionGranted;

  /// 本机扫蓝牙是否需要定位（安卓 6~11 为 true；安卓 12+ / iOS 为 false，原生没报时按 false）。
  final bool locationRequiredForScan;

  /// 手机定位服务总开关（原生没报或读不到时按打开处理，不因此拦住搜索）。
  final bool locationServiceEnabled;

  bool get bluetoothReady => scanBlock == null && bluetoothAvailable;

  /// 第几层不满足（null = 可以搜）。
  ///
  /// 顺序：定位总开关（不依赖权限）→ 蓝牙总开关 → 系统给 BoltStar 的权限。蓝牙总开关只在**已授权**时判：
  /// 没授权时系统报的蓝牙状态不可信（iOS 未授权时状态同样是「不可用」），说成「蓝牙没开」会让用户白跑一趟。
  BleScanBlock? get scanBlock {
    if (locationRequiredForScan && !locationServiceEnabled) {
      return BleScanBlock.systemLocationOff;
    }
    if (bluetoothPermissionGranted && !bluetoothEnabled) {
      return BleScanBlock.systemBluetoothOff;
    }
    if (!bluetoothPermissionGranted) {
      // 安卓 6~11 的蓝牙权限组里含定位：缺的是定位就按「没有定位权限」说
      return locationRequiredForScan && !locationPermissionGranted
          ? BleScanBlock.appLocationDenied
          : BleScanBlock.appBluetoothDenied;
    }
    return null;
  }

  factory DevicePermissionStatus.fromMap(Map<dynamic, dynamic>? value) {
    final map = value ?? const <dynamic, dynamic>{};
    return DevicePermissionStatus(
      bluetoothAvailable: map['bluetoothAvailable'] == true,
      bluetoothEnabled: map['bluetoothEnabled'] == true,
      bluetoothPermissionGranted: map['bluetoothPermissionGranted'] == true,
      locationPermissionGranted: map['locationPermissionGranted'] == true,
      cameraPermissionGranted: map['cameraPermissionGranted'] == true,
      locationRequiredForScan: map['locationRequiredForScan'] == true,
      locationServiceEnabled: map['locationServiceEnabled'] != false,
    );
  }
}

class GallerySelection {
  const GallerySelection({
    required this.uri,
    required this.title,
    required this.width,
    required this.height,
  });

  final String uri;
  final String title;
  final double width;
  final double height;

  factory GallerySelection.fromMap(Map<dynamic, dynamic> value) {
    return GallerySelection(
      uri: (value['uri'] ?? '').toString(),
      title: (value['title'] ?? '相册图片').toString(),
      width: _numberToDouble(value['width'], 3024),
      height: _numberToDouble(value['height'], 4032),
    );
  }

  static double _numberToDouble(Object? value, double fallback) {
    if (value is num && value > 0) {
      return value.toDouble();
    }
    return fallback;
  }
}

class NativeDeviceApi {
  NativeDeviceApi._();

  static const MethodChannel _channel = MethodChannel(
    'com.boltfox.boltstar/device_api',
  );

  static Future<DevicePermissionStatus> getStatus() async {
    final result = await _channel.invokeMapMethod<String, dynamic>('getStatus');
    return DevicePermissionStatus.fromMap(result);
  }

  /// 屏幕常亮开关（2026-10-29，WiFi 配网期间用，同小程序 `wx.setKeepScreenOn`）。best-effort：通道异常吞掉。
  static Future<void> setKeepScreenOn(bool on) async {
    try {
      await _channel.invokeMethod<void>('setKeepScreenOn', {'on': on});
    } catch (_) {
      // 未实现的平台 / 通道异常：不影响配网
    }
  }

  static Future<DevicePermissionStatus> requestBluetoothPermissions() async {
    // 通道异常（方法未实现的平台 / PlatformException）不能冒泡：
    // ensurePermission 等调用方没有兜底 try/catch，会直接崩掉连接流程。
    // 失败按「全不可用」返回，调用方走既有的「蓝牙不可用」提示分支。
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'requestBluetoothPermissions',
      );
      return DevicePermissionStatus.fromMap(result);
    } catch (_) {
      return DevicePermissionStatus.fromMap(null);
    }
  }

  static Future<DevicePermissionStatus> requestLocationPermission() async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'requestLocationPermission',
    );
    return DevicePermissionStatus.fromMap(result);
  }

  /// 手机当前连接的 WiFi 名称（2026-11-30，WiFi 配网「选择WiFi」页标「当前连接」）。
  ///
  /// 需要已授权定位（安卓精确定位、iOS 使用期间）；iOS 另需「Access WiFi Information」能力。
  /// 取不到（没授权、没连 WiFi、通道未实现）一律返回空串，不抛错。
  static Future<String> getCurrentWifiSsid() async {
    try {
      final ssid = await _channel.invokeMethod<String>('getCurrentWifiSsid');
      return (ssid ?? '').trim();
    } catch (_) {
      return '';
    }
  }

  static Future<DevicePermissionStatus> requestCameraPermission() async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'requestCameraPermission',
    );
    return DevicePermissionStatus.fromMap(result);
  }

  /// 把本地文件保存进系统相册。成功 true；失败 false（权限被拒 / 写入失败 / 通道未实现）。
  ///
  /// Android 走 MediaStore 写 `Pictures/BoltStar`（Q 起免权限，Q 以下会先申请
  /// WRITE_EXTERNAL_STORAGE 再自动补上这次保存）；iOS 走 Photos 的 **addOnly** 授权。
  /// 失败一律吞成 false 由调用方提示：这是「保存」这一步的失败，不该把整条链路炸掉。
  static Future<bool> saveImageToGallery(String path, {String? name}) async {
    if (path.isEmpty) {
      return false;
    }
    try {
      final ok = await _channel.invokeMethod<bool>('saveImageToGallery', {
        'path': path,
        if (name != null && name.isNotEmpty) 'name': name,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<GallerySelection?> openGallery() async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'openGallery',
    );
    if (result == null || result.isEmpty) {
      return null;
    }
    return GallerySelection.fromMap(result);
  }

  /// 把相册图片(content:// uri)解码并中心裁剪到设备分辨率，返回 RGBA 像素
  /// (长度 = width×height×4)。失败返回 null。解码/缩放在原生后台线程完成。
  static Future<Uint8List?> decodeImageRgba({
    required String uri,
    required int width,
    required int height,
  }) async {
    return _channel.invokeMethod<Uint8List>('decodeImageRgba', {
      'uri': uri,
      'width': width,
      'height': height,
    });
  }

  /// 屏幕是否处于亮屏可交互状态。用于在 App 进入 paused 时区分
  /// 「切出 App」（亮屏，BLE 宽限 15 分钟）与「息屏未切出」（灭屏，宽限 30 分钟）。
  /// 通道不可用（iOS/异常）时按亮屏处理——宁可用更短的宽限，不给更长的。
  static Future<bool> isScreenInteractive() async {
    try {
      final result = await _channel.invokeMethod<bool>('isScreenInteractive');
      return result ?? true;
    } catch (_) {
      return true;
    }
  }

  /// 启动 BLE 连接保活前台服务（Android）。连接建立时调用，挂常驻通知把进程
  /// 优先级提到前台服务档，防止切出后进程被 ROM 秒杀连带断开 BLE。
  /// iOS 无此机制，通道未实现时静默跳过。
  static Future<void> startConnectionKeepAliveService({
    required String title,
    required String text,
  }) async {
    try {
      await _channel.invokeMethod<void>('startConnectionService', {
        'title': title,
        'text': text,
      });
    } catch (_) {}
  }

  /// 停止 BLE 连接保活前台服务：连接断开（含租约到期主动断开）时调用，
  /// 让进程回到可回收状态。
  static Future<void> stopConnectionKeepAliveService() async {
    try {
      await _channel.invokeMethod<void>('stopConnectionService');
    } catch (_) {}
  }

  /// 打开系统蓝牙设置。绑定引导页的点按入口，通道异常时静默跳过（不崩）。
  static Future<void> openBluetoothSettings() async {
    try {
      await _channel.invokeMethod<void>('openBluetoothSettings');
    } catch (_) {}
  }

  /// 打开本 App 的系统设置页。同上，通道异常时静默跳过。
  static Future<void> openAppSettings() async {
    try {
      await _channel.invokeMethod<void>('openAppSettings');
    } catch (_) {}
  }

  /// 打开手机定位服务总开关所在的系统页（2026-12-12，只有安卓 6~11 会用到）。通道异常时静默跳过。
  static Future<void> openLocationSettings() async {
    try {
      await _channel.invokeMethod<void>('openLocationSettings');
    } catch (_) {}
  }

  // ── 崩溃日志（原生 CrashLogger）─────────────────────────────
  // 定位「应用因自身原因导致崩溃」这类进程级崩溃：JVM 未捕获异常由原生落盘，
  // Dart 未捕获异常经 [logDartError] 写入同一文件；下次启动读取展示。

  /// 读取上次崩溃日志；无记录/通道不可用返回 null。
  static Future<String?> getLastCrashLog() async {
    try {
      return await _channel.invokeMethod<String>('getLastCrashLog');
    } catch (_) {
      return null;
    }
  }

  /// 清除崩溃日志（展示后调用，避免每次启动重复弹）。
  static Future<void> clearCrashLog() async {
    try {
      await _channel.invokeMethod<void>('clearCrashLog');
    } catch (_) {}
  }

  /// Dart 侧未捕获异常写入崩溃日志文件（main.dart 的全局错误钩子调用）。
  /// 本方法自身绝不能抛错——它就跑在错误处理路径上。
  static Future<void> logDartError({
    required String kind,
    required String error,
    required String stack,
  }) async {
    try {
      await _channel.invokeMethod<void>('logDartError', {
        'kind': kind,
        'error': error,
        'stack': stack,
      });
    } catch (_) {}
  }

  // ── PayPal 支付回跳（安卓，2026-08-31）──────────────────────────
  //
  // PayPal 302 → 我们的 **https 中转页** → 中转页用 JS 跳
  // `boltstar://pay/paypal/return|cancel` → 原生 PayPalRedirectActivity 记一次性标记
  // 并把 App 提回前台。（中间为什么要垫一个 https 页，见那边的类注释。）
  //
  // 下面三个方法的异常一律吞掉：**iOS 没有这条通道**（也不走 PayPal），
  // 而这些只是把提示说准/少等几秒的旁路信号，拿不到就退回余额轮询判定，
  // 不该把确认流程炸掉。

  /// 读走并清掉「用户在 PayPal 点了取消」这一次信号；没有信号返回 false。
  ///
  /// **consume 语义**：一次取消只该被判定一次，读到就清。确认购买页在每次
  /// `resumed` 时问一句，读到 true 直接说「已取消支付」，不再走那条等「付成功」
  /// 的 9.4s 余额轮询。
  static Future<bool> consumePayPalCancel() async {
    try {
      final canceled = await _channel.invokeMethod<bool>('consumePayPalCancel');
      return canceled ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 读走并清掉「授权成功回跳」，返回 PayPal 带回来的 `{token, PayerID}`；
  /// 没有这一跳返回 null。
  ///
  /// ⚠️ **两个键名照抄 PayPal**（`token` 小写、`PayerID` 大写 P 大写 ID）：
  /// 调用方要把它们**原样**转发给 `GET /Client/Pay/getPayPalNotify`，后端拿去 capture。
  /// 端上全程不加工、不改名。
  ///
  /// ⚠️ 返回非 null 但两个值为空串是**可能**的（中转页丢了 query）：那时「回跳发生过」
  /// 这条信息仍然有用（说明用户是授权完回来的，不是自己切回来的），调用方据此
  /// 退回查单/轮询兜底即可，别把它当成没回跳。
  static Future<Map<String, String>?> consumePayPalReturn() async {
    try {
      final data = await _channel.invokeMapMethod<String, String>(
        'consumePayPalReturn',
      );
      return data;
    } catch (_) {
      return null;
    }
  }

  /// 系统分享面板发一段纯文本（2026-11-12，设备共享邀请「更多应用」：WhatsApp / LINE / Messenger / 邮件等）。
  /// Android 走 ACTION_SEND 选择器，iOS 走 UIActivityViewController；面板拉起返回 true（用户是否发出不回传），
  /// 拉不起 / 通道异常返回 false。
  static Future<bool> shareText({required String text, String? subject, String? chooserTitle}) async {
    try {
      return await _channel.invokeMethod<bool>('shareText', {
            'text': text,
            if (subject != null) 'subject': subject,
            if (chooserTitle != null) 'title': chooserTitle,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// 读走并清掉最近一次设备共享邀请链接（2026-11-12，boltstar://share/accept?… 的 query，原生侧已解码）；没有返回 null。
  /// Android 由 ShareLinkActivity、iOS 由 SceneDelegate 记下；读走即清，同一条链接只处理一次。
  static Future<Map<String, String>?> consumeShareLink() async {
    try {
      return await _channel.invokeMapMethod<String, String>('consumeShareLink');
    } catch (_) {
      return null;
    }
  }

  /// 清空可能残留的回跳标记。**每次发起新支付前调**：App 进程被系统回收时，
  /// 回跳会把标记置在一个没人来读的新进程里，不清掉的话下一单刚跳出去就会被旧标记误判。
  static Future<void> clearPayPalRedirect() async {
    try {
      await _channel.invokeMethod<void>('clearPayPalRedirect');
    } catch (_) {}
  }
}
