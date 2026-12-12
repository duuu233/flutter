import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:BoltStar/src/native_device_api.dart';
import 'package:BoltStar/src/shared/l10n/app_l10n.dart';
import 'package:BoltStar/src/shared/l10n/chinese_script.dart';
import 'package:BoltStar/src/state.dart' show AppLanguage;

/// 搜索 / 连接设备前的分层检查（2026-12-12，同小程序 `tests/scan-permission-layers.test.js` 的四层）。
///
/// 小程序四层：1 系统总开关 / 2 系统给「微信」的权限 / 3 微信给「这个小程序」的授权 / 4 网络不通、已授权但查不到坐标。
/// APP 不在微信里：第 2 层是系统给「BoltStar」的权限；没有第 3 层；APP 从不取位置坐标，也没有第 4 层。
/// 补上的缺口：安卓 6~11 扫蓝牙要定位开关开着，此前不判，关着时扫描静默返回空列表、只显示「未发现设备」。
void main() {
  DevicePermissionStatus status({
    bool enabled = true,
    bool permission = true,
    bool location = true,
    bool locationRequired = false,
    bool locationOn = true,
  }) => DevicePermissionStatus(
    bluetoothAvailable: true,
    bluetoothEnabled: enabled,
    bluetoothPermissionGranted: permission,
    locationPermissionGranted: location,
    cameraPermissionGranted: true,
    locationRequiredForScan: locationRequired,
    locationServiceEnabled: locationOn,
  );

  group('分层结论 scanBlock', () {
    test('都满足：可以搜', () {
      expect(status().scanBlock, isNull);
      expect(status(locationRequired: true).scanBlock, isNull);
    });

    test('第 1 层：蓝牙总开关（已授权时才这么说）', () {
      expect(status(enabled: false).scanBlock, BleScanBlock.systemBluetoothOff);
      expect(status(enabled: false, permission: false).scanBlock, BleScanBlock.appBluetoothDenied,
          reason: '没授权时系统报的蓝牙状态不可信（iOS 未授权也是不可用），按第 2 层说');
    });

    test('第 1 层：定位总开关只在安卓 6~11 判', () {
      expect(status(locationRequired: true, locationOn: false).scanBlock, BleScanBlock.systemLocationOff);
      expect(status(locationRequired: true, locationOn: false, permission: false, location: false).scanBlock,
          BleScanBlock.systemLocationOff, reason: '总开关不依赖权限，先判');
      expect(status(locationOn: false).scanBlock, isNull, reason: '安卓 12+ / iOS 扫蓝牙不需要定位开关');
    });

    test('第 2 层：系统给 BoltStar 的权限，安卓 6~11 缺的是定位就按定位说', () {
      expect(status(permission: false).scanBlock, BleScanBlock.appBluetoothDenied);
      expect(status(permission: false, location: false, locationRequired: true).scanBlock, BleScanBlock.appLocationDenied);
      expect(status(permission: false, location: false).scanBlock, BleScanBlock.appBluetoothDenied,
          reason: '安卓 12+ 不需要定位，缺的是附近设备');
    });

    test('原生没报新字段（iOS / 旧原生）：不判定位，行为同改动前', () {
      final legacy = DevicePermissionStatus.fromMap({
        'bluetoothAvailable': true,
        'bluetoothEnabled': true,
        'bluetoothPermissionGranted': true,
      });
      expect(legacy.locationRequiredForScan, isFalse);
      expect(legacy.locationServiceEnabled, isTrue);
      expect(legacy.scanBlock, isNull);
      expect(DevicePermissionStatus.fromMap(null).scanBlock, BleScanBlock.appBluetoothDenied, reason: '通道异常按没权限说，同改动前');
      final android11 = DevicePermissionStatus.fromMap({
        'bluetoothAvailable': true,
        'bluetoothEnabled': true,
        'bluetoothPermissionGranted': true,
        'locationRequiredForScan': true,
        'locationServiceEnabled': false,
      });
      expect(android11.scanBlock, BleScanBlock.systemLocationOff);
    });
  });

  group('各入口走同一套判断与提示', () {
    String code(String path) => File(path).readAsStringSync().replaceAll(RegExp(r'//[^\n]*'), '');

    test('绑定页、连接门卫、控制器、调试台', () {
      final bind = code('lib/src/features/devices/presentation/bind_device_flow.dart');
      expect(bind, contains('final block = status.scanBlock;'));
      expect(bind, contains('await showBleScanBlockGuide(context, block, status: status);'));
      expect(bind.contains('_showBluetoothGuide'), isFalse);
      final gate = code('lib/src/shared/permission_gate.dart');
      expect(gate, contains('final block = status.scanBlock;'));
      for (final block in ['systemBluetoothOff', 'systemLocationOff', 'appBluetoothDenied', 'appLocationDenied']) {
        expect(gate, contains('case BleScanBlock.$block:'), reason: '每层都有提示：$block');
      }
      expect(gate, contains('onAction: NativeDeviceApi.openLocationSettings,'), reason: '定位总开关直达系统定位设置');
      expect(code('lib/src/device/ble_controller.dart'), contains('return status.scanBlock == null;'));
      expect(code('lib/src/features/devices/presentation/ble_debug_page.dart'), contains('switch (status.scanBlock) {'), reason: '调试台也按层提示');
    });

    test('原生：安卓报定位开关与是否需要定位，并能打开定位设置；iOS 不需要定位', () {
      final android = File('android/app/src/main/kotlin/com/boltfox/boltstar/MainActivity.kt').readAsStringSync();
      expect(android, contains('"locationRequiredForScan" to (Build.VERSION.SDK_INT < Build.VERSION_CODES.S)'));
      expect(android, contains('"locationServiceEnabled" to isLocationServiceEnabled()'));
      expect(android, contains('Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS)'));
      final ios = File('ios/Runner/AppDelegate.swift').readAsStringSync();
      expect(ios, contains('case "openBluetoothSettings", "openAppSettings", "openLocationSettings":'));
    });
  });

  test('提示文案（中 / 繁 / 英）', () {
    const zh = AppL10n(AppLanguage.zh);
    const en = AppL10n(AppLanguage.en);
    expect(zh.permSystemBluetoothOffTitle, '手机蓝牙未打开');
    expect(zh.permSystemLocationOffTitle, '手机定位未打开');
    expect(zh.permAppBluetoothDeniedTitle, 'BoltStar 没有蓝牙权限');
    expect(zh.permAppLocationDeniedTitle, 'BoltStar 没有定位权限');
    expect(zh.permAppDeniedMessage(zh.permItemNearbyDevices), contains('「附近设备」'));
    expect(en.permAppDeniedMessage(en.permItemLocation), contains('"Location"'));
    expect(toTraditionalChinese(zh.permSystemBluetoothOffMessage), contains('下拉菜單裡'), reason: '「里」按词转成「裡」');
    expect(toTraditionalChinese(zh.permAppDeniedMessage(zh.permItemNearbyDevices)), contains('權限裡'));
  });
}
