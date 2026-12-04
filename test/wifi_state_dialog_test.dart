import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:BoltStar/src/features/wifi/wifi_l10n.dart';
import 'package:BoltStar/src/features/wifi/wifi_state_dialog.dart';
import 'package:BoltStar/src/features/wifi/wifi_status.dart';
import 'package:BoltStar/src/shared/l10n/app_l10n.dart';
import 'package:BoltStar/src/state.dart' show AppLanguage;

/// WiFi 版设备离线 / 已关机弹框与重新联网（2026-12-04，同小程序 `tests/wifi-state-dialog.test.js`）：
///   · 只有离线 / 已关机有弹框，休眠 / 本地模式 / 查不到照旧 toast；
///   · 离线「我知道了 / 重新联网」，重新联网进连接准备页；已关机只有「我知道了」；同一时间只弹一个；
///   · 页面里原来 toast 离线 / 关机提示的地方都先交给弹框；只涉及 WiFi 版，蓝牙版不动。
void main() {
  String read(String path) => File(path).readAsStringSync();
  const zh = AppL10n(AppLanguage.zh);

  test('有弹框的状态：只有离线 / 已关机', () {
    expect(wifiStateDialogKindOf(WifiOnlineStatus.offline), WifiStateDialogKind.offline);
    expect(wifiStateDialogKindOf(WifiOnlineStatus.shutdown), WifiStateDialogKind.shutdown);
    for (final status in [
      WifiOnlineStatus.online,
      WifiOnlineStatus.sleeping,
      WifiOnlineStatus.local,
      WifiOnlineStatus.unknown,
      WifiOnlineStatus.loading,
    ]) {
      expect(wifiStateDialogKindOf(status), isNull, reason: '$status 照旧 toast');
    }
  });

  test('文案与小程序逐字一致；繁中不残留简体', () {
    expect(zh.wifiStateOfflineTitle, '设备已离线');
    expect(zh.wifiStateOfflineMessage, '当前设备已离线，请检查网络。如果设备网络环境已更换，请重新为设备配网。');
    expect(zh.wifiStateReconnect, '重新联网');
    expect(zh.wifiStateShutdownTitle, '设备已关机');
    expect(zh.wifiStateShutdownMessage, '设备已关机，请长按button3秒，开机后可继续操作。');
    expect(zh.wifiReconnectTitle, '连接准备');
    expect(zh.wifiReconnectStep2Parts.join(), '指示灯蓝色缓慢闪烁，屏幕刷新为配网指引图');
    const hant = AppL10n(AppLanguage.zhHant);
    expect(hant.wifiReconnectStep2Parts[1], '藍色緩慢閃爍', reason: '烁 → 爍 已补进字表');
    expect(hant.wifiReconnectSubheading, '按照以下步驟操作設備', reason: '骤 → 驟 已补进字表');
    for (final language in AppLanguage.values) {
      final l10n = AppL10n(language);
      expect(l10n.wifiReconnectStep2Parts.length, 5);
      expect(l10n.wifiReconnectHelpItems.length, 3);
    }
  });

  testWidgets('离线框：我知道了 / 重新联网，重新联网进连接准备页；连点只弹一个', (tester) async {
    late BuildContext host;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            host = context;
            return const Scaffold(body: SizedBox.expand());
          },
        ),
      ),
    );
    showWifiStateDialog(host, WifiStateDialogKind.offline);
    showWifiStateDialog(host, WifiStateDialogKind.offline);
    await tester.pumpAndSettle();
    expect(find.text('设备已离线'), findsOneWidget, reason: '同一时间只弹一个');
    expect(find.text('当前设备已离线，请检查网络。如果设备网络环境已更换，请重新为设备配网。'), findsOneWidget);
    expect(find.text('我知道了'), findsOneWidget);
    await tester.tap(find.text('重新联网'));
    await tester.pumpAndSettle();
    expect(find.text('设备已离线'), findsNothing);
    expect(find.text('连接准备'), findsOneWidget);
    expect(find.text('让设备进入联网模式'), findsOneWidget);
    for (final label in ['LED', 'BUTTON', 'RESET']) {
      expect(find.text(label), findsOneWidget, reason: '示意图只标三处');
    }
    expect(find.text('下一步'), findsOneWidget);
  });

  testWidgets('关机框：只有「我知道了」，点了只关框', (tester) async {
    late BuildContext host;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            host = context;
            return const Scaffold(body: SizedBox.expand());
          },
        ),
      ),
    );
    showWifiStateDialog(host, WifiStateDialogKind.shutdown);
    await tester.pumpAndSettle();
    expect(find.text('设备已关机'), findsOneWidget);
    expect(find.text('设备已关机，请长按button3秒，开机后可继续操作。'), findsOneWidget);
    expect(find.text('重新联网'), findsNothing, reason: '已关机没有重新联网');
    await tester.tap(find.text('我知道了'));
    await tester.pumpAndSettle();
    expect(find.text('设备已关机'), findsNothing);
    expect(find.text('连接准备'), findsNothing, reason: '我知道了不跳转');
  });

  test('判断与提示：离线 / 关机交给弹框，在线分支不变', () {
    final status = read('lib/src/features/wifi/wifi_status.dart');
    final notify = status.substring(status.indexOf('void notifyWifiBlocked('), status.indexOf('bool offerWifiStateDialog('));
    expect(notify.contains('showWifiStateDialog(context, kind);'), isTrue);
    expect(notify.contains('AppToast.warn(context, text);'), isTrue, reason: '休眠 / 本地模式 / 查不到照旧 toast');
    final offer = status.substring(status.indexOf('bool offerWifiStateDialog('), status.indexOf('/// 一台 WiFi 版设备的云端状态'));
    expect(offer.contains('tip == l10n.wifiOfflineTip') && offer.contains('tip == l10n.wifiShutdownTip'), isTrue,
        reason: '只认离线 / 关机两种提示');
    expect(
      status.contains('WifiOnlineStatus.sleeping || WifiOnlineStatus.shutdown || WifiOnlineStatus.offline => wifiBlockedTip(l10n, state),'),
      isTrue,
      reason: '投屏严格口径：明确离线给离线提示（交给弹框），本地模式 / 查不到仍「设备不在线」',
    );
    final dialog = read('lib/src/features/wifi/wifi_state_dialog.dart');
    expect(dialog.contains("import 'wifi_status.dart'"), isFalse, reason: '弹框不依赖状态判断');
    expect(dialog.contains('showAppConfirmDialog(') && dialog.contains('showAppNoticeDialog('), isTrue, reason: '用全站统一弹框');
  });

  test('接入点：原来 toast 离线 / 关机提示的地方都先交给弹框', () {
    for (final path in [
      'lib/src/features/cast/presentation/cast_preview_page.dart',
      'lib/src/features/gallery/presentation/gallery_page.dart',
      'lib/src/features/wifi/presentation/wifi_slideshow_page.dart',
      'lib/src/features/wifi/presentation/wifi_sleep_page.dart',
      'lib/src/features/wifi/presentation/wifi_cast_result_page.dart',
    ]) {
      expect(read(path).contains('offerWifiStateDialog(context, '), isTrue, reason: path);
    }
    for (final path in [
      'lib/src/features/wifi/presentation/wifi_tf_page.dart',
      'lib/src/features/wifi/presentation/wifi_ota_page.dart',
    ]) {
      expect(read(path).contains('notifyWifiBlocked(context, '), isTrue, reason: path);
    }
    expect(read('lib/src/features/wifi/presentation/wifi_slideshow_page.dart').split('offerWifiStateDialog(context, ').length - 1, 3,
        reason: '轮播：保存前判断、保存失败、暂停失败');
    final preview = read('lib/src/features/cast/presentation/cast_preview_page.dart');
    final wifiBranch = preview.substring(preview.indexOf('if (widget.device.isWifi) {\n      final blocked = await wifiProjectBlockedTip('));
    expect(wifiBranch.indexOf('offerWifiStateDialog(context, blocked)') < wifiBranch.indexOf('AppLoadingDialog.show('), isTrue,
        reason: '预览页只在 WiFi 版分支里改，蓝牙版不动');
    final reconnect = read('lib/src/features/wifi/presentation/wifi_reconnect_page.dart');
    expect(reconnect.contains('pushNamed<void>(AppRoutes.figmaBindDeviceSearching)'), isTrue, reason: '下一步进搜索设备页，走原配网流程');
  });
}
