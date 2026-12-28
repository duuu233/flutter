import 'dart:async';

import 'package:flutter/material.dart';

import 'package:BoltStar/src/shared/widgets/app_widgets.dart';
import 'package:BoltStar/src/shared/widgets/device_name_dialog.dart';
import 'package:BoltStar/src/shared/widgets/figma_common.dart';
import '../../../device/ble_controller.dart';
import '../../../device/frame_device_protocol.dart';
import '../../../routes/app_routes.dart';
import '../../../shared/permission_gate.dart';
import '../../../shared/widgets/low_battery_tip.dart';
import '../../../shared/widgets/new_ui.dart';
import '../../../state.dart';
import '../../cast/cast_photo_picker.dart';
import '../../cast/presentation/cast_preview_page.dart';
import '../../gallery/official/official_gallery_entry.dart';
import '../../../shared/l10n/app_l10n.dart';
import '../../../shared/tap_guard.dart';
import '../firmware_gate.dart';

/// 当前会话 BLE 实读的固件版本（`0x03 GET_SW_VER`）。
///
/// 未连接一律空串：这一行讲的是**设备此刻在跑的版本**，而 [DeviceItem.firmwareVersion] 在 App 侧
/// 是**粘性**的（断开后不清，见 `state.dart` `applyDeviceInfo`），直接读它会把上一次连接留下的
/// 版本当成「现在的版本」显示出来——小程序侧断开时会把这个字段清掉，两端由这里对齐。
/// 已连接时优先用当前会话实读的那份，取不到再退回记录里的值（同 OTA 页 `currentVersion` 的口径）。
String _liveFirmwareVersion(DeviceItem device, bool connected) {
  if (!connected) {
    return '';
  }
  final live =
      BleController.instance.sessionMatchesSerial(
        device.serialNumber,
        screenCode: device.screenCode,
      )
      ? (BleController.instance.info?.firmwareVersion ?? '')
      : '';
  return (live.isNotEmpty ? live : device.firmwareVersion).trim();
}

/// 「固件升级」行右侧文案（2026-08-20 同步小程序）：**只展示设备当前在跑的固件版本号**。
///
/// 改动前显示的是比对结论文案（`有版本可更新` / `已是最新版本`）——用户看不到设备在跑哪个版本，
/// 报障时也说不出版本号。现在结论改由箭头旁的红点表达（见 [_hasFirmwareUpdate]）。
///
/// 读不到（未连接 / `0x03` 失败）时回落 `--`，与本页设备ID、最大照片数量同一套占位约定；
/// **绝不拿接口的 `newVersionNo` 顶上**：那是云端最新版本号，显示出来就是一个假的「当前版本」。
String _firmwareVersionText(DeviceItem device, bool connected) {
  final version = _liveFirmwareVersion(device, connected);
  return version.isEmpty ? '--' : version;
}

/// 「固件升级」行箭头旁的红点：**已连接**且检测到有新版本才亮（2026-08-20 同步小程序）。
///
/// 未连接一律不亮：那时右边就是 `--`，没有任何版本依据，挂个红色角标等于无凭据地报警，
/// 与本页其它 `--` 行自相矛盾。用户想查版本，点这一行照样能查（`startOtaFlow` 会重新拉
/// 详情接口 + 退回后端 `isUpdate`，「不连蓝牙也能查版本」的能力没丢），只是不再由红点催。
///
/// 已连接后判定与点击流程 **完全同源**（[evaluateFirmwareUpdate] + unknown 退回
/// [DeviceItem.hasFirmwareUpdate]，与 `startOtaFlow` 的 `canUpgradeNow` 一字不差），
/// 否则会出现「红点亮着、点进去弹已是最新版本」的自相矛盾。
/// `invalid`（版本不同但缺号/缺地址/非 `.bin`）**不亮**：点进去只会弹原因说明、根本升不了级。
bool _hasFirmwareUpdate(DeviceItem device, bool connected) {
  if (!connected) {
    return false;
  }
  final verdict = evaluateFirmwareUpdate(
    device,
    currentVersion: _liveFirmwareVersion(device, connected),
  );
  if (verdict == FirmwareUpdateVerdict.unknown) {
    return device.hasFirmwareUpdate;
  }
  return verdict == FirmwareUpdateVerdict.update;
}

/// 设备详情页：查看单个设备信息并进入 投屏 / 连接·断开 / 轮播设置 / 清空 / 删除 等操作。
///
/// 对照微信小程序 `photo-album/subpackages/device/detail`：摘要卡 + 顶部操作栏（投屏 / 连接·断开）+
/// 信息列表 + 操作列表（一键清空 / 解除绑定 / 删除设备），三者都走全局统一的二次确认弹窗
///（`AppDialog`，流程分别在 `device_clear_flow.dart` 与 `delete_device_flow.dart`）。
/// 展示当前选中设备（`state.selectedDevice`），随 [PhotoFrameState] 变化自动刷新。
class DeviceDetailsPage extends StatefulWidget {
  const DeviceDetailsPage({
    super.key,
    required this.state,
    required this.deviceId,
    this.onCarouselSettings,
    this.onClearDevice,
    this.onUnbindDevice,
    this.onDeleteDevice,
    this.onOtaUpgrade,
  });

  final PhotoFrameState state;
  final String deviceId;
  final VoidCallback? onCarouselSettings;
  final VoidCallback? onClearDevice;

  /// 「解除绑定」：只解绑，设备照片保留。
  final VoidCallback? onUnbindDevice;

  /// 「删除设备」：一键清空 + 断开 + 解除绑定。
  final VoidCallback? onDeleteDevice;
  final VoidCallback? onOtaUpgrade;

  @override
  State<DeviceDetailsPage> createState() => _DeviceDetailsPageState();
}

class _DeviceDetailsPageState extends State<DeviceDetailsPage> with RouteAware {
  // 让本 State 内既有的 `state.xxx` 调用继续可用（无需逐处改成 widget.state）。
  PhotoFrameState get state => widget.state;
  DeviceItem get device => state.deviceById(widget.deviceId);

  @override
  void initState() {
    super.initState();
    // 打开即重读一次真机内存/索引（对齐小程序 detail.js onShow→loadDetail→readDeviceInfo，Bug13）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_refreshDetail());
    });
  }

  /// 进页面/返回本页时刷新这一屏要用的两份数据（对齐小程序 `detail.js loadDetail`）。
  ///
  /// ① BLE 侧：内存/索引（0x01）；
  /// ② 云端侧：`getUserProductDetail` 的 `isUpdate` / `newVersionNo` / `downloadPath`。
  ///
  /// ⚠️ **② 是 2026-08-28 补的**：「固件升级」行的版本号与红点早就画好了，但没有人在本页拉过
  /// 云端版本字段——`newVersionNo` 一直是空串，[evaluateFirmwareUpdate] 于是恒判「已是最新」，
  /// **红点永远不亮**，要等用户点进 OTA 页才第一次比对。小程序在 `onShow` 里就拉了，
  /// 这就是那条「详情页没同步最新改动」的实际缺口。
  ///
  /// 顺序不能反：② 要把设备当前版本（①/0x03 读到的）作为 `productVersionNo` 发给后端，
  /// 后端拿它比对才算得出 `isUpdate`（见 [PhotoFrameState.fetchDeviceFirmwareInfo]）。
  /// 两步都是**静默 best-effort**：失败不弹错——本页主要信息不依赖它，红点不亮而已。
  Future<void> _refreshDetail() async {
    // includeFirmwareVersion: 本页「固件升级」那一行右侧显示的就是**设备当前在跑的版本号**，
    // 红点也靠它与云端 newVersionNo 比对，所以这里要连 0x03 一起读
    //（小程序 `loadDetail → readDeviceInfo` 一直是这么做的；App 之前只读 0x01，
    //  于是那一行长期显示 `--`、红点也无从判起）。
    await state.refreshConnectedDeviceInfo(
      widget.deviceId,
      includeFirmwareVersion: true,
    );
    if (!mounted) {
      return;
    }
    await state.fetchDeviceFirmwareInfo(widget.deviceId);
    if (mounted) {
      _checkFirmwareOnEnter();
    }
  }

  // ── 固件升级强提醒（2026-11-13 产品改口，规则见 features/devices/firmware_gate.dart）──
  // 强制升级已去掉，功能按钮不再判断。已连接才判断，进入后判断一次；判定直接用「固件升级」行红点的结果。

  /// 进入后那一次判断过就不再补（回到本页也不再弹）。
  bool _fwEntered = false;

  /// 进入后判断一次：本页第一次拿到「已连接」的设备信息时（进页已连着，或在本页连上后）；只判强提醒。
  void _checkFirmwareOnEnter() {
    if (_fwEntered || !mounted || !state.isDeviceActuallyConnected(widget.deviceId)) {
      return;
    }
    _fwEntered = true;
    final device = this.device;
    unawaited(checkFirmwareGateOnEnter(context, state, device, ready: true, hasUpdate: _hasFirmwareUpdate(device, true)));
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
    appRouteObserver.unsubscribe(this);
    super.dispose();
  }

  // 从被覆盖页（投屏预览/清空/删除确认等）返回时再刷一次（对齐小程序 onShow）。
  // 从 OTA 页回来尤其要刷：刚升完级，版本号与红点都得跟着变。
  @override
  void didPopNext() {
    unawaited(_refreshDetail());
  }

  @override
  Widget build(BuildContext context) {
    return FigmaScreen(
      title: AppL10n.of(context).devDetailTitle,
      nuiTitle: true,
      bodyPadding: const EdgeInsets.symmetric(horizontal: 16),
      body: AnimatedBuilder(
        animation: state,
        builder: (context, _) => DeviceDetailsBody(
          state: state,
          deviceId: widget.deviceId,
          onEditName: () => _renameDevice(context),
          onConnectToggle: () => _toggleConnection(context),
          // 防重复点击（2026-11-04 同小程序 tapGuard，key projection）
          onCast: () => TapGuard.run(this, 'projection', () => _startCast(context)),
          onCarouselSettings: widget.onCarouselSettings,
          onClearDevice: widget.onClearDevice,
          onUnbindDevice: widget.onUnbindDevice,
          onDeleteDevice: widget.onDeleteDevice,
          onOtaUpgrade: widget.onOtaUpgrade,
        ),
      ),
    );
  }

  void _snack(BuildContext context, String message) {
    AppToast.warn(context, message);
  }

  /// 摘要卡编辑图标：重命名当前设备（对齐小程序 detail.js `showRenameModal`）。
  Future<void> _renameDevice(BuildContext context) async {
    final device = this.device;
    // 统一样式的设备名称弹窗（列表页与绑定成功后的命名引导用的是同一个）。
    final name = await showDeviceNameDialog(
      context,
      initialValue: device.name,
      title: AppL10n.of(context).devRenameTitle,
      thumbAsset: device.thumbAsset,
    );
    if (name == null || name == device.name) {
      return;
    }
    if (!context.mounted) {
      return;
    }
    AppLoadingDialog.show(context, AppL10n.of(context).saving);
    final ActionFeedback feedback;
    try {
      feedback = await state.renameDevice(device.id, name);
    } finally {
      // 公共 Flutter 页面同时覆盖 iOS / Android；无论接口成功失败都关闭蒙层。
      // ignore: use_build_context_synchronously
      AppLoadingDialog.hide(context);
    }
    if (context.mounted && !feedback.success) {
      _snack(context, feedback.message);
    }
  }

  /// 连接/断开进行中标记：断开方向没有阻断 loading（对齐小程序，断开很快），
  /// 连点会并发两次 disconnect——BLE 层虽幂等，仍锁住避免交错。
  bool _togglingConnection = false;

  /// 顶部操作栏「连接 / 断开」（对齐小程序 detail.js `toggleConnection`）。
  Future<void> _toggleConnection(BuildContext context) async {
    if (_togglingConnection) {
      return;
    }
    _togglingConnection = true;
    try {
      await _doToggleConnection(context);
    } finally {
      _togglingConnection = false;
    }
  }

  Future<void> _doToggleConnection(BuildContext context) async {
    final device = this.device;
    final wasConnected = state.isDeviceActuallyConnected(device.id);
    // 连接方向先单独走授权框，全就绪才弹「连接中」loading（断开无需权限）。
    if (!wasConnected &&
        (!await PermissionGate.ensureBleReady(context) || !context.mounted)) {
      return;
    }
    if (!wasConnected) {
      AppLoadingDialog.show(context, AppL10n.of(context).devConnecting);
    }
    // hide 放 finally 且不做 mounted 门控（见 AppLoadingDialog.hide 注释）：
    // 页面在 await 期间被卸载时也要收掉 root 栈上 canPop:false 的蒙层。
    final ActionFeedback feedback;
    try {
      feedback = wasConnected
          ? await state.disconnectDevice(device.id)
          : await state.connectDevice(device.id);
    } finally {
      if (!wasConnected) {
        AppLoadingDialog.hide(context);
      }
    }
    if (!context.mounted) {
      return;
    }
    if (!feedback.success) {
      _snack(context, feedback.message);
      return;
    }
    // 主动点「连接」连上之后，电量 ≤10% 先提醒一次
    // （2026-08-27 补齐 08-21 那轮遗留的入口，对齐小程序 ensureConnectedForAction）。
    // 只在**连接**方向弹：断开不需要电量做判断，弹了也没有可操作的下一步。
    if (!wasConnected) {
      await showLowBatteryTipIfNeeded(context, state, device.id);
      // 在本页连上后补「进入后」那次固件升级判断（进页时未连接无从判断）
      _checkFirmwareOnEnter();
    }
  }

  /// 未连接则蒙层 loading 自动扫连（对齐小程序 detail.js startProjection→connectDevice）；
  /// 连上返回 true，失败提示并返回 false。
  Future<bool> _ensureConnected(BuildContext context, String deviceId) async {
    // 授权框先单独出现，全就绪才弹「连接中」loading。
    if (!await PermissionGate.ensureBleReady(context) || !context.mounted) {
      return false;
    }
    AppLoadingDialog.show(context, AppL10n.of(context).devConnecting);
    // 统一 hide 收口（精确移除 + 无 mounted 门控），替换掉盲 pop（历史闪退根源）。
    final ActionFeedback feedback;
    try {
      feedback = await state.connectDevice(deviceId);
    } finally {
      AppLoadingDialog.hide(context);
    }
    if (!context.mounted) {
      return false;
    }
    if (!feedback.success) {
      _snack(context, feedback.message);
      return false;
    }
    // 主动点「投屏」自动扫连上之后，电量 ≤10% 先提醒一次（与设备列表页 _ensureConnected 同一套）。
    await showLowBatteryTipIfNeeded(context, state, deviceId);
    return true;
  }

  /// 顶部操作栏「投屏」：未连接自动扫连 → 拍照 / 相册 / 官方图库 → 真实投屏（对齐小程序 detail.js `startProjection`）。
  Future<void> _startCast(BuildContext context) async {
    final device = this.device;
    if (!state.isDeviceActuallyConnected(device.id)) {
      final connected = await _ensureConnected(context, device.id);
      if (!connected || !context.mounted) {
        return;
      }
    } else {
      // 已连接这一支没走连接流程，低电量提醒在这里补（对齐首页 _startCast 的同名分支）。
      await showLowBatteryTipIfNeeded(context, state, device.id);
      if (!context.mounted) {
        return;
      }
    }
    // 共用卡片式弹层（对齐小程序 `.media-sheet`）；2026-12-14 起多一项「官方图库」（同小程序 detail.js chooseGallery）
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
        _snack(context, AppL10n.of(context).devPhotoReadFailed);
      }
      return;
    }
    if (!context.mounted || imagePaths.isEmpty) {
      return;
    }
    // 与小程序一致：选图后进入预览，可裁剪、旋转、还原原图，确认后再走后端转码与 BLE 图传。
    await Navigator.of(context).push<void>(
      AppPageRoute(
        // 选图后先进**投屏预览页**（裁剪/旋转/原图），确认后才开始投屏。
        builder: (_) => CastPreviewPage(
          state: state,
          device: state.deviceById(device.id),
          imagePaths: imagePaths,
        ),
      ),
    );
    // 2026-08-17：图库列表接口已下线，投屏后只需重拉投屏记录。
    state.refreshCastRecords(pageSize: 21); // 2026-11-14：只取首屏 21 条（原默认 100），「我的上传」进页 / 返回时按自己的分页加载
  }
}

/// 设备详情正文（供详情页与「删除 / 清空确认」页复用）。
class DeviceDetailsBody extends StatelessWidget {
  const DeviceDetailsBody({
    super.key,
    required this.state,
    required this.deviceId,
    this.onEditName,
    this.onConnectToggle,
    this.onCast,
    this.onCarouselSettings,
    this.onClearDevice,
    this.onUnbindDevice,
    this.onDeleteDevice,
    this.onOtaUpgrade,
  });

  final PhotoFrameState state;
  final String deviceId;

  /// 摘要卡编辑图标点击（重命名）；为空则不可点。
  final VoidCallback? onEditName;

  /// 顶部操作栏「连接/断开」。
  final VoidCallback? onConnectToggle;

  /// 顶部操作栏「投屏」。
  final VoidCallback? onCast;

  final VoidCallback? onCarouselSettings;
  final VoidCallback? onClearDevice;

  /// 「解除绑定」：只解绑，设备照片保留。
  final VoidCallback? onUnbindDevice;

  /// 「删除设备」：一键清空 + 断开 + 解除绑定。
  final VoidCallback? onDeleteDevice;
  final VoidCallback? onOtaUpgrade;

  String _carouselLabel(BuildContext context) {
    final device = state.deviceById(deviceId);
    final l10n = AppL10n.of(context);
    // 轮播设置是「连接才可信」的实时数据：未连接（含断开设备后）一律 -- 占位，与小程序详情页一致。
    if (!state.isDeviceActuallyConnected(device.id)) {
      return '--';
    }
    // 对齐小程序 getPlaybackLabel：manual 或未启用 → 「未启用」。
    if (device.playbackMode == FramePlaybackMode.manual ||
        !device.carouselEnabled) {
      return l10n.devCarouselDisabled;
    }
    // 2026-08-21 同步小程序：开着一律「已开启」，不再显示「顺序轮播/随机轮播」——
    // 这一行只回答「开没开」，把顺序/随机这个二选一摆在概览行上反而看不出开关状态，
    // 具体模式进轮播设置页看（devCarouselSequential/devCarouselRandom 仍由那一页使用）。
    return l10n.devCarouselEnabled;
  }

  static String _batteryAsset(int level) {
    const levels = <int>[0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100];
    var nearest = levels.first;
    for (final candidate in levels) {
      if ((candidate - level).abs() < (nearest - level).abs()) {
        nearest = candidate;
      }
    }
    return 'assets/images/BatteryLevel/battery-$nearest.png';
  }

  @override
  Widget build(BuildContext context) {
    final device = state.deviceById(deviceId);
    final connected = state.isDeviceActuallyConnected(device.id);
    final l10n = AppL10n.of(context);
    // 新版 UI（同小程序 detail.wxml）：设备卡（名称 + 连接状态 · 电量一行）→「投屏 | 连接 / 断开」一张卡
    // → 显示与播放设置 / 设备信息 / 设备管理三张带橙条标题的卡 → 红字「删除设备」。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: _SummaryCard(
            device: device,
            connected: connected,
            batteryAsset: device.hasBatteryReading
                ? _batteryAsset(device.batteryLevel)
                : null,
            onEditName: onEditName,
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: NuiCard(
            height: 42,
            radius: NuiCard.smallRadius,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _DeviceActionButton(
                    iconAsset: 'assets/images/screen-casting-icon01.png',
                    fallbackIcon: Icons.cast_rounded,
                    iconSize: 17,
                    label: l10n.devCast,
                    color: const Color(0xFFEB5F1B),
                    onTap: onCast,
                  ),
                ),
                const Center(
                  child: SizedBox(
                    width: 0.5,
                    height: 16,
                    child: ColoredBox(color: Color(0xFFBCBCBC)),
                  ),
                ),
                Expanded(
                  child: _DeviceActionButton(
                    iconAsset: connected
                        ? 'assets/images/disconnect-icon01.png'
                        : 'assets/images/bluetooth-connection.png',
                    fallbackIcon: connected
                        ? Icons.link_off_rounded
                        : Icons.bluetooth_rounded,
                    iconSize: 15,
                    label: connected
                        ? l10n.devDisconnectShort
                        : l10n.devConnectShort,
                    color: connected
                        ? const Color(0xFFEB5F1B)
                        : const Color(0xFF2079FC),
                    onTap: onConnectToggle,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        _SectionCard(
          title: l10n.devSectionDisplayPlayback,
          children: [
            _CarouselRow(
              title: l10n.devCarouselSetting,
              desc: l10n.devCarouselSettingDesc,
              value: _carouselLabel(context),
              onTap: onCarouselSettings,
            ),
          ],
        ),
        const SizedBox(height: 18),
        // 设备信息：只展示、不可点。
        _SectionCard(
          title: l10n.devSectionInfo,
          children: [
            _DetailRow(
              iconAsset: 'assets/images/device-detail-icon02.png',
              fallbackIcon: Icons.tag_rounded,
              label: l10n.devDeviceId,
              // 设备ID只在已连接时展示（用户定版：未连接一律 -- 占位）。
              // 也**不再回退 device.id**——那是后端记录主键 userProductId，
              // 不是设备ID，回退显示会让用户以为设备有个「默认ID」。
              value: connected && device.serialNumber.isNotEmpty
                  ? device.serialNumber
                  : '--',
            ),
            const _RowDivider(),
            // 屏幕尺寸：后台产品配置的尺寸型号 [DeviceItem.sizeModel]（如 3.6寸），没配整行（连同分隔线）不展示。
            if (device.sizeModel.isNotEmpty) ...[
              _DetailRow(
                iconAsset: '',
                iconWidget: const _ScreenSizeGlyph(),
                fallbackIcon: Icons.aspect_ratio_rounded,
                label: l10n.devScreenSize,
                value: device.sizeModel,
              ),
              const _RowDivider(),
            ],
            _DetailRow(
              iconAsset: 'assets/images/device-detail-icon03.png',
              fallbackIcon: Icons.sd_storage_outlined,
              label: l10n.devMaxPhotoCount,
              // 分数式 `已用/上限`（如 8/51）。内存占用是连接才读得到的实时数据（0x01 的 IMG_MASK）：
              // 未连接、或容量没读到（机型、屏型都认不出）一律 --，不用后端回落值或常量误导用户。
              value: connected && device.liveCapacity != null
                  ? '${device.imageCount}/${device.liveCapacity}'
                  : '--',
            ),
          ],
        ),
        const SizedBox(height: 18),
        _SectionCard(
          title: l10n.devSectionManage,
          children: [
            _DetailRow(
              iconAsset: 'assets/images/device-detail-icon04.png',
              fallbackIcon: Icons.system_update_alt_rounded,
              label: l10n.devOtaUpgrade,
              // 右侧是**设备当前在跑的版本号**（`0x03 GET_SW_VER`），读不到（未连接 / 0x03 失败）给 `--`，
              // 绝不拿云端的 `newVersionNo` 冒充；「有没有新版本」由箭头旁的红点表达，
              // 没有版本依据就不亮（见 [_hasFirmwareUpdate]）。
              value: _firmwareVersionText(device, connected),
              showDot: _hasFirmwareUpdate(device, connected),
              showChevron: true,
              onTap: onOtaUpgrade,
            ),
            const _RowDivider(),
            _DetailRow(
              iconAsset: 'assets/images/device-detail-icon05.png',
              fallbackIcon: Icons.cleaning_services_outlined,
              label: l10n.devClearAll,
              value: '',
              showChevron: true,
              onTap: onClearDevice,
            ),
            const _RowDivider(),
            // 解除绑定：只断账号关系，设备上的照片保留（与下面的「删除设备」不是一回事）。
            _DetailRow(
              iconAsset: 'assets/images/device-detail-icon06.png',
              fallbackIcon: Icons.link_off_rounded,
              label: l10n.devUnbindDevice,
              value: '',
              showChevron: true,
              onTap: onUnbindDevice,
            ),
          ],
        ),
        // 「删除设备」是最重的破坏性操作（一键清空 + 断开连接 + 解除绑定，需已连接），放在页面最底部。
        const SizedBox(height: 47),
        DeleteDeviceText(label: l10n.devDeleteDevice, onTap: onDeleteDevice),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// 顶部设备卡：设备图 + 名称（可改名）+「连接状态 · 电量」一行，电量只在已连接时展示。
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.device,
    required this.connected,
    required this.batteryAsset,
    this.onEditName,
  });

  final DeviceItem device;
  final bool connected;

  /// 电池图标；电量读不到时为空，只显示文案 `--`。
  final String? batteryAsset;
  final VoidCallback? onEditName;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final battery = batteryAsset;
    return NuiCard(
      radius: NuiCard.smallRadius,
      padding: const EdgeInsets.fromLTRB(22, 5, 20, 5),
      child: Row(
        children: [
          Image.asset(
            device.thumbAsset,
            width: 42,
            height: 42,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => const Icon(
              Icons.photo_library_outlined,
              color: Color(0xFFEB5F1B),
              size: 28,
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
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
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                    ),
                    // 点击区 40×40（见 FigmaEditIconButton），图标自带留白，不再另加间距
                    FigmaEditIconButton(onTap: onEditName),
                  ],
                ),
                Row(
                  children: [
                    Image.asset(
                      connected
                          ? 'assets/images/bluetooth-icon.png'
                          : 'assets/images/bluetooth-icon-not.png',
                      width: 11,
                      height: 13,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) =>
                          const SizedBox(width: 11, height: 13),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        connected ? l10n.devConnected : l10n.devDisconnected,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: connected
                              ? const Color(0xFF287DFF)
                              : const Color(0xFF8E8F94),
                          fontSize: 11,
                          height: 1.2,
                        ),
                      ),
                    ),
                    if (connected) ...[
                      const SizedBox(width: 16),
                      if (battery != null) ...[
                        Image.asset(
                          battery,
                          width: 15,
                          height: 9,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) =>
                              const Icon(
                                Icons.battery_4_bar_rounded,
                                size: 13,
                                color: Color(0xFF777E88),
                              ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        device.batteryLabel,
                        style: const TextStyle(
                          color: Color(0xFF777E88),
                          fontSize: 11,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ],
                ),
                // 名称行为了编辑按钮的点击区有 40 高，文字上方多出约 11；
                // 下方补同样的高度，整组文字才和左边设备图一起上下居中
                const SizedBox(height: 11),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 带橙条标题的分组卡（小程序 `.detail-card`）：显示与播放设置 / 设备信息 / 设备管理。
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return NuiCard(
      radius: NuiCard.smallRadius,
      padding: const EdgeInsets.fromLTRB(13, 14, 13, 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NuiSectionTitle(title),
          const SizedBox(height: 4),
          ...children,
        ],
      ),
    );
  }
}

/// 分组卡里的行间细线，左缘与行内图标对齐。
class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(left: 11, right: 2),
    child: NuiDivider(),
  );
}

/// 页面最底部的「删除设备」：红色粗体文字、不带底色（小程序 `.outline-delete-device`），蓝牙 / WiFi 详情共用。
class DeleteDeviceText extends StatelessWidget {
  const DeleteDeviceText({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFFF3045),
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 轮播设置行：橙色标题 + 一行说明，右侧当前状态与箭头。
class _CarouselRow extends StatelessWidget {
  const _CarouselRow({
    required this.title,
    required this.desc,
    required this.value,
    this.onTap,
  });

  final String title;
  final String desc;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 51),
        padding: const EdgeInsets.only(left: 11, right: 4),
        child: Row(
          children: [
            Image.asset(
              'assets/images/device-detail-icon01.png',
              width: 22,
              height: 14,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => const Icon(
                Icons.tune_rounded,
                size: 18,
                color: Color(0xFFFF4C00),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFFF4C00),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    desc,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xDE4E4E4E),
                      fontSize: 10.5,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 11),
            Text(
              value,
              style: const TextStyle(
                color: Color(0xFF8B8A90),
                fontSize: 12,
                height: 1.2,
              ),
            ),
            const SizedBox(width: 8),
            const NuiChevron(),
          ],
        ),
      ),
    );
  }
}

/// 详情/操作列表的单行：左侧图标 + 标题，右侧取值（+ 可选红点、箭头）。
class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.iconAsset,
    required this.fallbackIcon,
    required this.label,
    required this.value,
    this.iconWidget,
    this.showDot = false,
    this.showChevron = false,
    this.onTap,
  });

  static const Color _labelColor = Color(0xD43C3C3C);

  final String iconAsset;

  /// 直接给一个绘制型图标（无切图资源时用，如「屏幕尺寸」）；给了就不再读 [iconAsset]。
  final Widget? iconWidget;
  final IconData fallbackIcon;
  final String label;
  final String value;

  /// 取值与箭头之间的红点（目前只有「版本升级」行用：检测到新版本时亮）。
  /// 纯提示、不承载点击——整行本来就可点。
  final bool showDot;
  final bool showChevron;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 37),
        padding: const EdgeInsets.only(left: 11, right: 4),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child:
                  iconWidget ??
                  Image.asset(
                    iconAsset,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) =>
                        Icon(fallbackIcon, size: 18, color: _labelColor),
                  ),
            ),
            const SizedBox(width: 17),
            // 左侧标题按内容宽度（短标签），中间空间全部让给右侧取值，真放不下才省略。
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _labelColor,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                // 只展示的行字大一点、颜色深一点（小程序 `.row-value` 与 `.row-right`）
                style: showChevron
                    ? const TextStyle(
                        color: Color(0xFF8B8A90),
                        fontSize: 12,
                        height: 1.2,
                      )
                    : const TextStyle(
                        color: Color(0xD44E4E4E),
                        fontSize: 13.5,
                        height: 1.2,
                      ),
              ),
            ),
            // 新版本红点（对齐小程序 `.firmware-dot`）：贴着箭头
            if (showDot) ...[
              const SizedBox(width: 8),
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Color(0xFFFF3B30),
                  shape: BoxShape.circle,
                ),
              ),
            ],
            if (showChevron) ...[
              SizedBox(width: showDot ? 4 : 8),
              const NuiChevron(),
            ],
          ],
        ),
      ),
    );
  }
}

/// 「屏幕尺寸」行图标：相框 + 底座 + 顶部橙色双向标注箭头。
///
/// 1:1 复刻**小程序仓库**里的 `photo-album/assets/images/device-detail-screen-size.svg`
///（48×48 视图盒）。Flutter 侧没有 SVG 依赖，也不值得为一枚图标引入 flutter_svg，
/// 故按同一组坐标绘制（同 `_FrameLogoPainter` 的做法），按 18/48 缩放到行内 18×18。
/// ⚠️ 本仓一度也拷了一份同名 SVG，因为**从来没有代码引用**（用的就是本类），
/// 2026-08-27 随其它孤儿素材一并删除——要对坐标请回小程序那份看。
class _ScreenSizeGlyph extends StatelessWidget {
  const _ScreenSizeGlyph();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 18,
      height: 18,
      child: CustomPaint(painter: _ScreenSizePainter()),
    );
  }
}

class _ScreenSizePainter extends CustomPainter {
  const _ScreenSizePainter();

  @override
  void paint(Canvas canvas, Size size) {
    // SVG 视图盒是 48×48，这里等比缩放到实际绘制尺寸，坐标可直接照抄 SVG。
    final scale = size.width / 48;
    canvas.scale(scale);

    final frame = Paint()
      ..color = const Color(0xFF5D6672)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    // 屏幕主体 rect(9,11,30×23) rx=3.5。
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(9, 11, 30, 23),
        const Radius.circular(3.5),
      ),
      frame,
    );
    // 底座：立柱 + 横杆。
    canvas.drawLine(const Offset(24, 34), const Offset(24, 40), frame);
    canvas.drawLine(const Offset(18, 40), const Offset(30, 40), frame);

    // 顶部橙色尺寸标注：一条横线 + 两端向外的箭头。
    final measure = Paint()
      ..color = const Color(0xFFFF6A20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawLine(const Offset(10, 5), const Offset(38, 5), measure);
    canvas.drawPath(
      Path()
        ..moveTo(13, 7)
        ..lineTo(10, 4)
        ..lineTo(7, 7)
        ..moveTo(35, 7)
        ..lineTo(38, 4)
        ..lineTo(41, 7),
      measure,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 详情页顶部操作条内的图文按钮（小程序 `.device-action`）：图标 + 文案居中，
/// 文字 27rpx=13.5 / 粗体，颜色随按钮语义（投屏橙 / 连接蓝 / 断开橙）。
class _DeviceActionButton extends StatelessWidget {
  const _DeviceActionButton({
    required this.iconAsset,
    required this.fallbackIcon,
    required this.iconSize,
    required this.label,
    required this.color,
    this.onTap,
  });

  final String iconAsset;
  final IconData fallbackIcon;
  final double iconSize;
  final String label;
  final Color color;
  final VoidCallback? onTap;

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
            width: iconSize,
            height: iconSize,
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
