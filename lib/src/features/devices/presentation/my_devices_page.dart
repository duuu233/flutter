import 'package:flutter/material.dart';

import 'package:BoltStar/src/shared/widgets/app_widgets.dart';
import 'package:BoltStar/src/shared/widgets/device_name_dialog.dart';
import 'package:BoltStar/src/shared/widgets/figma_common.dart';
import 'package:BoltStar/src/shared/widgets/new_ui.dart';
import '../../../shared/l10n/app_l10n.dart';
import '../../../device/device_thumb.dart';
import '../../wifi/presentation/wifi_device_detail_page.dart' show WifiActionBar;
import '../../wifi/wifi_l10n.dart';
import '../../wifi/wifi_status.dart';
import '../../wifi/wifi_widgets.dart';

/// 我的设备列表页面，对应 UI 稿「我的设备」。
///
/// 2026-12-11（同小程序）：不再区分 WiFi版 / 蓝牙版（去掉 2026-11-06 起的 Tab），所有设备一个列表，
/// 在线的在上面——顺序由上层排好（见 `devices_page.dart` 的 `_sortedDevices`），本页按传入顺序渲染。
///
/// 设备的连接/断开、重命名均为本地伪逻辑（演示用），接入真实蓝牙能力时把
/// [_toggleConnection] / [_rename] 内部替换为实际接口调用即可。
class MyDevicesPage extends StatefulWidget {
  const MyDevicesPage({
    super.key,
    this.devices,
    this.loading = false,
    this.loadError = false,
    this.onRefresh,
    this.onAddDevice,
    this.onOpenDetail,
    this.onCast,
    this.onConnect,
    this.onDisconnect,
    this.onRename,
    this.promotedDeviceId = '',
    this.onWifiCast,
    this.onWifiSlideshow,
  });

  final List<MyDeviceOverview>? devices;

  /// WiFi 版卡片的「投屏」「轮播设置」（同步小程序 main-wifi；V1.4 更新说明 1.5：原「刷新状态」改为「轮播设置」，
  /// 状态随进页、状态推送与长连接重连自动重查）。
  final ValueChanged<String>? onWifiCast;
  final ValueChanged<String>? onWifiSlideshow;

  /// 设备列表首屏是否仍在加载。true 时显示 loading，不显示「暂无设备」空态——
  /// 否则接口返回前必然先闪一次空列表（对齐小程序 device/list 的 `loading:true` 门控）。
  final bool loading;

  /// 最近一次刷新是否失败：为 true 且列表为空时显示「加载失败 + 重试」，
  /// 而非误导性的「暂无设备」空态。
  final bool loadError;

  /// 下拉刷新 / 失败重试的回调（由上层接 `state.refreshDevices`）。
  final Future<void> Function()? onRefresh;
  final VoidCallback? onAddDevice;
  final ValueChanged<String>? onOpenDetail;
  final ValueChanged<String>? onCast;
  final ValueChanged<String>? onConnect;
  final ValueChanged<String>? onDisconnect;

  /// 重命名回调：(设备 id, 新名称)。由上层接 `state.renameDevice` 走真实接口。
  final void Function(String id, String name)? onRename;

  /// 刚被切换成「已连接」、需要播一次上移入场动效的设备 id（需求第 6 项）。
  /// 由上层在连接目标变化时置起、560ms 后清空（见 `devices_page.dart`）。
  final String promotedDeviceId;

  @override
  State<MyDevicesPage> createState() => _MyDevicesPageState();
}

class MyDeviceOverview {
  MyDeviceOverview({
    required this.id,
    required this.name,
    required this.connected,
    required this.battery,
    this.thumbAsset = DeviceThumb.defaultAsset,
    this.wifi = false,
    this.wifiStatus = WifiDeviceStatus.loading,
    this.sizeModel = '',
    this.serialNumber = '',
    this.wifiSlideshowOn = false,
  });

  final String id;
  String name;
  bool connected;
  String battery;

  /// 设备图（按机型区分，见 [DeviceThumb]）。
  final String thumbAsset;

  /// WiFi 版（按所属产品广播 ID 认）：不走蓝牙，状态取 [wifiStatus]（IoT 云端）。
  final bool wifi;
  final WifiDeviceStatus wifiStatus;

  /// 后台产品配置的尺寸型号（如「5.89寸」）与设备ID：名称下一行「尺寸 · 设备ID xxx」（同小程序 2026-10-27，
  /// 只显示尺寸、不带 WiFi版 / 蓝牙版；没配显示「--寸」）。
  final String sizeModel;
  final String serialNumber;

  /// WiFi 版轮播开启中（2026-11-02，strategy.running）：「轮播设置」旁显示绿点 +「轮播中」。
  final bool wifiSlideshowOn;

  MyDeviceOverview copy() => MyDeviceOverview(
    id: id,
    name: name,
    connected: connected,
    battery: battery,
    thumbAsset: thumbAsset,
    wifi: wifi,
    wifiStatus: wifiStatus,
    sizeModel: sizeModel,
    serialNumber: serialNumber,
    wifiSlideshowOn: wifiSlideshowOn,
  );
}

class _MyDevicesPageState extends State<MyDevicesPage> {
  // 列表数据以上层传入的 `widget.devices` 为准（单一数据源）；未传入时为空列表（不再用演示数据）。
  List<MyDeviceOverview> get _devices => widget.devices ?? const [];

  /// 设备列表滚动位置：新连上的设备排到第一张时要平滑滚回顶部（对齐小程序 2026-11-02）。
  final ScrollController _scroll = ScrollController();

  /// 左右边距放在各块自己身上、不交给 [FigmaScreen]：列表视口占满屏宽，卡片投影才不会被裁掉。
  static const _inset = EdgeInsets.symmetric(horizontal: 22.5);

  @override
  void didUpdateWidget(MyDevicesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // promotedDeviceId 由空变为某台 = 连接设备刚切换、那台已被排到第一张并开始播上移动效；
    // 用户停在列表下方时看不到它，所以同时把列表平滑滚回顶部。
    final promoted = widget.promotedDeviceId;
    if (promoted.isNotEmpty && promoted != oldWidget.promotedDeviceId) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToTop());
    }
  }

  void _scrollToTop() {
    if (!mounted || !_scroll.hasClients || _scroll.offset <= 0) {
      return;
    }
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final failed = _devices.isEmpty && widget.loadError;
    return FigmaScreen(
      title: l10n.devMyDevicesTitle,
      nuiTitle: true,
      scrollable: false,
      bodyPadding: EdgeInsets.zero,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          // 左「共 N 台设备」、右添加按钮，同一行；添加按钮常驻
          if (!widget.loading && !failed)
            Padding(
              padding: _inset,
              child: Row(
                children: [
                  Expanded(
                    child: _devices.isEmpty
                        ? const SizedBox.shrink()
                        : Text(
                            l10n.devTotalDevices(_devices.length),
                            style: const TextStyle(
                              color: Color(0xFF8E8F94),
                              fontSize: 12,
                              height: 1.2,
                            ),
                          ),
                  ),
                  _AddDeviceButton(onTap: widget.onAddDevice),
                ],
              ),
            ),
          Expanded(
            // 三分支互斥链（loading 优先）：加载中 → 失败重试 → 设备列表 / 空态。
            // 失败且无本地数据时显示「加载失败 + 重试」——断网时不能误显示「暂无设备」。
            child: widget.loading
                ? const PageLoading()
                : failed
                ? PageLoadError(
                    onRetry: () => widget.onRefresh?.call(),
                  )
                : RefreshIndicator(
                    // 下拉刷新：此前数据只在进页时刷新，无手动恢复手段。
                    onRefresh: () async => widget.onRefresh?.call(),
                    color: const Color(0xFFEB5F1B),
                    // 按上层排好的顺序（已连接蓝牙 → 在线 WiFi → 未连接蓝牙 → 离线 WiFi，组内按添加时间，见 sortMyDevices）。
                    child: ListView(
                      controller: _scroll,
                      padding: _inset.copyWith(top: 13, bottom: 24),
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: _deviceCards(context),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  List<Widget> _deviceCards(BuildContext context) {
    final l10n = AppL10n.of(context);
    // 没有设备：默认设备图 + 右下角加号，整块点击进搜索设备页，标题「暂无设备」
    if (_devices.isEmpty) {
      return [
        _EmptyTab(
          title: l10n.devEmptyTitle,
          desc: l10n.devEmptyTabAdd,
          onTap: widget.onAddDevice,
        ),
      ];
    }
    final children = <Widget>[];
    // WiFi 版与蓝牙版在同一个列表里（2026-12-11），各用各的卡片
    for (final device in _devices) {
      if (children.isNotEmpty) {
        children.add(const SizedBox(height: 14));
      }
      if (device.wifi) {
        children.add(
          _WifiDeviceCard(
            key: ValueKey('wifi-card-${device.id}'),
            device: device,
            onOpenDetail: () => widget.onOpenDetail?.call(device.id),
            onRename: () => _rename(device),
            onCast: () => widget.onWifiCast?.call(device.id),
            onSlideshow: () => widget.onWifiSlideshow?.call(device.id),
          ),
        );
        continue;
      }
      children.add(
        _PromotionTransition(
          // key 带上设备 id：列表重排后 Flutter 才不会把动画状态
          // 复用给恰好排在同一位置的另一台设备。
          key: ValueKey('device-card-${device.id}'),
          active: device.id == widget.promotedDeviceId,
          child: _DeviceCard(
            device: device,
            onOpenDetail: () => widget.onOpenDetail?.call(device.id),
            onCast: () => widget.onCast?.call(device.id),
            onRename: () => _rename(device),
            onToggleConnection: () => _toggleConnection(device),
          ),
        ),
      );
    }
    return children;
  }

  void _toggleConnection(MyDeviceOverview device) {
    // 连接态由上层状态维护（state.connectDevice 等会 notify 触发重建）。
    if (device.connected) {
      widget.onDisconnect?.call(device.id);
    } else {
      widget.onConnect?.call(device.id);
    }
  }

  Future<void> _rename(MyDeviceOverview device) async {
    // 统一样式的设备名称弹窗（详情页与绑定成功后的命名引导用的是同一个）。
    final name = await showDeviceNameDialog(
      context,
      initialValue: device.name,
      title: AppL10n.of(context).devDeviceNameTitle,
      thumbAsset: device.thumbAsset,
    );
    if (name != null && name != device.name) {
      // 通过回调走真实接口（上层带保存中 loading）；列表名称由 state 更新后重建。
      widget.onRename?.call(device.id, name);
    }
  }
}

/// 「切换连接设备」时新连上那台的上移入场动效。
///
/// 复刻小程序 `.device-card--promoted` 的 `@keyframes devicePromoted`：
/// 520ms 内从「下方 16px / 缩 0.985 / 半透明」升到位，中途 58% 处轻微过冲（上 3.5px / 1.008）
/// 再回落——用户能看清「这台被提到最上面了」，而不是列表突然重排。
///
/// [active] 由 false→true 时播一次；期间列表若重排，外层的 ValueKey 保证动画跟着设备走。
class _PromotionTransition extends StatefulWidget {
  const _PromotionTransition({
    super.key,
    required this.active,
    required this.child,
  });

  final bool active;
  final Widget child;

  @override
  State<_PromotionTransition> createState() => _PromotionTransitionState();
}

class _PromotionTransitionState extends State<_PromotionTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1, // 默认停在终态：没被提升的卡片不做任何变换
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) {
      _controller.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(_PromotionTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      // child 只建一次，动画每帧只重跑变换（卡片内部有若干 Image.asset，别每帧重建）。
      child: widget.child,
      builder: (context, child) {
        final t = _controller.value;
        if (t >= 1) {
          return child!;
        }
        // 0 → 0.58：16px 上移并轻微过冲到 -3.5px；0.58 → 1：回落到 0。
        final double dy;
        final double scale;
        if (t <= 0.58) {
          final p = Curves.easeOut.transform(t / 0.58);
          dy = 16 + (-3.5 - 16) * p;
          scale = 0.985 + (1.008 - 0.985) * p;
        } else {
          final p = Curves.easeOut.transform((t - 0.58) / 0.42);
          dy = -3.5 + 3.5 * p;
          scale = 1.008 + (1 - 1.008) * p;
        }
        return Opacity(
          opacity: 0.45 + 0.55 * t,
          child: Transform.translate(
            offset: Offset(0, dy),
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
    );
  }
}

/// 添加设备按钮（小程序 `.device-add-btn`，62rpx=31，用 `home-add-icon.png`）。
class _AddDeviceButton extends StatelessWidget {
  const _AddDeviceButton({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFEF7C3A).withValues(alpha: 0.24),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Image.asset(
          'assets/images/home-add-icon.png',
          width: 31,
          height: 31,
          // 图源 936×936，按显示尺寸解码
          cacheWidth: (31 * MediaQuery.devicePixelRatioOf(context)).round(),
          errorBuilder: (context, error, stackTrace) {
            return Container(
              width: 31,
              height: 31,
              decoration: const BoxDecoration(
                color: Color(0xFFFF6A24),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 22,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 没有设备（2026-11-06 同小程序 `.empty-tab`）：默认设备图 + 右下角加号 +「暂无设备」「点击添加设备」，
/// 整块点击进搜索设备页。取代原来全页的「暂无设备 + 添加设备」空态卡片（2026-12-11 去掉 Tab 后只在一台都没有时出现）。
class _EmptyTab extends StatelessWidget {
  const _EmptyTab({required this.title, required this.desc, this.onTap});

  final String title;
  final String desc;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: NuiCard(
          padding: const EdgeInsets.fromLTRB(18, 28, 18, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 180,
                height: 142,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Image.asset(
                        'assets/images/empty_device_art.png',
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) =>
                            const Icon(Icons.photo_library_outlined, color: Color(0xFFEB5F1B), size: 56),
                      ),
                    ),
                    Positioned(
                      right: 18,
                      bottom: 12,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFF661F).withValues(alpha: 0.24),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Image.asset(
                          'assets/images/home-add-icon.png',
                          width: 36,
                          height: 36,
                          cacheWidth: (36 * MediaQuery.devicePixelRatioOf(context)).round(),
                          errorBuilder: (context, error, stackTrace) =>
                              const Icon(Icons.add_circle_rounded, color: Color(0xFFFF6A24), size: 36),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF2D2D2D), fontSize: 16, fontWeight: FontWeight.w700, height: 1.2),
              ),
              const SizedBox(height: 6),
              Text(desc, style: const TextStyle(color: Color(0xFFFF6A20), fontSize: 13, height: 1.2)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 电量百分比文案（如 "80%"）→ `BatteryLevel/battery-{档}.png` 资源路径。
String _batteryIconForLabel(String label) {
  final match = RegExp(r'\d+').firstMatch(label);
  // tryParse：超长数字串（>19 位）会让 int.parse 抛 FormatException。
  final value = (match == null ? 100 : int.tryParse(match.group(0)!) ?? 100)
      .clamp(0, 100);
  const levels = <int>[0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100];
  var nearest = levels.first;
  for (final candidate in levels) {
    if ((candidate - value).abs() < (nearest - value).abs()) {
      nearest = candidate;
    }
  }
  return 'assets/images/BatteryLevel/battery-$nearest.png';
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.device,
    required this.onOpenDetail,
    required this.onCast,
    required this.onRename,
    required this.onToggleConnection,
  });

  final MyDeviceOverview device;
  final VoidCallback onOpenDetail;
  final VoidCallback onCast;
  final VoidCallback onRename;
  final VoidCallback onToggleConnection;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return _DeviceCardFrame(
      device: device,
      onOpenDetail: onOpenDetail,
      onRename: onRename,
      status: [
        Image.asset(
          device.connected
              ? 'assets/images/bluetooth-icon.png'
              : 'assets/images/bluetooth-icon-not.png',
          width: 10,
          height: 13,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) =>
              const SizedBox(width: 10, height: 13),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            device.connected ? l10n.devConnected : l10n.devDisconnected,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: device.connected
                  ? const Color(0xFF287DFF)
                  : const Color(0xFF8E8F94),
              fontSize: 11,
              height: 1.2,
            ),
          ),
        ),
        if (device.connected && device.battery.isNotEmpty) ...[
          const SizedBox(width: 12),
          _CardBattery(label: device.battery),
        ],
      ],
      actions: SizedBox(
        height: 43,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _DeviceActionButton(
                iconAsset: 'assets/images/screen-casting-icon01.png',
                fallbackIcon: Icons.cast_rounded,
                iconWidth: 17,
                iconHeight: 17,
                label: l10n.devCast,
                color: const Color(0xFFEB5F1B),
                onTap: onCast,
              ),
            ),
            const Center(
              child: SizedBox(
                width: 0.5,
                height: 18,
                child: ColoredBox(color: Color(0xFFBCBCBC)),
              ),
            ),
            Expanded(
              child: _DeviceActionButton(
                iconAsset: device.connected
                    ? 'assets/images/disconnect-icon01.png'
                    : 'assets/images/bluetooth-connection.png',
                fallbackIcon: device.connected
                    ? Icons.link_off_rounded
                    : Icons.bluetooth_rounded,
                iconWidth: 15,
                iconHeight: 16,
                label: device.connected
                    ? l10n.devDisconnectShort
                    : l10n.devConnectShort,
                color: device.connected
                    ? const Color(0xFFEB5F1B)
                    : const Color(0xFF2079FC),
                onTap: onToggleConnection,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 设备卡版式，蓝牙版与 WiFi 版共用：上半设备图 + 名称（可改名）+ 尺寸 · 设备ID + 状态行，一条细线，下面一排操作。
///
/// ⚠️ 「进详情」的点击区**只覆盖上半区**，操作栏是它的兄弟节点：原来整卡一个手势、按钮嵌在里面，
/// 实测点按钮会跳去详情页，所以结构上就不让两者重叠。
class _DeviceCardFrame extends StatelessWidget {
  const _DeviceCardFrame({
    required this.device,
    required this.onOpenDetail,
    required this.onRename,
    required this.status,
    required this.actions,
  });

  final MyDeviceOverview device;
  final VoidCallback onOpenDetail;
  final VoidCallback onRename;

  /// 状态行内容（图标、文案、信号、电量）。
  final List<Widget> status;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    return NuiCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpenDetail,
            child: Container(
              constraints: const BoxConstraints(minHeight: 102),
              padding: const EdgeInsets.fromLTRB(25, 4, 18, 4),
              child: Row(
                children: [
                  // 设备图与首页同口径（见 DeviceThumb），不区分连接状态；透明底线稿，不加底色容器
                  Image.asset(
                    device.thumbAsset,
                    width: 52,
                    height: 52,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => const Icon(
                      Icons.photo_library_outlined,
                      color: Color(0xFFEB5F1B),
                      size: 34,
                    ),
                  ),
                  const SizedBox(width: 23),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                device.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF2D2D2D),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            // 点击区 40×40（见 FigmaEditIconButton），图标自带留白，上下不再另加间距
                            FigmaEditIconButton(onTap: onRename),
                          ],
                        ),
                        _SizeIdLine(device: device),
                        const SizedBox(height: 6),
                        Row(children: status),
                        // 名称行为了编辑按钮的点击区有 40 高，文字上方多出约 10；
                        // 下方补同样的高度，整组文字才和左边设备图一起上下居中
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(
                  height: 0.5,
                  child: ColoredBox(color: Color(0xFFBCBCBC)),
                ),
                actions,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 状态行里的电池图标 + 电量。
class _CardBattery extends StatelessWidget {
  const _CardBattery({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          _batteryIconForLabel(label),
          width: 20,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => const Icon(
            Icons.battery_4_bar_rounded,
            size: 14,
            color: Color(0xFF777E88),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF777E88),
            fontSize: 11,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

/// 设备卡底部操作按钮（图标 + 文案）。
class _DeviceActionButton extends StatelessWidget {
  const _DeviceActionButton({
    required this.iconAsset,
    required this.fallbackIcon,
    required this.iconWidth,
    required this.iconHeight,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String iconAsset;
  final IconData fallbackIcon;
  final double iconWidth;
  final double iconHeight;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset(
            iconAsset,
            width: iconWidth,
            height: iconHeight,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) =>
                Icon(fallbackIcon, size: 16, color: color),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 名称下一行「尺寸 · 设备ID xxx」（同小程序 list.wxml `.device-id`）：尺寸没配显示「--寸」，设备ID 为空时只剩尺寸。
class _SizeIdLine extends StatelessWidget {
  const _SizeIdLine({required this.device});

  final MyDeviceOverview device;

  @override
  Widget build(BuildContext context) {
    final size = device.sizeModel.trim().isNotEmpty ? device.sizeModel.trim() : '--寸';
    final id = device.serialNumber.trim();
    return Text(
      id.isEmpty ? size : '$size · ${AppL10n.of(context).devDeviceId} $id',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(color: Color(0xFF8E8F94), fontSize: 11, height: 1.2),
    );
  }
}

/// WiFi 版设备卡（同小程序 list.wxml `device-card--wifi`）：不走蓝牙，状态来自 IoT 设备信息
/// （在线 / 休眠中 / 已关机 / 离线、信号、电量）；按钮：投屏、轮播设置（没有连接 / 断开：WiFi 不经手机蓝牙）。
/// 设备图、改名同蓝牙版。
class _WifiDeviceCard extends StatelessWidget {
  const _WifiDeviceCard({
    super.key,
    required this.device,
    required this.onOpenDetail,
    required this.onRename,
    required this.onCast,
    required this.onSlideshow,
  });

  final MyDeviceOverview device;
  final VoidCallback onOpenDetail;
  final VoidCallback onRename;
  final VoidCallback onCast;
  final VoidCallback onSlideshow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final status = device.wifiStatus;
    final online = status.online;
    final stateColor = switch (status.status) {
      WifiOnlineStatus.online => kWifiGreen,
      WifiOnlineStatus.sleeping => kWifiSleepBlue,
      WifiOnlineStatus.local => kWifiLocalPurple,
      _ => const Color(0xFF9BA2AD),
    };
    final battery = status.battery;
    return _DeviceCardFrame(
      device: device,
      onOpenDetail: onOpenDetail,
      onRename: onRename,
      status: [
        if (status.status == WifiOnlineStatus.loading)
          const WifiMiniSpinner(size: 11)
        else
          Icon(Icons.wifi_rounded, size: 13, color: stateColor),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            status.text(l10n),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: stateColor, fontSize: 11, height: 1.2),
          ),
        ),
        if (online && status.signalBars > 0) ...[
          const SizedBox(width: 12),
          SignalBars(level: status.signalBars),
        ],
        if (battery != null) ...[
          const SizedBox(width: 12),
          _CardBattery(label: '$battery%'),
        ],
      ],
      // 与蓝牙版卡片等高
      actions: SizedBox(
        height: 43,
        child: WifiActionBar(
          castLabel: l10n.devCast,
          slideshowLabel: l10n.wifiSlideshowSettings,
          onCast: onCast,
          onSlideshow: onSlideshow,
          // 轮播中标记只在 running 且设备在线时显示（2026-11-05，同小程序）
          slideshowOn: device.wifiSlideshowOn && online,
        ),
      ),
    );
  }
}
