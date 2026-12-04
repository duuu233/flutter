# 我的设备：同时有 WiFi 版和蓝牙版才显示 Tab（main）

> 类型：Historical Implementation Record
> 日期：2026-12-04；环境：远程 SSH 服务器；分支：main
> 依据：用户需求，同小程序同日改动（小程序 `subpackages/device/list`）。

## 需求

我的设备页 WiFi版 / 蓝牙版 Tab 切换，只有列表里同时有蓝牙版和 WiFi 版设备时才显示，否则不显示。

## 改法

`lib/src/features/devices/presentation/my_devices_page.dart`：

- `showTabs = wifiCount > 0 && bleCount > 0`，Tab（连同上方 12 间距）只在两类都有时渲染；添加按钮、「共 N 台设备」、卡片不变。
- 显示哪一类改由 `_resolveWifiTab` 决定：两类都有时同原规则（选过的优先，没选过按 `_defaultWifiTab`）；只有一类就是那一类；都没有按选过的 / 默认规则（只决定空态）。原来首页带 WiFi版 Tab 进来但只有蓝牙版时会停在 WiFi版 空态，Tab 不显示后没有切换入口，改为直接显示蓝牙版。
- 选过的 Tab 单独记在 `_chosenWifiTab`（取代 `_tabChosen` 布尔值）：只剩一类时让位给那一类，又有两类时恢复。
- 空态只在一台设备都没有时出现，标题改用已有的 `devEmptyTitle`「暂无设备」（原「暂无WiFi版设备 / 暂无蓝牙版设备」）。

## 测试

`test/my_devices_initial_tab_test.dart`：原 `_tabChosen` 两处查询挪到 `_chosenWifiTab` / `_resolveWifiTab`（判据「选过之后 build 不按默认规则改」不变），新增 Tab 显隐与空态标题的源码核对。

## 验证

本机无 Flutter：未运行测试、未 analyze、未编译、未真机。
