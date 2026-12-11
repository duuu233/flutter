import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 「我的设备」一个列表、在线的在上（2026-12-11，同小程序 `device/list`）：
/// 产品要求「不需要区分 WiFi版 和 蓝牙版，在线设备在上面」，2026-11-06 起的 WiFi版 / 蓝牙版 Tab 整个去掉——
/// 所有设备一个列表，排序：蓝牙版正连着的那台第一（单连接，2026-11-02 起连上即排第一）→ 在线的 WiFi 版 →
/// 最近绑定 → 接口原序。首页点设备卡改为直接进这台的设备详情（原 2026-11-12 起带 Tab 进列表），
/// 六宫格「我的设备」、我的页入口照旧进列表、不带参数。
///
/// 本文件由 `my_devices_initial_tab_test.dart` 改名而来：原「首页带 Tab / 选过的 Tab / 两类都有才显示 Tab」各条
/// 随 Tab 一起撤掉，判据挪到「一个列表 + 在线在上 + 设备卡进详情」上。
///
/// ⚠️ 只做源码静态核对（读源码、剥注释），实际排序、跳转需真机回归。
void main() {
  String read(String path) => File(path).readAsStringSync().replaceAll(RegExp(r'//[^\n]*'), '');
  final home = read('lib/src/features/home/presentation/home_page.dart');
  final mainView = read('lib/src/features/home/presentation/home_main_view.dart');
  final widgets = read('lib/src/features/home/presentation/home_widgets.dart');
  final routes = read('lib/src/routes/app_routes.dart');
  final devices = read('lib/src/features/devices/presentation/devices_page.dart');
  final page = read('lib/src/features/devices/presentation/my_devices_page.dart');
  final mine = read('lib/src/features/mine/presentation/mine_page.dart');

  test('首页：设备卡直接进设备详情，六宫格入口仍进列表', () {
    expect(home, contains('onOpenDevices: _openDeviceList,'));
    expect(home, contains('onOpenDeviceCard: _openDeviceDetail,'));
    final detail = home.substring(home.indexOf('Future<void> _openDeviceDetail(DeviceItem device) async {'));
    expect(detail, contains('widget.state.selectDevice(device.id);'));
    expect(detail, contains('pushNamed<void>(AppRoutes.figmaDeviceDetails, arguments: device.id)'));
    expect(home, contains('pushNamed<void>(AppRoutes.figmaMyDevices);'), reason: '六宫格「我的设备」不带参数');
    expect(home.contains('MyDevicesTab'), isFalse);
    expect(mainView, contains('onOpenDevice: onOpenDeviceCard,'));
    expect(mainView, contains('onTap: onOpenDevices,'), reason: '六宫格「我的设备」仍走无参入口');
    expect(widgets, contains('onOpenDevices: () => widget.onOpenDevice('));
    // 详情路由按设备类型分流：WiFi 版进 WiFi 详情
    expect(routes, contains('if (state.deviceById(detailDeviceId).isWifi) {'));
  });

  test('路由与列表页：不再有 Tab', () {
    expect(routes, contains('builder = (_) => DevicesPage(state: state);'));
    expect(routes.contains('MyDevicesTab'), isFalse);
    expect(devices.contains('initialTab'), isFalse);
    expect(page.contains('MyDevicesTab') || page.contains('_DeviceTypeTabs') || page.contains('_wifiTab'), isFalse);
    expect(mine, contains('pushNamed<void>(AppRoutes.figmaMyDevices);'), reason: '我的页入口不带参数');
  });

  test('一个列表：两类卡片按上层顺序渲染，空态只在一台都没有时出现', () {
    final cards = page.substring(page.indexOf('List<Widget> _deviceCards(BuildContext context) {'), page.indexOf('void _toggleConnection('));
    expect(cards, contains('for (final device in _devices) {'));
    expect(cards, contains('if (device.wifi) {'));
    expect(cards, contains('_WifiDeviceCard('));
    expect(cards, contains('_DeviceCard('));
    expect(cards, contains('if (_devices.isEmpty) {'));
    expect(cards, contains('title: l10n.devEmptyTitle,'), reason: '空态标题「暂无设备」');
    expect(cards, contains('l10n.devTotalDevices(_devices.length)'), reason: '设备数是全部设备');
  });

  test('排序：蓝牙已连接 → WiFi 在线 → 最近绑定 → 接口原序', () {
    final sort = devices.substring(devices.indexOf('List<DeviceItem> _sortedDevices() {'), devices.indexOf('void _notePromotion('));
    expect(sort, contains('return WifiStatusStore.instance.of(device.id).online ? 1 : 0;'));
    expect(sort, contains('return widget.state.isDeviceActuallyConnected(device.id) ? 2 : 0;'));
    expect(sort.indexOf('onlineRank(a.\$2)') < sort.indexOf('recentId.isNotEmpty && a.\$2.id == recentId'), isTrue,
        reason: '在线优先于最近绑定');
    expect(sort, contains('return a.\$1 - b.\$1;'), reason: '其余保持接口原顺序');
    expect(devices, contains('Listenable.merge([state, WifiStatusStore.instance, WifiSlideshowStore.instance])'),
        reason: 'WiFi 状态回来会重建、重新排序');
  });
}
