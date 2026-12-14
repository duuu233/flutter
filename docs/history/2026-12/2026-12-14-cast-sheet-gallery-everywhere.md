# 「选择投屏方式」弹层：官方图库箭头改用拍照的，我的设备与设备详情也加官方图库（main）

> 类型：Historical Implementation Record
> 日期：2026-12-14；环境：远程 SSH 服务器；分支：main
> 依据：产品要求，同小程序当天改动（见其 `docs/changes/2026-12-14-选择投屏方式统一加官方图库.md`）；接着 2026-12-11 结果页「继续投屏」加官方图库（`2026-12-11-ui-batch-device-detail.md`）。

## 产品口径

1. 投屏方式里「官方图库」一项右边的图标改成和「拍照」一样。
2. 我的设备、设备详情的「选择投屏方式」也加上「官方图库」。

## 改法

- `lib/src/features/cast/cast_photo_picker.dart`：官方图库那一行的箭头由首页官方图库徽标 `home-icon15`（原缩到 44 并内收 7.5）换成拍照的 `home-camera-card-right-icon.png`，与另两行同为 59；`_CastSheetRow` 的 `arrowSize` / `arrowEndInset` 只为那张徽标而设，一并删掉。
- 弹层不再分带不带官方图库：`_CastMethodSheet` 固定三项，删掉 `withGallery` 和旧的 `chooseSource`（返回 `ImageSourceType`），调用方统一用 `chooseSourceOrGallery`（返回 `CastSheetChoice`）。不再用到的 `state.dart` 导入删掉。
- 我的设备蓝牙版（`DevicesPage._startCast`）、蓝牙设备详情（`DeviceDetailsPage._startCast`）、WiFi 版入口（`startWifiCast`，我的设备卡片与 WiFi 设备详情共用）：选官方图库后 `openOfficialGallery(context)` push 官方图库列表，返回仍回本页；两张结果页仍是 `pushReplacementNamed`。删掉两页只转调 `chooseSource` 的 `_pickCastSource`。
- 去官方图库后，图库详情的「投屏」照旧自己弹选择设备框，与首页「官方图库」、结果页同一条路。
- `home-icon15` 回到 `test/unused_assets_test.dart` 的 parked 白名单。

## 测试

- `test/ui_batch_20261211_test.dart`：12-11「结果页继续投屏多一项官方图库」那条按新口径改写——不再有 `withGallery` / `chooseSource`，官方图库行箭头是拍照那张、不再引用 `home-icon15`；两张结果页仍走 `AppRoutes.officialGallery`，我的设备 / 蓝牙详情 / WiFi 入口都调 `chooseSourceOrGallery` 并 `openOfficialGallery`（原断言「设备列表不加官方图库」作废）。
- `test/unused_assets_test.dart`：parked 加回 `home-icon15`。

## 验证

本机无 Flutter：未运行 analyze / test、未编译、未真机。只做了静态自查（括号配平、引用与导入核对、`git diff --check`）。
