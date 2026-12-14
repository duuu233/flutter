# 我的设备排序：按连接 / 在线状态分四组，组内按添加时间（main）

> 类型：Historical Implementation Record
> 日期：2026-12-14；环境：远程 SSH 服务器；分支：main
> 依据：产品确认 2026-12-11「我的设备不需要区分 WiFi版 和 蓝牙版」的排序，同小程序当天改动（见其 `docs/changes/2026-12-14-我的设备排序按连接状态与添加时间.md`）。

## 产品口径

已连接的蓝牙版 > 在线的 WiFi 版（多台按添加时间排序）> 未连接的蓝牙版（多台按添加时间排序）> 离线的 WiFi 版（多台按添加时间排序）。

12-11 的排序是「蓝牙已连接 → WiFi 在线 → 最近绑定 → 接口原序」，未连接的蓝牙版和离线的 WiFi 版混在一起按接口顺序排。

## 改法

- 新增 `lib/src/features/devices/my_devices_order.dart`：`myDevicesGroup`（0 已连接蓝牙 / 1 在线 WiFi / 2 未连接蓝牙 / 3 不在线 WiFi）与 `sortMyDevices`（纯函数，可单测）。
  - WiFi 版只有 `WifiStatusStore` 为在线才算在线；离线、休眠、关机、本地模式、状态未知、还在查询都归第 4 组。
  - 添加时间：设备列表接口不下发添加时间，按 `userProductId`（`DeviceItem.id`，每绑定一次后端新建一条，主键递增）从小到大，先添加的在前；取不到数字的排在本组最后，再分不出时保持接口原顺序（`List.sort` 不稳定，按下标收尾）。
- `DevicesPage._sortedDevices` 改调 `sortMyDevices`：蓝牙版只认 `isDeviceActuallyConnected`，WiFi 版取 `WifiStatusStore`。排序在 build 里做，连接 / 断开、WiFi 状态回来都会重排；连上时排第一并播上移动效的逻辑不变。
- 撤掉「最近绑定」：删除 `lib/src/device/recently_bound_device.dart`，以及绑定成功时的 `remember`、解绑 / 退出登录 / 注销 / 会话失效时的 `clear`。刚绑完的蓝牙版是连着的，WiFi 版配网后在线，本来就在前两组。手机上旧的 `recently_bound_device_id` 偏好不再读取，不影响功能。

## 待确认

- 「按添加时间排序」按先添加的在前处理；要最新添加的在前，把 `sortMyDevices` 里添加先后的比较反过来即可。
- `userProductId` 越大越晚添加是按主键递增推断的，未经后端确认。若后端在删除后重新绑定时复用旧记录，这台会按第一次添加的时间排。

## 测试

- 新增 `test/my_devices_order_test.dart`：分组；接口顺序打乱的 8 台设备按四组与添加时间排出（含取不到数字的 id 排组末、不改动传入列表）；断开蓝牙 / WiFi 掉线后落到对应组；添加先后分不出时保持传入顺序。
- `test/my_devices_single_list_test.dart`：排序用例改为核对页面调用 `sortMyDevices`、蓝牙只认真实会话、WiFi 取 IoT 状态、不再引用 `RecentlyBoundDevice`。

## 验证

本机无 Flutter：未运行 analyze / test、未编译、未真机。只做了静态自查（括号配平、引用与导入核对、`git diff --check`）。
