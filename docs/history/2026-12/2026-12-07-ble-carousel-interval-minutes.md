# 蓝牙版轮播间隔：后端 carouselInterval 按分钟换算，并以后端配置为准（main）

> 类型：Historical Implementation Record
> 日期：2026-12-07；环境：远程 SSH 服务器；分支：main
> 依据：用户要求修复；对齐小程序 2026-08-03 的口径（小程序 `utils/api.js` `normalizeDevice` / `resolveCarouselIntervalSeconds`、`subpackages/device/slideshow`）。只涉及蓝牙版，WiFi 版不动。

## 问题

后端设备详情 `getUserProductDetail` 的 `carouselInterval` 单位 2026-08-03 起由小时改为**分钟**。小程序当时已改；APP 这边 `_deviceFromJson` 一直还是 `_asInt(carouselInterval) × 3600`（按小时），注释也写着「单位小时」，那次改动没有落到 APP。

实际影响比「放大 60 倍」更进一步：APP 里这个后端值根本到不了设备——

- 设备列表不下发 `carouselInterval`，解析出来是默认 2 小时；
- 设备详情的值虽然被解析，但 `fetchDeviceFirmwareInfo` 合并详情时没合并间隔；
- 连接后 0x01 读回的间隔直接写进 `carouselIntervalSeconds`，`setDeviceCarousel` 下发时用的就是它（没有就用默认 2 小时）。

所以 APP 蓝牙版切换轮播开关 / 顺序随机时，下发的是设备自己读回的旧间隔或 2 小时，后台配置的轮播间隔不生效；小程序则以后端配置为准，两端不一致。

## 改法

`lib/src/state.dart`：

- 新增 `_asDouble`（小数 / 字符串都认）与 `carouselSecondsFromMinutes(raw)`：分钟 ×60 四舍五入、最小 1 秒，0 / 没下发 / 非法为 0。`_deviceFromJson` 改用它，不再按小时。
- `DeviceItem` 新增 `serverCarouselSeconds`（后端配置换算的秒，0 = 没配）。和 `carouselIntervalSeconds` 分开存，后者连接后会被 0x01 读回值覆盖。
- `fetchDeviceFirmwareInfo`：详情带了 `carouselInterval` 键才写 `serverCarouselSeconds`（含 0），不动 `carouselIntervalSeconds`。
- 列表刷新（列表不带这个字段）沿用上一次详情拿到的 `serverCarouselSeconds`。
- `setDeviceCarousel` 改用 `carouselIntervalForWrite(device)`：后端配置优先，没配用真机读回值，再没有用默认 2 小时（同小程序 `resolveCarouselIntervalSeconds(device, device.intervalSeconds)`）；加日志 `[蓝牙轮播] 下发 …`。

`lib/src/features/devices/presentation/carousel_settings_page.dart`：进页静默再拉一次设备详情（同小程序轮播页 `loadDevice → getDeviceDetail`）。详情页进页本来也拉，但排在 BLE 读信息之后，点得快可能还没回来。

## 行为变化

后台给产品配置了轮播间隔时，APP 蓝牙版在轮播设置页开 / 关轮播、切顺序 / 随机，会把后台间隔下发给设备（原来下发设备自己的旧间隔）；后台没配（0）时照旧。与小程序一致。

## 测试

新增 `test/ble_carousel_interval_test.dart`：分钟换算（5 → 300、120 → 7200、0.5 → 30、"90" → 5400、0.001 → 1、0 / 空 / 非法 / 负数 → 0）；下发取值顺序（后端 > 读回 > 默认 2 小时）；源码核对（不再出现按小时换算、详情合并、列表沿用、下发走统一取值、轮播页进页刷新）。

## 验证

本机无 Flutter：未运行测试、未 analyze、未编译、未真机；未联调（未确认线上后台给蓝牙产品配的 `carouselInterval` 实际值）。
