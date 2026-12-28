part of 'home_page.dart';

// =============================================================================
// 首页系列的展示型（dumb）组件集合：无业务逻辑，只负责画 UI。
// 按使用场景分区：通用控件 / 标语区 / 设备卡 / 入口宫格 / 绑定设备流程。
// 所有控件均为私有，仅供本 home_page 库内部使用。
// 尺寸取自小程序 `pages/home/home.wxss`，rpx ÷ 2 = 这里的逻辑像素。
// =============================================================================

// -----------------------------------------------------------------------------
// 通用控件：跨场景复用（按钮、圆形图标按钮）。
// -----------------------------------------------------------------------------

/// 橙色渐变主按钮（绑定/重新扫描/我知道了等场景的主操作）。
class _GradientButton extends StatelessWidget {
  const _GradientButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 56,
    this.fontSize = 18,
  });

  final String label;
  final VoidCallback onPressed;
  final Widget? icon;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height / 2),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFF7D36), Color(0xFFFF621F)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFEB5F1B).withValues(alpha: 0.26),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(height / 2),
        child: InkWell(
          borderRadius: BorderRadius.circular(height / 2),
          onTap: onPressed,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[icon!, const SizedBox(width: 14)],
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w500,
                    height: 1.2,
                    letterSpacing: label.length <= 4 ? 2 : 1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 半透明圆形图标按钮（绑定流程顶部返回键）。
class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.52),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Icon(icon, color: const Color(0xFF2A2B2B), size: 20),
      ),
    );
  }
}

/// 电量百分比 → `BatteryLevel/battery-{档位}.png` 资源路径（每 10% 一档，就近取整）。
/// 与小程序 `utils/battery.js` 的 getBatteryIcon 一致。
String _batteryIconAsset(int level) {
  final value = level.clamp(0, 100);
  const levels = <int>[0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100];
  var nearest = levels.first;
  for (final candidate in levels) {
    if ((candidate - value).abs() < (nearest - value).abs()) {
      nearest = candidate;
    }
  }
  return 'assets/images/BatteryLevel/battery-$nearest.png';
}

// -----------------------------------------------------------------------------
// 标语区：BoltStar 标志 + 「呈现美好」，右侧星宝与添加设备按钮。
// -----------------------------------------------------------------------------

/// 标语区：标志与标语左对齐，和星宝在同一条横向中线上，整段在状态栏与设备卡之间上下居中；
/// 添加按钮单独放在右上角（2026-12-28 产品要求），不和标志对齐。
class _HomeHero extends StatelessWidget {
  const _HomeHero({required this.height, required this.onAddDevice});

  static const double minHeight = 110.5;

  /// 设备卡上方还有一截投影留白，内容区上边让出同样的高度，看上去才是真居中。
  static const double _top = _kDeviceCardShadowRoom;

  final double height;
  final VoidCallback onAddDevice;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          // 右边让出星宝与添加按钮；英文 / 日文标语更长，放不下时整组等比缩小
          Positioned(
            left: 28,
            top: _top,
            right: 164,
            bottom: 0,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Image.asset(
                    'assets/images/logo.png',
                    width: 99,
                    height: 20,
                    fit: BoxFit.contain,
                    // 图比框略窄，不靠左的话左边会空出约 2
                    alignment: Alignment.centerLeft,
                    semanticLabel: 'BoltStar',
                  ),
                  const SizedBox(height: 12),
                  // 字形左侧自带约 1 的空白，左移后笔画才与标志左缘对齐
                  Transform.translate(
                    offset: const Offset(-1, 0),
                    child: Text(
                      AppL10n.of(context).splashSlogan,
                      key: const Key('home-title'),
                      maxLines: 1,
                      style: _HomeTextStyles.slogan,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: _top,
            right: 80,
            bottom: 0,
            child: Center(
              widthFactor: 1,
              child: Image.asset(
                'assets/images/home-mascot.png',
                width: 74,
                height: 74,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ),
          ),
          Positioned(
            top: 0,
            // 热区 44、图标 24：图标右缘落在 18，与下面卡片的右缘对齐
            right: _kHomeInset - 10,
            child: _HomeAddButton(onTap: onAddDevice),
          ),
        ],
      ),
    );
  }
}

/// 右上角「添加设备」：图标 24，热区 44。
class _HomeAddButton extends StatelessWidget {
  const _HomeAddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: AppL10n.of(context).homeBindDevice,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Image.asset(
              'assets/images/home-add-icon.png',
              width: 24,
              height: 24,
              // 图源 936×936，按显示尺寸解码
              cacheWidth: (24 * MediaQuery.devicePixelRatioOf(context)).round(),
              errorBuilder: (context, error, stackTrace) => const Icon(
                Icons.add_circle_rounded,
                color: Color(0xFFFF7D36),
                size: 24,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 设备卡：左半设备图、右半名称 / 类型尺寸 / 状态 / 电量；未绑定时同一版式放绑定引导。
// -----------------------------------------------------------------------------

/// 设备卡、宫格的左右边距，与「我的」页一致，改一处要一起改。
const double _kHomeInset = 18;

/// 设备卡高。
const double _kDeviceCardHeight = 142;

/// 卡片上下为投影留的透明区。轮播视口高 = 卡高 + 两倍本值，投影才不会被视口裁掉。
const double _kDeviceCardShadowRoom = 6;

/// 轮播视口（未绑定时是同高的占位）。
const double _kDeviceAreaHeight =
    _kDeviceCardHeight + _kDeviceCardShadowRoom * 2;

/// 设备轮播：左右滑动切换已绑定的多台设备，下面是指示条。
class _DeviceCarousel extends StatefulWidget {
  const _DeviceCarousel({
    required this.devices,
    required this.activeDeviceId,
    required this.gapBelow,
    required this.onChanged,
    required this.onOpenDevice,
    required this.onConnectDevice,
  });

  /// 设备卡可见下沿到宫格的距离，指示条在里面上下居中。
  final double gapBelow;
  final List<DeviceItem> devices;
  final String activeDeviceId;
  final ValueChanged<DeviceItem> onChanged;

  /// 点卡片：带上点的是哪台，直接进这台的设备详情（2026-12-11 同小程序；原 2026-11-12 起进设备列表并停在对应 Tab）。
  final ValueChanged<DeviceItem> onOpenDevice;
  final ValueChanged<DeviceItem> onConnectDevice;

  @override
  State<_DeviceCarousel> createState() => _DeviceCarouselState();
}

class _DeviceCarouselState extends State<_DeviceCarousel> {
  late int _index;
  late int _page;
  late final PageController _controller;

  @override
  void initState() {
    super.initState();
    _index = _indexFor(widget.activeDeviceId);
    _page = _initialPage(_index);
    _controller = PageController(initialPage: _page);
  }

  int _initialPage(int index) {
    if (widget.devices.length <= 1) {
      return index;
    }
    return widget.devices.length * 1000 + index;
  }

  int _indexFor(String id) {
    final index = widget.devices.indexWhere((device) => device.id == id);
    return index < 0 ? 0 : index;
  }

  @override
  void didUpdateWidget(covariant _DeviceCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.devices.isEmpty) {
      _index = 0;
      return;
    }
    final next = _indexFor(widget.activeDeviceId);
    final deviceCountChanged =
        oldWidget.devices.length != widget.devices.length;
    if ((next != _index || deviceCountChanged) &&
        next < widget.devices.length) {
      _index = next;
      _page = deviceCountChanged
          ? _initialPage(next)
          : _nearestPage(next, widget.devices.length);
      if (_controller.hasClients) {
        // didUpdateWidget 处于 build/element 更新阶段，而 jumpToPage 会**同步**派发
        // onPageChanged → onChanged(selectDevice) → notifyListeners，等于在构建期给
        // 根部 AnimatedBuilder 这个祖先 markNeedsBuild（debug 直接断言红屏、release
        // 产生不一致帧）。推迟到本帧结束后再跳，语义不变。
        final page = _page;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _controller.hasClients) {
            _controller.jumpToPage(page);
          }
        });
      }
    }
  }

  int _nearestPage(int index, int count) {
    var target = _page - (_page % count) + index;
    if (target - _page > count / 2) {
      target -= count;
    } else if (_page - target > count / 2) {
      target += count;
    }
    return target;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: _kDeviceAreaHeight,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.devices.length == 1 ? 1 : null,
            onPageChanged: (page) {
              // 卫语句：devices 为空时 `% 0` 直接抛错。当前上游仅在有设备时渲染轮播，
              // 但解绑全部设备的边界时序不赌上游。
              if (widget.devices.isEmpty) {
                return;
              }
              _page = page;
              final index = page % widget.devices.length;
              setState(() => _index = index);
              widget.onChanged(widget.devices[index]);
            },
            itemBuilder: (context, page) => _HomeCardFrame(
              child: _ConnectedDeviceCard(
                device: widget.devices[page % widget.devices.length],
                onOpenDevices: () => widget.onOpenDevice(
                  widget.devices[page % widget.devices.length],
                ),
                onConnect: () => widget.onConnectDevice(
                  widget.devices[page % widget.devices.length],
                ),
              ),
            ),
          ),
        ),
        // 视口下沿比卡片可见下沿低一截投影留白：高度与底部内缩各扣一份，指示条才是真居中
        SizedBox(
          height: widget.gapBelow - _kDeviceCardShadowRoom,
          child: Padding(
            padding: const EdgeInsets.only(bottom: _kDeviceCardShadowRoom),
            child: Center(
              child: _CarouselDots(
                count: widget.devices.length,
                activeIndex: _index,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 设备卡的外框：左右边距、投影留白与白卡。
class _HomeCardFrame extends StatelessWidget {
  const _HomeCardFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: _kHomeInset,
        vertical: _kDeviceCardShadowRoom,
      ),
      child: NuiCard(height: _kDeviceCardHeight, child: child),
    );
  }
}

/// 卡内版式：左 150 定宽放图，浅橙竖线，右侧信息取剩余宽度、上下居中。尺寸与小程序首页设备卡一致。
///
/// 名称再长也挤不动左边的图（右侧省略）；系统字号调大、内容高过卡片时右侧整组等比缩小。
class _HomeCardBody extends StatelessWidget {
  const _HomeCardBody({required this.image, required this.children});

  final Widget image;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 150, child: Center(child: image)),
        const SizedBox(
          width: 0.5,
          height: 55,
          child: ColoredBox(color: Color(0xFFFFAC6F)),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 8, 12, 8),
            child: LayoutBuilder(
              builder: (context, constraints) => FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: constraints.maxWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: children,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ConnectedDeviceCard extends StatelessWidget {
  const _ConnectedDeviceCard({
    required this.device,
    required this.onOpenDevices,
    required this.onConnect,
  });

  final DeviceItem device;
  final VoidCallback onOpenDevices;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    // 「进设备详情」的手势层压在内容**下方**，卡内「连接蓝牙」按钮(opaque)自己拦截点击；内容层其余部分
    // 不吃点击，会落到手势层上。不用「整卡 GestureDetector 外层包裹」：那样与按钮的手势嵌套竞争，
    // 点「连接蓝牙」可能反而跳进详情（曾有用户反馈）。
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpenDevices,
        ),
        _HomeCardBody(
          image: IgnorePointer(
            child: Image.asset(
              device.thumbAsset,
              width: 64,
              height: 64,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => const Icon(
                Icons.photo_library_outlined,
                color: Color(0xFFFF5D00),
                size: 48,
              ),
            ),
          ),
          children: [
            IgnorePointer(
              child: Text(
                device.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _HomeTextStyles.deviceCardTitle,
              ),
            ),
            const SizedBox(height: 6),
            // 类型 + 尺寸标签：与搜索列表同款「WiFi版·5.89寸 / 蓝牙版·5.89寸」，没配尺寸显示 --寸。
            // 设计稿没有这枚标签，按产品已定的口径保留；标签前不放图标（状态行已有）。
            IgnorePointer(
              child: CommBadge(
                showIcon: false,
                wifi: device.isWifi,
                text:
                    '${device.isWifi ? l10n.wifiBadge : l10n.bleBadge}'
                    '·${device.sizeModel.trim().isNotEmpty ? device.sizeModel.trim() : '--寸'}',
              ),
            ),
            const SizedBox(height: 7),
            // WiFi 版：不走蓝牙，显示云端在线状态与电量，没有「连接蓝牙」
            if (device.isWifi)
              IgnorePointer(child: _WifiCardStatus(deviceId: device.id))
            else ...[
              IgnorePointer(
                child: _HomeStatusRow(
                  icon: Image.asset(
                    device.connected
                        ? 'assets/images/bluetooth-icon.png'
                        : 'assets/images/bluetooth-icon-not.png',
                    width: 14,
                    height: 14,
                    fit: BoxFit.contain,
                  ),
                  text: device.connected
                      ? l10n.homeConnected
                      : l10n.homeDisconnected,
                  // 已连接文字保持深色，区分靠前面的蓝色图标；未连接整行灰
                  color: device.connected ? null : const Color(0xFF8E8F94),
                ),
              ),
              if (device.connected) ...[
                const SizedBox(height: 6),
                // 电量只在已连接时展示；读不到时 batteryLabel 为 --，不画电池图标
                IgnorePointer(
                  child: _HomeBatteryRow(
                    label: device.batteryLabel,
                    level: device.hasBatteryReading
                        ? device.batteryLevel
                        : null,
                  ),
                ),
              ] else ...[
                const SizedBox(height: 8),
                _HomeConnectButton(onTap: onConnect),
              ],
            ],
          ],
        ),
      ],
    );
  }
}

/// 设备卡里的「图标 + 状态文字」一行。
class _HomeStatusRow extends StatelessWidget {
  const _HomeStatusRow({required this.icon, required this.text, this.color});

  final Widget icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        icon,
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _HomeTextStyles.deviceMeta.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

/// 设备卡里的电量一行；[level] 为空（读不到）时只显示文字。
class _HomeBatteryRow extends StatelessWidget {
  const _HomeBatteryRow({required this.label, this.level});

  final String label;
  final int? level;

  @override
  Widget build(BuildContext context) {
    final value = level;
    return Row(
      children: [
        if (value != null) ...[
          Image.asset(
            _batteryIconAsset(value),
            width: 18,
            height: 10,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => const Icon(
              Icons.battery_2_bar_rounded,
              color: Color(0xFFFF6A24),
              size: 14,
            ),
          ),
          const SizedBox(width: 5),
        ],
        Text(label, style: _HomeTextStyles.deviceBattery),
      ],
    );
  }
}

/// 首页 WiFi 版设备卡的状态（同小程序 home.wxml `wifi-status`）：WiFi 图标 + 在线 / 休眠中 / 已关机 / 离线 / 查询中，
/// 下一行接电量（在线且读得到才有）。状态来自 [WifiStatusStore]，单独监听，不随设备列表整页重建。
class _WifiCardStatus extends StatelessWidget {
  const _WifiCardStatus({required this.deviceId});

  final String deviceId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: WifiStatusStore.instance,
      builder: (context, _) {
        final status = WifiStatusStore.instance.of(deviceId);
        final battery = status.battery;
        // 在线青绿（与 WiFi版 角标同色），休眠中蓝，本地模式紫，离线 / 关机 / 未知 / 查询中灰
        final color = switch (status.status) {
          WifiOnlineStatus.online => kWifiGreen,
          WifiOnlineStatus.sleeping => kWifiSleepBlue,
          WifiOnlineStatus.local => kWifiLocalPurple,
          _ => const Color(0xFF8E8F94),
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _HomeStatusRow(
              icon: Icon(Icons.wifi_rounded, size: 14, color: color),
              text: status.text(AppL10n.of(context)),
              color: color,
            ),
            if (battery != null) ...[
              const SizedBox(height: 6),
              _HomeBatteryRow(label: '$battery%', level: battery),
            ],
          ],
        );
      },
    );
  }
}

/// 未连接时的主操作「连接蓝牙」。蓝色＝连接已有设备，橙色（[_UnboundDeviceCard]）＝绑定新设备。
class _HomeConnectButton extends StatelessWidget {
  const _HomeConnectButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      // 英文 / 日文文案较长，放不下时整颗等比缩小，不省略
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: _HomePill(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          colors: const [Color(0xFF2F95FF), Color(0xFF2079FC)],
          shadow: const BoxShadow(
            color: Color(0x3D2079FC),
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
          label: AppL10n.of(context).homeConnectBluetooth,
          fontSize: 11,
        ),
      ),
    );
  }
}

/// 蓝牙图标 + 文案的渐变小胶囊，宽度跟文案走，放不下时省略。
class _HomePill extends StatelessWidget {
  const _HomePill({
    required this.padding,
    required this.colors,
    required this.shadow,
    required this.label,
    required this.fontSize,
  });

  final EdgeInsetsGeometry padding;
  final List<Color> colors;
  final BoxShadow shadow;
  final String label;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: LinearGradient(colors: colors),
        boxShadow: [shadow],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/bluetooth-icon-white.png',
            width: 11,
            height: 11,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => const Icon(
              Icons.bluetooth_rounded,
              size: 11,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: fontSize,
                fontWeight: FontWeight.w500,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 未绑定：同一张卡的版式，左边默认设备线稿，右边提示 +「绑定设备」，整卡可点。
class _UnboundDeviceCard extends StatelessWidget {
  const _UnboundDeviceCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return SizedBox(
      height: _kDeviceAreaHeight,
      child: _HomeCardFrame(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: _HomeCardBody(
            image: Image.asset(
              DeviceThumb.defaultAsset,
              width: 56,
              height: 51,
              fit: BoxFit.contain,
              opacity: const AlwaysStoppedAnimation(0.6),
            ),
            children: [
              Text(l10n.homeUnboundHint, style: _HomeTextStyles.unboundHint),
              const SizedBox(height: 10),
              _HomePill(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                colors: const [Color(0xFFFF8538), Color(0xFFFF621F)],
                shadow: const BoxShadow(
                  color: Color(0x3DFF621F),
                  blurRadius: 10,
                  offset: Offset(0, 5),
                ),
                label: l10n.homeBindDevice,
                fontSize: 13,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 设备轮播指示条：每条 20.5×3，间距 10，当前项橙色。
class _CarouselDots extends StatelessWidget {
  const _CarouselDots({required this.count, required this.activeIndex});

  final int count;
  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    // 设备很多时整排等比缩小，不横向溢出
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Container(
              width: 20.5,
              height: 3,
              decoration: BoxDecoration(
                color: i == activeIndex
                    ? const Color(0xFFFF8824)
                    : const Color(0xFFE2E2E2),
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 入口宫格：上传照片 / AI创作 / 官方图库 / 我的设备。
// -----------------------------------------------------------------------------

/// 宫格里的一张入口卡：图标在上居中，左下标题、右下白色圆钮箭头。
class _HomeEntryCard extends StatelessWidget {
  const _HomeEntryCard({
    required this.title,
    required this.iconAsset,
    required this.titleFontSize,
    required this.onTap,
  });

  static const double height = 145;

  static const double _footLeft = 16;
  static const double _footRight = 14;
  static const double _arrowSize = 20;
  static const double _arrowGap = 6;

  /// 卡宽减掉它 = 标题可用宽度，[_HomeEntryGrid] 按它算四张卡的共用字号。
  static const double titleReserve =
      _footLeft + _footRight + _arrowSize + _arrowGap;

  final String title;
  final String iconAsset;

  /// 四张卡共用的字号，由 [_HomeEntryGrid] 按最长的标题统一算好。
  final double titleFontSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: NuiCard(
          height: height,
          radius: 23,
          child: Stack(
            children: [
              Positioned(
                top: 29,
                left: 0,
                right: 0,
                child: Center(
                  child: Image.asset(
                    iconAsset,
                    width: 44,
                    height: 44,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              Positioned(
                left: _footLeft,
                right: _footRight,
                bottom: 24,
                child: Row(
                  children: [
                    Expanded(
                      // 产品要求标题不出现「…」：字号已按最长的标题算好，这里只在量算有误差时再缩一点
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          title,
                          maxLines: 1,
                          softWrap: false,
                          style: _HomeTextStyles.entryTitle.copyWith(
                            fontSize: titleFontSize,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: _arrowGap),
                    Container(
                      width: _arrowSize,
                      height: _arrowSize,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x4775609D),
                            blurRadius: 10,
                            offset: Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const NuiChevron(
                        size: 5,
                        strokeWidth: 1.5,
                        color: Colors.black,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 入口宫格的一项。
typedef _HomeEntry = ({String title, String iconAsset, VoidCallback onTap});

/// 两列宫格。四张卡的标题共用一个字号：按最长的那条算，放不下就一起缩，不会一张大一张小。
class _HomeEntryGrid extends StatelessWidget {
  const _HomeEntryGrid({required this.entries});

  static const double _columnGap = 12;
  static const double _rowGap = 11;

  final List<_HomeEntry> entries;

  /// [count] 张卡排成两列的总高。
  static double heightOf(int count) {
    final rows = (count + 1) ~/ 2;
    return rows == 0
        ? 0
        : rows * _HomeEntryCard.height + (rows - 1) * _rowGap;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _kHomeInset),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cardWidth = (constraints.maxWidth - _columnGap) / 2;
          final fontSize = _titleFontSize(
            context,
            cardWidth - _HomeEntryCard.titleReserve,
          );
          return Column(
            children: [
              for (var i = 0; i < entries.length; i += 2) ...[
                if (i > 0) const SizedBox(height: _rowGap),
                Row(
                  children: [
                    Expanded(child: _card(entries[i], fontSize)),
                    const SizedBox(width: _columnGap),
                    Expanded(
                      child: i + 1 < entries.length
                          ? _card(entries[i + 1], fontSize)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _card(_HomeEntry entry, double fontSize) => _HomeEntryCard(
    title: entry.title,
    iconAsset: entry.iconAsset,
    titleFontSize: fontSize,
    onTap: entry.onTap,
  );

  double _titleFontSize(BuildContext context, double available) {
    // 与 Text 渲染时同一份解析后的样式：主题带来的 letterSpacing / fontFamily 漏掉会量窄
    final style = DefaultTextStyle.of(
      context,
    ).style.merge(_HomeTextStyles.entryTitle);
    final base = style.fontSize ?? 16;
    var scale = 1.0;
    for (final entry in entries) {
      final painter = TextPainter(
        text: TextSpan(text: entry.title, style: style),
        maxLines: 1,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      if (painter.width > available && available > 0) {
        final fit = available / painter.width;
        scale = fit < scale ? fit : scale;
      }
      painter.dispose();
    }
    return base * scale;
  }
}

// -----------------------------------------------------------------------------
// 「绑定设备」流程专用组件：蓝牙雷达、已发现设备列表项、扫描帮助插画。
// -----------------------------------------------------------------------------

/// 蓝牙搜索雷达插画（对照小程序 `.radar-art`）：
/// 搜索中用动图 `search-devices.gif`，已发现 `device_found_art.png`，
/// 未发现 `device_not_found_art.png`；[dimmed] 在弹出扫描帮助时压暗。
class _BluetoothRadar extends StatelessWidget {
  const _BluetoothRadar({
    required this.failed,
    required this.success,
    required this.dimmed,
  });

  final bool failed;
  final bool success;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final asset = success
        ? 'assets/images/device_found_art.png'
        : failed
        ? 'assets/images/device_not_found_art.png'
        : 'assets/images/search-devices.gif';
    // 压暗直接用 Image 自带的 opacity（着色时混合，逐帧零额外成本），不要包
    // Opacity——它对每帧都在动的 GIF 会持续 saveLayer 离屏合成。
    return Image.asset(
      asset,
      fit: BoxFit.contain,
      opacity: dimmed ? const AlwaysStoppedAnimation(0.56) : null,
      errorBuilder: (context, error, stackTrace) {
        return const _RadarFallback();
      },
    );
  }
}

class _RadarFallback extends StatelessWidget {
  const _RadarFallback();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        CustomPaint(
          size: const Size(224, 224),
          painter: _RadarFallbackPainter(),
        ),
        Container(
          width: 62,
          height: 62,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFF9759), Color(0xFFFF5E20)],
            ),
          ),
          child: const Icon(
            Icons.bluetooth_rounded,
            color: Colors.white,
            size: 34,
          ),
        ),
      ],
    );
  }
}

class _RadarFallbackPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    for (final radius in <double>[52, 76, 100]) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.76),
      );
    }
    canvas.drawCircle(
      center,
      62,
      Paint()..color = const Color(0xFFFFE8D9).withValues(alpha: 0.26),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 「已搜索到设备」列表里的单台设备项，可选中（小程序 `.nearby-device`）。
class _FoundDeviceTile extends StatelessWidget {
  const _FoundDeviceTile({
    required this.device,
    required this.selected,
    required this.iconAsset,
    required this.onTap,
  });

  final DeviceItem device;
  final bool selected;
  final String iconAsset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 17),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFFFFF7F2).withValues(alpha: 0.88)
              : Colors.white.withValues(alpha: 0.54),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? const Color(0xFFFF6421)
                : Colors.white.withValues(alpha: 0.86),
            width: selected ? 2 : 2,
          ),
        ),
        child: Row(
          children: [
            Image.asset(
              iconAsset,
              width: 48,
              height: 48,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return const Icon(
                  Icons.videocam_outlined,
                  color: Color(0xFFFF6A24),
                  size: 26,
                );
              },
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Text(
                _displayDeviceName(device),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF2A2D32),
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 26,
              height: 26,
              child: selected
                  ? Image.asset(
                      'assets/images/selected-icon.png',
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          decoration: const BoxDecoration(
                            color: Color(0xFFFF6421),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        );
                      },
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  String _displayDeviceName(DeviceItem device) {
    // 真实设备名直接展示（后端 productName / 蓝牙广播名），不再做演示别名映射。
    return device.name;
  }
}

/// 「扫描不到怎么办」弹层里的插画（加载失败时的回退图标）。
class _ScanHelpIconFallback extends StatelessWidget {
  const _ScanHelpIconFallback();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 115,
          height: 115,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFFFEAD9).withValues(alpha: 0.34),
          ),
        ),
        Container(
          width: 57,
          height: 57,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFB287), Color(0xFFFF8B62)],
            ),
          ),
          child: const Icon(
            Icons.center_focus_weak_rounded,
            color: Colors.white,
            size: 28,
          ),
        ),
      ],
    );
  }
}
