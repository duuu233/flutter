import 'package:flutter_test/flutter_test.dart';

import 'package:BoltStar/src/device/frame_device_protocol.dart';
import 'package:BoltStar/src/shared/widgets/device_picker_sheet.dart';
import 'package:BoltStar/src/state.dart';

/// 选择投屏设备（官方图库详情、AI 生图共用 [showDevicePickerSheet]）已连接的排前面
/// （2026-12-09，同小程序 `picker-devices.connectedFirst`）：蓝牙已连接 / WiFi 在线的先列，
/// 两组内部保持原顺序；全部列出、不过滤。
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
  test('已连接 / 在线的排前面，组内保持原顺序，不过滤', () {
    final devices = [
      _device('W1', wifi: true),
      _device('W2', wifi: true),
      _device('B1'),
      _device('B2'),
      _device('B3'),
    ];
    const ready = {'W2', 'B3'};
    final ordered = pickerConnectedFirst(devices, isReady: (device) => ready.contains(device.id));
    expect(ordered.map((device) => device.id), ['W2', 'B3', 'W1', 'B1', 'B2']);
    expect(ordered.length, devices.length);
    expect(devices.first.id, 'W1', reason: '不改调用方传进来的列表');
  });

  test('都没连接 / 都连着时保持原顺序', () {
    final devices = [_device('A'), _device('B'), _device('C')];
    expect(pickerConnectedFirst(devices, isReady: (_) => false).map((d) => d.id), ['A', 'B', 'C']);
    expect(pickerConnectedFirst(devices, isReady: (_) => true).map((d) => d.id), ['A', 'B', 'C']);
    expect(pickerConnectedFirst(const [], isReady: (_) => true), isEmpty);
  });
}
