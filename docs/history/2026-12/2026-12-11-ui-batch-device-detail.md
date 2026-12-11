# 设备详情改版、我的设备不分类型、首页设备卡进详情等一批界面调整（main）

> 类型：Historical Implementation Record
> 日期：2026-12-11；环境：远程 SSH 服务器；分支：main
> 依据：产品反馈，小程序与 APP 同步改（小程序见其 `docs/changes/2026-12-11-设备详情改版与一批界面调整.md`）。
> 取代：`2026-12-04-my-devices-tabs-when-both.md`（Tab 整个去掉）、`2026-11-12-device-tab-share-debug-log.md` 中「首页设备卡带 Tab 进我的设备」、
> `2026-11-12-wifi-cast-steps-ota-progress.md` 中 WiFi 投屏四步步骤卡；其余不变。

## 改了什么

1. **密码 6-20 位**：注册 / 忘记密码 / 修改密码三处正则由 `{6,12}` 改 `{6,20}`（仍需同时含字母和数字、只允许字母数字），
   `accPasswordRuleHint` / `accPasswordRuleError` 三语同步。
2. **我的设备不分 WiFi版 / 蓝牙版**：删 `MyDevicesTab`、`_DeviceTypeTabs` 与选 Tab 的状态，所有设备一个列表（`_deviceCards`，两类各用各的卡片）。
   `DevicesPage._sortedDevices`：蓝牙版正连着的那台第一（单连接，保留 2026-11-02「连上排第一 + 滚回顶部」）→ 在线的 WiFi 版（`WifiStatusStore`）
   → 最近绑定 → 接口原序；WiFi 状态回来随 `AnimatedBuilder` 重排。路由 `figmaMyDevices` 不再带参数。
3. / 8. **首页设备卡直接进设备详情**：`home_page.dart` 新增 `_openDeviceDetail`（先 `selectDevice`，再 `figmaDeviceDetails`，路由按 `isWifi`
   分流到 WiFi / 蓝牙详情），与六宫格「我的设备」共用防连点锁；六宫格、我的页照旧进列表。
4. **一键清空 / 解除绑定右侧说明去掉**（蓝牙版、WiFi 版详情都改）：删 `devClearAllValue`、`devUnbindDeviceValue`，两行只留箭头。
5. **星宝形象与默认头像**：产品给的两张图（小程序仓 `assets/ai/` 下的 2048 / 1792 原图）缩到 320 / 240 放进 `assets/images/ai-logo.png`、
   `assets/images/default-avatar.png`；AI 对话欢迎区用 `ai-logo.png`（原 `ai-welcome-star.png` 删），首页 / 我的 / 个人资料 / 共享成员的默认头像用
   `default-avatar.png`（原 `mine-header.jpg` 删）。
6. **投屏结果页「继续投屏」多一项官方图库**：`CastPhotoPicker.chooseSourceOrGallery` + `CastSheetChoice`（`chooseSource` 照旧给设备列表 / 详情用，
   不带官方图库）；图卡用首页官方图库线稿 `home-icon05` 垫浅橙底，箭头用 `home-icon15`（移出 `unused_assets_test` 的 parked 白名单）。
   蓝牙版 `CastingProgressPage`、WiFi 版 `WifiCastResultPage` 选官方图库后 `pushReplacementNamed(officialGallery)`。
7. **协议页首日期**：`LegalDocumentView` 原来把「Updated: …」「Effective: …」左右放在一个 `Row`，英文在手机宽度上放不下、直接溢出卡片；改为各占一行居中。
9. **「固件升级」改名「版本升级」**：`devOtaUpgrade`、`otaFirmwareUpgrade`（升级页标题 / 提醒框标题）、`wifiOtaTitle` 改为 版本升级 / Version Update /
   バージョンアップデート；状态文案（升级中、准备升级、WiFi 升级成功 / 失败消息）中文同步。协议正文不动。
10. **登录页**：协议勾选行从页面最底部挪到密码框正下方（左对齐，热区抵消掉与密码框的间距），下面接「忘记密码?」；英文里的 Sign in 一律改 Log in
   （含 Signing in / Signed in / sign-in，Sign up 不动）。
11. **WiFi 投屏页与蓝牙版统一**：`WifiCastResultPage` 改用蓝牙版同一组公共件（`ProjectionResultArt`、`projectionResultTitleStyle/DescStyle`、
   `ProjectionPercent`、`ProjectionProgress` 带「第几张/共几张」、`ProjectionTips`），间距照 `CastingProgressPage._buildScreen`；标题为阶段文案、说明为设备名；
   删四步步骤卡（`_buildSteps`、`_step*`、`failStep`、`WifiStepIcon` 引用）与灰字说明（`wifiCastNote`、`wifiCastPageIndex`），投屏中显示两条备注
   `wifiCastTip1/2`（保持亮屏、网络正常 / 图片在我的上传中可继续操作）。蓝牙版备注删去原第 2 条，「投屏记录」改「我的上传」（`castProgressTip1~3`）。
12. **蓝牙版设备详情改版**（`DeviceDetailsBody`）：设备卡下接「设备连接状态 | 已连接/未连接」一行（同一张卡，电量留在名称下）；「投屏」「连接/断开」
   拆成两颗独立玻璃按钮（`_ActionPill`）；下面三张带标题的卡（`_SectionCard`）：显示与播放设置（轮播设置）、设备信息（设备ID / 屏幕尺寸 / 照片存储，
   `devMaxPhotoCount` 改「照片存储」）、设备管理（版本升级 / 一键清空 / 解除绑定）；底部「删除设备」改成 44 高、淡红底的正常按钮（`_DeleteDeviceButton`）。
   需求原文卡片标题写的是「显示于播放设置」，按字义取「显示与播放设置」。WiFi 版详情只改第 4、9 项，版式未动。

## 测试

- `test/my_devices_initial_tab_test.dart` 改名为 `test/my_devices_single_list_test.dart`：原 Tab 各条随 Tab 撤掉，判据挪到一个列表、在线在上、首页设备卡进详情。
- `test/wifi_projection_progress_test.dart`：「步骤卡只在单张显示」改为「与蓝牙版同一组公共件、两条备注、蓝牙版备注删第 2 条」。
- 新增 `test/ui_batch_20261211_test.dart`：密码规则、登录页顺序与无 Sign in、详情页卡片顺序与内容、说明文案删除、版本升级、协议页首、官方图库选项、两张新图。
- `test/unused_assets_test.dart`：`home-icon15` 移出 parked 白名单（已是活引用）。

## 验证

本机无 Flutter：未运行测试、未 analyze、未编译、未真机。只做了静态自查（引用、导入、括号配平、`git diff --check`），并用 Python 复核了新测试里的源码扫描规则。
需要看：详情页新版式、登录页协议行位置（英文是否整行缩放）、官方图库选项图标大小、WiFi 投屏页与蓝牙版对齐、协议页首两行。
