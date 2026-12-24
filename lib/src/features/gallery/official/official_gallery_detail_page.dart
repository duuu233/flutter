import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../native_device_api.dart';
import '../../../routes/app_routes.dart';
import '../../../shared/l10n/app_l10n.dart';
import '../../../shared/permission_gate.dart';
import '../../../shared/tap_guard.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/device_picker_sheet.dart';
import '../../../shared/widgets/figma_common.dart';
import '../../../shared/widgets/low_battery_tip.dart';
import '../../../shared/widgets/new_ui.dart';
import '../../../state.dart';
import '../../cast/presentation/cast_preview_page.dart';
import '../../cast/recast_download.dart';
import '../../wifi/wifi_l10n.dart';
import '../../wifi/wifi_status.dart';
import 'official_gallery_api.dart';

/// 官方图库·图片详情，对照小程序 `photo-album/subpackages/gallery/detail`。
///
/// 版式（2026-12-10 同步小程序 2026-12-09 下午六轮改完的最终版）：
/// 顶栏（返回 +「图片详情」深色标题，**不再沉浸**）→ **图片框**（顶栏下沿 ~ 白卡上沿、宽满屏、透明底，
/// 留白露页面米色）→ 白卡（标题 + 收藏 + 简介）吃掉剩余高度，贴底浮着「开始投屏」。
///
///   ① 白卡上沿固定在屏高的 70%（= 小程序 `--hero-h: 70vh`），不再按图片比例算盒子；矮屏也一样
///      （2026-12-10 用户要求与小程序一致，撤掉了同日先加的「矮屏白卡至少 210」托底，见 [GalleryDetailHeroLayout]）；
///   ② 原图与缩略图一律 [BoxFit.contain]，整张图等比缩进框里、上下左右居中——**不裁、不压**：
///      横图宽满屏上下留白，很长的竖图高满框左右留白。取代 08-13「盒子比例＝图片比例」、
///      09-01「封顶」与 12-09 上午「按列表比例首屏定版 + 定版前整块转圈」；
///   ③ 白卡顶 = 图片框下沿，**不压图**；
///   ④ 图片框垫在底层不滚，白卡**随整页上滑、盖到图上**；内容不足一屏时整页不动（2026-12-10 用户要求
///      与小程序一致，取代 2026-09-02「上下分栏、白卡只滚内部、不盖图」）；白卡顶部两角圆角 16；
///   ⑤ 原图到之前先铺缩略图 + 正中转圈；原图失败保留缩略图，下沿提示「原图加载失败」；
///   ⑥ 点图片（含左右 / 上下留白处）全屏看大图，纯黑底、双指缩放、点一下关、长按「保存图片」（[_previewHero]）；
///   ⑦ 投屏准备中按钮显示「准备中…」半透明；详情拿不到时提示后 1.2 秒退回（均同小程序）。
///
/// ⚠️ 「适用设备尺寸」那一块 2026-08-12 已按产品要求去掉（两端一致）：用户不按分辨率挑图，
/// 它只是把白卡撑高、把大图挤没了。接口仍下发 `productSizeList`，端上不解析。
///
/// 投屏与「我的相册」的再次投屏**同一条链路**：连设备 → 把图下载到本地 → 进 [CastPreviewPage]
/// 构图 →「开始投屏」照常出帧 + BLE 图传 + 建记录。预览页只接受本地路径，所以必须先下载。
class OfficialGalleryDetailPage extends StatefulWidget {
  const OfficialGalleryDetailPage({
    super.key,
    required this.state,
    required this.photoId,
    this.fallbackTitle = '',
    this.fallbackImageUrl = '',
    this.fallbackThumbUrl = '',
  });

  final PhotoFrameState state;
  final int photoId;

  /// 列表已知的标题/原图：详情接口回来前先拿它顶上，进页面不至于空白一下。
  final String fallbackTitle;
  final String fallbackImageUrl;

  /// 列表已缓存的缩略图（2026-12-09 起由列表 / 收藏页交过来）：原图到之前先铺它。
  /// 12-09 上午一起交过来的列表比例 `fallbackRatio` 已随「按比例定版」撤掉（2026-12-10）。
  final String fallbackThumbUrl;

  @override
  State<OfficialGalleryDetailPage> createState() =>
      _OfficialGalleryDetailPageState();
}

/// 图片详情首屏版式（纯函数，单测直接核对各机型的数）。
abstract final class GalleryDetailHeroLayout {
  /// 白卡上沿离屏幕顶端的比例（= 小程序 `--hero-h: 70vh`；2026-12-09 先 75vh，第二轮收到 70vh
  /// 给按钮让出间距）。
  static const double heroFraction = 0.7;

  /// [FigmaTopBar] 的定高。
  static const double topBarHeight = 56;

  /// 白卡上沿离屏幕顶端的距离：所有屏都是屏高 × [heroFraction]，与小程序一致。
  ///
  /// ⚠️ 2026-12-10 同日先加过「矮屏白卡至少 210」的托底，用户要求矮屏也按 70% 后撤掉。代价：App 是固定 dp
  /// （小程序 rpx 会跟着屏宽缩），iPhone SE 1（568 高）上「开始投屏」会压住简介第二行约 13，
  /// 简介靠整页上滑看全（白卡随之盖到图上，同小程序）；SE 2/3（667）仍有约 16 间距。
  static double cardTop({required double screenHeight}) =>
      screenHeight * heroFraction;

  /// 图片框高度（顶栏下沿 ~ 白卡上沿）。窗口很矮（桌面端拖小、分屏）时差值会是负数，
  /// 负高度会让 SizedBox 直接断言崩掉，所以兜到 0。
  static double heroHeight({
    required double screenHeight,
    required double topInset,
  }) => math.max(
    0.0,
    cardTop(screenHeight: screenHeight) - topInset - topBarHeight,
  );
}

class _OfficialGalleryDetailPageState extends State<OfficialGalleryDetailPage> {
  OfficialPhotoDetail? _detail;
  bool _loading = true;
  bool _toggling = false;
  bool _projecting = false;

  /// 原图状态，只用来撤 / 换图片框上那一层（不再量尺寸，contain 自己按比例缩进框里）：
  /// [_heroLoaded] 原图解码完，转圈撤掉；[_heroFailed] 原图加载失败，转圈换成「原图加载失败」。
  bool _heroLoaded = false;
  bool _heroFailed = false;

  /// 已经挂过监听的原图 URL（详情回来前后 URL 可能换一次，换了要重挂）。
  String _watchedUrl = '';

  PhotoFrameState get state => widget.state;

  String get _title => _detail?.title ?? widget.fallbackTitle;
  String get _imageUrl =>
      (_detail?.url.isNotEmpty ?? false) ? _detail!.url : widget.fallbackImageUrl;
  String get _thumbUrl => widget.fallbackThumbUrl.isNotEmpty
      ? widget.fallbackThumbUrl
      : (_detail?.thumbUrl ?? '');
  bool get _favorited => _detail?.favorited ?? false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final detail = await OfficialGalleryApi.fetchDetail(widget.photoId);
      if (!mounted) {
        return;
      }
      if (detail == null) {
        _failAndBack(AppL10n.of(context).galleryPhotoGone);
        return;
      }
      // 直接进详情（列表没交缩略图）时 _thumbUrl 自动退到详情给的 imgThumb
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _loading = false);
      _failAndBack(AppL10n.of(context).galleryLoadFailed);
    }
  }

  /// 详情拿不到：提示后 1.2 秒退回列表（同小程序 `loadDetail`：`toast.show` + `setTimeout(navigateBack, 1200)`）。
  /// 原来下架是立刻退、接口失败是留在页面上，两种都与小程序不一致（2026-12-10 对齐）。
  void _failAndBack(String message) {
    AppToast.show(context, message);
    Future<void>.delayed(const Duration(milliseconds: 1200), () {
      if (mounted) {
        Navigator.of(context).maybePop();
      }
    });
  }

  /// 盯原图加载结果：解码完撤掉转圈，失败换提示（同小程序 `onHeroLoad` / `onHeroError`）。
  ///
  /// ⚠️ 与瀑布流那处同样的两个坑：图若已在缓存里，监听会**同步**触发，直接 setState
  /// 就是「build 期间 setState」；同一张挂一次就够，别在每次 build 里再挂监听。
  /// 与下面的 [CachedNetworkImage] 用同一个 provider / 缓存，不会多下一份。
  void _watchHero(String url) {
    if (url.isEmpty || url == _watchedUrl) {
      return;
    }
    // URL 换了（列表给的 → 详情给的）：状态从头算。这里在 build 里、读这两个字段之前，直接赋值即可
    _watchedUrl = url;
    _heroLoaded = false;
    _heroFailed = false;
    final stream = CachedNetworkImageProvider(
      url,
    ).resolve(const ImageConfiguration());
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (image, synchronousCall) {
        stream.removeListener(listener);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && url == _watchedUrl) {
            setState(() => _heroLoaded = true);
          }
        });
      },
      onError: (error, stackTrace) {
        stream.removeListener(listener);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && url == _watchedUrl) {
            setState(() => _heroFailed = true);
          }
        });
      },
    );
    stream.addListener(listener);
  }

  /// 点图片看大图（2026-12-10，同小程序 2026-12-09 `onPreviewHero` → `wx.previewImage`）：纯黑底、双指缩放、
  /// 点一下关闭、长按弹「保存图片」（[_onPreviewLongPress]）。默认看原图；原图加载失败、或还没拿到原图地址时
  /// 退回缩略图，两样都没有不响应。外面由 [TapGuard] 的 'preview' 锁包着（与投屏的 'projection' 分开），
  /// 弹层关掉前连点不会叠开第二层。
  Future<void> _previewHero() async {
    final thumb = _thumbUrl;
    final url = _heroFailed
        ? (thumb.isNotEmpty ? thumb : _imageUrl)
        : (_imageUrl.isNotEmpty ? _imageUrl : thumb);
    if (url.isEmpty) {
      return;
    }
    // 原图还在下载 / 下载失败时先垫已在缓存里的缩略图，不是一片黑
    Widget fallback(BuildContext context) => thumb.isNotEmpty && thumb != url
        ? CachedNetworkImage(imageUrl: thumb, fadeInDuration: Duration.zero)
        : const SizedBox.shrink();
    await showDialog<void>(
      context: context,
      // 纯黑（同 wx.previewImage；AI 对话页那处是 87% 黑，没动）
      barrierColor: Colors.black,
      builder: (dialogContext) => GestureDetector(
        onTap: () => Navigator.of(dialogContext).pop(),
        onLongPress: () => _onPreviewLongPress(dialogContext, url),
        child: InteractiveViewer(
          child: Center(
            child: CachedNetworkImage(
              imageUrl: url,
              placeholder: (context, url) => fallback(context),
              errorWidget: (context, url, error) => fallback(context),
            ),
          ),
        ),
      ),
    );
  }

  /// 大图预览里长按（同小程序 `wx.previewImage` 的长按菜单）：只放「保存图片」+「取消」。
  /// 微信菜单里的「发送给朋友 / 收藏 / 识别图中二维码」是微信自己的能力，App 没有对应项。
  Future<void> _onPreviewLongPress(BuildContext dialogContext, String url) async {
    final l10n = AppL10n.of(context);
    final save = await showModalBottomSheet<bool>(
      context: dialogContext,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _PreviewActionSheet(
        saveLabel: l10n.gallerySaveImage,
        cancelLabel: l10n.cancel,
      ),
    );
    if (save != true || !mounted) {
      return;
    }
    await _saveImage(url);
  }

  /// 存进系统相册：下载到临时文件 → [NativeDeviceApi.saveImageToGallery]（Android→MediaStore、
  /// iOS→Photos addOnly），三种收尾各自给话，同 AI 对话页「下载」。
  Future<void> _saveImage(String url) async {
    final l10n = AppL10n.of(context);
    AppLoadingDialog.show(context, l10n.castProcessing);
    String? path;
    var saved = false;
    try {
      path = await RecastDownload.toTempFile(url);
      if (path != null) {
        saved = await NativeDeviceApi.saveImageToGallery(path);
      }
    } finally {
      // 不做 mounted 门控：页面在 await 期间被卸载时也要收掉蒙层
      AppLoadingDialog.hide(context);
    }
    if (!mounted) {
      return;
    }
    AppToast.show(
      context,
      path == null
          ? l10n.castRecordImageDownloadFailed
          : (saved ? l10n.aiDownloaded : l10n.aiDownloadFailed),
    );
  }

  Future<void> _toggleFavorite() async {
    final detail = _detail;
    if (detail == null || _toggling) {
      return;
    }
    _toggling = true;
    final l10n = AppL10n.of(context);
    try {
      final favorited = await OfficialGalleryApi.toggleFavorite(
        detail.id,
        detail.favorited,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _detail = OfficialPhotoDetail(
          id: detail.id,
          title: detail.title,
          desc: detail.desc,
          url: detail.url,
          favorited: favorited,
          thumbUrl: detail.thumbUrl,
        );
      });
      AppToast.show(
        context,
        favorited ? l10n.galleryFavorited : l10n.galleryUnfavorited,
      );
    } catch (_) {
      if (mounted) {
        AppToast.warn(context, l10n.galleryFavoriteFailed);
      }
    } finally {
      _toggling = false;
    }
  }

  /// 「开始投屏」：一律先弹已绑定设备列表让用户选（2026-11-06 同小程序：取消「已连上蓝牙设备就直接进投屏」，
  /// 行上带连接状态），按下「投屏」后蓝牙版未连接先连上。
  Future<void> _startProjection() async {
    if (_projecting || _imageUrl.isEmpty) {
      return;
    }
    final l10n = AppL10n.of(context);
    final devices = state.devices;
    if (devices.isEmpty) {
      AppToast.show(context, l10n.galleryNoBoundDevice);
      return;
    }

    // ⚠️ 只有一台时也照样弹（2026-08-13）：投屏不可撤销，「只有一台就替他选」同样是端上
    // 替用户做了选择——用户按下「投屏」之前，谁都不该开始往设备写图。
    // 所有已绑定设备都列出（2026-11-06），WiFi 版先查一次状态给行上显示；不可投的选了由下面 ensureWifiDeviceOnline 提示
    await refreshPickerWifiStatuses(devices);
    if (!mounted) {
      return;
    }
    final DeviceItem? target = await showDevicePickerSheet(
      context,
      devices: devices,
      bleConnected: (device) => state.isDeviceActuallyConnected(device.id),
    );
    if (target == null || !mounted) {
      return;
    }
    // 拷进 final 局部：下面既要读它、又要在闭包里用，避免依赖可变局部的类型提升
    final DeviceItem device = target;

    _projecting = true;
    setState(() {});
    try {
      // WiFi 版（2026-10-27 同步小程序）：不连蓝牙，确认云端在线（明确离线提示并中止，查不到放行由投屏接口裁决），
      // 预览页导出后去 WiFi 投屏结果页
      if (device.isWifi) {
        if (!await ensureWifiDeviceOnline(context, device) || !mounted) {
          return;
        }
      } else if (!await PermissionGate.ensureBleReady(context) || !mounted) {
        // 权限门禁必须在 AppLoadingDialog **之前**（授权框与设备操作不同屏，见 PermissionGate 文档）
        return;
      }
      if (!device.isWifi && !device.connected) {
        AppLoadingDialog.show(context, l10n.castConnectingDevice);
        final ActionFeedback feedback;
        try {
          feedback = await state.connectDevice(device.id);
        } finally {
          // 不做 mounted 门控：页面在 await 期间被卸载时也要收掉蒙层
          AppLoadingDialog.hide(context);
        }
        if (!mounted) {
          return;
        }
        if (!feedback.success) {
          AppToast.warn(context, feedback.message);
          return;
        }
      }

      // 「连接并投屏」是主动操作：本来就连着 / 刚扫连上都提醒一次电量
      // （2026-08-27 补齐 08-21 遗留入口）。放在下载蒙层之前，不与蒙层抢屏。
      if (!device.isWifi) {
        await showLowBatteryTipIfNeeded(context, state, device.id);
        if (!mounted) {
          return;
        }
      }

      // 预览页只接受本地路径，远程图必须先下下来
      String? path;
      // 文案同小程序 `wx.showLoading({ title: '准备投屏' })`
      AppLoadingDialog.show(context, l10n.galleryPreparingCast);
      try {
        path = await RecastDownload.toTempFile(_imageUrl);
      } finally {
        AppLoadingDialog.hide(context);
      }
      if (!mounted) {
        return;
      }
      final localPath = path;
      if (localPath == null) {
        AppToast.warn(context, l10n.castRecordImageDownloadFailed);
        return;
      }
      await Navigator.of(context).push(
        AppPageRoute<void>(
          builder: (_) => CastPreviewPage(
            state: state,
            // 重新按 id 取一次：连接过程中列表会被刷新，用最新那份的连接态/分辨率
            device: state.deviceById(device.id),
            imagePaths: [localPath],
          ),
        ),
      );
    } finally {
      _projecting = false;
      if (mounted) {
        setState(() {});
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final media = MediaQuery.of(context);
    final topInset = media.padding.top;
    final bottomInset = media.padding.bottom;
    _watchHero(_imageUrl);
    // 详情接口失败、手上又没有原图地址：按原图失败处理（留缩略图 + 提示），别一直转圈
    final heroFailed = _heroFailed || (!_loading && _imageUrl.isEmpty);
    final heroHeight = GalleryDetailHeroLayout.heroHeight(
      screenHeight: media.size.height,
      topInset: topInset,
    );

    return Scaffold(
      backgroundColor: kNuiPhotoBackdrop,
      body: Stack(
        children: [
          // 图片框垫在最底层、不跟着滚（= 小程序 `.detail-hero` z-index:0）：顶栏下沿 ~ 白卡上沿、宽满屏、
          // 透明底（留白露页面米色）。原图到之前先铺缩略图（列表交来的、已在缓存里）+ 正中转圈，原图解码完
          // 淡入盖上、转圈撤掉；原图失败保留缩略图，转圈换成下沿「原图加载失败」。两张都是 contain、同一个框，
          // 比例相同就逐像素重合；缩略图一直垫在下面（原图有 500ms 淡入，撤早了中间会闪一下底色）。
          Positioned(
            top: topInset + GalleryDetailHeroLayout.topBarHeight,
            left: 0,
            right: 0,
            height: heroHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_thumbUrl.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: _thumbUrl,
                    fit: BoxFit.contain,
                    fadeInDuration: Duration.zero,
                    placeholder: (context, url) => const SizedBox.expand(),
                    errorWidget: (context, url, error) =>
                        const SizedBox.expand(),
                  ),
                if (_imageUrl.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: _imageUrl,
                    // 不裁不压（2026-12-09 第六轮）：横图宽满屏上下留白，长竖图高满框左右留白
                    fit: BoxFit.contain,
                    placeholder: (context, url) => const SizedBox.expand(),
                    errorWidget: (context, url, error) =>
                        const SizedBox.expand(),
                  ),
                if (!_heroLoaded && !heroFailed)
                  Center(
                    child: _HeroSpinner(semanticLabel: l10n.galleryLoading),
                  ),
                if (!_heroLoaded && heroFailed)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 12,
                    child: Center(
                      child: _HeroFailedBadge(
                        label: l10n.galleryOriginalLoadFailed,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // 顶栏 + 透明滚动区（= 小程序 page-nav + `.fold-scroll`）。2026-12-10 起白卡**随整页上滑、盖到图上**
          //（用户要求与小程序一致，取代 2026-09-02「上下分栏、白卡只滚内部、不盖图」）：
          // 滚动区第一块是与图片框同高的透明留白（= `.detail-spacer`），白卡接在它下面；
          // 内容不足一屏时白卡吃满剩余高度、整页不可滚（= `.detail-body{min-height:100%}` + `.detail-card{flex:1}`）。
          Positioned.fill(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: topInset),
                // 2026-12-10 起不沉浸（同小程序第六轮）：图片在顶栏下面，普通深色标题
                FigmaTopBar(title: l10n.galleryDetailTitle, showBack: true),
                Expanded(
                  child: CustomScrollView(
                    // 显式 Clamping：不写的话主滚动视图默认「内容不满也能拖」，iOS 上白卡会被拖得弹来弹去、
                    // 下面露出一条米色；小程序这页内容不足一屏时就是不动的。
                    physics: const ClampingScrollPhysics(),
                    slivers: [
                      // 留白：与图片框同高、正好盖在它上面，点它看大图（左右 / 上下留白处也算）。
                      // 图片框在滚动层下面收不到点击，同小程序把点击挂在 `.detail-spacer` 上；白卡上滑时它跟着上移，
                      // 始终对着露出来的那段图片。
                      SliverToBoxAdapter(
                        child: Semantics(
                          button: true,
                          label: l10n.galleryViewFullImage,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () =>
                                TapGuard.run(this, 'preview', _previewHero),
                            child: SizedBox(height: heroHeight),
                          ),
                        ),
                      ),
                      SliverFillRemaining(
                        hasScrollBody: false,
                        // 白卡顶部两角圆角 16（= `.detail-card` 的 `border-radius: 32rpx 32rpx 0 0`）。
                        child: Container(
                          clipBehavior: Clip.antiAlias,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(16),
                            ),
                          ),
                          padding: EdgeInsets.fromLTRB(
                            24,
                            16,
                            24,
                            // 让开贴底的「开始投屏」（= 小程序 196rpx + 安全区）：按钮浮在上面，
                            // 不留出这段高度，简介长一点就会从按钮底下穿过去
                            98 + bottomInset,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    child: Text(
                                      _title,
                                      style: const TextStyle(
                                        color: Color(0xFF2A2D32),
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  _FavoriteButton(
                                    favorited: _favorited,
                                    label: _favorited
                                        ? l10n.galleryCancelFavorite
                                        : l10n.galleryFavorite,
                                    onTap: _loading ? null : _toggleFavorite,
                                  ),
                                ],
                              ),
                              if ((_detail?.desc ?? '').isNotEmpty) ...[
                                const SizedBox(height: 11),
                                Text(
                                  _detail!.desc,
                                  style: const TextStyle(
                                    color: Color(0xFF8B8F96),
                                    fontSize: 14,
                                    height: 1.6,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // 贴底「开始投屏」：离底 20（小程序本页 40rpx ≈ 20px）。准备中同小程序：文字换「准备中…」、
          // 整枚按钮 55% 透明、不可点（`.cta-button--disabled`），不是灰底转圈。
          Positioned(
            left: 24,
            right: 24,
            bottom: 20 + bottomInset,
            child: IgnorePointer(
              ignoring: _projecting,
              child: Opacity(
                opacity: _projecting ? 0.55 : 1,
                child: FigmaPrimaryButton(
                  label: _projecting
                      ? l10n.galleryPreparing
                      : l10n.galleryStartCast,
                  onPressed: _startProjection,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 原图到之前图片框正中的转圈（2026-12-09 第四轮，同小程序 `.detail-hero-loading`）：
/// 36 圆形半透明底 + 18 的圈，2 宽浅白底环上一段白色顶边，0.8 秒匀速转一圈
///（= `.detail-hero-spinner`：`border-top-color: #fff` + `pageLoadingSpin 0.8s linear`），
/// 不用 Material 那种忽长忽短的转圈。
class _HeroSpinner extends StatefulWidget {
  const _HeroSpinner({required this.semanticLabel});

  final String semanticLabel;

  @override
  State<_HeroSpinner> createState() => _HeroSpinnerState();
}

class _HeroSpinnerState extends State<_HeroSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  )..repeat();

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.semanticLabel,
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: Color(0x611E1D1B),
          shape: BoxShape.circle,
        ),
        child: RotationTransition(
          turns: _spin,
          child: const CustomPaint(
            size: Size.square(18),
            painter: _SpinnerRingPainter(),
          ),
        ),
      ),
    );
  }
}

/// 浅白底环（35% 白）+ 顶部四分之一白边，同 CSS 圆形元素的 `border-top`。
class _SpinnerRingPainter extends CustomPainter {
  const _SpinnerRingPainter();

  static const double _stroke = 2;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_stroke / 2);
    canvas.drawCircle(
      rect.center,
      rect.width / 2,
      Paint()
        ..color = const Color(0x59FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke,
    );
    canvas.drawArc(
      rect,
      -3 * math.pi / 4,
      math.pi / 2,
      false,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 大图预览里长按弹出的菜单（同小程序 `wx.previewImage` 的长按菜单）：「保存图片」+「取消」。
/// 白底、顶部圆角、两行之间一条灰缝，与微信那张系统菜单同款排法。
class _PreviewActionSheet extends StatelessWidget {
  const _PreviewActionSheet({
    required this.saveLabel,
    required this.cancelLabel,
  });

  final String saveLabel;
  final String cancelLabel;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, bool value) => InkWell(
      onTap: () => Navigator.of(context).pop(value),
      child: SizedBox(
        height: 56,
        child: Center(
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xFF2A2D32),
              fontSize: 17,
              height: 1.2,
            ),
          ),
        ),
      ),
    );
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            row(saveLabel, true),
            const ColoredBox(
              color: Color(0xFFF2F2F2),
              child: SizedBox(height: 8),
            ),
            row(cancelLabel, false),
          ],
        ),
      ),
    );
  }
}

/// 原图加载失败：图片框下沿居中的一条提示，缩略图保留（同小程序 `.detail-hero-failed`）。
class _HeroFailedBadge extends StatelessWidget {
  const _HeroFailedBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0x731E1D1B),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.45),
      ),
    );
  }
}

class _FavoriteButton extends StatelessWidget {
  const _FavoriteButton({
    required this.favorited,
    required this.label,
    required this.onTap,
  });

  final bool favorited;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          border: Border.all(
            color: favorited
                ? const Color(0xFFFF6A1E).withValues(alpha: 0.5)
                : const Color(0xFFA0A6AE).withValues(alpha: 0.5),
          ),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              favorited
                  ? 'assets/images/heart-solid.png'
                  : 'assets/images/heart-outline.png',
              width: 16,
              height: 16,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => Icon(
                favorited ? Icons.favorite : Icons.favorite_border,
                size: 16,
                color: favorited
                    ? const Color(0xFFFE7B2D)
                    : const Color(0xFF9AA0A8),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: favorited
                    ? const Color(0xFFF2621F)
                    : const Color(0xFF2A2D32),
                fontSize: 14,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
