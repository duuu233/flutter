import 'dart:async';

import 'package:flutter/material.dart';

import '../../../routes/app_routes.dart';
import '../../../shared/l10n/app_l10n.dart';
import '../../../shared/permission_gate.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/low_battery_tip.dart';
import '../../cast/cast_photo_picker.dart';
import '../../cast/presentation/cast_preview_page.dart';
import '../../gallery/official/official_gallery_entry.dart';
import '../../wifi/wifi_cast_entry.dart';
import '../../wifi/wifi_status.dart';
import '../../wifi/wifi_watch.dart';
import '../my_devices_order.dart';
import 'my_devices_page.dart';
import '../../../state.dart';
import '../../../shared/tap_guard.dart';

/// 设备页：展示已绑定的相框设备，并提供进入设备相关页面的入口。
///
/// 打开时拉取后端设备列表（`getUserProductList`）；重命名走 `editUserProduct`。
/// 通过 [AnimatedBuilder] 监听 [PhotoFrameState]，设备增删改后自动刷新列表。
class DevicesPage extends StatefulWidget {
  const DevicesPage({super.key, required this.state});

  final PhotoFrameState state;

  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> with RouteAware {
  /// 上一帧处于「已连接」的设备 id。用来识别「切换了连接设备」这一刻——
  /// 新连上的那台会被排到最上面，同时给它一次上移入场动效（需求第 6 项）。
  String _lastConnectedId = '';

  /// 正在播放上移动效的设备 id（560ms 后清空，与小程序 `reorderingDeviceId` 同一时长）。
  String _promotedId = '';
  Timer? _promotionTimer;

  /// 首帧只记录当前连接目标、不播动效：动效表达的是「**切换**了连接设备」，
  /// 每次进页都对已连接那台放一遍就成了无意义的入场噪音。
  bool _promotionPrimed = false;

  /// 进页等 WiFi 版在线状态的上限，超时就先按已有状态排。
  static const Duration _wifiStatusWait = Duration(seconds: 3);

  /// 首次渲染列表前 WiFi 版状态是否已经有结果（同小程序 `prefetchWifiStatus`）：没有结果时都按不在线排在最后，
  /// 查回来又往上跳，页面会闪，所以先等齐再排序、一次显示。状态有全局缓存，首页查过的不用再等。
  late bool _wifiStatusSettled = _hasAllWifiStatus();

  bool _hasAllWifiStatus() =>
      widget.state.devicesLoaded &&
      widget.state.devices.every(
        (device) =>
            !device.isWifi ||
            WifiStatusStore.instance.of(device.id).status !=
                WifiOnlineStatus.loading,
      );

  /// WiFi 版状态推送（同小程序 device/list watchWifiDevices）：本页可见时订阅，收到推送重查那一台，
  /// 长连接重连成功全部重查；进下一页时退订，回来再订。
  late final WifiWatch _wifiWatch = WifiWatch(
    (deviceNos) => WifiStatusStore.instance.refreshAll(widget.state.devices, deviceNos: deviceNos),
  );

  @override
  void initState() {
    super.initState();
    // 先按已有列表订阅（回前台 / 返回本页时立刻生效），_reload 后再按最新列表更新
    _wifiWatch.update(widget.state.devices);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _reload();
      }
    });
  }

  /// 排序（2026-12-14 产品确认，对齐小程序 `list.js sortDevices`，规则见 [sortMyDevices]）：
  /// 已连接的蓝牙版 → 在线的 WiFi 版 → 未连接的蓝牙版 → 不在线的 WiFi 版，每组按添加时间（userProductId）先后。
  ///
  /// 蓝牙连接态只认 [PhotoFrameState.isDeviceActuallyConnected] 校验过的活动会话，
  /// 不能用后端记录里的 connected 字段——那只是上一次刷新的缓存；WiFi 版在线取 [WifiStatusStore]（IoT 云端）。
  /// 本方法在 build 里调用：连接 / 断开、WiFi 状态回来都会重建，顺序随之更新。
  List<DeviceItem> _sortedDevices() {
    return sortMyDevices(
      widget.state.devices,
      isReady: (device) => device.isWifi
          ? WifiStatusStore.instance.of(device.id).online
          : widget.state.isDeviceActuallyConnected(device.id),
    );
  }

  /// 连接设备发生切换时，给新连上的那台标记一次上移动效。
  ///
  /// 在 build 里检测（连接是异步完成的，没有单一回调能覆盖「列表页连接 / 详情页连接 /
  /// 自动重连」三条路径），所以用 postFrame 回调改状态，避免在 build 期间 setState。
  void _notePromotion(String connectedId) {
    if (connectedId == _lastConnectedId) {
      return;
    }
    _lastConnectedId = connectedId;
    final primed = _promotionPrimed;
    _promotionPrimed = true;
    if (connectedId.isEmpty || !primed) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      setState(() => _promotedId = connectedId);
      _promotionTimer?.cancel();
      _promotionTimer = Timer(const Duration(milliseconds: 560), () {
        if (mounted) {
          setState(() => _promotedId = '');
        }
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    _promotionTimer?.cancel();
    _wifiWatch.stop();
    appRouteObserver.unsubscribe(this);
    super.dispose();
  }

  /// 从设备详情等页 pop 回来时重新拉数（本页原来只在 initState 拉一次，
  /// 详情页里改名/连接/清空后返回，列表还是旧的）。
  @override
  void didPopNext() {
    _wifiWatch.update(widget.state.devices);
    _reload();
  }

  /// 进下一页：退订 WiFi 状态推送（隐藏的页面不跟着刷新），回来 [didPopNext] 再订。
  @override
  void didPushNext() {
    _wifiWatch.stop();
  }

  /// 后端列表 + 已连接设备的真机实时值。
  ///
  /// 电量/内存是**蓝牙**字段，后端不下发。这里对当前连接设备补一次核心信息刷新；
  /// 内存走 0x01，电量由状态层按 15 秒缓存策略在后台走 0x04，旧值持续可见。
  Future<void> _reload() async {
    await widget.state.refreshDevices();
    if (!mounted) {
      return;
    }
    // WiFi 版设备的在线 / 信号 / 电量（IoT 云端，不走蓝牙）：沿用上一次的结果先显示，查询回来再替换
    final statuses = [
      for (final device in widget.state.devices)
        if (device.isWifi) WifiStatusStore.instance.refresh(device),
    ];
    // 轮播中标记：随每次拉列表（含从轮播设置页返回的 didPopNext）重查（2026-11-02 同小程序）
    WifiSlideshowStore.instance.refreshAll(widget.state.devices);
    _wifiWatch.update(widget.state.devices);
    if (!_wifiStatusSettled) {
      // 刚拉到列表时可能多出还没查过的 WiFi 版，等它们回来再显示；没回来的之后照常回填
      if (!_hasAllWifiStatus()) {
        await Future.wait(
          statuses,
        ).timeout(_wifiStatusWait, onTimeout: () => const []);
        if (!mounted) {
          return;
        }
      }
      setState(() => _wifiStatusSettled = true);
    }
    for (final device in widget.state.devices) {
      if (device.connected) {
        await widget.state.refreshConnectedDeviceInfo(device.id);
        break; // BLE 同时只保持一条会话，最多只有一台是连接态
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return AnimatedBuilder(
      animation: Listenable.merge([state, WifiStatusStore.instance, WifiSlideshowStore.instance]),
      builder: (context, _) {
        final ordered = _sortedDevices();
        // 已连接的那台排序后必然在第一位（若有）；连接目标变了就播一次上移动效。
        // 判据与排序用同一个（真实会话），不看记录里可能过期的 connected 缓存。
        final connectedId =
            ordered.isNotEmpty &&
                state.isDeviceActuallyConnected(ordered.first.id)
            ? ordered.first.id
            : '';
        _notePromotion(connectedId);
        return MyDevicesPage(
          // 首屏未出结果前显示 loading，不先闪空列表。
          loading: !state.devicesLoaded || !_wifiStatusSettled,
          loadError: state.devicesLoadError,
          onRefresh: _reload,
          promotedDeviceId: _promotedId,
          devices: ordered
              .map(
                (device) => MyDeviceOverview(
                  id: device.id,
                  name: device.name,
                  connected: device.connected,
                  battery: device.batteryLabel,
                  thumbAsset: device.thumbAsset,
                  wifi: device.isWifi,
                  wifiStatus: WifiStatusStore.instance.of(device.id),
                  sizeModel: device.sizeModel,
                  serialNumber: device.serialNumber,
                  wifiSlideshowOn: WifiSlideshowStore.instance.of(device.id),
                ),
              )
              .toList(),
          // WiFi 版「投屏」：不连蓝牙，离线先拦，选图后进同一个预览页（预览页导出后去 WiFi 投屏结果页）
          // 防重复点击（2026-11-04 同小程序 tapGuard，key projection）
          onWifiCast: (deviceId) =>
              TapGuard.run(this, 'projection', () => startWifiCast(context, state, state.deviceById(deviceId))),
          // WiFi 版「轮播设置」（V1.4 更新说明 1.5，取代原「刷新状态」）：离线也能看，本地模式只提示
          onWifiSlideshow: (deviceId) =>
              openWifiSlideshow(context, state, state.deviceById(deviceId)),
          onAddDevice: () {
            Navigator.of(
              context,
            ).pushNamed<void>(AppRoutes.figmaBindDeviceSearching);
          },
          onOpenDetail: (deviceId) {
            state.selectDevice(deviceId);
            Navigator.of(context).pushNamed<void>(
              AppRoutes.figmaDeviceDetails,
              arguments: deviceId,
            );
          },
          onCast: (deviceId) => TapGuard.run(this, 'projection', () => _startCast(context, deviceId)),
          onRename: (deviceId, name) async {
            AppLoadingDialog.show(context, AppL10n.of(context).saving);
            final ActionFeedback feedback;
            try {
              feedback = await state.renameDevice(deviceId, name);
            } finally {
              // iOS / Android 共用此 Flutter 流程；即使页面状态变化也要收掉 root 蒙层。
              // ignore: use_build_context_synchronously
              AppLoadingDialog.hide(context);
            }
            if (!context.mounted) {
              return;
            }
            if (!feedback.success) {
              _showMessage(context, feedback.message);
            }
          },
          onConnect: (deviceId) async {
            // 授权框先单独出现，全就绪才弹「连接中」loading（拒绝时内部已弹「去设置」引导）。
            if (!await PermissionGate.ensureBleReady(context) ||
                !context.mounted) {
              return;
            }
            // 真实 BLE 连接：复用活动会话或扫描匹配（只认序列号，改名不影响连接）。
            AppLoadingDialog.show(context, AppL10n.of(context).devConnecting);
            final ActionFeedback feedback;
            try {
              feedback = await state.connectDevice(deviceId);
            } finally {
              // hide 不做 mounted 门控（见 AppLoadingDialog.hide 注释）。
              AppLoadingDialog.hide(context);
            }
            if (!context.mounted) {
              return;
            }
            if (!feedback.success) {
              _showMessage(context, feedback.message);
            }
          },
          onDisconnect: (deviceId) async {
            final feedback = await state.disconnectDevice(deviceId);
            if (!context.mounted) {
              return;
            }
            if (!feedback.success) {
              _showMessage(context, feedback.message);
            }
          },
        );
      },
    );
  }

  void _showMessage(BuildContext context, String message) {
    AppToast.warn(context, message);
  }

  /// 列表项「投屏」：选中设备 → 未连接自动扫连 → 拍照 / 相册 / 官方图库 → 真实投屏（对齐小程序 list.js startProjection）。
  Future<void> _startCast(BuildContext context, String deviceId) async {
    final state = widget.state;
    state.selectDevice(deviceId);
    if (!state.isDeviceActuallyConnected(deviceId)) {
      final connected = await _ensureConnected(context, deviceId);
      if (!connected || !context.mounted) {
        return;
      }
    }
    // 共用卡片式弹层（对齐小程序 `.media-sheet`）；2026-12-14 起多一项「官方图库」（同小程序 list.js chooseGallery）
    final source = await CastPhotoPicker.chooseSourceOrGallery(context);
    if (source == null || !context.mounted) {
      return;
    }
    if (source == CastSheetChoice.gallery) {
      // 去官方图库挑图：图库详情的「投屏」自己选设备、连接后进预览，与首页「官方图库」同一条路
      openOfficialGallery(context);
      return;
    }
    List<String> imagePaths;
    try {
      // 统一走 CastPhotoPicker：选图时就用平台原生解码器把长边降到 1920，
      // 避免把 4~12MB 的相机原图整个传给后端（投屏耗时大头在上传，不在 BLE）。
      imagePaths = (source == CastSheetChoice.camera)
          ? await CastPhotoPicker.takePhoto()
          : await CastPhotoPicker.pickFromAlbum();
    } catch (_) {
      if (context.mounted) {
        _showMessage(context, AppL10n.of(context).devicesReadPhotoFailed);
      }
      return;
    }
    if (!context.mounted || imagePaths.isEmpty) {
      return;
    }
    final device = state.deviceById(deviceId);
    await Navigator.of(context).push<void>(
      AppPageRoute(
        // 选图后先进**投屏预览页**（裁剪/旋转/原图），确认后才开始投屏。
        builder: (_) => CastPreviewPage(
          state: widget.state,
          device: device,
          imagePaths: imagePaths,
        ),
      ),
    );
    // 2026-08-17：图库列表接口已下线，投屏后只需重拉投屏记录。
    state.refreshCastRecords(pageSize: 21); // 2026-11-14：只取首屏 21 条（原默认 100），「我的上传」进页 / 返回时按自己的分页加载
  }

  /// 未连接则蒙层 loading 自动扫连（对齐小程序 ensureConnectedForAction）；连上 true，失败提示 false。
  Future<bool> _ensureConnected(BuildContext context, String deviceId) async {
    // 授权框先单独出现，全就绪才弹「连接中」loading。
    if (!await PermissionGate.ensureBleReady(context) || !context.mounted) {
      return false;
    }
    AppLoadingDialog.show(context, AppL10n.of(context).bindConnecting);
    // 统一 hide 收口（精确移除 + 无 mounted 门控），替换掉盲 pop（历史闪退根源）。
    final ActionFeedback feedback;
    try {
      feedback = await widget.state.connectDevice(deviceId);
    } finally {
      AppLoadingDialog.hide(context);
    }
    if (!context.mounted) {
      return false;
    }
    if (!feedback.success) {
      _showMessage(context, feedback.message);
      return false;
    }
    // 主动点「连接」/「投屏」连上之后，电量 ≤10% 先提醒一次（2026-08-21 同步小程序）。
    await showLowBatteryTipIfNeeded(context, widget.state, deviceId);
    return true;
  }
}
