import 'dart:async';

import 'package:flutter/material.dart';

import '../../routes/app_routes.dart';
import '../../shared/l10n/app_l10n.dart';
import '../../shared/widgets/app_dialog.dart';
import 'presentation/wifi_reconnect_page.dart';
import 'wifi_l10n.dart';

/// WiFi 版设备状态弹框（2026-12-04，同小程序 `utils/wifi-state-dialog.js`）：设备离线 / 已关机时，
/// 各处操作不再 toast，改弹这里的框。
///   · 离线：「设备已离线」+「我知道了 / 重新联网」，重新联网进 [WifiReconnectPage] → 搜索设备 → 原配网流程；
///   · 已关机：「设备已关机」+「我知道了」（只有一个按钮）。
///
/// 只用于设备已离线 / 已关机的场景：本文件不判断设备状态、不发请求，状态由 `wifi_status.dart`（或接口 4041 补查）
/// 判断后再调 [showWifiStateDialog]；在线时的主流程不经过这里。版式用全站统一的 [showAppConfirmDialog]，
/// 不另造样式。页面拿到的只有提示文案时，用 `wifi_status.dart` 的 `offerWifiStateDialog`。
enum WifiStateDialogKind { offline, shutdown }

/// 同一时间只弹一个（一次操作里多处判断到离线、或连点入口，都不叠框）。
bool _showing = false;

/// 弹 [kind] 对应的框，不等用户选择（调用方照常拦下当前操作）。
void showWifiStateDialog(BuildContext context, WifiStateDialogKind kind) {
  if (_showing) {
    return;
  }
  _showing = true;
  unawaited(_show(context, kind).whenComplete(() => _showing = false));
}

Future<void> _show(BuildContext context, WifiStateDialogKind kind) async {
  final l10n = AppL10n.of(context);
  switch (kind) {
    case WifiStateDialogKind.offline:
      final reconnect = await showAppConfirmDialog(
        context,
        icon: Icons.wifi_off_rounded,
        title: l10n.wifiStateOfflineTitle,
        message: l10n.wifiStateOfflineMessage,
        cancelLabel: l10n.gotIt,
        confirmLabel: l10n.wifiStateReconnect,
      );
      if (reconnect == true && context.mounted) {
        openWifiReconnectPage(context);
      }
    case WifiStateDialogKind.shutdown:
      await showAppNoticeDialog(
        context,
        icon: Icons.power_settings_new_rounded,
        title: l10n.wifiStateShutdownTitle,
        message: l10n.wifiStateShutdownMessage,
      );
  }
}

/// 进连接准备页（离线框「重新联网」）。
void openWifiReconnectPage(BuildContext context) {
  unawaited(Navigator.of(context).push<void>(AppPageRoute(builder: (_) => const WifiReconnectPage())));
}
