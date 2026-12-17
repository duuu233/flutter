import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../device/serial_match.dart';
import '../../../routes/app_routes.dart';
import '../../../shared/l10n/app_l10n.dart';
import '../../../shared/permission_gate.dart';
import '../../../shared/widgets/low_battery_tip.dart';
import '../../../state.dart';
import 'package:BoltStar/src/shared/widgets/app_dialog.dart';
import 'package:BoltStar/src/shared/widgets/app_widgets.dart';
import 'package:BoltStar/src/shared/widgets/device_filter_chip.dart';
import 'package:BoltStar/src/shared/widgets/figma_common.dart';
import '../../cast/cast_upload_limit.dart';
import '../../cast/presentation/cast_preview_page.dart';
import '../../cast/recast_download.dart';
import '../../../network/iot/iot_api.dart';
import '../../../network/iot/iot_client.dart';
import '../../wifi/wifi_l10n.dart';
import '../../wifi/wifi_status.dart';

/// 「我的相册」，对照微信小程序 `photo-album/subpackages/album/list`
/// （2026-08-04 由原「设备照片」+「投屏管理」两个模块合并而来）。
///
/// 口径：
/// - 列表 = **投屏成功**的记录（[PhotoFrameState.refreshCastRecords] 带 `deviceUploadState:1`），
///   按设备分类（顶栏设备下拉即分类器），缩略图就是当次投屏的那张，与设备上的画面一致；
/// - 沿用原「设备照片」页的整套 UI：常驻可选（全选 + 数量 + 每格选择圈 + 底部三枚圆钮）；
/// - 底部第一枚由原「刷新屏幕(0x24)」改为「再次投屏」：单选投一张、多选/全选按批量传输
///   走同一条链路（上限 [CastUploadLimit.batchLimit]）；
/// - 底部第二枚是删除：设备槽位(0x12) + **来源投屏记录**两处一起删。
///
/// ⚠️ 本页（2026-08-17 起）**不再调用任何「我的图库」接口**：数据来源只剩设备列表
///    （[PhotoFrameState.refreshDevices]，铺设备下拉）与投屏成功记录
///    （[PhotoFrameState.refreshCastRecords]，铺网格）。
///    · 删除索引的唯一来源是**这条投屏记录自己的 `imgIndex`**（见
///      [PhotoFrameState.resolveDeleteSlots]）：列表本就是投屏记录铺的，记录里的索引正是投屏成功时
///      `editUserProductImgRecord` 写进去的那份；缺索引整批终止，绝不推算。
///    · 再次投屏的图直接用记录自己的 `img`：2026-07-22 起上传的就是原图，图库照片与这条记录
///      本就是同一次上传的同一张，绕图库那一跳只多一个请求。
///    · 唯一保留的「清空」相关行为是提醒：进页面/切设备时查 `getUserProductClearImg`
///      （[_checkDeviceClearStatus]），它查的是 UserProduct 侧设备状态，不属于图库列表链路。
class GalleryPage extends StatefulWidget {
  const GalleryPage({super.key, required this.state});

  final PhotoFrameState state;

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> with RouteAware {
  /// 已选中的**投屏记录 id**（upirId），不是相册照片 id。
  final Set<String> _selectedIds = <String>{};
  // 仅记当前页最近一批未确认的记录。图片是否命中缓存不影响删除状态。
  Set<String> _pendingDeleteIds = {};
  bool _refreshingTiles = false;
  int _thumbnailRevision = 0;
  String? _deviceFilter;

  /// 每次拉取记录的本地 loading（区别于 state.castRecordsLoaded 这个「一旦成功就常驻 true」的
  /// stale-while-revalidate 标记）。切设备/首屏期间都显示 loading，避免数据回来前先闪空态。
  /// 与投屏管理页同一套做法。
  bool _loading = true;

  // 一键清除状态查询的防竞态：自增序号标记「最新一次查询」（切换设备时旧结果丢弃），
  // _clearModalShowing 防止提醒弹窗叠加（对齐小程序 clearCheckSeq / clearImgModalShowing）。
  int _clearCheckSeq = 0;
  bool _clearModalShowing = false;

  /// 再次投屏在途锁：连接（可达 10s+）+ 逐张下载（每张超时 20s）期间锁住重复点击，
  /// 否则连点会并发两次 connectDevice 并先后 push 两个预览页（对齐投屏管理页 _recasting）。
  bool _recasting = false;

  PhotoFrameState get state => widget.state;

  /// 投屏记录每页条数（2026-11-03 同小程序）：3 列 × 7 行，滑到底加载下一页。只管本页，其它页照旧一次 100 条。
  static const int _pageSize = 21;

  /// 已加载到第几页（0 = 还没加载成功过）；静默刷新按它一次取 k × 21 条，之后第 k+1 页仍按每页 21 条接得上。
  int _page = 0;
  bool _loadingMore = false;
  bool _moreError = false;

  /// 作废在途的记录请求：切设备 / 重新加载时自增，翻页回包认这个序号，旧回包不得追加到新设备的列表。
  int _recordSeq = 0;

  @override
  void initState() {
    super.initState();
    // 订阅全局状态：本页原来完全不订阅、只靠交互后的手动 setState，页面打开期间
    // BLE 断链（reconcileConnectionFlags → notify）等外部变化不会反映到界面——
    // 用户会在「看似已连接」的页面发起删除/投屏，多等一轮自动重连超时。
    // 与 devices_page 等页的订阅模式收敛为一种。
    widget.state.addListener(_handleStateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAll());
  }

  /// 首屏/重入的完整加载：
  /// 1. 先拿设备列表——设备回来才知道默认筛哪台（记录接口要带 userProductId，顺序不能并发）；
  /// 2. 再拉当前设备的投屏成功记录（本页唯一的列表数据源）；
  /// 3. 最后查一次一键清除状态。
  ///
  /// 2026-08-17：第 2 步原本是「相册照片 + 投屏记录」两个接口并发，图库那个已经没有消费方了，
  /// 留着等于让一个用不上的接口有权把整页打成「加载失败」（它和 getDevices 一起进 Future.wait）。
  Future<void> _loadAll() async {
    if (mounted) {
      setState(() => _loading = true);
    }
    await state.refreshDevices();
    if (!mounted) {
      return;
    }
    _ensureDeviceFilter();
    await _refreshRecords();
    if (!mounted) {
      return;
    }
    setState(() => _loading = false);
    // 设备在别处被一键清空过则弹「请重新上传图片」提醒。
    _checkDeviceClearStatus();
  }

  /// 只拉当前设备的**投屏成功**记录第一页（每页 21 条），后面的页滑到底时由 [_loadMore] 追加。
  /// 设备为空（未绑定任何设备）时不带 userProductId，与原页面「没有设备也展示已有内容」的行为一致。
  /// [silent]（下拉刷新 / 从其它页面返回，2026-11-03 同小程序）：已翻到第 k 页就一次取 k × 21 条（pageIndex=1），
  /// 回包后整表替换，翻页位置保留；失败保留现有内容。已作废的请求返回 null。
  Future<bool?> _refreshRecords({bool silent = false}) async {
    final seq = ++_recordSeq;
    final pages = silent && _page > 0 ? _page : 1;
    if (!silent) {
      _page = 0;
    }
    _loadingMore = false;
    _moreError = false;
    final feedback = await state.refreshCastRecords(
      userProductId: _deviceFilter,
      deviceUploadState: 1,
      deviceId: _filterDeviceId,
      pageIndex: 1,
      pageSize: _pageSize * pages,
      discardIf: () => seq != _recordSeq,
    );
    if (!mounted || seq != _recordSeq) return null;
    if (feedback.success) {
      _page = pages;
      final visible = _records.map((record) => record.id).toSet();
      _selectedIds.retainAll(visible);
      if (!state.castRecordsHasMore) _pendingDeleteIds.retainAll(visible);
      if (silent) _thumbnailRevision++;
    }
    return feedback.success;
  }

  /// 点击缩略图上的刷新只重新查询记录，不重发删除。失败时保留现有列表。
  Future<void> _refreshFromTile() async {
    if (_refreshingTiles || _loading || _loadingMore) return;
    setState(() => _refreshingTiles = true);
    try {
      final refreshed = await _refreshRecords(silent: true);
      if (mounted && refreshed == false) {
        AppToast.warn(context, AppL10n.of(context).galRefreshFailed);
      }
    } finally {
      if (mounted) setState(() => _refreshingTiles = false);
    }
  }

  /// 滑到底加载下一页，追加到网格末尾；已选状态保留。失败只在底部提示「点击重试」，不清已加载的照片。
  Future<void> _loadMore() async {
    if (_loading || _refreshingTiles || _loadingMore ||
        _page <= 0 || !state.castRecordsHasMore) {
      return;
    }
    final seq = _recordSeq;
    final pageIndex = _page + 1;
    setState(() {
      _loadingMore = true;
      _moreError = false;
    });
    final feedback = await state.refreshCastRecords(
      userProductId: _deviceFilter,
      deviceUploadState: 1,
      deviceId: _filterDeviceId,
      pageIndex: pageIndex,
      pageSize: _pageSize,
      append: true,
      discardIf: () => seq != _recordSeq,
    );
    if (!mounted || seq != _recordSeq) {
      return;
    }
    setState(() {
      _loadingMore = false;
      if (feedback.success) {
        _page = pageIndex;
      } else {
        _moreError = true;
      }
    });
  }

  /// 照片所属设备（删除、再次投屏共用，2026-11-06 同小程序 resolveOwnerDevice）：返回本人设备列表里的那台的 id，
  /// 跨设备返回 `mixed`。每条记录依次按：① 记录的 userProductId 对上本人设备；② 记录的完整设备 ID 对上本人设备；
  /// ③ 都对不上 → 当前设备下拉选中的那台。按设备 ID 查（2026-11-03 起）会带出这台设备上**所有人**上传的照片，
  /// 共享成员 / 解绑重绑前上传的记录带的是上传人自己那条绑定的 userProductId，本人设备列表里没有，按 ②③ 归到这台。
  ({String deviceId, bool mixed}) _ownerOf(List<CastRecord> records) {
    final devices = state.devices;
    final owners = <String>{};
    for (final record in records) {
      var owner = '';
      if (record.deviceId.isNotEmpty && devices.any((device) => device.id == record.deviceId)) {
        owner = record.deviceId;
      } else if (record.productDeviceId.isNotEmpty) {
        for (final device in devices) {
          if (canonicalDeviceSerial(device.serialNumber) == record.productDeviceId) {
            owner = device.id;
            break;
          }
        }
      }
      owners.add(owner.isNotEmpty ? owner : (_deviceFilter ?? ''));
    }
    if (owners.length > 1) {
      return (deviceId: '', mixed: true);
    }
    return (deviceId: owners.isEmpty ? '' : owners.first, mixed: false);
  }

  /// 选了具体设备时，该设备的完整 6 字节设备 ID：投屏记录接口带上它，后端改按设备查（2026-11-03 同小程序）。
  /// 未选设备、设备列表里找不到、或没有完整 ID 时返回 null，不传，仍按用户查。
  String? get _filterDeviceId {
    final id = _deviceFilter;
    if (id == null || id.isEmpty) {
      return null;
    }
    final matches = state.devices.where((device) => device.id == id);
    if (matches.isEmpty) {
      return null;
    }
    final serial = canonicalDeviceSerial(matches.first.serialNumber);
    return serial.isEmpty ? null : serial;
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
    widget.state.removeListener(_handleStateChanged);
    appRouteObserver.unsubscribe(this);
    super.dispose();
  }

  void _handleStateChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  /// 被覆盖的页 pop 回来（重入，如再次投屏走完一轮）：回后端重新对账
  /// （对齐小程序 onShow loadPhotos）。再次投屏会新增一条成功记录，必须重拉才能看到。
  @override
  void didPopNext() {
    // 从下一级页面返回（再次投屏、预览等，可能多了新记录）：静默刷新，不清网格、不转圈。
    // App 切后台再回来不经过这里（没有 onShow 那一跳），已加载的照片、已选与翻页原样保留（2026-11-03 同小程序）。
    _reloadFromBackend();
  }

  /// 下拉刷新 / 重入用的静默重拉：不切 _loading（切了会把列表整页换成 loading，
  /// 从预览页返回时白闪一下），数据回来 setState 即可。
  Future<void> _reloadFromBackend() async {
    await state.refreshDevices();
    if (!mounted) {
      return;
    }
    // 期间可能解绑了当前筛选的设备：重新定一次默认设备再拉数据（换了设备就从第一页拉）。
    final previous = _deviceFilter;
    _ensureDeviceFilter();
    await _refreshRecords(silent: previous == _deviceFilter);
    if (!mounted) {
      return;
    }
    setState(() => _loading = false);
    _checkDeviceClearStatus();
  }

  /// 下拉每次展开前只重拉设备接口，不复用上次进页时的设备列表，也不连带重拉记录。
  Future<void> _refreshDeviceFiltersForMenu() async {
    await state.refreshDevices();
    if (!mounted) {
      return;
    }
    final previous = _deviceFilter;
    _ensureDeviceFilter();
    setState(() {});
    if (previous != _deviceFilter) {
      // 默认设备真的变了才重拉记录：仅仅展开一下下拉不该把列表清成转圈。
      _checkDeviceClearStatus();
      await _reloadRecordsForFilter();
    }
  }

  /// 切设备后重拉记录：列表区域局部 loading（与投屏管理页切 tab 同一套观感）。
  Future<void> _reloadRecordsForFilter({bool keepPages = false}) async {
    if (mounted) {
      setState(() => _loading = true);
    }
    await _refreshRecords(silent: keepPages);
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  /// 设备筛选下拉的选项列表（对齐小程序 2026-07-30 改动）：
  /// **完全以设备接口返回的绑定设备为准**，返回几台就几项（含刚绑定还没照片的），
  /// 按设备ID去重——设备名允许重复，两台同名设备必须各占一项、各筛各的照片。
  ///
  /// (2026-07-30)已删「照片里带的设备ID、但设备列表里没有的（已解绑设备老照片）并入下拉」
  /// 的兜底：这类照片不再单独成筛选项，也不会出现在任何设备的筛选结果里。
  List<DeviceFilterOption> get _filterOptions {
    final options = <DeviceFilterOption>[];
    for (final device in state.devices) {
      if (device.id.isEmpty || options.any((option) => option.id == device.id)) {
        continue;
      }
      options.add(
        DeviceFilterOption(
          id: device.id,
          label: device.name,
          serialTail: deviceSerialTail(device.serialNumber),
        ),
      );
    }
    return disambiguateDeviceFilterLabels(options);
  }

  /// 默认选中单台设备（对齐小程序 `album/list.js pickDefaultFilter`，2026-08-17 收成三档）：
  ///
  /// 1. **保留用户当前选中的那台**（仍在筛选项里）——本页 `didPopNext` 会重跑，不保留的话
  ///    「点进照片再返回」会把用户手动切过的设备冲掉；
  /// 2. 否则**第一台连接中的**设备（外面刚连上哪台，进来就看哪台）；
  /// 3. 再否则设备列表首台。
  ///
  /// 2026-08-17 删掉了原来夹在 2、3 之间的「第一台有照片的设备」：它的判据取自图库照片的归属
  /// 设备，而本页数据源是投屏记录、图库列表已不再拉。要按「哪台有照片」排就得把每台设备的记录
  /// 都拉一遍（一台一个请求），代价远大于收益——且第 2 档已经覆盖了最常见的场景。
  ///
  /// ⚠️ 连接态**现算**（[PhotoFrameState.isDeviceActuallyConnected] = 真实 BLE 会话 + 身份比对），
  /// 不看 [DeviceItem.connected] 那个缓存标记——它可能是上一次刷新前的旧值，也可能只表示
  /// 「App 连着某台设备」。与小程序 `activeDevice.findConnectedDeviceId` 同一判据。
  /// 单连接下最多命中一台；真出现多台就取设备接口顺序里的第一台。
  ///
  /// 筛选项只来自设备接口，所以设备列表为空即无筛选项，_deviceFilter 置空。
  void _ensureDeviceFilter() {
    final options = _filterOptions;
    if (_deviceFilter != null &&
        options.any((option) => option.id == _deviceFilter)) {
      return; // 已选且仍在筛选项里
    }
    final devices = state.devices;
    if (options.isEmpty || devices.isEmpty) {
      _deviceFilter = null;
      return;
    }
    // 取值口径与 _filterOptions 一致：只认成得了筛选项的设备，默认值不能落到下拉里没有的项上。
    final selectable = options.map((option) => option.id).toSet();
    final connected = devices.where(
      (device) =>
          selectable.contains(device.id) &&
          state.isDeviceActuallyConnected(device.id),
    );
    _deviceFilter =
        (connected.isNotEmpty ? connected.first : null)?.id ??
        devices
            .firstWhere(
              (device) => selectable.contains(device.id),
              orElse: () => devices.first,
            )
            .id;
  }

  /// 列表数据源 = 当前设备的**投屏成功**记录。
  ///
  /// 后端已按 `userProductId` + `deviceUploadState:1` 过滤；本地再筛一层兜底
  /// （后端忽略过滤参数时也不串设备、不串状态），与投屏管理页同一口径。
  List<CastRecord> get _records {
    final filter = _deviceFilter;
    // 选了设备且带完整设备 ID 查的（2026-11-03 起后端按设备查）：返回的就是这台设备上所有人上传的照片
    //（含共享成员 / 重绑前，userProductId 不是本人这条），不再按 userProductId 在端上过滤，同小程序
    final byDevice = _filterDeviceId != null;
    return state.castRecords
        .where(
          (record) =>
              record.status == CastStatus.success &&
              (filter == null || byDevice || record.deviceId == filter),
        )
        .toList();
  }

  /// 已选记录，按**网格展示顺序**返回（不是 Set 的迭代顺序）：
  /// 批量再次投屏时预览页的图片顺序要与用户在网格里看到的一致。
  List<CastRecord> get _selectedRecordsInOrder =>
      _records.where((record) => _selectedIds.contains(record.id)).toList();

  String get _filterLabel {
    final options = _filterOptions;
    final filter = _deviceFilter;
    if (filter != null) {
      final active = options.where((option) => option.id == filter);
      if (active.isNotEmpty) {
        return active.first.label;
      }
      return state.deviceName(filter);
    }
    return options.isNotEmpty
        ? options.first.label
        : AppL10n.of(context).galFrame;
  }

  void _toggleAll() {
    setState(() {
      final ids = _records.map((record) => record.id).toSet();
      if (_selectedIds.length == ids.length && ids.isNotEmpty) {
        _selectedIds.clear();
      } else {
        _selectedIds
          ..clear()
          ..addAll(ids);
      }
    });
  }

  void _toggleOne(String id) {
    setState(() {
      if (!_selectedIds.remove(id)) {
        _selectedIds.add(id);
      }
    });
  }

  /// 切换设备筛选（下拉菜单选项回调，见 [DeviceFilterChip]）。
  void _pickDeviceFilter(String deviceId) {
    if (deviceId == _deviceFilter) {
      return;
    }
    setState(() {
      _deviceFilter = deviceId;
      _selectedIds.clear();
    });
    // 每次切换设备筛选都查一次该设备的一键清除状态（与进入本页同一汇合点）。
    _checkDeviceClearStatus();
    // 记录是按设备向后端筛的，换设备必须重新拉。
    _reloadRecordsForFilter();
  }

  /// 查询当前设备的一键清除状态并按需弹「请重新上传图片」提醒（对齐小程序 checkDeviceClearStatus）。
  ///
  /// 进入图库 / 每次切换设备筛选时调用。取查询设备：优先当前筛选设备；筛选为「全部相框」或图库为空
  /// （设备被清空后图库自然为空）时，回退用设备列表第一台——正需靠它弹「重新上传」提醒；设备也没有则不查。
  /// 自增序号防切换竞态（查询期间又切了设备则丢弃旧结果），_clearModalShowing 防叠弹窗。
  Future<void> _checkDeviceClearStatus() async {
    final userProductId =
        _deviceFilter ??
        (state.devices.isNotEmpty ? state.devices.first.id : null);
    if (userProductId == null || userProductId.isEmpty) {
      return;
    }
    final seq = ++_clearCheckSeq;
    final cleared = await state.fetchDeviceClearImgStatus(userProductId);
    if (!mounted || seq != _clearCheckSeq || _clearModalShowing) {
      return;
    }
    if (cleared != true) {
      return;
    }
    _clearModalShowing = true;
    final confirmed = await showAppConfirmDialog(
      context,
      // 纯告知弹窗：必须点「确认」才复位清除标记，点遮罩不算确认。
      barrierDismissible: false,
      showCancel: false,
      icon: Icons.image_outlined,
      title: AppL10n.of(context).galTip,
      message: AppL10n.of(context).galDeviceClearedNotice,
      confirmLabel: AppL10n.of(context).galConfirm,
    );
    _clearModalShowing = false;
    if (confirmed == true) {
      // 确认后复位清除标记，避免每次进入都弹（失败静默，下次进入会再提醒）。
      await state.resetDeviceClearImgFlag(userProductId);
    }
  }

  /// 顶栏标题位的设备下拉（2026-08-01 从工具栏上移，替代原来的「设备照片」标题；
  /// 2026-08-02 从右上角挪到居中的标题位）。
  Widget _buildDeviceFilterChip() {
    return DeviceFilterChip(
      label: _filterLabel,
      options: _filterOptions,
      selectedId: _deviceFilter,
      onSelected: _pickDeviceFilter,
      onOpen: _refreshDeviceFiltersForMenu,
    );
  }

  /// 图库为空时的正文：设备接口有数据仍展示当前屏幕照片说明 + 空态引导重新投屏；
  /// 设备也没有则只显示空态（对齐小程序「无照片有设备 / 都空」两态）。
  /// 设备下拉已上移到顶栏，两态下都常驻，不必在这里再摆一份。
  Widget _buildEmptyBody() {
    if (state.devices.isEmpty) {
      return const _GalleryEmptyState();
    }
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 7),
        _ScreenPhotoHint(),
        Expanded(child: _GalleryEmptyState()),
      ],
    );
  }

  /// 删除选中照片（对齐小程序 album/list.js confirmDeleteSelected）：
  /// 设备槽位(0x12，含删到屏显图时的补刷屏) → **来源投屏记录**，两处一起删。
  ///
  /// 2026-08-20 口径：两半**互不阻断**——先发设备删除指令，无论它成功、失败还是设备根本没应答，
  /// 都继续删投屏记录；反过来记录接口失败也不回滚设备。两半的结果最后合并成一条提示
  ///（都成功=已删除 / 设备失败=「投屏记录已删除，<原因>」/ 记录失败 / 都失败）。
  /// 两个例外走 [DevicePhotoDeleteOutcome.blocked]（两半都不执行、只 toast 原因）：
  /// ① 连接前置——连不上这台设备时端上一条 0x12 都没发出去；
  /// ② **设备繁忙 0x0B**（2026-08-24）——指令被设备主动拒绝、根本没执行，提示「当前电子纸设备
  ///    繁忙，请稍后重试」后**记录一条不删、列表不刷新、选中态保留**，用户稍后原样再点即可。
  /// 代价（产品已确认接受）：设备**真失败**（0x04/0x09/断连超时）时记录先没了，相框上那张图成了
  /// 只能靠「一键清空」清理的幽灵图——删除以「从我的相册里消失」为准，设备侧尽力而为。
  ///
  /// 必须连投屏记录一起删：本页列表就是按成功记录铺的，只删设备侧的话，下次进来这张还在列表里。
  /// 2026-08-17 起端上到此为止，**不再删图库照片**（`delUserProductImg` 已整体下线），
  /// 图库照片的清理归后端。
  Future<void> _confirmDelete() async {
    final records = _selectedRecordsInOrder;
    if (records.isEmpty) {
      return;
    }
    final l10n = AppL10n.of(context);
    // WiFi 版：没有槽位、不连蓝牙，单独一条链路（见 [_deleteWifiPhotos]）；确认弹窗多一句「可能需手动切换」
    final wifiOwner = _wifiOwnerOf(records);
    final confirmed = await showAppConfirmDialog(
      context,
      icon: Icons.delete_outline_rounded,
      tone: AppDialogTone.danger,
      title: l10n.galDeletePhotos,
      message: wifiOwner == null
          ? l10n.galDeleteConfirm(records.length)
          : '${l10n.galDeleteConfirm(records.length)}\n${l10n.wifiDeleteMayNeedSwitch}',
      confirmLabel: l10n.galConfirm,
    );
    if (confirmed != true || !mounted) {
      return;
    }
    if (wifiOwner != null) {
      await _deleteWifiPhotos(records, wifiOwner);
      return;
    }
    // 待删槽位只认**每条投屏记录自己的 imgIndex**：任意一条缺索引/非法就整批终止，
    // 绝不按设备掩码或列表顺序推算位置（推算只会删掉别人的图）。
    final slots = PhotoFrameState.resolveDeleteSlots(records);
    if (slots == null) {
      AppToast.warn(context, l10n.galDeleteNoSlot);
      return;
    }
    // 目标设备 = 照片所属的那台（[_ownerOf]：记录的 userProductId → 完整设备 ID → 当前分类的这台）；
    // 跨设备直接拦下（同一份掩码解析出的槽位只对一台设备成立）。
    final owner = _ownerOf(records);
    if (owner.mixed) {
      AppToast.warn(context, l10n.galOnlySameDevice);
      return;
    }
    final targetDeviceId = owner.deviceId;
    if (targetDeviceId.isEmpty) {
      AppToast.warn(context, l10n.galRecastNoDevice);
      return;
    }
    // 权限门禁：删除会走设备侧 0x12，未连接时 deleteDevicePhotoSlots 内部自动扫连
    // （state.dart `connectDevice`）——扫连**必须**先拿到蓝牙/定位授权。
    // 位置在「用户已确认删除」之后、蒙层 loading 之前：授权框要单独出现，
    // 不能和设备操作同屏（见 PermissionGate 文档）。
    if (!await PermissionGate.ensureBleReady(context) || !mounted) {
      return;
    }
    // 主动点「删除」= 一次设备操作：先提醒电量，再进「删除中」蒙层
    // （对齐小程序 album/list.js `ensureConnectedDevice` → ensureConnectedForAction；
    //  2026-08-27 补齐 08-21 那轮遗留的入口）。
    // ⚠️ 与小程序有一处**有意的收窄**：那边是「先连上再弹」，App 侧这条链路的扫连发生在
    // `deleteDevicePhotoSlots` 内部（连接前置刻意留在 state 层），所以未连接时端上此刻
    // 读不到电量 → 不弹（没有判据就不报警），只有本来就连着这台才提醒。
    await showLowBatteryTipIfNeeded(context, state, targetDeviceId);
    if (!mounted) {
      return;
    }
    // 设备侧删除(0x12)可能耗时较久（最长约 180s），期间用蒙层 loading 阻断误操作
    // （对齐小程序 wx.showLoading({title:'删除中', mask:true})）。
    _showBlockingLoading(l10n.galDeleting);
    // dismiss 不做 mounted 门控（hide 本就不依赖 context）：页面在 await 期间被
    // 卸载时也要收掉 root 栈上 canPop:false 的蒙层，否则整个 App 假死。
    // 与 _recastSelected 同一套写法：非空 final 在 try 里赋值，异常时后面的代码本就到不了。
    final DevicePhotoDeleteOutcome deviceOutcome;
    CastRecordDeleteResult? recordResult;
    try {
      deviceOutcome = await state.deleteDevicePhotoSlots(
        deviceId: targetDeviceId,
        slots: slots,
      );
      // 2026-08-20 口径：设备侧删没删掉**都**照删投屏记录，两半互不阻断。
      // 只有 blocked 才两半都不执行：前置条件不满足（没选照片 / 设备不存在 / 连不上这台设备）——
      // 那时端上一条 0x12 都没发出去，照删记录等于用户完全没碰到设备就丢了记录；
      // 以及**设备繁忙 0x0B**（2026-08-24）——指令被主动拒绝、根本没执行，重试即可，
      // 先删记录只会白留一张幽灵图。
      // 允许部分失败：不能因为记录没删干净就回滚设备（设备上的图已经删掉了）。
      if (!deviceOutcome.blocked) {
        recordResult = await state.deleteCastRecords(
          records.map((record) => record.id),
          logTag: '[相册删除]',
        );
      }
    } finally {
      _dismissBlockingLoading();
    }
    if (!mounted) {
      return;
    }
    if (recordResult == null) {
      // 设备端拦截了这一批删除。数据一点没动：**不清选中、不刷列表**，用户稍后原样再点一次就能重试（繁忙尤其如此）。
      AppToast.warn(context, deviceOutcome.blockedMessage);
      return;
    }
    _selectedIds.clear();
    _pendingDeleteIds = recordResult.pendingIds;
    // 未确认时保留已加载页数，避免后面几页的待确认记录被误以为已删除。
    await _reloadRecordsForFilter(keepPages: _pendingDeleteIds.isNotEmpty);
    if (!mounted) {
      return;
    }
    // 两半的结果合并成一条提示：谁失败就说谁，都失败就都说，都成功才是「已删除」
    //（对齐小程序 confirmDeleteSelected 第 6 步的四分支表）。设备侧的失败**必须**报出来，
    // 否则用户只会看到「已删除」，而相框上那张图其实还在。
    if (recordResult.pendingIds.isNotEmpty) {
      AppToast.warn(
        context,
        l10n.galDeleteUnconfirmed(recordResult, device: deviceOutcome),
      );
      return;
    }
    final recordFailed = recordResult.failed > 0;
    final deviceError = deviceOutcome.deviceError;
    if (deviceError.isNotEmpty && recordFailed) {
      AppToast.warn(context, l10n.galDeleteBothFailed(deviceError));
      return;
    }
    if (deviceError.isNotEmpty) {
      AppToast.warn(context, l10n.galDeleteRecordOnly(deviceError));
      return;
    }
    if (recordFailed) {
      AppToast.warn(context, l10n.galDeleteRecordPartialFail);
      return;
    }
    // 「刷屏失败」这类「删成功但结果不理想」走警告样式。
    if (deviceOutcome.refreshWarn.isNotEmpty) {
      AppToast.warn(context, deviceOutcome.refreshWarn);
    } else {
      _showFeedback(l10n.galDeleteDone);
    }
  }

  /// 照片属于同一台 WiFi 版设备时返回那台设备，其余（蓝牙版 / 跨设备 / 找不到）一律返回 null，
  /// 交回原蓝牙链路（同小程序 album/list.js ownerIfWifi）。
  DeviceItem? _wifiOwnerOf(List<CastRecord> records) {
    // 所属设备同 [_ownerOf]（2026-11-06 起共享成员上传的照片也归到当前这台）
    final owner = _ownerOf(records);
    final ownerId = owner.mixed ? '' : owner.deviceId;
    if (ownerId.isEmpty) {
      return null;
    }
    final device = state.deviceById(ownerId);
    return !device.isPlaceholder && device.isWifi ? device : null;
  }

  /// WiFi 版删除（同小程序 album/list.js deleteWifiPhotos，V1.4 更新说明 9.4）：
  /// ① 老服务删相册记录 → ② IoT 删云端 bin（只删记录真删掉了的那些，每批 200）。
  /// 两步互不回滚：记录删了但云端没删，设备拉的播放列表也已经不含它（列表读的就是相册记录），只是 OSS 上留个文件。
  /// nextImageUrl 取相册里剩下的第一张：删到屏上当前图时服务端用它换图。服务端靠设备下载记录反推当前图，
  /// 反推不到就不切图（实现报告反馈追加内容第三节），所以没自动切图时提示「若相框未更新，请手动切换或重新设置轮播」。
  /// 结果以响应的 deviceAction / deviceNotified 为准。
  /// 全删（2026-11-10，同小程序）：当前设备的照片已加载完（没有下一页）且全选，记录与云端都删成功后，
  /// 再调 [_restoreBuiltinAfterDeleteAll]（restore-builtin，scene=DELETE_ALL_PHOTOS）让相框回到内置图片。
  Future<void> _deleteWifiPhotos(List<CastRecord> records, DeviceItem device) async {
    final l10n = AppL10n.of(context);
    final ids = [for (final record in records) record.id];
    // 删之前判：删完列表会重载
    final deletesAll = !state.castRecordsHasMore && _records.every((record) => ids.contains(record.id));
    final remaining = _records.where((record) => !ids.contains(record.id) && (record.imgBle ?? '').isNotEmpty).toList();
    final nextImageUrl = remaining.isEmpty ? '' : remaining.first.imgBle!;
    _showBlockingLoading(l10n.galDeleting);
    final CastRecordDeleteResult recordResult;
    var cloudError = '';
    var offline = false;
    var switched = false;
    var restored = false;
    try {
      recordResult = await state.deleteCastRecords(ids, logTag: '[相册删除][WiFi]');
      final imgUrls = <String>[];
      for (final record in records) {
        final url = record.imgBle ?? '';
        if (record.id.isNotEmpty &&
            !recordResult.failures.containsKey(record.id) &&
            url.isNotEmpty &&
            !imgUrls.contains(url)) {
          imgUrls.add(url);
        }
      }
      debugPrint('[相册删除][WiFi] 记录删除 ${recordResult.total} 条失败 ${recordResult.failed}，待删云端 ${imgUrls.length} 张，下一张 $nextImageUrl');
      for (var start = 0; start < imgUrls.length; start += 200) {
        final end = start + 200 < imgUrls.length ? start + 200 : imgUrls.length;
        final body = <String, Object?>{
          'deviceNo': device.serialNumber,
          'imgUrls': imgUrls.sublist(start, end),
          if (nextImageUrl.isNotEmpty) 'nextImageUrl': nextImageUrl,
        };
        // 请求日志（2026-11-06 同小程序）：记实际 body，deviceNo 已去冒号
        final logBody = <String, Object?>{...body, 'deviceNo': IotApi.plainDeviceNo(device.serialNumber)};
        debugPrint('[相册删除][WiFi] 接口【删除云端照片】POST /api/device/photo/delete 参数 $logBody');
        try {
          final res = await IotApi.deletePhotos(body);
          debugPrint('[相册删除][WiFi] → 返回 $res');
          if (res['deviceNotified'] == false) {
            offline = true;
          } else if (res['deviceAction'] == 'PLAY_NEXT') {
            switched = true;
          }
        } catch (error) {
          debugPrint('[相册删除][WiFi] → 失败 ${error is IotException ? '${error.code} ${error.message}' : error}');
          cloudError = error is IotException ? error.message : l10n.wifiCloudDeleteFailed;
        }
      }
      if (deletesAll && recordResult.failed == 0 && recordResult.total > 0 && cloudError.isEmpty) {
        restored = await _restoreBuiltinAfterDeleteAll(device);
      }
    } finally {
      _dismissBlockingLoading();
    }
    if (!mounted) {
      return;
    }
    final deletedCount = recordResult.total - recordResult.failed;
    if (deletedCount > 0) _selectedIds.clear();
    _pendingDeleteIds = recordResult.pendingIds;
    await _reloadRecordsForFilter(keepPages: _pendingDeleteIds.isNotEmpty);
    if (!mounted) {
      return;
    }
    if (recordResult.pendingIds.isNotEmpty) {
      AppToast.warn(
        context,
        l10n.galDeleteUnconfirmed(recordResult, cloudError: cloudError),
      );
    } else if (deletedCount <= 0) {
      AppToast.warn(context, l10n.wifiDeleteFailed);
    } else if (restored) {
      _showFeedback(l10n.wifiDeleteRestoredBuiltin);
    } else if (cloudError.isNotEmpty) {
      AppToast.warn(context, l10n.wifiDeleteCloudFailed(cloudError));
    } else if (recordResult.failed > 0) {
      AppToast.warn(context, l10n.wifiDeletePartial(deletedCount, recordResult.failed));
    } else if (offline) {
      _showFeedback(l10n.wifiDeleteOffline);
    } else if (switched) {
      _showFeedback(l10n.wifiDeleteSwitched);
    } else {
      _showFeedback(l10n.wifiDeleteDoneMaySwitch);
    }
  }

  /// 「我的相册」把这台 WiFi 版设备的照片全删了（2026-11-10，同小程序 restoreBuiltinAfterDeleteAll）：
  /// 调 restore-builtin 并带 scene=DELETE_ALL_PHOTOS，renderMode 同投屏取产品配置（取不到不传）。
  /// 照片已经删掉，这一步出错只记日志（401 已由接口层引导重登）、不改删除结果。
  /// 返回 true = 已下发（status=SENT）；SKIPPED（离线 / 休眠 / 本地模式等没下发）或出错返回 false，照原提示收场。
  Future<bool> _restoreBuiltinAfterDeleteAll(DeviceItem device) async {
    try {
      final renderMode = await state.resolveRenderMode(device);
      final logBody = IotApi.restoreBuiltinBody(
        device.serialNumber,
        renderMode: renderMode,
        scene: IotApi.restoreSceneDeleteAllPhotos,
      );
      debugPrint('[相册删除][WiFi] 接口【恢复内置图片】POST /api/device/restore-builtin 参数 $logBody');
      final res = await IotApi.restoreBuiltin(
        device.serialNumber,
        renderMode: renderMode,
        scene: IotApi.restoreSceneDeleteAllPhotos,
      );
      debugPrint('[相册删除][WiFi] → 返回 $res');
      return res['status'] == 'SENT';
    } catch (error) {
      debugPrint('[相册删除][WiFi] → 失败 ${error is IotException ? '${error.code} ${error.message}' : error}');
      return false;
    }
  }

  /// 蒙层阻断式 loading（不可返回/不可点透），配合耗时的设备 BLE 操作。
  /// 统一走公共的 [AppLoadingDialog]（原来这里有一份私有实现，遮罩偏黑、文字还会被
  /// Flutter 渲染成黄色双下划线——dialog 路由下没有 Material 祖先）。
  void _showBlockingLoading(String text) =>
      AppLoadingDialog.show(context, text);

  void _dismissBlockingLoading() => AppLoadingDialog.hide(context);

  /// 「再次投屏」（2026-08-04 取代原「刷新屏幕」按钮，对齐小程序底栏第一枚圆钮）。
  ///
  /// 与投屏管理页的「再次投屏」**完全同链路**：连设备 → 把服务器图片下载到本地 →
  /// 进投屏预览页构图 → 点「开始投屏」照常出帧 + BLE 图传 + 建**新记录**。
  /// 所以再次投屏产出的是一张新照片、一条新记录，不改动被选中的那条。
  ///
  /// 单选投一张；多选/全选按批量传输走同一条链路（预览页左右切图逐张构图，
  /// 结果页按张串行图传），张数上限复用 [CastUploadLimit.batchLimit]（常规 10 张）。
  Future<void> _recastSelected() async {
    if (_recasting) {
      return;
    }
    final records = _selectedRecordsInOrder;
    if (records.isEmpty) {
      return;
    }
    final l10n = AppL10n.of(context);
    final limit = CastUploadLimit.batchLimit;
    if (records.length > limit) {
      _showFeedback(l10n.galRecastLimit(limit));
      return;
    }
    // 图源直接取记录自己的 img（2026-08-17：不再按 uProductImgId 回图库找原图）。
    // 那一跳的旧理由是「记录里的 img 是后端按设备尺寸转换过的，直接预览会显得被拉伸」，写于
    // 2026-07-06；自 2026-07-22 `setUserProductUpload` 改传**原图**（只按设备长边等比缩、
    // 不改比例）起就已失效——图库那条照片与这条记录本就是同一次上传的同一张图，绕一圈只多一个
    // 请求。缩略图仅在 img 缺失时兜底。与小程序 doRetryProjection 同口径。
    final urls = <String>[];
    for (final record in records) {
      // 2026-08-20 诊断日志（同步小程序 list.js doRetryProjection）：把「相册选中的记录」
      // 打进「选中记录 → 写入设备的槽位(0x20) → 刷新设备的槽位(0x24)」这条可对账的链。
      // ⚠️ 这里的 imageIndex 是这条记录**当年**写进设备的旧槽位——再次投屏走的是完整链路、
      // 选**新的**空闲槽位、建**新**记录，旧值不参与本次，别拿它去对 0x20 那行的 index。
      debugPrint(
        '[相册再投] 选中记录 id=${record.id} deviceId=${record.deviceId} '
        '旧槽位imgIndex=${record.imageIndex} img=${record.imageUrl ?? ''}',
      );
      final url = record.imageUrl ?? record.thumbUrl ?? '';
      if (url.isNotEmpty) {
        urls.add(url);
      }
    }
    if (urls.isEmpty) {
      _showFeedback(l10n.galRecastNoImage);
      return;
    }
    // 目标设备 = 照片所属的那台（[_ownerOf]，同删除）；跨设备拦下。
    final owner = _ownerOf(records);
    if (owner.mixed) {
      _showFeedback(l10n.galOnlySameDevice);
      return;
    }
    final targetDeviceId = owner.deviceId;
    if (targetDeviceId.isEmpty) {
      _showFeedback(l10n.galRecastNoDevice);
      return;
    }
    // WiFi 版（同小程序 doRetryProjection）：不连蓝牙，确认在线（休眠 / 关机 / 离线先拦）后下载原图进预览页，
    // 预览页认出 WiFi 版、导出后去 WiFi 投屏结果页（会写一条新的相册记录）。
    final wifiOwner = _wifiOwnerOf(records);
    if (wifiOwner != null) {
      await _recastWifi(wifiOwner, urls);
      return;
    }
    // 重入锁在权限门禁之前上：授权框停留期间用户还能再点，不锁就会并发两次 connectDevice。
    // 整段包在一个 try/finally 里——中途任何一条 return（连不上、下载全失败…）都必须解锁，
    // 否则本页的「再次投屏」会永久点不动。
    _recasting = true;
    try {
      // 权限门禁：下一步就是 connectDevice(扫连)，蓝牙/定位授权必须先拿到，
      // 且必须在 AppLoadingDialog **之前**（授权框与设备操作不同屏，见 PermissionGate 文档）。
      if (!await PermissionGate.ensureBleReady(context) || !mounted) {
        return;
      }
      // 连接与下载分两段 loading：AppLoadingDialog 的文案不能中途改，批量下载可能要几十秒，
      // 一直显示「连接设备中」会让用户以为卡在连接上。
      final ActionFeedback connectFeedback;
      _showBlockingLoading(l10n.castConnectingDevice);
      try {
        connectFeedback = await state.connectDevice(targetDeviceId);
      } finally {
        // 不做 mounted 门控：页面在 await 期间被卸载时也要收掉 root 栈上 canPop:false 的蒙层。
        _dismissBlockingLoading();
      }
      if (!mounted) {
        return;
      }
      if (!connectFeedback.success) {
        _showFeedback(connectFeedback.message);
        return;
      }
      final device = state.deviceById(targetDeviceId);
      // 「再次投屏」自己建的连接：连上之后提醒一次电量，再进下载蒙层
      // （2026-08-27 补齐 08-21 遗留入口；提醒不阻断，用户点掉就继续下载）。
      await showLowBatteryTipIfNeeded(context, state, targetDeviceId);
      if (!mounted) {
        return;
      }

      // 逐张下载到本地：小程序的预览页能直接吃远程 URL，Flutter 预览页只接受本地路径。
      final paths = <String>[];
      _showBlockingLoading(l10n.galRecastPreparing);
      try {
        for (var i = 0; i < urls.length; i++) {
          final path = await RecastDownload.toTempFile(urls[i], seq: i);
          if (path != null) {
            paths.add(path);
          }
        }
      } finally {
        _dismissBlockingLoading();
      }
      if (!mounted) {
        return;
      }
      if (paths.isEmpty) {
        // 一张都没下下来就只能中止：预览页只接受本地路径，没有第二条路可退。
        _showFeedback(l10n.castRecordImageDownloadFailed);
        return;
      }
      if (paths.length < urls.length) {
        // 部分失败：能投的先投，但要明确告诉用户少了几张，不静默吞掉。
        _showFeedback(l10n.castRecordImageDownloadFailed);
      }
      // 与手选照片完全同链路：进预览页构图 →「开始投屏」出帧 + 建**新**记录。
      await Navigator.of(context).push(
        AppPageRoute(
          builder: (_) =>
              CastPreviewPage(state: state, device: device, imagePaths: paths),
        ),
      );
      if (!mounted) {
        return;
      }
      // 再次投屏会新增成功记录；列表由 didPopNext 重新对账，这里只清掉选中态。
      setState(_selectedIds.clear);
    } finally {
      _recasting = false;
    }
  }

  Future<void> _recastWifi(DeviceItem device, List<String> urls) async {
    _recasting = true;
    try {
      final l10n = AppL10n.of(context);
      // 2026-10-29（同小程序）：离线 / 本地模式 / 状态未知一律提示「设备不在线」（休眠 / 关机沿用各自提示）；删除照片不受影响
      // 2026-12-04：明确离线 / 已关机弹对应的框（离线可重新联网），其余照旧提示
      final blocked = await wifiProjectBlockedTip(l10n, device);
      if (!mounted) {
        return;
      }
      if (blocked.isNotEmpty) {
        if (!offerWifiStateDialog(context, blocked)) {
          AppToast.warn(context, blocked);
        }
        return;
      }
      final paths = <String>[];
      _showBlockingLoading(l10n.galRecastPreparing);
      try {
        for (var i = 0; i < urls.length; i++) {
          final path = await RecastDownload.toTempFile(urls[i], seq: i);
          if (path != null) {
            paths.add(path);
          }
        }
      } finally {
        _dismissBlockingLoading();
      }
      if (!mounted) {
        return;
      }
      if (paths.isEmpty) {
        _showFeedback(l10n.castRecordImageDownloadFailed);
        return;
      }
      if (paths.length < urls.length) {
        _showFeedback(l10n.castRecordImageDownloadFailed);
      }
      await Navigator.of(context).push(
        AppPageRoute(
          builder: (_) => CastPreviewPage(state: state, device: device, imagePaths: paths),
        ),
      );
      if (mounted) {
        setState(_selectedIds.clear);
      }
    } finally {
      _recasting = false;
    }
  }

  void _showFeedback(String message) {
    AppToast.show(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final records = _records;
    final hasSelection = _selectedIds.isNotEmpty;

    return FigmaScreen(
      // 2026-08-01 产品要求：去掉页面标题，改由设备下拉承担标题作用（下拉同时是「按设备分类」的分类器）。
      // title 传空串（而不是 null）：null 会连整条顶栏一起不渲染，返回键也没了。
      // 2026-08-02：下拉从 trailing（靠右贴边）挪到 centerContent（标题位、水平居中）。
      title: '',
      centerContent: _filterOptions.isEmpty ? null : _buildDeviceFilterChip(),
      scrollable: false,
      bodyPadding: EdgeInsets.zero,
      // 全ページ共通背景 bg02.jpg（小程序は全画面 mock-bg = 単一背景）。
      background: Image.asset('assets/images/bg02.jpg', fit: BoxFit.cover),
      // 四分支互斥链（loading 优先）：接口没回来之前只显示 loading，绝不先渲染空态；
      // 刷新失败且本地无数据 → 「加载失败 + 重试」（断网时不能误显示「还没有照片」）。
      body: _loading || !state.devicesLoaded
          ? const PageLoading()
          : records.isEmpty &&
                (state.castRecordsLoadError || state.devicesLoadError)
          ? PageLoadError(onRetry: _loadAll)
          : records.isEmpty
          ? _buildEmptyBody()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 工具栏：全选 + 数量（设备下拉已上移到顶栏标题位）。
                Padding(
                  padding: const EdgeInsets.fromLTRB(23, 7, 23, 11),
                  child: Row(
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _toggleAll,
                        child: Text(
                          AppL10n.of(context).galSelectAll,
                          style: const TextStyle(
                            color: Color(0xFFFF5F1F),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            height: 1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Text(
                        // 「共 N 张」：后端按状态过滤时取 recordCount（含没翻到的页），否则按已加载的张数
                        AppL10n.of(context).galTotalCount(
                          state.castRecordsTotal > records.length ? state.castRecordsTotal : records.length,
                        ),
                        style: const TextStyle(
                          color: Color(0xFF777E88),
                          fontSize: 14,
                          height: 1,
                        ),
                      ),
                    ],
                  ),
                ),
                const _ScreenPhotoHint(),
                Expanded(
                  // 下拉刷新：此前数据只在进页/回页时刷新，用户没有任何手动恢复手段。
                  child: RefreshIndicator(
                    onRefresh: _reloadFromBackend,
                    color: const Color(0xFFEB5F1B),
                    // 滑到离底部不到一屏的 1/4 时加载下一页（每页 21 张，2026-11-03 同小程序）
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (notification) {
                        final metrics = notification.metrics;
                        if (metrics.axis == Axis.vertical &&
                            metrics.maxScrollExtent - metrics.pixels <= metrics.viewportDimension / 4) {
                          _loadMore();
                        }
                        return false;
                      },
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 23),
                            sliver: SliverGrid(
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 3,
                                    mainAxisSpacing: 7,
                                    crossAxisSpacing: 7,
                                    childAspectRatio: 1,
                                  ),
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final record = records[index];
                                  return _GalleryTile(
                                    record: record,
                                    selected: _selectedIds.contains(record.id),
                                    deletePending: _pendingDeleteIds.contains(record.id),
                                    revision: _thumbnailRevision,
                                    refreshing: _refreshingTiles,
                                    onRefresh: _refreshFromTile,
                                    onTap: () => _toggleOne(record.id),
                                  );
                                },
                                childCount: records.length,
                              ),
                            ),
                          ),
                          // 分页尾：加载中 / 加载失败点击重试 / 上拉加载更多 / 没有更多了（只有一页时不显示）
                          if (_loadingMore || _moreError || state.castRecordsHasMore || records.length > _pageSize)
                            SliverToBoxAdapter(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _moreError ? _loadMore : null,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  child: Text(
                                    _loadingMore
                                        ? AppL10n.of(context).galLoadingMore
                                        : _moreError
                                        ? AppL10n.of(context).galLoadMoreFailed
                                        : state.castRecordsHasMore
                                        ? AppL10n.of(context).galPullToLoadMore
                                        : AppL10n.of(context).galNoMore,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Color(0xFF8B9098), fontSize: 12),
                                  ),
                                ),
                              ),
                            ),
                          SliverToBoxAdapter(child: SizedBox(height: hasSelection ? 16 : 17)),
                        ],
                      ),
                    ),
                  ),
                ),
                if (hasSelection)
                  _SelectionBar(
                    onDelete: _confirmDelete,
                    // 2026-08-04：原「刷新屏幕」改为「再次投屏」，单选/多选都走同一个入口。
                    onRecast: _recastSelected,
                    onCancel: () => setState(_selectedIds.clear),
                  ),
              ],
            ),
    );
  }
}

/// 列表顶部的说明条（小程序 `.album-hint`）：橙点 + 「选中照片可再次投屏或删除…」。
///
/// 说明这一页看到的是**投屏成功、当前还在相框那块屏上的照片**，不是手机相册——
/// 用户此前会把它当成「App 里的相册」，删照片时不理解为什么要连设备。
class _ScreenPhotoHint extends StatelessWidget {
  const _ScreenPhotoHint();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(23, 0, 23, 11),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.5),
          border: Border.all(color: Colors.white.withValues(alpha: 0.82)),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 橙点 + 外扩光晕（小程序 .album-hint__dot 的 box-shadow 扩散环）。
            Container(
              width: 5,
              height: 5,
              margin: const EdgeInsets.only(top: 5, left: 3, right: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFF6725),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF6725).withValues(alpha: 0.1),
                    spreadRadius: 3.5,
                  ),
                ],
              ),
            ),
            Expanded(
              child: Text(
                AppL10n.of(context).galScreenHint,
                style: const TextStyle(
                  color: Color(0xFF747D89),
                  fontSize: 11.5,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 网格瓦片。2026-08-04 数据源由相册照片改为**投屏成功记录**：
/// 缩略图取记录的 `imgThumb`，就是当次投屏到设备上的那张，与屏幕画面一致。
class _GalleryTile extends StatelessWidget {
  const _GalleryTile({
    required this.record,
    required this.selected,
    required this.deletePending,
    required this.revision,
    required this.refreshing,
    required this.onRefresh,
    required this.onTap,
  });

  final bool deletePending;
  final int revision;
  final bool refreshing;
  final VoidCallback onRefresh;
  final CastRecord record;
  final bool selected;
  final VoidCallback onTap;

  Widget _refreshHint(BuildContext context) {
    final l10n = AppL10n.of(context);
    return Container(
      width: double.infinity,
      color: Colors.black54,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              deletePending ? l10n.galDeletePending : l10n.galleryLoadFailed,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onRefresh,
            child: SizedBox(
              width: double.infinity,
              height: 28,
              child: Center(
                child: refreshing
                    ? const SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          l10n.galRefreshList,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            decoration: TextDecoration.underline,
                            decorationColor: Colors.white,
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    record.color.withValues(alpha: 0.92),
                    record.color.withValues(alpha: 0.5),
                    const Color(0xFFF3F2F0),
                  ],
                ),
              ),
            ),
            if (record.thumbUrl?.trim().isNotEmpty == true)
              Positioned.fill(
                child: CachedNetworkImage(
                  key: ValueKey((record.id, revision)),
                  // 列表只取缩略图 imgThumb（无则回退 img），对齐小程序 list.wxml 的 item.imgThumb。
                  imageUrl: record.thumbUrl!,
                  // aspectFit：完整显示、保持比例不裁切不拉伸（对齐小程序 list.wxml mode=aspectFit），
                  // 留白落在下方色块渐变上；避免 cover 中心裁切与后端记录 img 比例不一致。
                  fit: BoxFit.contain,
                  // 3 列网格瓦片约 120lp，按物理像素解码：原图(≤1920 长边)解码位图
                  // ~11MB/张，一页 100 张远超 ImageCache 100MB 上限，滚动时反复
                  // 解码+重下载；限宽后 ~30 倍内存降幅，可全量驻留缓存。
                  memCacheWidth: (140 * MediaQuery.devicePixelRatioOf(context))
                      .round(),
                  // 磁盘缓存同样限宽：不设的话磁盘存的是服务端原图（≤1920 长边），
                  // 百张相册量级要占几十 MB，逐出后二次解码也更贵；瓦片场景 800 足够。
                  maxWidthDiskCache: 800,
                  errorWidget: (context, url, error) => deletePending
                      ? const SizedBox.shrink()
                      : _refreshHint(context),
                ),
              )
            else if (!deletePending)
              _refreshHint(context),
            if (deletePending)
              Align(
                alignment: Alignment.bottomCenter,
                child: _refreshHint(context),
              )
            else
              Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    record.source == ImageSourceType.camera
                        ? Icons.photo_camera_outlined
                        : Icons.collections_outlined,
                    color: Colors.white.withValues(alpha: 0.9),
                    size: 14,
                  ),
                ),
              ),
            Positioned(
              right: 7,
              top: 7,
              child: _SelectCircle(selected: selected),
            ),
          ],
        ),
      ),
    );
  }
}

/// 选择圈（小程序 `.select-circle`）：未选空心白环，选中 `selected-icon.png`。
class _SelectCircle extends StatelessWidget {
  const _SelectCircle({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    if (selected) {
      return SizedBox(
        width: 21,
        height: 21,
        child: Image.asset(
          'assets/images/selected-icon.png',
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              decoration: const BoxDecoration(
                color: Color(0xFFFF6A24),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                color: Colors.white,
                size: 14,
              ),
            );
          },
        ),
      );
    }
    return Container(
      width: 21,
      height: 21,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.88),
          width: 1.5,
        ),
      ),
    );
  }
}

/// 选中底栏（小程序 `.album-bottom-bar`）：透明浮层，居中三枚渐变圆按钮 再次投屏/删除/取消。
/// 无白底、无阴影、无「已选 N 张」文案（对齐小程序 background:transparent + 三圆居中）。
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.onDelete,
    this.onRecast,
    required this.onCancel,
  });

  final VoidCallback onDelete;

  /// 再次投屏（2026-08-04 取代原「刷新屏幕 0x24」）：单选投一张，多选/全选按批量传输走。
  final VoidCallback? onRecast;

  /// 取消选择：清空已选（对齐小程序底栏「取消」）。
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    // padding: 24rpx 46rpx calc(24rpx + safe-bottom)；背景透明、无阴影。
    return Padding(
      padding: EdgeInsets.fromLTRB(
        23,
        12,
        23,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // 再次投屏：橙色渐变（.action-retry，2026-08-04 前是「刷新屏幕」）。
          _CircleAction(
            asset: 'assets/images/album-icon01.png',
            fallback: Icons.cast_rounded,
            iconSize: 28,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFF8B3D), Color(0xFFFF641F)],
            ),
            shadowColor: const Color(0xFFFF641F).withValues(alpha: 0.32),
            onTap: onRecast,
            label: AppL10n.of(context).galRecast,
          ),
          const SizedBox(width: 45), // gap:90rpx
          // 删除：红色渐变（.action-delete）。
          _CircleAction(
            asset: 'assets/images/album-icon02.png',
            fallback: Icons.delete_outline_rounded,
            iconSize: 28,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFF5B56), Color(0xFFF5322C)],
            ),
            shadowColor: const Color(0xFFF5322C).withValues(alpha: 0.30),
            onTap: onDelete,
            label: AppL10n.of(context).galDeletePhotos,
          ),
          const SizedBox(width: 45),
          // 取消：深色实底、图标更小（.action-cancel）。
          _CircleAction(
            asset: 'assets/images/album-icon03.png',
            fallback: Icons.close_rounded,
            iconSize: 20,
            color: const Color(0xFF2F3033),
            shadowColor: const Color(0xFF2F3033).withValues(alpha: 0.28),
            onTap: onCancel,
            label: AppL10n.of(context).cancel,
          ),
        ],
      ),
    );
  }
}

/// 单枚圆形操作按钮（小程序 `.bottom-action`）：48 圆，渐变/实底 + 彩色投影。
class _CircleAction extends StatelessWidget {
  const _CircleAction({
    required this.asset,
    required this.fallback,
    required this.iconSize,
    required this.shadowColor,
    required this.onTap,
    required this.label,
    this.gradient,
    this.color,
  });

  final String asset;
  final IconData fallback;
  final double iconSize;
  final Color shadowColor;
  final VoidCallback? onTap;

  /// 无障碍语义标签：纯图标按钮对读屏器不可见，必须显式标注。
  final String label;
  final Gradient? gradient;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            gradient: gradient,
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: shadowColor,
                blurRadius: 13,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Center(
            child: Image.asset(
              asset,
              width: iconSize,
              height: iconSize,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
                  Icon(fallback, color: Colors.white, size: iconSize),
            ),
          ),
        ),
      ),
    );
  }
}

/// 「我的相册」空态，对照小程序 `.album-empty`：插图 + 标题 + 描述，**无按钮**
/// （wxml 只有 image/title/desc 三个元素；`.empty-action` 样式已废弃不渲染）。
/// rpx→dp 按 0.5 折算：padding-top 250rpx→125、插图 350x342rpx→175x171、
/// 标题 margin 54rpx→27、描述 margin 20rpx→10。
class _GalleryEmptyState extends StatelessWidget {
  const _GalleryEmptyState();

  @override
  Widget build(BuildContext context) {
    // 小程序为固定顶距顶部对齐（非垂直居中）；SingleChildScrollView 兜底小屏溢出。
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(23, 125, 23, 24),
      child: Column(
        children: [
          Image.asset(
            'assets/images/album-bg01.png',
            width: 175,
            height: 171,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => const Icon(
              Icons.image_outlined,
              color: Color(0xFFB9CCF0),
              size: 88,
            ),
          ),
          const SizedBox(height: 27),
          Text(
            AppL10n.of(context).galEmptyTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF25282D),
              fontSize: 19,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            AppL10n.of(context).galEmptySubtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF777E88),
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
