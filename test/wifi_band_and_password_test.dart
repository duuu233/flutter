import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:BoltStar/src/device/wifi/blufi.dart';
import 'package:BoltStar/src/features/wifi/phone_wifi.dart';
import 'package:BoltStar/src/features/wifi/wifi_passwords.dart';
import 'package:BoltStar/src/features/wifi/wifi_scan_list.dart';

/// 选择 WiFi 页频段、手机当前 WiFi 与记住密码（2026-11-30，同小程序 `tests/wifi-band-and-password.test.js`）。
///
///   ① 默认只列 2.4G（和没带信道、分不出频段的），5G 收起，列表末尾「查看更多」点开后接在后面（不加标识）；
///      顶部手动输入入口下灰字「建议优先连接 2.4GHz Wi-Fi」；
///   ② 双频合一：同名既在 2.4G 信道又在 5G 信道扫到 → 标「双频」，算 2.4G、信号取 2.4G 那路；
///   ③ 手机当前连接的 WiFi：进页申请定位、授权了才读名称，在列表里置顶并标「当前连接」（5G 的在 5G 部分置顶），
///      名称不自动填进账号密码页；
///   ④ 记住密码：配网成功才记，账号密码页名称对上就带出，自动带出的随名称换、手输的不动。
///
/// ⚠️ 整理与存取逻辑是真单元测试；页面与原生接线只做源码静态核对，弹窗、标签观感与真实读到的 WiFi 名称需真机回归。
void main() {
  List<String> rows(List<WifiScanItem> list) =>
      [for (final e in list) '${e.ssid}|${e.band.name}${e.current ? '|当前' : ''}'];

  group('buildWifiScanList', () {
    const scan = [
      BlufiWifi(ssid: 'Home', rssi: -40, channel: 149), // 双频合一：5G 那路更强，信号仍取 2.4G 那路
      BlufiWifi(ssid: 'Home', rssi: -58, channel: 6),
      BlufiWifi(ssid: 'Office', rssi: -45, channel: 11),
      BlufiWifi(ssid: 'Cafe_5G', rssi: -50, channel: 36),
      BlufiWifi(ssid: 'Far_5G', rssi: -80, channel: 165),
      BlufiWifi(ssid: 'Legacy', rssi: -70), // 乐鑫标准格式没带信道：分不出，照常显示
      BlufiWifi(ssid: '  ', rssi: -20, channel: 1), // 隐藏网络不列
    ];

    test('频段：非 5G 在前按信号排，5G 收在后面；双频合一信号取 2.4G 那路', () {
      final list = buildWifiScanList(scan);
      expect(rows(list), ['Office|g24', 'Home|dual', 'Legacy|unknown', 'Cafe_5G|g5', 'Far_5G|g5']);
      expect(list.firstWhere((e) => e.ssid == 'Home').rssi, -58);
      expect(list.where((e) => e.folded).length, 2, reason: '收起 2 个 5G，「查看更多」');
    });

    test('手机当前连接：置顶并标注；单独名称的 5G 只在 5G 部分置顶', () {
      expect(rows(buildWifiScanList(scan, phoneSsid: 'Legacy')).first, 'Legacy|unknown|当前');
      expect(rows(buildWifiScanList(scan, phoneSsid: 'Far_5G')),
          ['Office|g24', 'Home|dual', 'Legacy|unknown', 'Far_5G|g5|当前', 'Cafe_5G|g5']);
      expect(buildWifiScanList(scan).any((e) => e.current), isFalse, reason: '取不到手机 WiFi 时不标');
    });

    test('信道分段：1~14 为 2.4G，≥32 为 5G，没带 / 认不出为 unknown', () {
      expect([1, 14, 36, 165, null, 0, 20].map(wifiBandOf),
          [WifiBand.g24, WifiBand.g24, WifiBand.g5, WifiBand.g5, WifiBand.unknown, WifiBand.unknown, WifiBand.unknown]);
    });
  });

  group('WifiPasswords', () {
    test('按名称记最近 10 个，同名覆盖，开放网络删除', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      expect(await WifiPasswords.recall('Home'), '');
      await WifiPasswords.remember('Home', 'pw-1');
      await WifiPasswords.remember(' Office ', 'pw-2');
      expect(await WifiPasswords.recall('Home'), 'pw-1');
      expect(await WifiPasswords.recall('Office'), 'pw-2', reason: '名称去首尾空白');
      await WifiPasswords.remember('Home', 'pw-3');
      expect(await WifiPasswords.recall('Home'), 'pw-3', reason: '同名覆盖');
      final prefs = await SharedPreferences.getInstance();
      expect([for (final e in WifiPasswords.decode(prefs.getString(WifiPasswords.storageKey))) e.ssid], ['Home', 'Office'],
          reason: '最近的在前');
      await WifiPasswords.remember('Office', '');
      expect(await WifiPasswords.recall('Office'), '', reason: '密码为空（开放网络）删掉原来记的');
      for (var i = 0; i < 15; i++) {
        await WifiPasswords.remember('Net$i', 'p$i');
      }
      expect(WifiPasswords.decode(prefs.getString(WifiPasswords.storageKey)).length, WifiPasswords.maxEntries);
      expect(await WifiPasswords.recall('Net14'), 'p14');
      expect(await WifiPasswords.recall('Home'), '', reason: '超出上限挤掉最久的');
      await WifiPasswords.remember('', 'x');
      expect(WifiPasswords.decode(prefs.getString(WifiPasswords.storageKey)).length, WifiPasswords.maxEntries,
          reason: '名称为空不记');
    });

    test('存储内容不对按没记过', () {
      expect(WifiPasswords.decode(null), isEmpty);
      expect(WifiPasswords.decode('not json'), isEmpty);
      expect(WifiPasswords.decode(jsonEncode({'ssid': 'Home'})), isEmpty);
      expect(WifiPasswords.decode(jsonEncode([{'ssid': 1}, {'ssid': 'A', 'password': 'p'}])).length, 1);
    });
  });

  test('PhoneWifi.normalizeSsid：去引号与空白，系统占位值算取不到', () {
    expect(PhoneWifi.normalizeSsid('"MyWiFi"'), 'MyWiFi');
    expect(PhoneWifi.normalizeSsid('  Cafe  '), 'Cafe');
    expect(PhoneWifi.normalizeSsid('<unknown ssid>'), '');
    expect(PhoneWifi.normalizeSsid(''), '');
  });

  group('页面与原生接线（源码静态核对）', () {
    String read(String path) => File(path).readAsStringSync().replaceAll(RegExp(r'//[^\n]*'), '');
    final page = read('lib/src/features/wifi/presentation/wifi_list_page.dart');
    final config = read('lib/src/features/wifi/presentation/wifi_config_page.dart');
    final provision = read('lib/src/features/wifi/wifi_provision.dart');
    final l10n = read('lib/src/features/wifi/wifi_l10n.dart');

    test('选择WiFi页：建议文案、标签、查看更多、手机当前 WiFi', () {
      final hint = page.indexOf('l10n.wifiManualHint');
      final band = page.indexOf('l10n.wifiBandHint');
      expect(band, greaterThan(hint), reason: '频段建议紧跟手动输入入口');
      expect(band, lessThan(page.indexOf('FigmaGlassCard(')), reason: '在列表卡片之上');
      expect(page.substring(hint, band), isNot(contains('GestureDetector')), reason: '频段建议不可点');
      expect(page, contains('if (_list[i].band == WifiBand.dual)'));
      expect(page, contains('if (_list[i].current)'));
      expect(page, isNot(contains('WifiBand.g5)')), reason: '展开的 5G 不加标识');
      expect(page, contains('if (_moreCount > 0 && !_showMore)'));
      expect(page, contains('onTap: _showMoreWifi'));
      expect(page, contains('PhoneWifi.currentSsid()'));
      expect(page.substring(page.indexOf('Future<void> _scan()')), contains('_showMore = false;'),
          reason: '重新搜索收起 5G');
      expect(l10n, contains("'建议优先连接 2.4GHz Wi-Fi'"));
      expect(l10n, contains("pick('双频'"));
      expect(l10n, contains("pick('当前连接'"));
      expect(l10n, contains("pick('查看更多'"));
    });

    test('账号密码页带出记住的密码、不自动填名称；配网成功才记', () {
      expect(config, contains('WifiPasswords.recall(ssid)'));
      expect(config, contains('current.isNotEmpty && current != _autoPassword'), reason: '用户自己输入的密码不动');
      expect(config, isNot(contains('PhoneWifi')), reason: '名称不自动填');
      final success = provision.substring(provision.indexOf("onStep(3, 'done');"));
      expect(success.indexOf('WifiPasswords.remember(credentials.ssid, credentials.password)'),
          lessThan(success.indexOf('return bound.deviceId;')),
          reason: '设备上云后才记');
    });

    test('原生：定位权限与读当前 WiFi', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync()
          .replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
      expect(manifest, contains('<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>'),
          reason: '各版本都声明精确定位（不再限 maxSdkVersion=30）');
      expect(manifest, contains('android.permission.ACCESS_COARSE_LOCATION'), reason: 'Android 12+ 申请精确定位须同时申请粗略');
      expect(manifest, contains('android.permission.ACCESS_WIFI_STATE'));
      final activity = File('android/app/src/main/kotlin/com/boltfox/boltstar/MainActivity.kt').readAsStringSync();
      expect(activity, contains('"getCurrentWifiSsid" -> result.success(currentWifiSsid())'));
      expect(activity,
          contains('arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)'));
      final delegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();
      expect(delegate, contains('case "getCurrentWifiSsid":'));
      expect(delegate, contains('NEHotspotNetwork.fetchCurrent'));
      expect(File('ios/Runner/Runner.entitlements').readAsStringSync(),
          contains('<key>com.apple.developer.networking.wifi-info</key>'));
    });
  });
}
