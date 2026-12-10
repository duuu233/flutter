import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../routes/app_routes.dart';
import '../../../shared/l10n/app_l10n.dart';
import '../../../shared/permission_gate.dart';
import '../../../shared/tap_guard.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/device_picker_sheet.dart';
import '../../../shared/widgets/figma_common.dart';
import '../../../shared/widgets/low_battery_tip.dart';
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
///   ① 白卡上沿固定在屏高的 70%（= 小程序 `--hero-h: 70vh`），不再按图片比例算盒子；
///      矮屏上白卡至少留 [GalleryDetailHeroLayout.cardMinHeight]（App 独有，见那条常量）；
///   ② 原图与缩略图一律 [BoxFit.contain]，整张图等比缩进框里、上下左右居中——**不裁、不压**：
///      横图宽满屏上下留白，很长的竖图高满框左右留白。取代 08-13「盒子比例＝图片比例」、
///      09-01「封顶」与 12-09 上午「按列表比例首屏定版 + 定版前整块转圈」；
///   ③ 白卡顶 = 图片框下沿，**不压图**；
///   ④ **整页不滚**（2026-09-02）：白卡只滚自己内部，图片一像素都盖不到。
///      ⚠️ 与小程序的差异：小程序白卡随整页上滑会盖到图上，App 保持 09-02 的分栏做法；
///   ⑤ 原图到之前先铺缩略图 + 正中转圈；原图失败保留缩略图，下沿提示「原图加载失败」；
///   ⑥ 点图片框（含左右 / 上下留白处）全屏看大图（[_previewHero]，同 AI 对话页点图）。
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

  /// 白卡最少留多高（App 独有的下限）：内边距 16 + 标题 / 收藏行 36 + 简介间距 11 + 两行 45
  /// + 让开贴底「开始投屏」的 98 ≈ 206，取整 210；底部安全区另加。
  ///
  /// 小程序用 rpx，小屏上字号、按钮跟着屏宽一起缩，70vh 在 SE 上仍有约 13px 间距；App 是固定 dp，
  /// 矮屏（≈ 700 以下）上 30% 屏高放不下标题 + 两行简介 + 按钮，所以在这里托底，白卡上沿取两者中更靠上的。
  /// iPhone 13 / 大屏安卓仍是 70%，只有矮屏会让图片框矮一点。
  static const double cardMinHeight = 210;

  /// [FigmaTopBar] 的定高。
  static const double topBarHeight = 56;

  /// 白卡上沿离屏幕顶端的距离。
  static double cardTop({
    required double screenHeight,
    required double bottomInset,
  }) => math.min(
    screenHeight * heroFraction,
    screenHeight - bottomInset - cardMinHeight,
  );

  /// 图片框高度（顶栏下沿 ~ 白卡上沿）。窗口很矮（桌面端拖小、分屏）时差值会是负数，
  /// 负高度会让 SizedBox 直接断言崩掉，所以兜到 0。
  static double heroHeight({
    required double screenHeight,
    required double topInset,
    required double bottomInset,
  }) => math.max(
    0.0,
    cardTop(screenHeight: screenHeight, bottomInset: bottomInset) -
        topInset -
        topBarHeight,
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
        AppToast.warn(context, AppL10n.of(context).galleryPhotoGone);
        Navigator.of(context).maybePop();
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
      AppToast.warn(context, AppL10n.of(context).galleryLoadFailed);
    }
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

  /// 点图片看大图（2026-12-10，同小程序 2026-12-09 `onPreviewHero`）：全屏黑底、双指缩放、点一下关闭，
  /// 写法同 AI 对话页 `_previewImage`。默认看原图；原图加载失败、或还没拿到原图地址时退回缩略图，
  /// 两样都没有不响应。外面由 [TapGuard] 的 'preview' 锁包着（与投屏的 'projection' 分开），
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
      barrierColor: Colors.black87,
      builder: (dialogContext) => GestureDetector(
        onTap: () => Navigator.of(dialogContext).pop(),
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
      AppLoadingDialog.show(context, l10n.galRecastPreparing);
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
      bottomInset: bottomInset,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF8F5EF),
      body: Stack(
        children: [
          // 顶栏 / 图片框 / 白卡是**上下分栏**（2026-09-02），不是「白卡浮在大图上」：
          // 白卡 Expanded 吃掉剩下的全部高度、正好从图片框下沿接起。
          // ⚠️ 别改回整页 SingleChildScrollView：那样白卡能被滑上来盖住图片，而图片是不滚的，
          // 被盖住的部分就永远看不到 —— 产品要的「下面的文字不要挡住图片」正是这一条。
          // 文字长了只滚白卡**内部**（见下面那个 SingleChildScrollView）。
          Positioned.fill(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: topInset),
                // 2026-12-10 起不沉浸（同小程序第六轮）：图片在顶栏下面，普通深色标题
                FigmaTopBar(title: l10n.galleryDetailTitle, showBack: true),
                // 图片框：透明底，留白露页面米色（原来的灰底 #DFE3E9 随「封顶留边」一起撤掉）。
                // 整块可点看大图，左右 / 上下留白处也算（同小程序 `.detail-spacer` 接点击）。
                Semantics(
                  button: true,
                  label: l10n.galleryViewFullImage,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => TapGuard.run(this, 'preview', _previewHero),
                    child: SizedBox(
                      height: heroHeight,
                      // 原图到之前先铺缩略图（列表交来的、已在缓存里）+ 正中转圈，原图解码完淡入盖上、转圈撤掉；
                      // 原图失败保留缩略图，转圈换成下沿「原图加载失败」。两张都是 contain、同一个框，
                      // 比例相同就逐像素重合；缩略图一直垫在下面（不在原图到时撤掉）：原图有 500ms 淡入，
                      // 撤早了中间会闪一下底色。
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (_thumbUrl.isNotEmpty)
                            CachedNetworkImage(
                              imageUrl: _thumbUrl,
                              fit: BoxFit.contain,
                              fadeInDuration: Duration.zero,
                              placeholder: (context, url) =>
                                  const SizedBox.expand(),
                              errorWidget: (context, url, error) =>
                                  const SizedBox.expand(),
                            ),
                          if (_imageUrl.isNotEmpty)
                            CachedNetworkImage(
                              imageUrl: _imageUrl,
                              // 不裁不压（2026-12-09 第六轮）：横图宽满屏上下留白，长竖图高满框左右留白
                              fit: BoxFit.contain,
                              placeholder: (context, url) =>
                                  const SizedBox.expand(),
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
                  ),
                ),
                // 白卡吃掉剩余高度（＝小程序 `.detail-body{min-height:100%}` + `.detail-card{flex:1}`）：
                // 底下不会露出一条页面米色。
                Expanded(
                  // 白卡顶部两角圆角 16（2026-12-10 用户要求与小程序一致：`.detail-card` 的
                  // `border-radius: 32rpx 32rpx 0 0`）。取代 2026-09-02「不切圆角」——当时图片框是灰底、
                  // 圆角露出的米色像没对齐；现在图片框本身就是透明底露米色，与小程序观感相同。
                  // clip：白卡内部滚动时文字不会画到圆角外面。
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                    ),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        24,
                        16,
                        24,
                        // 让开贴底的「开始投屏」：按钮是浮在上面的，不留出这段高度，
                        // 简介长一点就会从按钮底下穿过去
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
                ),
              ],
            ),
          ),
          // 离底 20（小程序 2026-12-09 第二轮把本页按钮从 60rpx 挪到 40rpx ≈ 20px，App 本来就是 20，不用动）
          Positioned(
            left: 24,
            right: 24,
            bottom: 20 + bottomInset,
            child: FigmaPrimaryButton(
              label: l10n.galleryStartCast,
              loading: _projecting,
              onPressed: _projecting ? null : _startProjection,
            ),
          ),
        ],
      ),
    );
  }
}

/// 原图到之前图片框正中的转圈（2026-12-09 第四轮，同小程序 `.detail-hero-loading`）：
/// 36 圆形半透明底 + 18 白色转圈，去掉了原来的「加载中」文字。
class _HeroSpinner extends StatelessWidget {
  const _HeroSpinner({required this.semanticLabel});

  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: Color(0x611E1D1B),
          shape: BoxShape.circle,
        ),
        child: const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: Colors.white,
            backgroundColor: Color(0x59FFFFFF),
          ),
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
