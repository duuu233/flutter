# 选择 WiFi 页只显示 2.4G，顶部恢复 2.4G 提示条（main）

> 类型：Historical Implementation Record
> 日期：2026-12-11；环境：远程 SSH 服务器；分支：main
> 依据：产品要求，小程序与 APP 同步改（小程序见其 `docs/changes/2026-12-11-选择WiFi页只显示2.4G.md`）。
> 取代 `docs/history/2026-11/2026-11-30-wifi-list-band-password.md` 中「默认只列 2.4G、查看更多展开 5G」与灰字建议两项；双频合一、当前连接、记住密码不变。

## 需求

WiFi 版配网搜索 WiFi 只显示 2.4G，其余频段不显示；列表顶部把原来去掉的「设备仅支持 2.4G」提示放回来，文案为「选择2.4GHz Wi-Fi网络为设备配网」。

## 改法

- `lib/src/features/wifi/wifi_scan_list.dart`：`buildWifiScanList` 遇到只在 5G 信道扫到的直接跳过，双频合一（`dual`）与没带信道分不出的（`unknown`）照常显示；排序只剩「手机当前连接的置顶，其余信号强的在前」；去掉 `WifiScanItem.folded`。`WifiBand.g5` 保留给 `wifiBandOf` 分段用。手机连的是只有 5G 的 WiFi 时不在列表里。
- `lib/src/features/wifi/presentation/wifi_list_page.dart`：去掉 `_all`、`_showMore`、`_visible`、`_moreCount`、`_showMoreWifi` 和列表末尾的「查看更多」行，逐条亮出直接用整理后的列表；顶部恢复 `WifiTipRow`（橙色圆形 i + 文字，11-05 去掉前的位置：手动输入灰字之上），手动输入灰字上下间距回到 10；去掉 11-30 的灰字建议。
- `lib/src/features/wifi/wifi_l10n.dart`：`wifiOnly24G` 换成 `wifiChoose24G`（选择2.4GHz Wi-Fi网络为设备配网 / Choose a 2.4 GHz Wi-Fi network to set up the device / デバイスの設定には2.4GHzのWi-Fiネットワークを選択してください，繁中自动转换）；删 `wifiBandHint`、`wifiShowMore`；列表为空的 `wifiScanNo24G` 写回 2.4G（只扫到 5G 时列表同样为空）。
- 账号密码页不动，仍不显示 2.4G 提示。

## 测试

- `test/wifi_band_and_password_test.dart`：原「5G 收在后面 / 查看更多 / 建议文案在手动输入下方」各条按新口径改写——只列 2.4G 与分不出的、只扫到 5G 时为空、手机连的 5G 不显示；源码核对顶部提示条在手动输入与列表卡片之上、没有 `_showMore` / `wifiShowMore` / `wifiBandHint`、新文案与空列表提示。
- `test/wifi_list_reveal_test.dart`：`_apply` 截取终点由已删的 `_showMoreWifi` 挪到 `_reveal`，收尾补齐查询回到 `_list = items;`，判据不变。

## 验证

本机无 Flutter：未运行测试、未 analyze、未编译、未真机。需要看：附近有 5G / 双频合一 / 只有 5G 时的列表与空列表提示，顶部提示条三语种是否一行放得下。
