import '../../state.dart';

// 「我的设备」排序（2026-12-14 产品确认，同小程序 `subpackages/device/list` 的 `sortDevices`）。

/// 排序分组，从上到下：0 已连接的蓝牙版（单连接，最多一台）→ 1 在线的 WiFi 版 →
/// 2 未连接的蓝牙版 → 3 不在线的 WiFi 版（离线、休眠、关机、本地模式、状态未知或还在查询都算）。
int myDevicesGroup({required bool isWifi, required bool ready}) {
  if (isWifi) {
    return ready ? 1 : 3;
  }
  return ready ? 0 : 2;
}

/// 按 [myDevicesGroup] 分组排序，返回新列表，不改动 [devices]。
///
/// [isReady]：蓝牙版是否真实连接中、WiFi 版是否在线。
///
/// 每组内按添加时间先后，先添加的在前。设备列表接口不下发添加时间，按 `userProductId`
/// （即 [DeviceItem.id]；每绑定一次后端新建一条，主键递增）从小到大；取不到数字的排在本组最后，
/// 再分不出时保持传入顺序（接口原顺序）。2026-12-11 的「最近绑定的在前」已撤掉。
List<DeviceItem> sortMyDevices(
  List<DeviceItem> devices, {
  required bool Function(DeviceItem device) isReady,
}) {
  final entries = <({DeviceItem device, int group, int? added, int index})>[
    for (var i = 0; i < devices.length; i++)
      (
        device: devices[i],
        group: myDevicesGroup(isWifi: devices[i].isWifi, ready: isReady(devices[i])),
        added: _addedOrder(devices[i].id),
        index: i,
      ),
  ];
  // List.sort 不保证稳定，最后按传入下标收尾。
  entries.sort((a, b) {
    if (a.group != b.group) {
      return a.group - b.group;
    }
    final aAdded = a.added;
    final bAdded = b.added;
    if (aAdded != bAdded) {
      if (aAdded == null) {
        return 1;
      }
      if (bAdded == null) {
        return -1;
      }
      return aAdded.compareTo(bAdded);
    }
    return a.index - b.index;
  });
  return [for (final entry in entries) entry.device];
}

int? _addedOrder(String id) {
  final value = int.tryParse(id.trim());
  return value != null && value > 0 ? value : null;
}
