import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:BoltStar/src/device/frame_device_protocol.dart';
import 'package:BoltStar/src/state.dart';

/// 蓝牙版轮播间隔（2026-12-07 补齐小程序 2026-08-03 的口径，见小程序 `tests/carousel-interval.test.js`）：
///   · 后端设备详情 `carouselInterval` 单位是**分钟**（可能带小数 / 字符串），端上统一存秒、四舍五入、最小 1 秒；
///     原来按小时 ×3600，是漏改；
///   · 下发 0x10 时以后端配置为准（单独存在 [DeviceItem.serverCarouselSeconds]，不被连接后 0x01 读回值覆盖），
///     后端没配才用真机读回值，再没有用默认 2 小时。
DeviceItem _device({int carouselIntervalSeconds = 0, int serverCarouselSeconds = 0}) => DeviceItem(
  id: 'd1',
  name: '',
  kind: '',
  screenType: FrameScreenType.inch589,
  batteryLevel: 0,
  charging: false,
  connected: false,
  role: DeviceRole.owner,
  serialNumber: 'D0:CF:13:F0:2F:F8',
  hardwareVersion: '',
  firmwareVersion: '',
  imageMask: 0,
  currentImageIndex: -1,
  playbackMode: FramePlaybackMode.sequence,
  carouselIntervalSeconds: carouselIntervalSeconds,
  carouselEnabled: true,
  serverCarouselSeconds: serverCarouselSeconds,
);

void main() {
  test('分钟 → 秒：5 分钟 = 300 秒（旧口径按小时会算成 18000），小数 / 字符串照认，最小 1 秒', () {
    expect(PhotoFrameState.carouselSecondsFromMinutes(5), 300);
    expect(PhotoFrameState.carouselSecondsFromMinutes(120), 7200);
    expect(PhotoFrameState.carouselSecondsFromMinutes(0.5), 30);
    expect(PhotoFrameState.carouselSecondsFromMinutes('90'), 5400);
    expect(PhotoFrameState.carouselSecondsFromMinutes(' 0.5 '), 30);
    expect(PhotoFrameState.carouselSecondsFromMinutes(0.001), 1, reason: '大于 0 的极小值不落成 0');
    for (final raw in <Object?>[0, '0', null, '', 'abc', -5]) {
      expect(PhotoFrameState.carouselSecondsFromMinutes(raw), 0, reason: 'carouselInterval=$raw');
    }
  });

  test('下发间隔：后端配置优先，盖过真机读回的旧值；后端没配用读回值；都没有用默认 2 小时', () {
    expect(PhotoFrameState.carouselIntervalForWrite(_device(carouselIntervalSeconds: 7200, serverCarouselSeconds: 300)), 300);
    expect(PhotoFrameState.carouselIntervalForWrite(_device(carouselIntervalSeconds: 300)), 300);
    expect(
      PhotoFrameState.carouselIntervalForWrite(_device()),
      FrameProtocolConfig.defaultCarouselIntervalSeconds,
    );
    expect(FrameProtocolConfig.defaultCarouselIntervalSeconds, 2 * 3600);
  });

  test('源码：详情解析按分钟、详情合并只写后端值、列表刷新沿用、下发走统一取值', () {
    final source = File('lib/src/state.dart').readAsStringSync().replaceAll(RegExp(r'//[^\n]*'), '');
    expect(source, contains("final serverCarouselSeconds = carouselSecondsFromMinutes(data['carouselInterval']);"));
    expect(source, isNot(contains('carouselHours')), reason: '不再按小时换算');
    expect(source, contains("if (row.containsKey('carouselInterval')) {\n          device.serverCarouselSeconds = detail.serverCarouselSeconds;"));
    expect(source, contains('fresh.serverCarouselSeconds = old.serverCarouselSeconds;'));
    expect(source, contains('final intervalSeconds = carouselIntervalForWrite(device);'));
    final page = File('lib/src/features/devices/presentation/carousel_settings_page.dart').readAsStringSync();
    expect(page, contains('unawaited(widget.state.fetchDeviceFirmwareInfo(widget.deviceId));'), reason: '进页静默刷新后端间隔');
  });
}
