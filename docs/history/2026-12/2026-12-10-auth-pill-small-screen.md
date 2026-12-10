# 登录 / 注册输入框兼容小屏，密码规则提示改「请设置」（main）

> 类型：Historical Implementation Record
> 日期：2026-12-10；环境：远程 SSH 服务器；分支：main
> 依据：用户需求。只涉及 APP（小程序是微信登录，没有邮箱注册 / 设密码）。

## 需求

1. 「请输入6-12位数字加英文密码」改为「请设置6-12位数字加英文密码」。
2. 输入框图标和文字的间距缩小一点；一些小尺寸手机上文案显示不完整，缩小间距或文字，兼容小屏。

## 原因

注册页密码行（`AuthPillTextField`）一行里排着：左内边距 24 + 图标 24 + 间距 16 + 提示 + 8 + 眼睛按钮 36 + 右内边距 25，页面左右再各留 26。提示文字可用宽度 ≈ 屏宽 − 185dp：360dp 屏约 175dp，而这句提示 14 号字约 184dp（含主题字距约 191dp），于是被截成省略号；320dp 屏更窄。

## 改法

`lib/src/features/account/presentation/auth_widgets.dart`（`AuthPillTextField`，登录、注册共用）：

- 图标—文字间距登录 / 注册统一为 `AuthPillTextField.iconGap` = 10（原登录 14、注册 16）；去掉 `iconGap` 参数与 `registerIconGap`，`register_page.dart` 四处传参删除。
- 胶囊宽度 < `compactBelowWidth`（320，约 372dp 以下的屏）时走紧凑间距：左右内边距 18、图标间距 8、尾部控件前间距 4。360dp 屏上密码提示可用宽度约 198dp，按 14 号字完整放下；375dp 及以上的屏内边距不变。
- 仍放不下时（320dp 屏、系统大字体）只缩**占位提示**字号：按当前 textScaler 实测，0.5 一档缩到一行放得下，最小 10；输入的文字不缩。量宽度时并上主题 `bodyLarge`（InputDecorator 画提示时会垫在底下，M3 字距 0.5）。
- 输入区用 `LayoutBuilder` 量宽度；调用方外层的 `SizedBox(height: 56)` 让页面 `IntrinsicHeight` 量高度时不会问到它，不能去掉。

`lib/src/shared/l10n/app_l10n.dart`：`accPasswordRuleHint` 中文改「请设置6-12位数字加英文密码」，繁体随转换（請設置…）；英 / 日原本就不带「输入」，不动。这条文案同时用在注册、忘记密码、修改密码的新密码行，三处都是设新密码，一并生效。

## 测试

新增 `test/auth_pill_small_screen_test.dart`：宽胶囊提示保持 14 号、内边距 24、图标—文字间距 10；窄于 320 走内边距 18；提示放不下时缩字号且真实渲染不出省略号（看 `RenderParagraph.didExceedMaxLines`）；到下限停在 10；中文文案与繁体转换。

## 验证

本机无 Flutter：未运行测试、未 analyze、未编译、未真机。需要在 360dp / 320dp 安卓与 iPhone SE 上看注册页四行和登录页两行。
