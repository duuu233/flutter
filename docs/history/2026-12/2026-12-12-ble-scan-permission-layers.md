# 搜索 / 连接设备前分层检查与提示（main）

> 类型：Historical Implementation Record
> 日期：2026-12-12；环境：远程 SSH 服务器；分支：main
> 依据：产品要求「提示与可不可以分 4 层」，同小程序当天改动（见其 `docs/changes/2026-12-12-搜索设备前四层检查与提示.md`），「假如是 APP 有的功能」。

## 背景

小程序现场问题：用户权限都给了，仍提示「没有权限」。复现只在两种情况出现——手机定位总开关没开；定位给了但网络不通（安卓 `wx.getLocation` 直接报错，苹果给旧坐标）。小程序因此改成四层：

1. 系统总开关；2. 系统给「微信」的权限；3. 微信给「这个小程序」的授权；4. 手机网络不通，已授权但无法查询到位置坐标（不拦）。

## APP 对应哪几层

- 第 1 层：有。手机蓝牙总开关（原来就判）；**定位服务总开关原来没判**——安卓 6~11 扫蓝牙要定位开着，关着时扫描静默返回空列表，用户只看到「未发现设备」。
- 第 2 层：有，换成系统给「BoltStar」的权限：蓝牙（安卓 12+ 叫「附近设备」）；安卓 6~11 还要定位权限。原来两样混成一句「需要『蓝牙』与『附近设备』权限（部分系统显示为『位置信息』）」。
- 第 3 层：没有（APP 不在微信里）。
- 第 4 层：没有。APP 从不取位置坐标（安卓 12+ 用 `BLUETOOTH_SCAN`(neverForLocation)，6~11 只要定位权限和定位开关），网络通不通不影响搜索。

## 改法

- 安卓原生 `MainActivity.kt`：`buildStatus` 增加 `locationRequiredForScan`（SDK < 31）与 `locationServiceEnabled`（`LocationManager.isLocationEnabled`，P 以下看 GPS / 网络定位提供者，读不到按打开）；新增 `openLocationSettings`（`ACTION_LOCATION_SOURCE_SETTINGS`）。
- iOS `AppDelegate.swift`：`openLocationSettings` 归到打开本 App 设置页（iOS 扫蓝牙不需要定位，正常不会调到）。
- `native_device_api.dart`：`DevicePermissionStatus` 加两个字段（原生没报时按「不需要定位 / 开关开着」，iOS 与旧原生行为不变）与 `BleScanBlock` 分层结论 `scanBlock`：定位总开关（不依赖权限，先判）→ 蓝牙总开关（**已授权时才这么说**：没授权时系统报的蓝牙状态不可信，iOS 未授权也是「不可用」）→ 系统给 BoltStar 的权限（安卓 6~11 缺的是定位就按定位说）。新增 `openLocationSettings()`。
- `shared/permission_gate.dart`：`ensureBleReady` 改按 `scanBlock` 判；新增 `showBleScanBlockGuide` 按层提示——「手机蓝牙未打开」（安卓「去打开」系统蓝牙设置，iOS 只说明）、「手机定位未打开」（「去打开」系统定位设置）、「BoltStar 没有蓝牙权限」（安卓 12+ 说「附近设备」，6~11 与 iOS 说「蓝牙」）、「BoltStar 没有定位权限」，后两个「去设置」本 App 权限页。
- 绑定页 `bind_device_flow.dart` 改用同一套判断与提示（删 `_showBluetoothGuide`）；`BleController.ensurePermission` 改为 `scanBlock == null`；调试台按层 toast。
- 文案：新增 `permSystem*` / `permApp*` / `permItem*` / `permGoTurnOn`（中英日，繁中自动转，`chinese_script.dart` 补「菜单里」「权限里」两个词）；删去不再使用的 `bindBtPermissionTitle/Message`、`bindBtOffTitle/Message`、`bindGoOpenBt`、`permBleConnectMessage`、`permBtOffConnectMessage`。

## 测试

新增 `test/ble_scan_layers_test.dart`：`scanBlock` 各层结论（含未授权时不说「蓝牙没开」、定位开关只在安卓 6~11 判、原生没报新字段时行为同改动前）；各入口走同一套判断；原生字段与定位设置入口；中英繁文案。

## 验证

本机无 Flutter / Android / Xcode：未运行测试、未 analyze、未编译、未真机。只做了静态自查（引用、导入、括号配平、`git diff --check`）。需要看：安卓 11 及以下关定位总开关、拒定位权限；安卓 12+ 拒「附近设备」；关蓝牙（安卓「去打开」、iOS 说明）；iOS 关掉 BoltStar 的蓝牙权限。
