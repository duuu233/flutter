import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';

import '../native_device_api.dart';
import 'l10n/app_l10n.dart';
import 'widgets/app_dialog.dart';

/// 蓝牙运行时权限门卫：在设备操作**之前**先完成系统授权并确认蓝牙已开启。
///
/// 产品要求（2026-07 反馈）：
/// 1. 授权框要先于「设备操作」（扫描/连接的 loading、雷达动画）单独出现，二者不同屏。
/// 2. 用户拒绝时弹「去设置」引导框；在系统设置里手动关闭后再次使用，
///    这里会重新弹系统授权框（每次都按当前真实状态请求，同拍照的行为）。
///
/// 相册不经过本门卫：Android 使用系统 Photo Picker，只读取用户主动选中的图片。
class PermissionGate {
  PermissionGate._();

  /// 搜索 / 连接设备前的分层检查（2026-12-12，同小程序四层，APP 只有前两层，见 [BleScanBlock]）：
  /// 1 系统总开关（蓝牙；安卓 6~11 还有定位）/ 2 系统给 BoltStar 的权限（蓝牙或「附近设备」；安卓 6~11 还有定位）。
  ///
  /// 供「连接 / 投屏自动连接」等设备操作在弹 loading **之前**调用：
  /// 授权框先单独出现，全就绪才开始设备操作；不满足则按层弹引导框并返回 false。
  /// 绑定流程页走同一套判断与提示（[showBleScanBlockGuide]），只是页面状态自己管。
  static Future<bool> ensureBleReady(BuildContext context) async {
    // requestBluetoothPermissions 内部已兜异常（通道缺失返回全 false）。
    final status = await NativeDeviceApi.requestBluetoothPermissions();
    if (!context.mounted) {
      return false;
    }
    final block = status.scanBlock;
    if (block == null) {
      return true;
    }
    await showBleScanBlockGuide(context, block, status: status);
    return false;
  }
}

/// 按层提示（2026-12-12）：每层说清楚是哪个开关 / 哪项权限，并给直达入口——
/// 第 1 层「去打开」系统蓝牙 / 定位设置页（iOS 没有直达系统蓝牙开关的入口，只说明，不给按钮）；
/// 第 2 层「去设置」本 App 的系统权限页。
Future<void> showBleScanBlockGuide(
  BuildContext context,
  BleScanBlock block, {
  DevicePermissionStatus? status,
}) async {
  final l10n = AppL10n.of(context);
  final android = defaultTargetPlatform == TargetPlatform.android;
  switch (block) {
    case BleScanBlock.systemBluetoothOff:
      if (!android) {
        await showAppNoticeDialog(
          context,
          title: l10n.permSystemBluetoothOffTitle,
          message: l10n.permSystemBluetoothOffMessage,
          icon: Icons.bluetooth_disabled_rounded,
        );
        return;
      }
      await showPermissionGuideDialog(
        context,
        title: l10n.permSystemBluetoothOffTitle,
        message: l10n.permSystemBluetoothOffMessage,
        actionLabel: l10n.permGoTurnOn,
        onAction: NativeDeviceApi.openBluetoothSettings,
        icon: Icons.bluetooth_disabled_rounded,
      );
    case BleScanBlock.systemLocationOff:
      await showPermissionGuideDialog(
        context,
        title: l10n.permSystemLocationOffTitle,
        message: l10n.permSystemLocationOffMessage,
        actionLabel: l10n.permGoTurnOn,
        onAction: NativeDeviceApi.openLocationSettings,
        icon: Icons.location_off_outlined,
      );
    case BleScanBlock.appBluetoothDenied:
      // 安卓 12+ 的蓝牙扫描权限叫「附近设备」；安卓 6~11（需要定位的那批）与 iOS 叫「蓝牙」
      final nearby = android && !(status?.locationRequiredForScan ?? false);
      await showPermissionGuideDialog(
        context,
        title: l10n.permAppBluetoothDeniedTitle,
        message: l10n.permAppDeniedMessage(nearby ? l10n.permItemNearbyDevices : l10n.permItemBluetooth),
        actionLabel: l10n.bindGoSettings,
        onAction: NativeDeviceApi.openAppSettings,
      );
    case BleScanBlock.appLocationDenied:
      await showPermissionGuideDialog(
        context,
        title: l10n.permAppLocationDeniedTitle,
        message: l10n.permAppDeniedMessage(l10n.permItemLocation),
        actionLabel: l10n.bindGoSettings,
        onAction: NativeDeviceApi.openAppSettings,
      );
  }
}

/// 权限被拒 / 开关未开的引导弹窗：「取消 / 去设置（或去打开）」。
Future<void> showPermissionGuideDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String actionLabel,
  required Future<void> Function() onAction,
  IconData icon = Icons.lock_outline_rounded,
}) async {
  final go = await showAppConfirmDialog(
    context,
    title: title,
    message: message,
    icon: icon,
    confirmLabel: actionLabel,
  );
  if (go != true) {
    return;
  }
  try {
    await onAction();
  } catch (_) {
    // 打开系统设置失败不阻断（如 iOS 通道未实现），用户可手动去设置。
  }
}
