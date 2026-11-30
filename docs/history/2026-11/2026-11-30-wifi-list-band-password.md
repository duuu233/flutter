# 选择 WiFi 页频段、双频合一、当前连接与记住密码（main）

> 类型：Historical Implementation Record
> 日期：2026-11-30；环境：远程 SSH 服务器；分支：main
> 依据：用户需求，同小程序同日改动（小程序 `subpackages/device/wifi-list` / `wifi-config` / `wifi-provision`）。产品口径：默认只显示 2.4G，「查看更多」展开 5G 且不加标识；手动输入入口下加「建议优先连接 2.4GHz Wi-Fi」；双频合一标「双频」；手机当前连接的 WiFi 置顶标「当前连接」、名称不自动填；APP 进「选择WiFi」页时申请定位（用户确认）；iOS「Access WiFi Information」能力由用户在 Apple Developer / Xcode 配置。

## 能不能做

- 双频合一：设备扫描回的每条带信道（`BlufiWifi.channel`），同名同时有 1~14 与 ≥32 信道即双频合一。设备只扫到一路、回乐鑫标准格式（无信道）时分不出；不同路由器同名会误标。
- 手机当前连接的 WiFi：WiFi 名称是系统定义的位置敏感信息，安卓各版本都要精确定位授权且定位开关打开，iOS 要定位授权 + `com.apple.developer.networking.wifi-info` 能力。原来 APP 只在安卓 ≤11 有定位（BLE 扫描用），iOS 从没申请过。
- 读取系统里保存的 WiFi 密码：iOS、安卓都不开放，改为 App 自己记。

## 改法

- `wifi_scan_list.dart`（新）：`buildWifiScanList` 同名合行并带 `WifiBand`（g24 / g5 / dual / unknown），双频合一信号取 2.4G 那路；排序非 5G 在前、5G 在后，各自部分里手机当前连接的置顶。从页面私有方法挪出，便于单元测试。
- `wifi_list_page.dart`：
  - 默认不列 5G，列表末尾「查看更多」（有收起的 5G 且未展开时）点开后 5G 接在后面，不加标识；扫描中点开一次亮出已收到的 5G；重新搜索收起；
  - 名称后标签：双频合一橙色「双频」、手机当前连接绿色「当前连接」；
  - 手动输入入口下灰字「建议优先连接 2.4GHz Wi-Fi」（不可点）；
  - 进页同时调 `PhoneWifi.currentSsid()`，晚到也重排；每批改走 `_apply`（整理后交给逐条亮出），逐条亮出没有新条目时也刷新排序与标签。
- `phone_wifi.dart`（新）：先 `requestLocationPermission`，授权了才调原生 `getCurrentWifiSsid`；拒绝 / 只给大致位置 / 没连 WiFi / 通道异常都返回空串，不弹「去设置」。
- 原生：
  - Android：`ACCESS_FINE_LOCATION` 去掉 `maxSdkVersion="30"`，新增 `ACCESS_COARSE_LOCATION`（12+ 申请精确定位须一起申请）与 `ACCESS_WIFI_STATE`；`requestLocationPermission` 改为精确 + 粗略一起申请；新增 `getCurrentWifiSsid`（`WifiManager.connectionInfo`，名称带引号才算，`<unknown ssid>` / 十六进制回空串）；
  - iOS：`AppDelegate` 新增 `getCurrentWifiSsid`（`NEHotspotNetwork.fetchCurrent`）；`Runner.entitlements` 加 `com.apple.developer.networking.wifi-info`；定位用途说明（Info.plist 与四种语言 InfoPlist.strings）补上「WiFi 配网时识别手机当前连接的 WiFi」。
- `wifi_passwords.dart`（新）：`shared_preferences` 键 `wifi_passwords`，最多 10 个、最近成功的在前、同名覆盖、密码为空删除；`WifiProvision.run` 设备上云后记住；`wifi_config_page.dart` 名称对上自动带出密码（自动带出的随名称换，用户输入的不动），名称不自动填。
- `wifi_l10n.dart`：`wifiBandHint`、`wifiTagDualBand`、`wifiTagConnected`、`wifiShowMore`（简中 / 英 / 日）。
- 测试：新增 `test/wifi_band_and_password_test.dart`（整理与存取为单元测试，页面与原生接线为源码静态核对）；`wifi_list_reveal_test.dart` 的「`_reveal(_toList(all))`」「`_list = items`」两处查询挪到新写法（`_apply(all)` → `_reveal(all)`、`_list = _visible(items)`），判据不变。

## 需要注意

- 「设置 → 隐私政策」里定位权限写的是「只用于蓝牙扫描」，现在多了读当前 WiFi 名称的用途，内容需产品 / 法务确认后更新（本次未改法律文本）。
- iOS 构建前需在 App ID 打开「Access WiFi Information」并刷新描述文件，否则签名会报描述文件缺这项能力。

## 验证

本机无 Flutter / Xcode / Android SDK：未运行测试、未 analyze、未编译、未真机。
