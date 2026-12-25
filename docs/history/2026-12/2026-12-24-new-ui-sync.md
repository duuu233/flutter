# 新版 UI 从小程序同步（2026-12-24）

> 状态：代码已改，未运行 `flutter analyze` / `flutter test`（改动所在机器没有 Flutter 工具链），未真机

以小程序 `main` 的新版 UI 为模板，把视觉和随之调整的首页入口同步到 App。换算口径：小程序 rpx ÷ 2 = App 逻辑像素。

## 共用皮肤 `lib/src/shared/widgets/new_ui.dart`

- `NuiPageBackground`：全站统一背景，`#FBFDFF` 浅底加上下两组很淡的飘带，直接画出来，不用图片。`FigmaScreenBackground`、登录 / 注册、首页、我的、闪屏都用它。
- `NuiCard`（大卡圆角 20、小卡 10）、`NuiSectionTitle`、`NuiDivider`、`NuiChevron`。
- `NuiBackCircle`：返回键的浅灰圆钮，`FigmaBackButton` 用它，全站统一，点击区仍是 44×44。
- `NuiTabBar`：首页和「我的」共用的底栏，仍是两项。原来两页各画一份。
- 项目没有 SVG 依赖，底栏图标、返回箭头和飘带按小程序 SVG 的坐标绘制。

原生启动图（Android `splash_bg.png`、iOS `LaunchImage*.png`）和启动底色一起换成新背景，冷启动交接时不跳色。启动图由 `tools/page-bg/gen_page_bg.py` 生成；同一脚本加 `--dart` 可以重新导出飘带数据。

## 各页面

- **首页**：标志与「呈现美好」、星宝、右上角添加设备；设备卡改为左图右文，状态与电量上下两行；宫格由六项改为四项：上传照片、AI创作、官方图库、我的设备。「上传照片」先检查绑定、连接 / 在线，再弹「选择投屏方式」（拍照 / 相册 / 官方图库）。首页不再有头像和「我的上传」，换头像在「我的 → 个人资料」，「我的上传」在「我的」页。
- **我的**：资料卡、两张快捷卡、三行服务换成白卡，星币图标换成 `token-coin.png`，余额文案改为「剩余N星币」。
- **我的设备**：「共 N 台设备」与添加按钮同一行；蓝牙版和 WiFi 版卡片共用一个版式。首次进页时，如果有 WiFi 版还没查到在线状态，最多等 3 秒，查完再排序显示，避免列表跳动。
- **设备详情（蓝牙版）**：连接状态与电量回到设备卡一行；「投屏 | 连接 / 断开」合成一张卡；轮播设置带说明；设备管理三行统一深灰；删除设备为红字。WiFi 版换同一套卡片。
- **AI 创作**：欢迎区、建议胶囊、输入卡、工具按钮换新样式。
- **操作指南**：问号图改为橙色圈号，行距加大。
- **照片底色**：「我的上传」和 WiFi 轮播「选择照片」的照片格改为 `#F8F5EF`，与官方图库详情一致。

## 设备图

`DeviceThumb` 与小程序同口径：默认图改为 `icon-device.png`；WiFi 版先于机型判断，按 `sizeModel` 分大（≥ 12 寸或没配）、中（≥ 9 寸）、小三张。搜索页查到尺寸前先用大图，接受分享页固定用大图。

## 与小程序不同的地方

- 首页顶部没有微信胶囊，那一行改成可伸缩留白（最多 44），矮屏先收它。
- 宫格标题仍是四张卡共用一个字号，英文 / 日文放不下时一起缩小，不出现省略号。
- 未绑定时点设备卡直接进搜索设备页，沿用 App 原来的流程。

## 素材

- 从小程序复制 12 张：四个宫格图标、`icon-device`、`home-mascot`、`home-add-icon`、五张设备图。小程序里还没有页面使用的 9 张 `icon-*.jpg` 没有复制。
- 删除被替换的旧图：`home-icon01~04`、`06`、`11~16`、`home-device-thumb`、`mine-header-bg01`、`mine-icon-token`、`tabbar-*`、`why-icon01`、`ai-back-button`。
- `bg02.jpg`（约 1 MB）和 `home-bg03.png`（383 KB）不再引用，产品确认后同日删除，要用从 git 历史取回。

## 测试

- 新增 `test/new_ui_test.dart`；`device_thumb_test` 增加 WiFi 版三档；`ui_batch_20261211_test`、`my_devices_single_list_test`、`unused_assets_test` 按新口径调整，原因写在用例里。
- 只做了静态检查：Dart 括号与字符串配平、代码引用的图片都存在、改动文件里没有孤立的私有标识符、原生 XML / JSON 可解析。
- 需要在有 Flutter 3.44.6 的机器上运行 `flutter analyze` 和 `flutter test`，并真机查看各页、冷启动衔接、英文 / 日文和小屏。

## 修复：打包报错

换新样式时误删了 `_HomeTextStyles.sectionTitle`，绑定设备页的「附近设备」标题还在用，导致 `Member not found` 打包失败。已按原值补回；全仓静态检查没有其他同类引用，未运行 analyze / test / 打包。
