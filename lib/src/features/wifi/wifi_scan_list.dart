import '../../device/wifi/blufi.dart';

/// 选择 WiFi 页的频段（2026-11-30，同小程序 `subpackages/device/wifi-list` 的 `band`）：按设备回的信道分。
enum WifiBand {
  /// 只在 2.4G 信道（1~14）扫到。
  g24,

  /// 只在 5G 信道（≥32）扫到：不显示（2026-12-11 起只显示 2.4G，同小程序；原「查看更多」展开去掉）。
  g5,

  /// 同名 2.4G、5G 都扫到：双频合一，算 2.4G。
  dual,

  /// 没带信道（乐鑫标准格式）或认不出：照常显示。
  unknown,
}

/// 选择 WiFi 页的一行：同名合成一行。
class WifiScanItem {
  const WifiScanItem(this.ssid, this.rssi, {this.band = WifiBand.unknown, this.current = false});

  final String ssid;
  final int rssi;
  final WifiBand band;

  /// 手机当前连接的 WiFi。
  final bool current;
}

/// 信道 → 频段：1~14 为 2.4G、≥32 为 5G，没带信道或认不出为 unknown。
WifiBand wifiBandOf(int? channel) {
  final is24 = Blufi.is24GChannel(channel);
  if (is24 == true) {
    return WifiBand.g24;
  }
  return is24 == false && channel! >= 32 ? WifiBand.g5 : WifiBand.unknown;
}

/// 设备回的列表整理成页面数据（同小程序 toWifiList）：去掉名称为空的隐藏网络，同名合成一行。
///   · 同名同频段取信号强的；2.4G、5G 都有为双频合一，信号取 2.4G 那路；[phoneSsid] 对上的标 current；
///   · 只在 5G 的（[WifiBand.g5]）不显示（2026-12-11），双频合一与分不出频段的照常显示；
///   · 排序：手机当前连接的置顶，其余信号强的在前。
List<WifiScanItem> buildWifiScanList(List<BlufiWifi> list, {String phoneSsid = ''}) {
  final groups = <String, Map<WifiBand, int>>{};
  for (final item in list) {
    final ssid = item.ssid.trim();
    if (ssid.isEmpty) {
      continue;
    }
    final group = groups.putIfAbsent(ssid, () => <WifiBand, int>{});
    final band = wifiBandOf(item.channel);
    final best = group[band];
    if (best == null || item.rssi > best) {
      group[band] = item.rssi;
    }
  }
  final items = <WifiScanItem>[];
  groups.forEach((ssid, group) {
    final has24 = group.containsKey(WifiBand.g24);
    final has5 = group.containsKey(WifiBand.g5);
    final WifiBand band;
    if (has24 && has5) {
      band = WifiBand.dual;
    } else if (has24) {
      band = WifiBand.g24;
    } else if (has5 && !group.containsKey(WifiBand.unknown)) {
      return; // 只在 5G：不显示
    } else {
      band = WifiBand.unknown;
    }
    final rssi = band == WifiBand.unknown ? group[WifiBand.unknown]! : group[WifiBand.g24]!;
    items.add(WifiScanItem(ssid, rssi, band: band, current: phoneSsid.isNotEmpty && ssid == phoneSsid));
  });
  items.sort((a, b) {
    if (a.current != b.current) {
      return a.current ? -1 : 1;
    }
    return b.rssi.compareTo(a.rssi);
  });
  return items;
}
