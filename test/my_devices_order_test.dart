import 'package:flutter_test/flutter_test.dart';

import 'package:BoltStar/src/device/frame_device_protocol.dart';
import 'package:BoltStar/src/features/devices/my_devices_order.dart';
import 'package:BoltStar/src/state.dart';

/// 「我的设备」排序（2026-12-14 产品确认，同小程序 `device/list sortDevices`）：
/// 已连接蓝牙 > 在线 WiFi（多台按添加时间）> 未连接蓝牙（按添加时间）> 离线 WiFi（按添加时间）。
/// 接口不下发添加时间，按 userProductId（[DeviceItem.id]）从小到大；取不到数字的排在组末。
DeviceItem _device(String id, {bool wifi = false}) => DeviceItem(
      id: id,
      name: id,
      kind: '',
      screenType: FrameScreenType.inch589,
      batteryLevel: 0,
      charging: false,
      connected: false,
      role: DeviceRole.owner,
      serialNumber: '',
      hardwareVersion: '',
      firmwareVersion: '',
      imageMask: 0,
      currentImageIndex: -1,
      playbackMode: FramePlaybackMode.sequence,
      carouselIntervalSeconds: 0,
      carouselEnabled: false,
      versionType: wifi ? DeviceItem.versionTypeWifi : DeviceItem.versionTypeBle,
    );

void main() {
  test('分组：已连接蓝牙 0、在线 WiFi 1、未连接蓝牙 2、不在线 WiFi 3', () {
    expect(myDevicesGroup(isWifi: false, ready: true), 0);
    expect(myDevicesGroup(isWifi: true, ready: true), 1);
    expect(myDevicesGroup(isWifi: false, ready: false), 2);
    expect(myDevicesGroup(isWifi: true, ready: false), 3);
  });

  test('四组从上到下，组内按添加时间（userProductId）先后，与接口顺序无关', () {
    final devices = [
      _device('15'),
      _device('3', wifi: true),
      _device('20', wifi: true),
      _device('local-ble'),
      _device('8'),
      _device('12', wifi: true),
      _device('5', wifi: true),
      _device('9'),
    ];
    const ready = {'9', '12', '20'};
    final ordered = sortMyDevices(devices, isReady: (device) => ready.contains(device.id));
    expect(
      ordered.map((device) => device.id).toList(),
      ['9', '12', '20', '8', '15', 'local-ble', '3', '5'],
      reason: '已连接蓝牙 → 在线 WiFi（12 < 20）→ 未连接蓝牙（8 < 15，取不到数字的在组末）→ 离线 WiFi（3 < 5）',
    );
    expect(devices.first.id, '15', reason: '不改动传入列表');
  });

  test('断开蓝牙 / WiFi 掉线后按同一规则落到对应组', () {
    final devices = [_device('9'), _device('12', wifi: true), _device('8'), _device('3', wifi: true)];
    final ordered = sortMyDevices(devices, isReady: (device) => device.id == '12');
    expect(ordered.map((device) => device.id).toList(), ['12', '8', '9', '3'],
        reason: '9 断开后排进未连接蓝牙，在 8 后面');
    final allOff = sortMyDevices(devices, isReady: (_) => false);
    expect(allOff.map((device) => device.id).toList(), ['8', '9', '3', '12'],
        reason: '没有连接 / 在线的：蓝牙版在前，WiFi 版在后');
  });

  test('添加先后相同或都取不到时保持传入顺序', () {
    final devices = [_device('b'), _device('a'), _device('c')];
    final ordered = sortMyDevices(devices, isReady: (_) => false);
    expect(ordered.map((device) => device.id).toList(), ['b', 'a', 'c']);
  });
}
