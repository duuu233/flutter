part of 'home_page.dart';

/// 首页主视图（未进入绑定流程时显示，即 `_bindMode == none`），同小程序 `pages/home` 新版。
///
/// 自上而下：标语区（标志、「呈现美好」、星宝、添加设备）→ 设备卡（已绑定为轮播 + 指示条，未绑定为绑定引导）
/// → 2×2 入口宫格 → 底栏。底栏在滚动区外，「我的」入口始终可见。
///
/// 纵向：各块高度固定，富余高度先把三处留白（标语区、设备卡与宫格之间、宫格与底栏之间）一起撑到标准值，
/// 还有剩余再平分给前两处；指示条在设备卡与宫格之间居中。屏幕太矮装不下时整页滚动。
class _HomeMainView extends StatelessWidget {
  const _HomeMainView({
    required this.activeDevice,
    required this.devices,
    required this.onBindDevice,
    required this.onAddDevice,
    required this.onDeviceChanged,
    required this.onOpenDevices,
    required this.onOpenDeviceCard,
    required this.onConnectDevice,
    required this.onUpload,
    required this.onOpenAi,
    required this.onOpenGallery,
    required this.onOpenMine,
  });

  /// 当前展示的设备；为空表示未绑定场景。
  final DeviceItem? activeDevice;
  final List<DeviceItem> devices;

  /// 未绑定场景点设备卡。
  final VoidCallback onBindDevice;

  /// 点右上角「添加设备」。
  final VoidCallback onAddDevice;

  /// 首页设备轮播切换。
  final ValueChanged<DeviceItem> onDeviceChanged;

  /// 宫格「我的设备」：进设备列表。
  final VoidCallback onOpenDevices;

  /// 点设备卡：直接进这台的设备详情。
  final ValueChanged<DeviceItem> onOpenDeviceCard;

  /// 未连接时点卡内「连接蓝牙」。
  final ValueChanged<DeviceItem> onConnectDevice;

  /// 宫格「上传照片」：检查设备后选拍照 / 相册 / 官方图库。
  final VoidCallback onUpload;
  final VoidCallback onOpenAi;
  final VoidCallback onOpenGallery;

  /// 点击底部「我的」Tab。
  final VoidCallback onOpenMine;

  // 2026-12-28 产品要求设备卡、宫格和底栏整体下移一点：标语区加高，宫格到底栏由设计稿的 30 收到 24。

  /// 设备卡与宫格之间的留白：最小、标准（设计稿）、最大。
  static const double _minCardGap = 20;
  static const double _normalCardGap = 58;
  static const double _maxCardGap = 100;

  /// 标语区在最小高度之外多出的留白（内容始终在里面上下居中）：标准、最大。
  static const double _normalTopGap = 24;
  static const double _maxTopGap = 60;

  /// 宫格到底栏：最小、标准。
  static const double _minGridToTab = 14;
  static const double _normalGridToTab = 24;

  /// 按富余高度 [spare] 分配三处留白。
  static ({double top, double card, double tab}) _gapsFor(double spare) {
    const toNormal =
        _normalTopGap +
        (_normalCardGap - _minCardGap) +
        (_normalGridToTab - _minGridToTab);
    final t = math.min(1.0, spare / toNormal);
    final rest = math.max(0.0, spare - toNormal) / 2;
    return (
      top: math.min(_maxTopGap, _normalTopGap * t + rest),
      card: math.min(
        _maxCardGap,
        _minCardGap + (_normalCardGap - _minCardGap) * t + rest,
      ),
      tab: _minGridToTab + (_normalGridToTab - _minGridToTab) * t,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    // 两个灰度开关保留：App 改动要发版过审，应急下线时对应的卡整张不渲染
    final entries = <_HomeEntry>[
      (
        title: l10n.homeEntryUploadTitle,
        iconAsset: 'assets/images/icon-image-add.png',
        onTap: onUpload,
      ),
      if (kAiEntryEnabled)
        (
          title: l10n.homeEntryAiTitle,
          iconAsset: 'assets/images/icon-magic-wand.png',
          onTap: onOpenAi,
        ),
      if (kGalleryEntryEnabled)
        (
          title: l10n.tabGallery,
          iconAsset: 'assets/images/icon-gallery.png',
          onTap: onOpenGallery,
        ),
      (
        title: l10n.devMyDevicesTitle,
        iconAsset: 'assets/images/icon-trend.png',
        onTap: onOpenDevices,
      ),
    ];
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final fixed =
                  _HomeHero.minHeight +
                  _kDeviceAreaHeight -
                  _kDeviceCardShadowRoom +
                  _minCardGap +
                  _HomeEntryGrid.heightOf(entries.length) +
                  _minGridToTab;
              final spare = math.max(0.0, constraints.maxHeight - fixed);
              final gaps = _gapsFor(spare);
              return SingleChildScrollView(
                child: Column(
                  children: [
                    _HomeHero(
                      height: _HomeHero.minHeight + gaps.top,
                      onAddDevice: onAddDevice,
                    ),
                    ..._deviceArea(gaps.card),
                    _HomeEntryGrid(entries: entries),
                    SizedBox(height: gaps.tab),
                  ],
                ),
              );
            },
          ),
        ),
        NuiTabBar(
          active: NuiTab.home,
          homeLabel: l10n.tabHome,
          mineLabel: l10n.tabMine,
          onSelect: (_) => onOpenMine(),
        ),
        SizedBox(height: NuiTabBar.bottomInset(context)),
      ],
    );
  }

  /// 设备卡及其下方留白，两种场景等高，宫格位置一致。
  List<Widget> _deviceArea(double cardGap) {
    final active = activeDevice;
    if (active == null) {
      return [
        _UnboundDeviceCard(onTap: onBindDevice),
        SizedBox(height: cardGap - _kDeviceCardShadowRoom),
      ];
    }
    return [
      _DeviceCarousel(
        devices: devices,
        activeDeviceId: active.id,
        gapBelow: cardGap,
        onChanged: onDeviceChanged,
        onOpenDevice: onOpenDeviceCard,
        onConnectDevice: onConnectDevice,
      ),
    ];
  }
}
