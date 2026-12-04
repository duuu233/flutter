# WiFi 版设备离线 / 已关机弹框，离线「重新联网」+ 连接准备页（main）

> 类型：Historical Implementation Record
> 日期：2026-12-04；环境：远程 SSH 服务器；分支：main
> 依据：用户需求，同小程序同日改动（小程序 `utils/wifi-state-dialog.js`、`components/wifi-state-dialog`、`subpackages/device/wifi-reconnect`）。产品口径：只涉及 WiFi 版、蓝牙版不动；只影响设备离线 / 已关机时的提示，在线等主流程不变；离线才走重新联网，已关机只有「我知道了」；共享设备的接收者同样适用。

## 需求

- WiFi 版设备离线时，各处操作弹「设备已离线」框（我知道了 / 重新联网）；重新联网进连接准备页，用设备示意图（只标 LED、BUTTON、RESET）教用户让设备进入联网模式，「下一步」搜索设备，走原配网流程。
- 已关机原来是 toast，改成同样式的弹框，只有「我知道了」，文案「设备已关机，请长按button3秒，开机后可继续操作。」。

## 改法

- `wifi_state_dialog.dart`（新）：弹什么、点了去哪，不判断状态、不依赖 `wifi_status.dart`。`showWifiStateDialog(context, kind)`：
  - 离线：`showAppConfirmDialog`（图标 `Icons.wifi_off_rounded`，「我知道了」/「重新联网」），重新联网 push `WifiReconnectPage`；
  - 已关机：`showAppNoticeDialog`（图标 `Icons.power_settings_new_rounded`，只有「我知道了」）；
  - 不等用户选择（调用方照常拦下当前操作）；同一时间只弹一个（连点或一次操作多处判断到离线不叠框）。
  - 版式用全站统一的 `AppDialog`（本就 1:1 对齐小程序 confirm-dialog），不另造组件、不加图片资源。
- `wifi_status.dart`：只判断状态。
  - 新增 `wifiStateDialogKindOf`（离线 / 已关机有弹框，其余没有）、`notifyWifiBlocked`（离线 / 已关机弹框，休眠 / 本地模式照旧 toast，其余 toast `fallbackTip`）、`offerWifiStateDialog`（手里只有提示文案时：离线提示 / 关机提示弹框并返回 true，其余返回 false 由页面 toast）。
  - `requireWifiOnline`、`ensureWifiDeviceOnline` 的拦下提示改走 `notifyWifiBlocked`；`wifiProjectBlockedTip` 明确离线改返回离线提示（本地模式 / 查不到仍「设备不在线」）。
- 接入点（原来 toast 离线 / 关机提示的地方）：
  - 首页拍照 / 相册、我的设备投屏 / 轮播设置、WiFi 详情投屏 / 轮播设置 / 固件升级、设备信息优雅刷新升级、结果页继续投屏、AI 对话与官方图库选设备投屏：经 `requireWifiOnline` / `ensureWifiDeviceOnline`，不用改页面；
  - 我的相册再次投屏（`gallery_page.dart`）、预览页「开始投屏」（`cast_preview_page.dart`，只在 WiFi 版分支）：`offerWifiStateDialog`；
  - TF 卡开启前现查（`wifi_tf_page.dart`）、固件升级页「立即升级」（`wifi_ota_page.dart`）：`notifyWifiBlocked`；
  - 轮播设置页保存前判断、保存 / 暂停回 4041 补查（`wifi_slideshow_page.dart`）、休眠设置保存回 4041 补查（`wifi_sleep_page.dart`）：`offerWifiStateDialog`；
  - 投屏中途回 4041（`wifi_cast_result_page.dart`）：逐张文案不变，这一轮结束后，若有失败文案是离线 / 关机提示就弹对应的框（页面还在时）。
- `presentation/wifi_reconnect_page.dart`（新）：连接准备页，版式同配网状态页（`FigmaScreen` + 玻璃卡片 + 底部主按钮）：标题、示意图（`CustomPainter` 按小程序 `wifi-reconnect-device.svg` 的 600×300 坐标画，三处标注是文字组件叠在图上，BUTTON 标「1」并有「连按两次」、LED 标「2」）、两步说明（第 2 步「蓝色缓慢闪烁」蓝色、「配网指引图」橙色）、默认展开的「设备没有进入联网模式？」、「下一步」`pushNamed(AppRoutes.figmaBindDeviceSearching)`（页面还开着时不重复进）。
- 共享设备：弹框不看是否所有者；配网第 3 步 `PhotoFrameState.bindWifiDevice` 先刷新并在自己的设备列表里按设备 ID 找，接收者接受分享时建的成员记录会被沿用，不新建绑定、所有者关系不变（刷新失败时用缓存列表）。
- 文案：`wifi_l10n.dart` 新增状态弹框与连接准备页文案（简中与小程序逐字一致，另有英 / 日）；`chinese_script.dart` 字表补「烁→爍」「骤→驟」（新文案里仅这两个简体字缺表）。
- 测试：新增 `test/wifi_state_dialog_test.dart`（状态与弹框对应、文案与繁中、离线框 / 关机框 widget 测试、接入点源码核对）；`wifi_click_online_test.dart` 原「查不到提示设备不在线」查询挪到 `notifyWifiBlocked(..., fallbackTip: l10n.wifiNotOnlineTip)`，判据不变。

## 需要注意

- 关机后开机但连不上云端时，服务端的关机标记要设备重新登录才清，期间一直报已关机，只弹「我知道了」；此时可从「添加设备」重新配网。
- 小程序同日的「我的设备两类都有才显示 Tab」不属于离线需求，本次未同步。

## 验证

本机无 Flutter / Xcode / Android SDK：未运行测试、未 analyze、未编译、未真机。只做了静态检查（括号配对、繁中字表核对、源码匹配串核对）。
