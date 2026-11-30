import 'dart:async';

import 'package:flutter/material.dart';

import '../../../device/ble_controller.dart';
import '../../../device/wifi/blufi.dart';
import '../../../device/wifi/broadcast_match.dart';
import '../../../routes/app_routes.dart';
import '../../../shared/l10n/app_l10n.dart';
import '../../../shared/widgets/figma_common.dart';
import '../../../state.dart';
import '../phone_wifi.dart';
import '../wifi_l10n.dart';
import '../wifi_provision.dart';
import '../wifi_scan_list.dart';
import '../wifi_widgets.dart';
import 'wifi_config_page.dart';
import 'wifi_glyphs.dart';

/// WiFi 版设备配网第一步：选择 WiFi，同步小程序 `subpackages/device/wifi-list`。
///
///   搜索页已蓝牙连上设备 → 本页让**设备**扫描附近 WiFi（BluFi 0x09，页面显示「正在搜索网络...」）
///   → 显示列表（名称 + 信号格）→ 点一行即带名称进账号密码页 → 配网状态页下发参数。
///
///   · 列表来自设备扫描，不用手机扫：iOS 拿不到附近列表、手机扫到的也不一定是设备那边收得到的；
///     本设备是双频芯片，按设备回的信道分频段（频段过滤 10-28 取消、10-29 恢复、11-05 再次取消）。
///     2026-11-30 起（同小程序）默认只显示 2.4G，5G 收起：列表末尾「查看更多」点开后接在 2.4G 后面（不加标识）；
///     没带信道的（乐鑫标准格式）分不出频段，照常显示；顶部手动输入入口下加灰字「建议优先连接 2.4GHz Wi-Fi」；
///   · 双频合一（2026-11-30）：同名设备既在 2.4G 信道又在 5G 信道扫到 → 名称后标「双频」，算 2.4G、信号取 2.4G 那路；
///     设备只扫到其中一路时分辨不出；
///   · 手机当前连接的 WiFi（2026-11-30，[PhoneWifi]）：进页时申请定位（拒绝就不标），在列表里就置顶并标「当前连接」
///     （5G 的在展开后的 5G 部分置顶），晚到也会重排；名称不自动填进账号密码页（产品要求）；
///   · 搜一个显示一个（2026-11-11，仿搜索设备页，同小程序）：设备每回一批，没显示过的按信号从强到弱逐条亮出
///     （间隔 [_revealInterval]，新行淡入）；头部「正在搜索网络...」只在一条都还没有时显示，列表出来后头部即换成
///     「重新搜索」（可随时重搜，旧一轮结果作废）；后台照旧收后续批次，最后一批后再等 5 秒才算结束，不再挂着转圈；
///   · 同名去重取信号强的、信号强的在前；隐藏网络（名称为空）不列；
///   · 这条蓝牙连接一直留着给配网状态页复用（同一会话、序号连续），离开本页（返回搜索页）才断开；
///   · 连不上设备 / 设备没回列表 / 设备报扫描失败：提示原因，给「重新搜索」；搜不到时可手动输入。
class WifiListPage extends StatefulWidget {
  const WifiListPage({super.key, required this.state});

  final PhotoFrameState state;

  @override
  State<WifiListPage> createState() => _WifiListPageState();
}

class _WifiListPageState extends State<WifiListPage> {
  /// 等设备回 WiFi 列表的上限 60 秒；设备报错会立即结束，不必等满。
  static const Duration _scanTimeout = Duration(seconds: 60);

  /// 搜一个显示一个：每隔多久亮出下一条（2026-11-11）。
  static const Duration _revealInterval = Duration(milliseconds: 100);

  List<WifiScanItem> _list = const [];
  bool _scanning = true;
  bool _connecting = true; // true 连接设备中 / false 设备扫描中
  String _tip = '';
  String _remoteId = '';

  /// 每轮搜索一个序号：列表出来后可随时重新搜索，旧一轮之后回来的批次 / 结果一律作废。
  int _scanSeq = 0;

  /// 设备回的累计原始列表：手机 WiFi 名称晚到、点「查看更多」时据此重排；新一轮搜索清空。
  List<BlufiWifi>? _raw;

  /// 最新整理好的完整列表（含收起的 5G）。
  List<WifiScanItem> _all = const [];

  /// 已点「查看更多」：本轮搜索 5G 一起显示，重新搜索时收起。
  bool _showMore = false;

  /// 手机当前连接的 WiFi 名称，取不到为空。
  String _phoneSsid = '';

  /// 逐条亮出：当前该显示的列表（未展开时不含 5G）、已亮出的名称、下一拍定时器。
  List<WifiScanItem> _revealAll = const [];
  final Set<String> _revealShown = <String>{};
  Timer? _revealTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_loadPhoneWifi());
      unawaited(_scan());
    });
  }

  /// 手机当前连接的 WiFi：和设备扫描同时进行（先申请定位），拿到时列表已经出来就按它重排（置顶 + 标注）。
  Future<void> _loadPhoneWifi() async {
    final ssid = await PhoneWifi.currentSsid();
    if (!mounted || ssid.isEmpty) {
      return;
    }
    _phoneSsid = ssid;
    final raw = _raw;
    if (raw != null) {
      _apply(raw);
    }
  }

  @override
  void dispose() {
    _revealTimer?.cancel();
    // 返回搜索页（或整个配网流程结束）时断开蓝牙；往后跳到账号密码页时本页不销毁，连接保留给配网复用
    if (_remoteId.isNotEmpty) {
      unawaited(Blufi.release(_remoteId));
    }
    super.dispose();
  }

  /// 当前该显示的：未展开时去掉 5G。
  List<WifiScanItem> _visible(List<WifiScanItem> all) =>
      _showMore ? all : all.where((item) => !item.folded).toList();

  /// 收起的 5G 条数：> 0 且未展开时列表末尾显示「查看更多」。
  int get _moreCount => _all.where((item) => item.folded).length;

  /// 设备回的累计列表（或手机 WiFi 名称、展开状态变了）重新整理后上屏：扫描中交给逐条亮出，扫描结束后整表刷新。
  void _apply(List<BlufiWifi> raw) {
    _raw = raw;
    final all = buildWifiScanList(raw, phoneSsid: _phoneSsid);
    if (_scanning) {
      _reveal(all);
      return;
    }
    setState(() {
      _all = all;
      _list = _visible(all);
    });
  }

  /// 查看更多：收起的 5G 接在后面显示（扫描中一次亮出已收到的，之后新来的照常逐条亮出）。
  void _showMoreWifi() {
    if (_showMore) {
      return;
    }
    _showMore = true;
    if (_scanning) {
      _revealShown.addAll(_all.where((item) => item.folded).map((item) => item.ssid));
    }
    final raw = _raw;
    if (raw != null) {
      _apply(raw);
    } else {
      setState(() {});
    }
  }

  /// 搜一个显示一个：[all] 是最新整理好的完整列表（去重、分频段、排序），只逐条亮出当前该显示的部分（未展开时不含 5G）。
  /// 已亮出的跟着刷新信号与位置，没亮出的立即亮一条（定时器空闲时），其余每隔 [_revealInterval] 按顺序再亮一条。
  void _reveal(List<WifiScanItem> all) {
    _all = all;
    _revealAll = _visible(all);
    if (_revealTimer != null) {
      _renderRevealed();
      return;
    }
    _revealNext();
  }

  void _revealNext() {
    _revealTimer = null;
    if (!mounted) {
      return;
    }
    final pending = _revealAll.where((item) => !_revealShown.contains(item.ssid)).toList();
    if (pending.isEmpty) {
      // 没有新的可亮：已亮出的照样按最新信号、排序、标注刷新（如手机 WiFi 名称晚到）
      _renderRevealed();
      return;
    }
    _revealShown.add(pending.first.ssid);
    _renderRevealed();
    if (pending.length > 1) {
      _revealTimer = Timer(_revealInterval, _revealNext);
    }
  }

  void _renderRevealed() {
    if (mounted) {
      setState(() => _list = _revealAll.where((item) => _revealShown.contains(item.ssid)).toList());
    }
  }

  void _resetReveal() {
    _revealTimer?.cancel();
    _revealTimer = null;
    _revealAll = const [];
    _revealShown.clear();
  }

  /// 列表出来后即可重新搜索（不必等后台收尾）；连接设备、一条都没出来时不响应。
  void _rescan() {
    if (!_scanning || _list.isNotEmpty) {
      unawaited(_scan());
    }
  }

  Future<void> _scan() async {
    final l10n = AppL10n.of(context);
    final seq = ++_scanSeq;
    bool current() => mounted && _scanSeq == seq;
    _resetReveal();
    final target = WifiProvision.target;
    if (target == null || target.bleRemoteId.isEmpty) {
      setState(() {
        _scanning = false;
        _list = const [];
        _tip = l10n.wifiTargetExpired;
      });
      return;
    }
    _remoteId = target.bleRemoteId;
    // ① 蓝牙连接设备（从搜索页进来时已连上，这里直接复用；断了就重连）
    setState(() {
      _scanning = true;
      _connecting = true;
      _tip = '';
      _list = const [];
      _raw = null;
      _all = const [];
      _showMore = false;
    });
    BlufiSession session;
    try {
      await BleController.instance.stopScan();
      session = await Blufi.connect(target.bleRemoteId);
    } catch (error) {
      debugPrint('[WiFi列表] 蓝牙连接设备失败 $error');
      if (current()) {
        setState(() {
          _scanning = false;
          _tip = l10n.wifiListConnectFailed;
        });
      }
      return;
    }
    if (!current()) {
      return;
    }

    // ② 设备扫描附近 WiFi：每回一批就交给逐条显示（搜一个显示一个），扫描结束前头部不再挂转圈
    setState(() => _connecting = false);
    // 耗时日志（2026-11-11）：发出扫描指令到每一批回来各用了多久，真机日志据此区分慢在设备扫描还是别处
    final watch = Stopwatch()..start();
    var batches = 0;
    List<BlufiWifi>? list;
    try {
      list = await session.scanWifi(
        _scanTimeout,
        onBatch: (all) {
          if (!current()) {
            return;
          }
          batches++;
          debugPrint('[WiFi列表] 第 $batches 批，累计 ${all.length} 条，距发出扫描 ${watch.elapsedMilliseconds}ms');
          _apply(all);
        },
      );
    } on BlufiException catch (error) {
      debugPrint('[WiFi列表] 设备扫描失败 $error，距发出扫描 ${watch.elapsedMilliseconds}ms');
      if (current()) {
        // 设备报的错（带 code：扫描失败、要求加密、断开等）告诉用户；写指令本身失败给通用提示
        setState(() {
          _scanning = false;
          _tip = error.code != null ? l10n.wifiScanDeviceError(error.message) : l10n.wifiScanSendFailed;
        });
      }
      return;
    } catch (error) {
      debugPrint('[WiFi列表] 发送扫描指令失败 $error');
      if (current()) {
        setState(() {
          _scanning = false;
          _tip = l10n.wifiScanSendFailed;
        });
      }
      return;
    }
    if (!current()) {
      return;
    }
    if (list == null) {
      debugPrint('[WiFi列表] 设备未返回 WiFi 列表，等了 ${watch.elapsedMilliseconds}ms');
      _resetReveal();
      setState(() {
        _scanning = false;
        _tip = l10n.wifiScanNoList;
      });
      return;
    }
    final items = buildWifiScanList(list, phoneSsid: _phoneSsid);
    debugPrint('[WiFi列表] 设备返回 ${list.length} 条（$batches 批），整理后 ${items.length} 个网络'
        '（5G ${items.where((item) => item.folded).length} 个），含收尾等待共 ${watch.elapsedMilliseconds}ms');
    // 收尾：还没逐条亮出的一次补齐（最后一批后已等 5 秒，正常早已亮完）；只扫到 5G 时默认列表为空，不出「没有搜到」
    _resetReveal();
    setState(() {
      _scanning = false;
      _raw = list;
      _all = items;
      _list = _visible(items);
      _tip = items.isEmpty ? l10n.wifiScanNo24G : '';
    });
  }

  void _goConfig(String ssid) {
    Navigator.of(context).push<void>(
      AppPageRoute(builder: (_) => WifiConfigPage(state: widget.state, initialSsid: ssid)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return FigmaScreen(
      title: l10n.wifiListTitle,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          // 顶部「设备仅支持 2.4G WiFi 配网」提示条：10-27 去掉、10-29 恢复，2026-11-05 再次去掉（同小程序）
          // 搜不到时的手动入口：灰字，点击进账号密码页手动填名称
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _goConfig(''),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 10, 0, 3),
              child: Text(
                l10n.wifiManualHint,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF8B9098), fontSize: 13),
              ),
            ),
          ),
          // 频段建议（2026-11-30 产品要求，同小程序 .wifi-band-hint）：紧跟手动输入入口下方，同样灰字，不可点
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              l10n.wifiBandHint,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF8B9098), fontSize: 13),
            ),
          ),
          FigmaGlassCard(
            borderRadius: 16,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.wifiListHead,
                        style: const TextStyle(
                          color: Color(0xFF2A2D32),
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    // 列表出来后头部即换成「重新搜索」，不再挂着转圈（2026-11-11）
                    if (!_scanning || _list.isNotEmpty)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _rescan,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Image.asset(
                                'assets/images/refresh-icon.png',
                                width: 16,
                                height: 16,
                                errorBuilder: (context, error, stackTrace) => const Icon(
                                  Icons.refresh_rounded,
                                  size: 16,
                                  color: Color(0xFFFF6A24),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                l10n.wifiRescan,
                                style: const TextStyle(color: Color(0xFFFF6A24), fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                // 只在一条都还没收到时转圈；收到后由下面的列表逐条亮出（搜一个显示一个）
                if (_scanning && _list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const WifiMiniSpinner(size: 14),
                        const SizedBox(width: 8),
                        Text(
                          _connecting ? l10n.wifiConnectingDevice : l10n.wifiSearchingNetwork,
                          style: const TextStyle(color: Color(0xFF8B9098), fontSize: 13),
                        ),
                      ],
                    ),
                  )
                else if (!_scanning && _tip.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      _tip,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFF8B9098), fontSize: 13, height: 1.4),
                    ),
                  ),
                // 点一行即选中该网络，直接进账号密码页。每行按 ssid 保留状态：新出现的行淡入一次，
                // 已显示的行刷新信号 / 排序时不重播（2026-11-11）
                for (var i = 0; i < _list.length; i++)
                  _WifiRowFadeIn(
                    key: ValueKey<String>(_list[i].ssid),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (i > 0) const Divider(height: 1, color: Color(0x14000000)),
                        InkWell(
                          onTap: () => _goConfig(_list[i].ssid),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Row(
                              children: [
                                // 与小程序同一枚图标（badge-wifi.svg，见 wifi_glyphs.dart）
                                const WifiBadgeGlyph(size: 20),
                                const SizedBox(width: 10),
                                // 名称 + 标签：名称过长省略号，标签紧跟名称不被挤掉（2026-11-30）
                                Expanded(
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          _list[i].ssid,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(color: Color(0xFF2A2D32), fontSize: 15),
                                        ),
                                      ),
                                      // 双频合一橙色、当前连接绿色；展开的 5G 不加标识（同小程序）
                                      if (_list[i].band == WifiBand.dual)
                                        _WifiTag(text: l10n.wifiTagDualBand, color: const Color(0xFFFF6421)),
                                      if (_list[i].current)
                                        _WifiTag(text: l10n.wifiTagConnected, color: const Color(0xFF0E9F87)),
                                    ],
                                  ),
                                ),
                                // 信号强度：信号格（与搜索设备列表同一组件）
                                SignalBars(level: rssiToBars(_list[i].rssi), small: false),
                                const SizedBox(width: 8),
                                const Icon(Icons.chevron_right_rounded, size: 18, color: Color(0xFFB7BBC0)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                // 查看更多（2026-11-30，同小程序 .wifi-more）：有收起的 5G 且未展开时显示在列表末尾，
                // 点开后 5G 接在后面，本轮不再收起
                if (_moreCount > 0 && !_showMore)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _showMoreWifi,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            l10n.wifiShowMore,
                            style: const TextStyle(color: Color(0xFF5C6470), fontSize: 13),
                          ),
                          const SizedBox(width: 2),
                          const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: Color(0xFF5C6470)),
                        ],
                      ),
                    ),
                  ),
                // 手动输入：橙字居中，列表下方；列表出来即显示（2026-11-11）
                if (!_scanning || _list.isNotEmpty)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _goConfig(''),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        l10n.wifiManualInput,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFFFF6A24),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// 名称后的小标签（2026-11-30，同小程序 .wifi-item__tag）：描边 + 浅底，颜色由 [color] 定。
class _WifiTag extends StatelessWidget {
  const _WifiTag({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 0.5),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: TextStyle(color: color, fontSize: 10, height: 1.4)),
    );
  }
}

/// 新出现的 WiFi 行淡入下滑一次（2026-11-11 搜一个显示一个，同小程序 `.wifi-item` 的 wifiItemIn）。
/// 行按 ssid 作 key：已显示的行刷新信号 / 排序时保留状态，不重播。
class _WifiRowFadeIn extends StatelessWidget {
  const _WifiRowFadeIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, -6 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}

/// 「i 设备仅支持 2.4G WiFi 配网」提示行（选择 WiFi / 账号密码两页共用）。
class WifiTipRow extends StatelessWidget {
  const WifiTipRow({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 14,
          height: 14,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: Color(0xFFFF8A3D), shape: BoxShape.circle),
          child: const Text(
            'i',
            style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700, height: 1),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(color: Color(0xFF5E6470), fontSize: 13),
          ),
        ),
      ],
    );
  }
}
