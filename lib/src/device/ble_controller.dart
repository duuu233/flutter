import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../native_device_api.dart';
import '../network/boltfox_api.dart';
import '../shared/l10n/app_l10n.dart';
import '../state.dart' show AppLanguage;
import 'ble/ble_direct_connect_cache.dart';
import 'ble/ble_tuning.dart';
import 'ble/device_ble.dart';
import 'ble/frame_protocol.dart';
import 'ble/ota_ble.dart';
import 'ble_connection_lease.dart';
import 'device_interaction_trace.dart';
import 'serial_match.dart';

/// 蓝牙信号档位（由 UI 层按当前语言渲染文字，见 [BleController.rssiToSignalLevel]）。
enum BleSignalLevel { veryStrong, strong, normal, weak, veryWeak }

/// 这个异常是不是「超时」类（2026-08-01，对齐小程序 `active-device.isConnectTimeoutMessage`）。
///
/// flutter_blue_plus 的连接超时既可能抛 [TimeoutException]，也可能抛 `FlutterBluePlusException`
/// 且消息里带 timeout / time out；两种都要认，否则中文用户会看到英文原文
/// （`TimeoutException after 0:00:08.000000: Future not completed`）。
bool isBleTimeoutError(Object? error) {
  if (error is TimeoutException) {
    return true;
  }
  final text = error?.toString().toLowerCase() ?? '';
  return text.contains('timeout') || text.contains('time out');
}

/// 直连快路径的结果，见 `BleController._tryDirectConnect`。
enum _DirectConnectOutcome {
  /// 已连上并通过 0x01 完整 ID 验身。
  verified,

  /// 探测过但没成（连不上或验身不过）——回落完整扫描。
  missed,

  /// 没有可用缓存 / 快路径已停用，本次压根没探测。
  skipped,
}

/// 0x01 完整身份校验的结局（见 `BleController._verifyBoundDeviceIdentity`）。
///
/// 分成三态而不是 bool，是因为 [unreadable] 与 [mismatched] 的处置**完全相反**：
/// 前者要继续给这个候选机会，后者必须把它排除掉。混为一谈的代价见该方法的文档注释。
enum _IdentityVerdict {
  /// 读到 0x01 且完整 Device_ID 与目标一致。
  verified,

  /// 读到了，但**不是**这一台（或屏型不符）——串台证据确凿，排除该候选。
  mismatched,

  /// 0x01 读不回来（超时 / 异常 / 应答里没有 Device_ID），**无从判定**。
  /// 不是「不是这台」的证据：设备刚被中断的 DFU 折腾过时，这恰恰是常态。
  unreadable,
}

/// 「弱信号不抢第一帧」闸门（移植小程序 `active-device.scanForTarget`）。
///
/// 扫描一命中就发起连接，抓到的往往是整个窗口里信号最差的那一帧——本相框广播间隔约 3s，
/// 第一帧擦边收到时链路质量最差，CONNECT_IND 极易丢，正是「-67~-78dBm 区间经常连不上」
/// 的成因。信号弱时先不连，给一个短窗口等更强的一帧；期间来一帧达标的立刻连，
/// 等满了也照常连——**绝不因为信号弱就不让用户连**。
class _WeakSignalGate {
  final Stopwatch _waited = Stopwatch();

  /// 现在就该发起连接吗？[rssi] 是本次命中候选的原始 RSSI。
  bool shouldConnectNow(int rssi) {
    if (!_waited.isRunning) {
      _waited.start();
    }
    return BleController.shouldConnectAtRssi(rssi, _waited.elapsed);
  }
}

/// 全局 BLE 会话控制器（单例）。
///
/// 持有唯一的 [FrameBleClient]，让「已连接设备」跨页面存活：绑定页连接后，
/// 首页 / 投屏页直接复用同一连接做图传，无需重连。
///
/// 调用序列严格对齐已验证的调试页 `ble_debug_page.dart`：
/// 权限 → 扫描 → 连接 → 读设备信息 → 图传。UI 页面只读这里的状态并触发动作，
/// 不直接持有 [FrameBleClient]。
class BleController extends ChangeNotifier {
  BleController._() {
    _connectionLease = BleConnectionLease(
      isConnected: () => connected,
      isBusy: () => _hasActiveTask,
      disconnect: disconnect,
    );
    _client.onActivity = _connectionLease.noteActivity;
    _client.onLinkStateChanged = _handleLinkStateChanged;
    _client.onTransferSessionChanged = _handleTransferSessionChanged;
  }

  static final BleController instance = BleController._();

  /// 由状态层注入的语言解析器：BLE 层没有 BuildContext，用户可见文案经此本地化。
  /// PhotoFrameState 构造时赋值；未注入时兜底简体中文。
  AppLanguage Function()? languageResolver;

  /// 用户可见文案按当前语言取（connectBySerial 的错误提示等直达 toast）。
  AppL10n get _l10n => AppL10n(languageResolver?.call() ?? AppLanguage.zh);

  final FrameBleClient _client = FrameBleClient();
  late final BleConnectionLease _connectionLease;
  bool _transferInProgress = false;

  FrameBleClient get client => _client;

  bool scanning = false;
  bool connecting = false;
  String deviceName = '';
  FrameDeviceInfo? info;
  List<ScanResult> results = const [];

  /// 当前会话连接时从广播解析到的 4 字节 Device_ID（无广播数据则为空串）。
  /// 与固件 0x01 读到的 6 字节 Device_ID 一起构成会话登记的序列号，
  /// 供跨页面/改名/重拉列表后按序列号交叉认领这条活动会话（对齐小程序
  /// device-ble 会话登记 + active-device.findConnectedDeviceId）。
  String broadcastDeviceId = '';

  /// 当前会话连接时从广播解析到的屏幕类型码（0=未知）。与序列号一起用于「跨型号串台」防护：
  /// 交叉匹配设备记录与活动会话时，型号(尺寸)对不上直接一票否决。
  int broadcastScreenType = 0;

  bool uploading = false;
  double uploadPercent = 0;
  String uploadStatus = '';

  bool get connected => _client.connected;

  /// 当前这条链路是**什么时候**建起来的（断开即清空）。
  ///
  /// 2026-08-13 核对小程序「复位第二刀砍到用户新连接」那条风险时补的判据：OTA 中断的收尾
  /// 可能晚到几秒~十几秒才执行（传输循环要走到下一个窗口间隙、END 最长等 15s 才发现中断），
  /// 那时用户往往已经回详情页重新连上了。收尾方据此判断「现在这条链路还是不是我那条」，
  /// 是别人的就不许断（宁可这一轮没收尾，也不能把用户正用着的连接拆了）。
  DateTime? linkEstablishedAt;

  bool get _hasActiveTask => connecting || _transferInProgress || otaInProgress;

  /// Applies only the outer session lease. Scan, connect, reconnect, MTU,
  /// connection interval, and protocol behavior remain owned by FrameBleClient.
  /// 相位由 App 生命周期层判定：前台 / 切出（宽限 15 分钟）/ 息屏未切出（30 分钟）。
  Future<void> setLifecyclePhase(BleLeasePhase phase) =>
      _connectionLease.setPhase(phase);

  void _handleLinkStateChanged(bool alive) {
    if (alive) {
      linkEstablishedAt = DateTime.now();
      _connectionLease.noteActivity();
      _startKeepAlive();
      // 连接保活前台服务与连接同生命周期（连接必然发生在 App 前台，
      // 不触碰 Android 12+ 的后台启动前台服务限制）。进程优先级提到前台服务档，
      // 切出/息屏后进程才能活到租约到期（15/30 分钟），而不是被 ROM 秒杀。
      unawaited(
        NativeDeviceApi.startConnectionKeepAliveService(
          title: 'BoltStar',
          text: _l10n.bleKeepAliveNotification,
        ),
      );
      return;
    }
    _stopKeepAlive();
    linkEstablishedAt = null;
    // 断开（含租约到期主动断开）即撤前台服务，进程回到可回收状态。
    unawaited(NativeDeviceApi.stopConnectionKeepAliveService());
    _transferInProgress = false;
    _connectionLease.linkEnded();
    _clearConnectionState();
    notifyListeners();
  }

  // ── 空闲保活心跳 ─────────────────────────────────────────
  //
  // 相框固件对空闲链路有自己的断链超时（1~2 分钟无流量即设备侧断开），
  // 「场景策略」里的前台 10 分钟/后台宽限 3 分钟只有靠心跳把链路喂活才成立。
  // 心跳只在连接存活期间跑：链路建立启动、断开即停；租约到期断开后自然停止。
  // 图传/OTA 期间跳过（本就有持续流量，且不能往停等协议里插帧）。
  // 心跳不刷新租约（countsAsActivity=false），空闲满时长照常断开。

  Timer? _keepAliveTimer;
  static const Duration _keepAlivePeriod = Duration(seconds: 25);

  void _startKeepAlive() {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = Timer.periodic(_keepAlivePeriod, (_) {
      if (!connected || _hasActiveTask) {
        return;
      }
      unawaited(_client.keepAlivePing());
    });
  }

  void _stopKeepAlive() {
    _keepAliveTimer?.cancel();
    _keepAliveTimer = null;
  }

  void _handleTransferSessionChanged(bool active) {
    _transferInProgress = active;
    uploading = active;
    if (active) {
      _connectionLease.taskStarted();
    } else {
      _connectionLease.taskFinished();
    }
    notifyListeners();
  }

  void _clearConnectionState() {
    info = null;
    deviceName = '';
    broadcastDeviceId = '';
    broadcastScreenType = 0;
    uploading = false;
    uploadPercent = 0;
    uploadStatus = '';
  }

  /// 当前会话登记的序列号（广播短 ID + 固件完整 ID，可能只有其一）。
  ///
  /// 本次会话见过的序列号（广播 ID + 0x01 读回的 ID）。
  /// **只用于「这条会话看起来像不像目标」的启发式判断**，判断之后必须再走一次
  /// [_verifyBoundDeviceIdentity]（见 [connectBoundDevice] 的第二段）。
  List<String> get sessionSerials => [
    if (broadcastDeviceId.isNotEmpty) broadcastDeviceId,
    if ((info?.deviceId ?? '').isNotEmpty) info!.deviceId,
  ];

  /// **经 0x01 GET_INFO 核实过**的会话身份 —— 认领后端记录只认它。
  ///
  /// 2026-08-11（同步小程序「会话认领只认 0x01 核实过的 ID」）：老固件时代广播只有 4 字节，
  /// 天然被 `isCompleteDeviceSerial` 挡在认领门外，这道闸是**隐式**的；固件把广播扩到
  /// 6 字节后，明文、可伪造重放的广播值就有了认领活动会话的资格 —— 一台设备播的 ID 恰好
  /// 等于另一条记录的完整 ID，投屏/删图/**OTA** 就会打到错的设备上（且不可逆）。
  List<String> get verifiedSessionSerials => [
    if ((info?.deviceId ?? '').isNotEmpty) info!.deviceId,
  ];

  /// 当前活动会话的屏幕类型码：优先固件 0x01 读到的，其次连接时广播里的（都没有则 0=未知）。
  int get sessionScreenCode =>
      info != null ? info!.screenType : broadcastScreenType;

  /// 这台后端记录的序列号是否指向当前活动会话。
  /// 后端记录与会话都必须有 6 字节完整 ID 并精确相等，且会话那一侧必须是
  /// **0x01 核实过**的值（见 [verifiedSessionSerials]）——广播值不具备认领资格。
  /// [screenCode]：设备记录的屏幕类型码（FrameScreenType.code）。传入后先按型号一票否决，
  /// 防「序列号 4/6 字节偶合」把不同型号设备误认成当前会话（跨型号串台）。
  bool sessionMatchesSerial(String serial, {int screenCode = 0}) {
    if (!connected || !isCompleteDeviceSerial(serial)) {
      return false;
    }
    if (!sameScreenCode(screenCode, sessionScreenCode)) {
      return false;
    }
    return sessionSerialsMatch(verifiedSessionSerials, serial);
  }

  /// 扫描结果的展示名：platformName → 广播名 → MAC。
  /// 完整蓝牙广播名（同小程序 `broadcast-match.fullBroadcastName`，2026-10-27 绑定时默认昵称用）：
  /// platformName / advName 取较长的那个。真机上两者常常只有一个带全（另一个为空或被截短），
  /// 取长的才是完整广播，如 `IJ_E348C21ED428`、`EF6-370`。都取不到返回空串，由调用方回落到原来的取值。
  static String fullBroadcastName(ScanResult result) {
    final a = result.device.platformName.trim();
    final b = result.advertisementData.advName.trim();
    return b.length > a.length ? b : a;
  }

  static String displayName(ScanResult result) {
    if (result.device.platformName.isNotEmpty) {
      return result.device.platformName;
    }
    if (result.advertisementData.advName.isNotEmpty) {
      return result.advertisementData.advName;
    }
    return result.device.remoteId.str;
  }

  /// 把蓝牙信号强度(RSSI，单位 dBm，越接近 0 越强)归到用户能看懂的展示档位。
  ///
  /// 现场 RSSI 容易受瞬时尖峰影响，展示口径与小程序统一保守下调一级：
  /// 原「极强」显示为「强」，其余依次下调，最弱档仍封底为「弱」。
  /// 此方法只供 UI 展示，不参与连接门槛或重试策略。
  /// 文字由 UI 层按当前语言渲染（见 bind_device_flow 的 signal 映射）；
  /// RSSI 缺省(0)或非法(≥0)时返回 null，由页面兜底成「--」。
  static BleSignalLevel? rssiToSignalLevel(int rssi) {
    if (rssi == 0 || rssi >= 0) {
      return null;
    }
    if (rssi >= -55) {
      return BleSignalLevel.strong;
    }
    if (rssi >= -67) {
      return BleSignalLevel.normal;
    }
    if (rssi >= -78) {
      return BleSignalLevel.weak;
    }
    return BleSignalLevel.veryWeak;
  }

  /// 连接前的信号闸阈值（原始 RSSI，dBm）：命中候选弱于此值时先等更强的一帧。
  /// -70dBm 取在原始 RSSI 的 -67~-78dBm 区间靠前位置，与小程序
  /// `active-device.WEAK_SIGNAL_RSSI` 同值。**与展示档位无关**——展示文案保守下调过一级
  /// （见 [rssiToSignalLevel]），但连接策略必须用原始 RSSI。
  static const int weakSignalRssi = -70;

  /// 弱信号最多等多久。广播间隔约 3s，1.5s 意味着「等下一帧再决定」；
  /// 等满仍不达标也照常连，绝不因信号弱阻断用户。
  static const Duration weakSignalWait = Duration(milliseconds: 1500);

  /// 弱信号闸的判据（[_WeakSignalGate] 与单测共用）。
  /// [rssi] 为 0 或非法（≥0）= 该机型没上报信号强度，无从判断，按原行为立即连。
  static bool shouldConnectAtRssi(int rssi, Duration waited) {
    if (rssi >= weakSignalRssi) {
      return true;
    }
    return waited >= weakSignalWait;
  }

  /// 扫描结果广播里解析到的屏幕尺寸文字（如 `3.7寸`/`5.89寸`）；无广播厂商数据时返回空串。
  static String screenLabelOf(ScanResult result) {
    final ad = advertisingOf(result);
    if (ad == null) {
      return '';
    }
    return FrameProtocol.screenTypes[ad.screenType]?.label ?? '';
  }

  /// 扫描结果广播里解析到的电量（0-100）；无广播厂商数据时返回 null。
  static int? batteryOf(ScanResult result) => advertisingOf(result)?.battery;

  /// 扫描结果广播里解析到的产品型号（如 `EF6-370`）；无广播厂商数据时返回空串。
  /// 供绑定时按机型匹配产品列表解析 productId（对齐小程序 `productScore` 的 model 维度）。
  static String modelOf(ScanResult result) {
    final ad = advertisingOf(result);
    if (ad == null) {
      return '';
    }
    return FrameProtocol.screenTypes[ad.screenType]?.model ?? '';
  }

  /// 解析扫描结果广播里的厂商数据（Screen_Type + 6 字节 Device_ID + 电量）。
  /// flutter_blue_plus 把厂商数据按 Company_ID 拆成 map，这里还原成
  /// [CompanyID(2 小端), ...payload] 的原始字节序喂给协议层（小程序侧拿到的就是这个布局）。
  static FrameAdvertising? advertisingOf(ScanResult result) {
    for (final entry in result.advertisementData.manufacturerData.entries) {
      final parsed = FrameProtocol.parseAdvertising([
        entry.key & 0xFF,
        (entry.key >> 8) & 0xFF,
        ...entry.value,
      ]);
      if (parsed != null) {
        return parsed;
      }
    }
    return null;
  }

  /// 把后端已绑定设备(只有序列号/名称)和扫描结果匹配，返回该设备的 [ScanResult]。
  /// 移植小程序 active-device.matchScannedDevice + list/detail 兜底规则：
  /// 连接已绑定设备不按名称匹配——设备名可随意改，广播名始终是产品名（EF6-370 等），
  /// 按名匹配在改名后必然「搜不到设备/连接不上」，且同型号广播名相同可能连错台。
  /// 没有完整序列号的历史记录不再按名称兜底；需要删除记录后重新绑定。
  ///
  /// 2026-08-11（同步小程序）：序列号比对改用 [broadcastCandidateMatch] 的**强弱两轮**
  /// —— 固件把广播 Device_ID 换成 6 字节后，`serialsMatch` 的「长度相同却不相等」会把
  /// 唯一的候选一票否决（写法/字节序但凡不同就筛不出任何设备）。**先挑强匹配**：
  /// 同批设备共享 OUI，弱匹配的 4 字节锚段可能偶合到邻居，让强匹配先挑走正主。
  /// 身份闸不动：连上后仍由 0x01 精确校验裁决。
  static ScanResult? matchScannedDevice(
    List<ScanResult> found, {
    required String serial,
    String name = '',
    int screenCode = 0,
    Set<String> excludedDeviceIds = const {},
  }) {
    if (!isCompleteDeviceSerial(serial)) {
      return null;
    }
    ScanResult? pick({required bool strongOnly}) {
      for (final result in found) {
        if (excludedDeviceIds.contains(result.device.remoteId.str)) {
          continue;
        }
        final ad = advertisingOf(result);
        if (ad == null) {
          continue;
        }
        // 型号(尺寸)对不上直接跳过，防扫描重连时把不同型号设备误配上（跨型号串台）。
        if (!sameScreenCode(screenCode, ad.screenType)) {
          continue;
        }
        if (broadcastCandidateMatch(ad.deviceId, serial, strongOnly: strongOnly)) {
          return result;
        }
      }
      return null;
    }

    return pick(strongOnly: true) ?? pick(strongOnly: false);
  }

  /// 扫描窗口走满、按序列号一个候选都没筛出来时的**兜底候选**（2026-08-11 同步小程序
  /// `matchScannedDeviceFallback`）：从「确认是本产品广播（Company_ID=0xFFFF）+ 屏型与本
  /// 记录一致」的设备里挑信号最强的一台，连上去让 0x01 裁决。
  ///
  /// ⚠️ **只在完整窗口结束后用，绝不能放进 `until`**：第一帧来的邻居设备会被抢着连上。
  /// 它的存在意义是「固件把广播 ID 换成了我们完全没预料到的写法」时仍有一条路可走；
  /// 连错了也只是多断一次链（身份闸照旧）。
  static ScanResult? matchScannedDeviceFallback(
    List<ScanResult> found, {
    int screenCode = 0,
    Set<String> excludedDeviceIds = const {},
  }) {
    ScanResult? best;
    for (final result in found) {
      if (excludedDeviceIds.contains(result.device.remoteId.str)) {
        continue;
      }
      final ad = advertisingOf(result);
      if (ad == null || !ad.companyMatched) {
        continue;
      }
      // 屏型必须对得上，且这里**要求两侧都已知**：兜底本就宽，不能再让「未知屏型」也进来。
      if (screenCode == 0 || ad.screenType != screenCode) {
        continue;
      }
      if (best == null || result.rssi > best.rssi) {
        best = result;
      }
    }
    return best;
  }

  /// 请求蓝牙权限并确认可以搜索（分层检查见 [BleScanBlock]，2026-12-12 起含安卓 6~11 的定位开关 / 定位权限）。
  /// 返回 false 表示不可用（调用方提示后中止）。
  Future<bool> ensurePermission() async {
    final status = await NativeDeviceApi.requestBluetoothPermissions();
    return status.scanBlock == null;
  }

  /// 内置广播名兜底白名单：拉产品列表失败/为空时用它，保证 3.7 寸 EF6-370 / 5.89 寸 EF6-589
  /// 两款目标相框仍能被搜到（对齐小程序 `bluetooth.js FALLBACK_BROADCAST_IDS`）。
  /// WiFi 版模板 `IJ_*` 只对 includeWifi 的扫描生效（见 [FrameBleClient.scan]）。
  static const List<String> _fallbackBroadcastIds = ['EF6-370', 'EF6-589', 'IJ_*'];

  /// 产品列表 broadcastId 白名单缓存：首次扫描拉取后整次会话复用；失败不缓存，便于下次重试
  /// （对齐小程序 `bluetooth.js cachedBroadcastIds`）。
  List<String>? _cachedBroadcastIds;

  /// 在途的白名单请求：多路扫描并发时共用同一次网络往返，不各打一遍。
  Future<List<String>>? _broadcastIdsRequest;

  /// **同步**取当前已知的白名单：缓存命中就是产品列表那份，否则内置兜底。
  ///
  /// 2026-08-28「搜设备要等几秒」的一半原因就在这里：原来每次扫描都先
  /// `await` 一次产品列表接口才起扫，弱网下这一步就是几秒（超时还会静默重试两次，
  /// 最坏 ~30s），而且接口返回空表时不写缓存 —— **每一次**扫描都要重付这笔。
  /// 现在扫描立刻用已知名单开跑，产品列表另走 [_refreshBroadcastIds] 在后台补。
  List<String> _knownBroadcastIds() {
    final cached = _cachedBroadcastIds;
    return cached != null && cached.isNotEmpty ? cached : _fallbackBroadcastIds;
  }

  /// 后台刷新产品列表白名单，交给 [FrameBleClient.scan] 的 `pendingAllowedNames` 收口。
  ///
  /// 已有缓存返回 null（不必刷）；拉取失败/为空返回空表（当作没刷到，继续用兜底名单）。
  /// 失败不写缓存，下次扫描会再试一次 —— 与原实现同口径，只是不再堵在起扫前面。
  Future<List<String>>? _refreshBroadcastIds() {
    final cached = _cachedBroadcastIds;
    if (cached != null && cached.isNotEmpty) {
      return null;
    }
    final inflight = _broadcastIdsRequest;
    if (inflight != null) {
      return inflight;
    }
    final request = BoltFoxApi.getProductBroadcastIds()
        .then((ids) {
          if (ids.isNotEmpty) {
            _cachedBroadcastIds = ids;
          }
          return ids;
        })
        // 拉产品列表失败（未登录/网络异常）：扫描继续用内置广播名兜底。
        .catchError((Object _) => const <String>[])
        .whenComplete(() => _broadcastIdsRequest = null);
    _broadcastIdsRequest = request;
    return request;
  }

  /// 扫描附近设备（去重 + 按信号强度排序）。
  ///
  /// [allowAll]=false（默认）：按产品列表 broadcastId 白名单只保留目标相框（兜底 EF6-370/EF6-589
  /// 两个尺寸），对齐小程序 `discoverDevices` 默认过滤——绑定/列表/详情/自动重连都只显示/匹配目标相框，
  /// 而不是把周围所有蓝牙设备都列出来。[allowAll]=true 放开过滤（硬件调试台排查用）。
  /// [onUpdate]：增量回调「当前已搜到的列表」，供绑定页「搜出一个显示一个」，不必等满 timeout。
  /// [includeWifi]：同时收录 WiFi 版设备（只有搜索设备页传；不传时与接入 WiFi 版之前完全一致）。
  Future<List<ScanResult>> scan({
    Duration timeout = const Duration(seconds: 8),
    bool allowAll = false,
    void Function(List<ScanResult> devices)? onUpdate,
    bool Function(List<ScanResult> devices)? until,
    bool includeWifi = false,
  }) async {
    // 在任何 await 之前先换代：这不仅作废已经进入底层的旧扫描，也能作废仍卡在
    // 产品白名单接口上的旧调用。否则页面退出时底层尚未起扫，stopScan 无从可停；
    // 等接口回包后旧页面反而会在后台新开一轮扫描，重进/刷新便再次互相干扰。
    final generation = ++_scanGeneration;
    // 已有在途扫描：**接管**它——先停掉、等它收网，再起自己这一轮。
    //
    // 旧实现是 `if (scanning) return results;`，即拿上一轮的存量结果直接返回。
    // 这正是「退出搜索页再进来搜不了、点刷新也没反应」的成因：从发现页按返回键
    // 出去时没人停扫（页面此前也没有 dispose），20s 窗口还在跑，重进来的这一轮
    // 于是原地返回上一轮的旧列表——页面瞬间画出一模一样的内容、`_scanning` 立刻置
    // false，看上去就是「刷新键是死的」。而一旦上一轮因为任何原因永远结束不了，
    // 这个标记就永久为真，只能杀进程（用户反馈的正是这个）。
    // 现在：新一轮总是真的开始，且 [FrameBleClient.scan] 的收网不再依赖平台状态流。
    await _supersedeRunningScan();
    if (generation != _scanGeneration) {
      return const <ScanResult>[];
    }
    scanning = true;
    // 上一轮的扫描结果必须清空后再扫。留着的话，「刚断开→立刻重连」这种时序里
    // matchScannedDevice 会匹配到上一轮的 ScanResult，把一个已失效的
    // BluetoothDevice 句柄交给 connect()，连接必然失败——正是「断开再连要点两次」
    // 的另一半成因。
    results = const [];
    notifyListeners();
    Future<List<ScanResult>>? run;
    try {
      // 白名单不再 await：先用已知名单开扫，产品列表在后台补（见 [_knownBroadcastIds]）。
      run = FrameBleClient.scan(
        timeout: timeout,
        allowedNames: allowAll ? null : _knownBroadcastIds(),
        pendingAllowedNames: allowAll ? null : _refreshBroadcastIds(),
        onUpdate: (list) {
          if (generation != _scanGeneration) {
            return;
          }
          results = list;
          notifyListeners();
          if (onUpdate != null) {
            onUpdate(list);
          }
        },
        until: until,
        includeWifi: includeWifi,
      );
      _runningScan = run;
      final scanned = await run;
      if (generation != _scanGeneration) {
        return const <ScanResult>[];
      }
      results = scanned;
      return results;
    } finally {
      if (run != null && identical(_runningScan, run)) {
        _runningScan = null;
      }
      // 旧轮次晚到的 finally 不能把新一轮的扫描状态关掉。
      if (generation == _scanGeneration) {
        scanning = false;
        notifyListeners();
      }
    }
  }

  /// 在途扫描的 future；[_supersedeRunningScan] 靠它等上一轮真正收网。
  Future<List<ScanResult>>? _runningScan;

  /// 扫描代次：新扫描/主动停扫都会递增，用于作废网络等待期和 BLE 等待期的旧调用。
  int _scanGeneration = 0;

  /// 停掉在途扫描并等它收完（无在途扫描时零开销）。
  ///
  /// 兜底超时是最后一道防线：万一 [FrameBleClient.scan] 因平台异常仍然挂住，
  /// 也只是这一次多等 2 秒，绝不能重演「`scanning` 永久为真、必须杀进程」。
  Future<void> _supersedeRunningScan() async {
    final running = _runningScan;
    if (running == null) {
      return;
    }
    try {
      await FrameBleClient.stopScan().timeout(const Duration(seconds: 2));
    } catch (_) {
      // 底层先同步触发 Dart 收网，再等待原生停扫；即便个别 ROM 的原生回调挂住，
      // 也不能让刷新按钮永远卡死。
    }
    try {
      await running.timeout(const Duration(seconds: 2));
    } catch (_) {
      // 上一轮自己的 finally 会归位状态；等不到也照常开新一轮。
    }
  }

  /// 立刻停止在途扫描，保留已搜到的 [results]。
  ///
  /// 在途的 [scan] 会因此提前 return（已搜到的照常返回），它自己的 finally 负责把
  /// `scanning` 归位并 notify，这里不抢着改状态。
  /// 不再用 `scanning` 做前置短路：那个标记只反映**本控制器**发起的扫描，
  /// 而停扫的意图是「让射频安静下来」，无条件下发才对（底层 stopScan 本身幂等）。
  Future<void> stopScan() async {
    final generation = ++_scanGeneration;
    final running = _runningScan;
    try {
      await FrameBleClient.stopScan().timeout(const Duration(seconds: 2));
    } catch (_) {
      // stopScan 的 Dart 收网动作已同步执行；原生层不回调时最多等到这里，不能永久锁住 UI。
    }
    if (running != null) {
      try {
        await running.timeout(const Duration(seconds: 2));
      } catch (_) {}
    }
    if (running != null && identical(_runningScan, running)) {
      _runningScan = null;
    }
    // 若停扫期间已有更新一代的新扫描启动，不能用旧 stop 的收尾覆盖它。
    if (generation == _scanGeneration) {
      scanning = false;
      notifyListeners();
    }
  }

  /// 连接设备并读取设备信息。成功返回 null，失败返回错误文案。
  Future<String?> connect(ScanResult result) {
    final ad = advertisingOf(result);
    return _connectDevice(
      result.device,
      traceName: 'connect-device',
      label: displayName(result),
      // 会话登记广播 4 字节 Device_ID：连接后广播就停了，此刻不记就再也拿不到
      broadcastId: ad?.deviceId ?? '',
      screenType: ad?.screenType ?? 0,
      plan: _connectPlanForRssi(result.rssi),
    );
  }

  /// 按候选的**原始** RSSI 选建连预算（见 [BleConnectPlan]）。
  ///
  /// 三档（分档仅 Android；iOS 的 `connect` 本身就是「一直等到连上」的语义，
  /// 而且 autoConnect 兜底在 iOS 上是空操作，一律用正常档）：
  ///
  /// | 档位 | 判据 | 定向连接 | autoConnect 兜底 | 总预算 |
  /// | --- | --- | --- | --- | --- |
  /// | 正常 | ≥ -70dBm | 5s → 8s | 8s | ≈21.4s |
  /// | 弱 | < -70dBm | 12s | 8s | ≈20.0s |
  /// | 极弱 | < -80dBm | 16s | 5s | ≈21.0s |
  ///
  /// 2026-08-01 重排：**总预算与上一版持平**，但把时间从 autoConnect（占空比 ≈0.9%）
  /// 挪回常规定向连接（≈50%）。上一版的分配（弱=5s+15s、极弱=0s+20s）建立在
  /// 「autoConnect 是弱信号唯一有效的牌」这个判断上，而按占空比算，那 15~20 秒里
  /// 真正在等广播的时间只有一百多毫秒——等于把弱信号最需要的「多覆盖几个广播事件」
  /// 花在了几乎不监听的机制上。旧分配可在自检页一键切回做对照
  /// （[BleTuning.androidConnectStrategy]）。
  ///
  /// `rssi == 0`（读不到）天然落进「正常」档：0 不小于任何一个负阈值。
  static BleConnectPlan _connectPlanForRssi(int rssi) {
    final legacy =
        BleTuning.androidConnectStrategy == AndroidConnectStrategy.autoConnectFirst;
    if (!Platform.isAndroid) {
      return legacy ? BleConnectPlan.legacyNormal : BleConnectPlan.normal;
    }
    if (rssi < FrameBleClient.veryWeakSignalRssi) {
      return legacy ? BleConnectPlan.legacyVeryWeak : BleConnectPlan.veryWeak;
    }
    if (rssi < weakSignalRssi) {
      return legacy ? BleConnectPlan.legacyWeak : BleConnectPlan.weak;
    }
    return legacy ? BleConnectPlan.legacyNormal : BleConnectPlan.normal;
  }

  /// 按 remoteId 直接建连（**不经扫描**），供直连快路径使用。
  ///
  /// 没有 ScanResult 也就没有广播厂商数据：`broadcastDeviceId`/`broadcastScreenType`
  /// 留空，会话身份完全由建连后读到的 0x01 完整 ID 提供——这不降低安全性，
  /// 因为广播短 ID 本来就只能筛候选、不能验身（见 `BLE_CONNECTION_AND_IDENTITY.md`）。
  Future<String?> connectByRemoteId(String remoteId, {String name = ''}) {
    return _connectDevice(
      BluetoothDevice.fromId(remoteId),
      traceName: 'connect-direct',
      label: name,
      broadcastId: '',
      screenType: 0,
      // 快路径是「赌一把」：赌不中必须马上回落扫描，既不重试也不走 autoConnect 兜底。
      plan: BleConnectPlan.probe,
    );
  }

  Future<String?> _connectDevice(
    BluetoothDevice device, {
    required String traceName,
    required String label,
    required String broadcastId,
    required int screenType,
    BleConnectPlan plan = BleConnectPlan.normal,
  }) async {
    // 重入护栏：并发连接（列表快速双击 / 自动重连撞上手动点连接）会让两次
    // _client.connect 交错覆盖 _device/订阅/_writeChar，且 broadcastDeviceId 与
    // 实际连上的设备错位——这正是序列号交叉认领最怕的输入。第二路直接拒绝。
    if (connecting) {
      return _l10n.bleBusyConnecting;
    }
    final trace = DeviceInteractionTrace(traceName);
    connecting = true;
    _connectionLease.taskStarted();
    deviceName = label;
    broadcastDeviceId = broadcastId;
    broadcastScreenType = screenType;
    notifyListeners();
    try {
      await trace.measure('gatt-connect-and-discover', () async {
        await _client.connect(device, plan: plan);
      });
      try {
        // 连接成功只同步页面需要的 0x01 核心信息。固件版本 0x03 不应挡在
        // loading 结束前；OTA 页面有独立的版本接口，详情已有后端版本兜底。
        info = await trace.measure(
          'read-core-info-0x01',
          _client.readTransferInfo,
        );
      } catch (_) {
        // 设备信息读取失败不阻断连接，后续可重试。
        info = null;
      }
      // 记住这台设备的 remoteId，下次复连可整段跳过扫描（见 [connectByRemoteId]）。
      // 写入点收敛在这里一处，绑定页/详情页/自动重连三条入口自动全覆盖；
      // 键用 0x01 自报的完整 ID —— 它就是后端记录的稳定身份，串台不了。
      final learned = info?.deviceId ?? '';
      if (isCompleteDeviceSerial(learned)) {
        unawaited(
          BleDirectConnectCache.instance.put(learned, device.remoteId.str),
        );
      }
      notifyListeners();
      trace.finish(success: true);
      return null;
    } catch (error) {
      info = null;
      notifyListeners();
      trace.finish(success: false);
      // 原始异常（含 android-code:133 / ANDROID_SPECIFIC_ERROR 等）只写日志，
      // 返回给 UI 的是本地化友好文案——避免把技术异常串直接弹进 toast，也让提示跟随语种。
      debugPrint('BLE connect failed: $error');
      // 超时单独成句（2026-08-01）：等一会儿再试比「靠近设备」更贴合超时的成因，
      // 且必须走 _l10n 才能跟随语种（TimeoutException 的 toString 恒为英文）。
      return isBleTimeoutError(error)
          ? _l10n.bleConnectTimeout
          : _l10n.bleConnectFailed;
    } finally {
      connecting = false;
      _connectionLease.taskFinished(afterTransfer: false);
      notifyListeners();
    }
  }

  /// 重新读取设备信息（图传前后刷新容量 / IMG_MASK）。
  Future<void> refreshInfo() async {
    try {
      info = await _client.readDeviceInfo();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> disconnect() async {
    _stopKeepAlive();
    unawaited(NativeDeviceApi.stopConnectionKeepAliveService());
    _connectionLease.linkEnded();
    await _client.disconnect();
    _transferInProgress = false;
    _clearConnectionState();
    notifyListeners();
  }

  /// 对已建立的 GATT 会话做最终身份确认。
  ///
  /// 扫描广播只有 4 字节短 ID，同尺寸设备可能相同；必须读取 0x01 的 6 字节完整
  /// Device_ID 后再与用户点击的后端记录核对。名称是可编辑展示字段，不参与物理身份。
  /// 验身的三种结局。
  ///
  /// **[unreadable] 与 [mismatched] 必须分开**（2026-08-12，同步小程序
  /// `docs/changes/2026-08-12-OTA失败中断不再拖垮设备连接.md` ①）：
  /// 「0x01 读不回来」**不是**「这台不是我要的」的证据 —— 设备刚被中断的 DFU 折腾过、
  /// 正在收拾自己的状态机时，读超时是常态。此前两者都返回 false，调用方一律按「串台」处理：
  /// 把这个 remoteId **永久排除**出本次编排、并删掉直连缓存。于是 OTA 失败后第一次重连
  /// 就把**正确的那台**排除掉了，后面几轮无论怎么扫都只剩「未搜索到该电子纸设备」——
  /// 与小程序那边「升级失败后连不上，杀掉重进才好」是同一个现场，只是成因相反：
  /// 小程序是**该断不断**，这里是**断了还顺手把它拉黑**。
  Future<_IdentityVerdict> _verifyBoundDeviceIdentity({
    required String serial,
  }) async {
    if (!isCompleteDeviceSerial(serial)) {
      return _IdentityVerdict.mismatched;
    }
    // 连上后只认 0x01 完整 6 字节 ID（对齐小程序 deviceInfoMatches），不再按屏型否决：
    // 完整 ID 精确相等本身就比屏型强；原来这里拿记录码和 0x01 原始屏型字节比，新机型报
    // 不认识的码就被判「不是这台」，断开、排除后报未搜到，且不打日志（2026-10-23，EC-370）。
    var actual = info?.deviceId ?? '';
    if (actual.isEmpty) {
      try {
        info = await _client.readTransferInfo();
        actual = info?.deviceId ?? '';
        notifyListeners();
      } catch (error) {
        debugPrint(
          '[BLE identity] failed to read 0x01 expected=$serial error=$error',
        );
        return _IdentityVerdict.unreadable;
      }
      if (actual.isEmpty) {
        // 读回来了却没有 Device_ID：同样是「无从判定」，不能当成「不是这台」
        debugPrint('[BLE identity] 0x01 returned no device id expected=$serial');
        return _IdentityVerdict.unreadable;
      }
    }
    final matched = verifiedDeviceSerialMatch(serial, actual);
    if (!matched) {
      debugPrint(
        '[BLE identity] mismatch expected=${normalizeSerial(serial)} '
        'actual=${normalizeSerial(actual)} '
        'broadcast=${normalizeSerial(broadcastDeviceId)} '
        'name=$deviceName',
      );
    }
    return matched ? _IdentityVerdict.verified : _IdentityVerdict.mismatched;
  }

  /// 连接一台已绑定设备（移植小程序 active-device.ensureDeviceConnected 语义）。
  /// ① 已有活动会话且完整身份匹配 → 直接复用（切页/改名/重拉列表后不再重扫，
  ///    否则设备被自己这条会话占线不广播，重扫必然搜不到）；
  /// ② 否则扫描广播只筛候选 → 建连读取 0x01 完整 ID 严格确认；
  /// ③ 身份不符则断开、排除该 BLE 候选并继续扫描，绝不把 B 会话认领给 A。
  /// 成功返回 null，失败返回错误文案。
  Future<String?> connectBoundDevice({
    required String serial,
    String name = '',
    int screenCode = 0,
  }) async {
    // 同 [connect] 的重入护栏：连接编排进行中不接受第二路。
    if (connecting) {
      return _l10n.bleBusyConnecting;
    }
    if (!isCompleteDeviceSerial(serial)) {
      return _l10n.bleIncompleteDeviceIdentity;
    }
    final trace = DeviceInteractionTrace('connect-bound-device');
    if (sessionMatchesSerial(serial, screenCode: screenCode)) {
      _connectionLease.noteActivity();
      trace.mark('reuse-active-session');
      trace.finish(success: true);
      return null;
    }
    // 现有会话可能只登记到广播 ID（此前 0x01 读取失败）。如果它**看起来**像目标，
    // 先补读 0x01 验身；确认成功才复用，失败再断开重扫。
    // 判据用候选口径（[broadcastCandidateMatch]，含 6 字节字节序相反的写法）而不是严格的
    // serialsMatch：这里放宽是安全的 —— 紧接着就是 0x01 精确校验，放宽只影响「要不要多读一次」。
    if (connected &&
        sameScreenCode(screenCode, sessionScreenCode) &&
        sessionSerials.any((value) => broadcastCandidateMatch(value, serial))) {
      if (await _verifyBoundDeviceIdentity(
            serial: serial,
          ) ==
          _IdentityVerdict.verified) {
        _connectionLease.noteActivity();
        trace.mark('reuse-verified-active-session');
        trace.finish(success: true);
        return null;
      }
    }
    final permitted = await trace.measure('permission', ensurePermission);
    if (!permitted) {
      trace.finish(success: false, stage: 'permission-denied');
      return _l10n.bleUnavailable;
    }
    // 单连接模型：正连着别的设备时先断开，避免底层双连接互相干扰。
    if (connected) {
      await trace.measure('disconnect-previous-session', disconnect);
    }
    final excludedDeviceIds = <String>{};
    // 同一个 remoteId 已经连失败几次。连接失败**不等于**「这台不是我要的」：
    // 句柄可能刚失效（设备重启/安卓随机地址轮换）、也可能就是一次瞬时抖动，
    // 重扫拿到新鲜句柄再连往往就成了。所以只有反复失败才把它排除掉。
    final connectFailures = <String, int>{};
    String? lastConnectError;

    // ① 系统已连接表兜底：设备被系统层占着时**它不广播**，扫描永远搜不到。
    if (await _tryConnectSystemDevice(
      serial: serial,
      name: name,
      screenCode: screenCode,
      trace: trace,
      excludedDeviceIds: excludedDeviceIds,
    )) {
      trace.finish(success: true, stage: 'system-device-verified');
      return null;
    }

    // ② 直连快路径：命中本机缓存就短超时直连上次的 remoteId，成功即整段跳过扫描。
    final directProbed = await _tryDirectConnect(
      serial: serial,
      name: name,
      screenCode: screenCode,
      trace: trace,
      excludedDeviceIds: excludedDeviceIds,
    );
    if (directProbed == _DirectConnectOutcome.verified) {
      trace.finish(success: true, stage: 'direct-connect-verified');
      return null;
    }

    // ③ 完整扫描 → 筛候选 → 建连 → 0x01 验身。
    // 同短 ID 设备通常为两台，且每台允许一次「原地重连」，最多 4 轮，
    // 避免异常广播环境下无限循环。
    //
    // 整条编排有两道刹车，都是为了「连不上时别把用户按在 loading 上磨到天荒地老」：
    //  · [_connectOrchestrationBudget]：到点后不再**开**新一轮（进行中的那一轮跑完）；
    //  · 连接失败优先「原地重连」而不是重扫（见下面的 retryTarget）。
    final orchestration = Stopwatch()..start();
    // 上一轮连失败、值得原地再试一次的候选（不重扫，直接拿同一个句柄再连）。
    ScanResult? retryTarget;
    for (var attempt = 0; attempt < 4; attempt += 1) {
      if (orchestration.elapsed >= _connectOrchestrationBudget) {
        trace.mark('orchestration-budget-exhausted-${attempt + 1}');
        break;
      }
      var target = retryTarget;
      retryTarget = null;
      if (target != null) {
        // 原地重连：设备刚被我们断开，要几百毫秒~1s 才恢复广播；定向连接靠的正是
        // 那个广播事件，立刻重发只会白扔一次机会。
        trace.mark('retry-without-rescan-${target.device.remoteId.str}');
        await Future<void>.delayed(_directRetryDelay);
      } else {
        // 弱信号不抢第一帧：命中即停会在「刚擦边收到第一帧」时就发起连接，而那一帧往往是
        // 整个窗口里信号最差的时刻，连接成功率最低（现场表现正是高 RSSI 一点就连上、
        // -67~-78dBm 区间经常连不上）。信号够强/读不到 RSSI 时行为完全不变：扫到即走。
        final gate = _WeakSignalGate();
        // 闸门放行的那一台**就地捕获**，不再等扫描返回后重新 match 一遍。两个理由：
        // ① 同短 ID 的两台都在场时，窗口末尾按 RSSI 重排后「第一个匹配」可能已经换了一台，
        //    于是连的不是闸门放行的那一台；
        // ② 建连预算是按「开闸那一刻那一帧的 RSSI」选的（见 [_connectPlanForRssi]），
        //    重新 match 拿到的是最后一包的 RSSI，两者对不上时会选错档位。
        ScanResult? gated;
        final found = await trace.measure(
          'scan-${attempt + 1}',
          () => scan(
            // 12 秒（原 6 秒）：相框被 GATT 占着时不广播，断开后要好几秒才恢复广播。
            // 排除已验错候选后继续扫，直到找到另一个同短 ID、同尺寸候选。
            timeout: const Duration(seconds: 12),
            until: (list) {
              final hit = matchScannedDevice(
                list,
                serial: serial,
                name: name,
                screenCode: screenCode,
                excludedDeviceIds: excludedDeviceIds,
              );
              if (hit == null || !gate.shouldConnectNow(hit.rssi)) {
                return false;
              }
              gated = hit;
              return true;
            },
          ),
        );
        // 闸门没开过（等满整窗才收网）时才回落到「在最终列表里找」。
        target =
            gated ??
            matchScannedDevice(
              found,
              serial: serial,
              name: name,
              screenCode: screenCode,
              excludedDeviceIds: excludedDeviceIds,
            );
        if (target == null) {
          // 整窗都没筛出候选：最后从「本产品广播 + 同屏型」里挑信号最强的一台试一次
          // （固件换了我们没预料到的广播 ID 写法时的唯一出路，身份仍由 0x01 裁决）。
          target = matchScannedDeviceFallback(
            found,
            screenCode: screenCode,
            excludedDeviceIds: excludedDeviceIds,
          );
          if (target != null) {
            trace.mark('fallback-candidate-${target.device.remoteId.str}');
            debugPrint(
              '[BLE] 按序列号未筛出候选，改用同型号兜底候选 '
              '${target.device.remoteId.str}（连上后仍由 0x01 校验身份）',
            );
          }
        }
      }
      if (target == null) {
        break;
      }
      // 定住这一轮的候选：下面的闭包捕获的必须是不可变的那个引用
      // （`target` 是可变局部变量，闭包里不参与类型提升）。
      final chosen = target;
      final remoteId = chosen.device.remoteId.str;
      // 扫描与 GATT 建连抢同一路射频：等停扫真正沉淀下来再连（弱信号下这是主因之一）。
      await FrameBleClient.settleAfterScan();
      final error = await trace.measure(
        'connect-and-read-info-${attempt + 1}',
        () => connect(chosen),
      );
      if (error != null) {
        lastConnectError = error;
        final failures = (connectFailures[remoteId] ?? 0) + 1;
        connectFailures[remoteId] = failures;
        // 只有同一台反复连不上才排除。第二次机会**不再重扫**：
        //  · 安卓的 remoteId 就是 MAC，本相框不做地址轮换，句柄不会因为一次失败就失效；
        //  · 重扫要付 12s + 一个起扫名额，而安卓 5 次/30s 的限额一旦触顶，
        //    后面的扫描会被系统静默降级成「整窗搜不到」——重试自己把重试搞垮。
        // 真·句柄失效（设备重启换了地址）由「排除后的下一轮重扫」兜底，语义不变。
        if (failures >= _maxConnectFailuresPerCandidate) {
          excludedDeviceIds.add(remoteId);
          trace.mark('connect-failed-excluded-$remoteId');
        } else {
          retryTarget = chosen;
          trace.mark('connect-failed-will-retry-$remoteId');
        }
        if (connected) {
          await disconnect();
        }
        continue;
      }
      final verdict = await _verifyBoundDeviceIdentity(
        serial: serial,
      );
      if (verdict == _IdentityVerdict.verified) {
        if (directProbed == _DirectConnectOutcome.missed) {
          // 直连没连上、扫描却连上了同一台 ⇒ 设备本来就够得着，是直连这条路不通。
          _noteDirectConnectMiss();
        }
        trace.finish(success: true, stage: 'identity-verified');
        return null;
      }
      // 验身没过一律先断链：连上了却不能用的链路留着，只会让设备被自己占住不广播
      //（单连接设备被占时不再广播，下一轮扫描必然「未搜索到」）。断链是幂等的。
      await disconnect();
      if (verdict == _IdentityVerdict.mismatched) {
        excludedDeviceIds.add(remoteId);
        // 身份不符：这个句柄绝不能再留在直连缓存里，否则每次复连都先串一次台。
        await BleDirectConnectCache.instance.remove(serial);
        trace.mark('identity-mismatch-excluded-$remoteId');
      } else {
        // 读不到 0x01：**不排除、也不删缓存**——这多半就是我们要的那台，只是它此刻
        // 正忙（刚被中断的 DFU、刚重启）。按「连接失败」同款处理：允许原地重连一次，
        // 反复读不到才排除。把它拉黑等于亲手制造「设备就在眼前却搜不到」。
        final failures = (connectFailures[remoteId] ?? 0) + 1;
        connectFailures[remoteId] = failures;
        if (failures >= _maxConnectFailuresPerCandidate) {
          excludedDeviceIds.add(remoteId);
          trace.mark('identity-unreadable-excluded-$remoteId');
        } else {
          retryTarget = chosen;
          trace.mark('identity-unreadable-will-retry-$remoteId');
        }
      }
    }
    trace.finish(success: false, stage: 'verified-target-not-found');
    return lastConnectError ?? _l10n.bleDeviceNotFound;
  }

  /// 同一个 remoteId 允许连失败几次才把它排除出候选。
  static const int _maxConnectFailuresPerCandidate = 2;

  /// 「原地重连」前的等待：设备刚被断开要几百毫秒~1s 才恢复广播，
  /// 而定向连接等的就是那个广播事件——立刻重发等于白扔一次机会。
  static const Duration _directRetryDelay = Duration(milliseconds: 800);

  /// 整条连接编排的软预算：到点后不再**开**新一轮（已经开始的那一轮跑完）。
  ///
  /// 取 35s 的算法：最坏的一轮 = 扫描 12s + 弱档建连 ≈20s ≈ 32s，所以正常情况下
  /// 「第一轮扫描 + 第一台候选连两次」跑得完；而一旦真的连不上，用户最多在 loading 上
  /// 等到「当前这一轮结束」，不会像改前那样最坏 4 轮 ≈128s——那种长度用户只会当成卡死，
  /// 早就自己杀进程了，多出来的那几十秒一点收益都没有。
  static const Duration _connectOrchestrationBudget = Duration(seconds: 35);

  /// 系统已连接表里最多试几个候选（每个都要花一次短超时建连，必须夹住）。
  static const int _maxSystemDeviceCandidates = 2;

  /// 系统已连接表兜底：**扫描治不了的那一类「搜不到」**。
  ///
  /// BLE 设备一旦被连上就停止广播。所以只要相框此刻被系统层占着——微信小程序还连着、
  /// 上一个进程被杀时 GATT 没收干净、或别的 App 连过——扫描窗口开到 60 秒也一台都搜不到，
  /// 用户看到的是「设备明明开着、就是搜不到」，还会被引到「是不是没开机」的错误方向。
  /// 这类情况下设备就躺在系统的已连接表里，直接拿它建连几乎瞬时完成（ACL 链路已经在了，
  /// 只是我们这个 App 还没有自己的 GATT 客户端）。
  ///
  /// 安全边界：
  /// ① Android 的 `systemDevices` 会把**所有** GATT 已连接设备都返回（服务过滤只在 iOS 生效），
  ///    耳机/手表都在里面。所以先用扫描同款的广播名白名单筛一遍——名字取不到就直接跳过，
  ///    宁可放弃这次提速，也绝不拿 3 秒超时去连用户的耳机。
  /// ② 白名单只筛「是不是相框」，**认不认领由 0x01 完整 ID 说了算**，与扫描路径同一把尺子。
  /// ③ 候选数量夹在 [_maxSystemDeviceCandidates]，最坏多花两次短超时。
  ///
  /// 返回 true 表示已连上并通过验身，调用方可直接成功返回。
  Future<bool> _tryConnectSystemDevice({
    required String serial,
    required String name,
    required int screenCode,
    required DeviceInteractionTrace trace,
    required Set<String> excludedDeviceIds,
  }) async {
    List<BluetoothDevice> candidates;
    try {
      // 只用**已缓存**的白名单，绝不在这里 await 产品列表接口：那是一次网络请求，
      // 弱网下能卡好几秒——快路径一旦要等网络就不再是快路径了（扫描那一步本来就会拉，
      // 拉到后整次会话复用）。没缓存就退回内置的两款相框广播名，够用且零开销。
      final allow = (_cachedBroadcastIds ?? _fallbackBroadcastIds)
          .map((s) => s.trim().toUpperCase())
          .where((s) => s.isNotEmpty)
          .toList();
      if (allow.isEmpty) {
        return false; // 没有白名单就没有安全的筛选依据，直接放弃这条快路径。
      }
      final sys = await FlutterBluePlus.systemDevices([
        Guid(FrameProtocol.serviceUuid),
      ]);
      candidates = sys
          .where((device) {
            if (excludedDeviceIds.contains(device.remoteId.str)) {
              return false;
            }
            final platformName = device.platformName.toUpperCase();
            return allow.any((allowed) => platformName.contains(allowed));
          })
          .take(_maxSystemDeviceCandidates)
          .toList();
    } catch (_) {
      return false; // 查询失败不影响主链：照常走扫描。
    }
    if (candidates.isEmpty) {
      return false;
    }
    for (final device in candidates) {
      final remoteId = device.remoteId.str;
      final error = await trace.measure(
        'system-device-connect',
        () => _connectDevice(
          device,
          traceName: 'connect-system-device',
          label: name,
          // 没有 ScanResult 就没有广播厂商数据；身份完全由 0x01 提供（同直连快路径）。
          broadcastId: '',
          screenType: 0,
          // 链路已经在了，连不上多半是刚被放掉：短超时快速失败、回落扫描。
          plan: BleConnectPlan.probe,
        ),
      );
      final verdict = error == null
          ? await _verifyBoundDeviceIdentity(
              serial: serial,
            )
          : null;
      if (verdict == _IdentityVerdict.verified) {
        return true;
      }
      if (verdict == _IdentityVerdict.mismatched) {
        // 是相框但不是这一台：排除，别让紧接着的扫描再连一遍。
        excludedDeviceIds.add(remoteId);
        trace.mark('system-device-identity-mismatch-$remoteId');
        // 刚用 0x01 证明了这个句柄不是本设备。若直连缓存正好指着它，那条记录
        // 已被证伪，立刻删掉——留着只会让下次复连先白花一次 3s 探测。
        if (await BleDirectConnectCache.instance.get(serial) == remoteId) {
          await BleDirectConnectCache.instance.remove(serial);
        }
      } else if (verdict == _IdentityVerdict.unreadable) {
        // 读不到 0x01 不构成「不是这台」的证据（见 [_IdentityVerdict]）：不排除、不删缓存，
        // 下面断链后交给扫描路径再试一次——它可能正是我们要的那台，只是此刻正忙。
        trace.mark('system-device-identity-unreadable-$remoteId');
      }
      if (connected) {
        await disconnect();
      }
    }
    return false;
  }

  /// 直连快路径连续「设备够得着、但直连不通」几次后，本进程内不再尝试快路径。
  ///
  /// 这条自适应闸门是为 iOS 准备的：Android 的 remoteId 就是 MAC，不扫描直接连是
  /// 标准用法；iOS 的 remoteId 是系统给外设生成的 UUID，能否不扫描直连取决于插件
  /// 底层有没有走 `retrievePeripherals(withIdentifiers:)`。若这条路在某个平台/版本上
  /// 根本不通，探测就会变成每次复连白花 3 秒——累计两次即自动关掉，不留长期回归。
  static const int _directConnectMissLimit = 2;
  int _directConnectMisses = 0;
  bool _directConnectDisabled = false;

  void _noteDirectConnectMiss() {
    if (_directConnectDisabled) {
      return;
    }
    _directConnectMisses += 1;
    if (_directConnectMisses >= _directConnectMissLimit) {
      _directConnectDisabled = true;
      debugPrint(
        '[BLE direct] 连续 $_directConnectMisses 次「直连失败但扫描成功」，'
        '本次进程内停用直连快路径',
      );
    }
  }

  /// 直连快路径：命中缓存就按上次的 remoteId 短超时直连，跳过整段扫描。
  ///
  /// 三种结果：[_DirectConnectOutcome.verified] 已连上并通过 0x01 验身（调用方可直接返回成功）；
  /// [_DirectConnectOutcome.missed] 探测过但没成（调用方回落扫描，并在扫描成功时记一次 miss）；
  /// [_DirectConnectOutcome.skipped] 没有可用缓存 / 已停用（不计 miss）。
  Future<_DirectConnectOutcome> _tryDirectConnect({
    required String serial,
    required String name,
    required int screenCode,
    required DeviceInteractionTrace trace,
    required Set<String> excludedDeviceIds,
  }) async {
    if (_directConnectDisabled) {
      return _DirectConnectOutcome.skipped;
    }
    final cachedId = await BleDirectConnectCache.instance.get(serial);
    if (cachedId.isEmpty || excludedDeviceIds.contains(cachedId)) {
      return _DirectConnectOutcome.skipped;
    }
    final error = await trace.measure(
      'direct-connect-probe',
      () => connectByRemoteId(cachedId, name: name),
    );
    final verdict = error == null
        ? await _verifyBoundDeviceIdentity(
            serial: serial,
          )
        : null;
    if (verdict == _IdentityVerdict.verified) {
      _directConnectMisses = 0;
      return _DirectConnectOutcome.verified;
    }
    // 连上了但**读到的 ID 不是这台**（缓存串台）：排除这个句柄，别让它下次再来一遍。
    // 读不到 0x01 则不排除（见 [_IdentityVerdict]）——缓存指的很可能就是正确的那台，
    // 只是它此刻正忙；把它拉黑会让紧接着的扫描连正确设备都跳过。
    if (verdict == _IdentityVerdict.mismatched) {
      excludedDeviceIds.add(cachedId);
      trace.mark('direct-connect-identity-mismatch');
    } else if (verdict == _IdentityVerdict.unreadable) {
      trace.mark('direct-connect-identity-unreadable');
    }
    // 赌不中就必须把缓存删掉：留着的话，设备真的离线/换了地址时，
    // 每次复连都要先白花一次探测超时。下一次扫描连上后会重新写入。
    await BleDirectConnectCache.instance.remove(serial);
    if (connected) {
      await disconnect();
    }
    return _DirectConnectOutcome.missed;
  }

  /// 回前台「连接体检」（移植小程序 device-ble.reconcileConnections）：
  /// 系统在后台挂起蓝牙时，断开事件可能不补发，内存会话会假报「已连接」——
  /// 下次操作复用死会话导致写失败/超时。这里用系统「已连接设备」列表对账，
  /// 已断的清掉，使 connected 恢复如实；不主动重连（连接保持「按需手动」）。
  /// 返回 true 表示清理掉了一条死会话。查询异常时保守不动，留待下次操作真实校验。
  Future<bool> reconcileConnections() async {
    final dev = _client.device;
    if (dev == null || !_client.connected) {
      return false; // 没有会话，零开销
    }
    try {
      // 问 **OS** 的真实已连接表（systemDevices），而不是 FlutterBluePlus 自己的
      // 内存镜像（connectedDevices）——后者恰恰由「可能没补发的断开事件」驱动更新，
      // 本方法要治理的死会话场景下它会和 _client.connected 一起谎报 true，
      // 体检就成了恒 false 的空转。iOS 要求按服务过滤，传相框主服务 FF00。
      final sys = await FlutterBluePlus.systemDevices([
        Guid(FrameProtocol.serviceUuid),
      ]);
      final alive = sys.any((d) => d.remoteId == dev.remoteId);
      if (alive) {
        return false;
      }
      await disconnect();
      return true;
    } catch (_) {
      // 查询异常保守不动（维持原语义），留待下次操作时真实校验。
      return false;
    }
  }

  bool otaInProgress = false;

  /// 设备固件 OTA(DFU) 升级。复用图传已建立的连接（OTA 走独立的 FF10 服务）。
  ///
  /// 升级要求当前已连接设备（[connected]），否则抛 [OtaException]。
  ///
  /// ⚠️ 2026-08-13（两端同步）：**干跑（本地校验编码/分包，不连蓝牙）整套已删除**——
  /// 它让「升级成功」有了两种含义，真机联调时很容易把干跑的成功当成设备真的升上去了。
  Future<OtaResult> upgradeFirmware(
    OtaFirmwarePackage pkg, {
    String expectedSerial = '',
    int expectedScreenCode = 0,
    void Function(OtaProgress)? onProgress,
    bool Function()? shouldAbort,
    void Function(String dir, String hex)? onMonitor,
    int pace = 3,
    int expectPanel = 0,
    String expectVersion = '',
  }) async {
    if (expectedSerial.isEmpty ||
        !sessionMatchesSerial(expectedSerial, screenCode: expectedScreenCode)) {
      throw OtaException('当前连接的不是要升级的设备，请返回详情页重新连接');
    }

    otaInProgress = true;
    _connectionLease.taskStarted();
    notifyListeners();
    try {
      try {
        return await _runDfuAttempt(
          pkg,
          onProgress: onProgress,
          shouldAbort: shouldAbort,
          onMonitor: onMonitor,
          pace: pace,
          expectPanel: expectPanel,
          expectVersion: expectVersion,
        );
      } on OtaAbortedException {
        rethrow;
      } on OtaException catch (error) {
        // 设备还停在上一轮没走完的 DFU 里（START 回 0x05 / 头信息始终收不下）：
        // 此刻它一个 payload 字节都没收下，断链让它复位后从 START 整轮重来是安全的。
        // 不这么做的话，用户之后每次点升级都被同一个状态挡住，只能去重启设备。
        if (!error.isWedgedSession || (shouldAbort?.call() ?? false)) rethrow;
        onProgress?.call(
          const OtaProgress(
            phase: 'starting',
            percent: 13,
            message: '设备仍停在上一次升级状态，正在断开复位后重试…',
          ),
        );
        await disconnect();
        await Future<void>.delayed(_dfuStateResetWait);
        if (shouldAbort?.call() ?? false) throw OtaAbortedException();
        final reconnectError = await connectBoundDevice(
          serial: expectedSerial,
          screenCode: expectedScreenCode,
        );
        if (reconnectError != null) {
          throw OtaException('设备复位后重连失败：$reconnectError');
        }
        try {
          return await _runDfuAttempt(
            pkg,
            onProgress: onProgress,
            shouldAbort: shouldAbort,
            onMonitor: onMonitor,
            pace: pace,
            expectPanel: expectPanel,
            expectVersion: expectVersion,
          );
        } on OtaException catch (retryError) {
          throw _wedgedRetryError(retryError);
        }
      }
    } finally {
      otaInProgress = false;
      _connectionLease.taskFinished();
      notifyListeners();
    }
  }

  /// 断链复位后留给设备退出 DFU 状态的时间。
  static const Duration _dfuStateResetWait = Duration(seconds: 3);

  /// 一轮完整的 DFU：开传输档 → START → 头信息握手 → 传数据 → END。
  Future<OtaResult> _runDfuAttempt(
    OtaFirmwarePackage pkg, {
    void Function(OtaProgress)? onProgress,
    bool Function()? shouldAbort,
    void Function(String dir, String hex)? onMonitor,
    int pace = 3,
    int expectPanel = 0,
    String expectVersion = '',
  }) async {
    final dev = _client.device;
    if (dev == null || !_client.connected) {
      throw OtaException('设备未连接，请先在详情页连接设备后再升级');
    }
    final ota = FrameOtaClient(dev)..onMonitor = onMonitor;
    try {
      // OTA 与图传共用同一物理连接：升级前同样切到极速连接间隔（0x13 + HIGH 优先级），
      // 结束后回落空闲档。否则整轮 OTA 跑在 100ms 空闲间隔上，PRN=3 的停等每次
      // ACK 往返最多白等 ~100ms，240KB 固件要多花约 1 分钟。
      await _client.beginTransferSession();
      return await ota.upgradeFirmware(
        pkg,
        onProgress: onProgress,
        shouldAbort: shouldAbort,
        pace: pace,
        expectPanel: expectPanel,
        expectVersion: expectVersion,
      );
    } finally {
      // 只取消 OTA 自身的 FF11 通知订阅；物理连接由 _client 持有（升级后设备多半已重启断开）。
      await ota.disconnect();
      // 回落空闲连接间隔。升级成功设备会复位重启断开连接——endTransferSession
      // 对已断链是安全的 best-effort（内部检查 _linkAlive 并吞掉 0x13 失败）。
      await _client.endTransferSession();
    }
  }

  /// 复位重来那一轮仍然失败：把「该去断电重启设备」说清楚，别让用户以为是包或信号的问题。
  OtaException _wedgedRetryError(OtaException error) {
    if (error.kind == OtaFailureKind.startRejectedBusy) {
      return OtaException(
        'OTA 启动被拒绝：设备仍停在上一次未完成的升级状态（${otaResultText(0x05)}）。请把设备断电重启后再试。',
      );
    }
    if (error.kind == OtaFailureKind.headerStuck) {
      final rejected = error.message.contains('状态错误');
      return OtaException(
        rejected
            ? '设备一直报「设备状态错误」：它接受了 START，却在两轮连接、多次重发里始终不肯受理 128 字节头信息，'
                  '说明设备端的 OTA 状态没有复位。请把设备断电重启后再试。（升级包本身不对时设备会回 0x0A~0x0E，而不是 0x05。）'
            : '头信息握手无应答：设备接受了 START，却在两轮连接、多次重发里都没有回复 128 字节头信息的校验结果。'
                  '请把设备断电重启后再试（升级包与面板/型号不匹配时设备会明确回 0x0C，而不是不应答）。',
      );
    }
    return error;
  }
}
