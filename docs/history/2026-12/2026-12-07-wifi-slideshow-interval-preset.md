# WiFi 版轮播：间隔 1 小时起，接口配置了轮播时间就不让选（main）

> 类型：Historical Implementation Record
> 日期：2026-12-07；环境：远程 SSH 服务器；分支：main
> 依据：用户需求，同小程序同日改动（小程序 `utils/wifi-strategy.js`、`subpackages/device/wifi-slideshow`）。只涉及 WiFi 版，蓝牙版轮播不动。

## 需求

1. WiFi 轮播设置里选择间隔时间，最低改为 1 小时。
2. 按接口配置的轮播时间判断：为 0 照旧给开始 / 结束时间和间隔时间选择；不为 0 隐藏开始 / 结束时间和间隔时间选择，直接用接口配置的轮播时间，起止默认 00:00~24:00。

## 接口字段

设备详情 `GET /Client/UserProduct/getUserProductDetail` 的 `carouselInterval`（int，分钟，后台产品配置「轮播间隔(分钟)」）。设备列表不下发它，本地设备缓存拿不到，所以轮播设置页进页另调一次详情（与轮播配置、相册照片并发）。0、没下发、非数字、详情没查到都按 0 处理。

## 改法

`lib/src/features/wifi/wifi_strategy.dart`：

- `intervalOptions` 改为 1 / 2 / 3 / 6 / 12 / 24 小时（去掉 10 / 15 / 30 分钟），`minTimingSeconds` 改为 3600；存量不足 1 小时的回显落到 1 小时，保存按 1 小时提交。
- 新增 `presetIntervalMinutes(detail)`：取 `carouselInterval`，大于 0 返回分钟数，否则 0。
- `buildPayload` / `cardPayload` 加命名参数 `presetMinutes`（默认 0），一路传到 `_bothGroups` / `_intervalGroup`。大于 0 时间隔那组不看表单，固定为 `beginTime=00:00`、`endTime=24:00`、`timingTime=carouselInterval×60`。这个值由后台配置，不受页面 1 小时下限约束，原样提交，范围由服务端判断（超出回 4000，按原有逻辑提示服务端原文）。

`lib/src/features/wifi/wifi_l10n.dart`：`wifiSlideIntervalRange` 改为「轮播间隔需在 1 小时到 24 小时之间」（英 / 日同步）。

`lib/src/features/wifi/presentation/wifi_slideshow_page.dart`：

- `_load` 并发多查 `BoltFoxApi.getUserProductDetail`，算出 `_presetInterval`，日志 `[WiFi轮播] 设备详情轮播间隔 carouselInterval=…`。
- `_presetInterval > 0` 时，简单模式和高级卡片（工作日 / 周末 / 纪念日）在间隔模式下都不显示开始时间、结束时间、每隔几小时三行；轮播方式、时区、固定时间的播放频率与时间点、轮播照片、播放顺序照旧。
- 保存时把 `_presetInterval` 传给 `buildPayload`。

## 测试

`test/wifi_slideshow_server_test.dart`：

- 有意改口径：原「低于 10 分钟落到 10 分钟」改为落到 1 小时；保存组的表单间隔由 30 分钟改为 2 小时（`timingTime` 7200），判据不变。
- 新增：10 / 30 分钟不让存（简单模式与卡片）、1 小时可以、档位与文案；`presetIntervalMinutes` 各种取值；不为 0 时简单模式 / 固定模式 / 三类卡片（含停用但保留参数的周末）都提交 00:00~24:00 + 接口间隔，30 分钟原样提交，表单起止不合法不拦；为 0 照旧用表单。

## 验证

本机无 Flutter：未运行测试、未 analyze、未编译、未真机；未联调（线上设备详情实际下发的 `carouselInterval` 值未确认）。
