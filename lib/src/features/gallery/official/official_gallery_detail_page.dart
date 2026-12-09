import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../routes/app_routes.dart';
import '../../../shared/l10n/app_l10n.dart';
import '../../../shared/permission_gate.dart';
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
/// 版式：**上下分栏**——大图铺到状态栏（沉浸式，高度**按图片真实比例**算）在上，
/// 白卡（标题 + 收藏 + 简介）接在图的下沿、吃掉剩余高度，贴底浮着「开始投屏」。
///
/// 产品要求「下面的文字不要挡住图片、整张图要完整展示、下面适当减少高度」，
/// 为此定死四条（前三条与小程序 `detail.wxss` 的 --hero-max/--detail-card-min 同一套）：
///   ① 白卡顶 = 大图下沿，**不压图**（2026-09-01 去掉了原来往上压的 3% 屏高，
///      压上去的那一条正好是图的下沿）；
///   ② 大图高度封顶在「屏高 − 底部文字区」，底部文字区收到 [_kCardMinHeight]（够放标题 + 两行简介
///      + 让开贴底按钮）而不是原来写死的 45% 屏高；
///   ③ 封顶后盒子比例不再等于图片比例，[BoxFit.cover] 会开始裁两边，所以改用 [BoxFit.contain]
///      —— 没被封顶时（绝大多数图）两者逐像素相同；
///   ④ **整页不滚**（2026-09-02）：原来大图垫在一个整页 [SingleChildScrollView] 下面、自己不跟着滚，
///      白卡一被滑上来就把图盖住，盖住的部分永远看不到。①②③ 只保证了「静止时」看得全，
///      标题折两行或简介超过两行就会让整页可滚，图照样被盖 —— 这正是反馈里「图片还是被下方的
///      内容遮挡」。现在改成 [Column] 分栏，白卡只滚**自己内部**，大图一像素都盖不到
///      （＝小程序 `.detail-body{min-height:100%}` + `.detail-card{flex:1}` 那套常态不可滚的效果）。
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
    this.fallbackRatio = 0,
  });

  final PhotoFrameState state;
  final int photoId;

  /// 列表已知的标题/原图：详情接口回来前先拿它顶上，进页面不至于空白一下。
  final String fallbackTitle;
  final String fallbackImageUrl;

  /// 列表已缓存的缩略图与已量到的比例（宽/高，0＝没量到），2026-12-09 起由列表 / 收藏页交过来：
  /// 首屏就按真实比例占位、先铺缩略图，原图到了再换上——横图不再先按 3:4 竖图撑高、等原图到了才缩回去。
  final String fallbackThumbUrl;
  final double fallbackRatio;

  @override
  State<OfficialGalleryDetailPage> createState() =>
      _OfficialGalleryDetailPageState();
}

class _OfficialGalleryDetailPageState extends State<OfficialGalleryDetailPage> {
  OfficialPhotoDetail? _detail;
  bool _loading = true;
  bool _toggling = false;
  bool _projecting = false;

  /// 顶部大图的**真实**高宽比（高/宽）。首屏按 3:4 竖图占位（与列表 [OfficialGalleryApi
  /// .kDefaultRatio] 同源），图解码完按真实宽高校正这一张。
  ///
  /// ⚠️ 只能靠加载完的图去量：后端列表与详情**都不下发图片宽高**
  /// （见 [OfficialGalleryApi] 文件头缺口①）。
  double _heroAspect = 1 / OfficialGalleryApi.kDefaultRatio;

  /// 已经量过的那张图的 URL（详情回来前后 URL 会换一次，换了要重量）。
  String _measuredUrl = '';

  /// 2026-12-09（横图点进详情先撑高再缩回、原图加载慢，同小程序 detail `heroSized` 一套）：
  /// - [_heroSized] 比例已经定了（列表交来的比例 / 量缩略图 / 原图解码完）；没定之前大图和白卡都隐去、只转圈，
  ///   定了才一次性亮出来，所以屏上看不到盒子先按 3:4 撑高再缩回去；最多等 [_kHeroPendingMax]；
  /// - [_heroLoaded] 原图解码完：「加载中」角标撤掉（缩略图一直垫在原图下面）；[_heroFailed] 原图加载失败（角标改失败提示）。
  bool _heroSized = false;
  bool _heroLoaded = false;
  bool _heroFailed = false;
  String _measuredThumb = '';
  Timer? _pendingTimer;
  static const Duration _kHeroPendingMax = Duration(seconds: 3);

  /// 极端比例钳制（对齐小程序 `heroPad` 的 `[40, 240]`）：太扁的图会让白卡几乎顶到
  /// 导航栏。⚠️ 2026-09-01 起「能不能看全图」由 [_kCardMinHeight] 那条封顶负责，
  /// 这两个钳位只剩「别把盒子算成离谱值」的兜底作用。
  static const double _kMinHeroAspect = 0.4;
  static const double _kMaxHeroAspect = 2.4;

  /// 底部文字区（白卡）最少要留多高：内边距 16 + 标题/收藏行 36 + 简介 11 + 两行 45 +
  /// 让开贴底「开始投屏」的 98 ≈ 206，取整 210；底部安全区另加。
  /// 与小程序 `--detail-card-min: 420rpx` 同一笔账（420rpx 在 375pt 屏上正是 210）。
  ///
  /// ⚠️ 它同时是大图的高度上限（屏高 − 它）。调小 = 图更大、文字区更挤；
  /// 调大 = 矮屏上更多图会被缩进框里（两侧留底色）。
  static const double _kCardMinHeight = 210;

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
    final ratio = widget.fallbackRatio;
    if (ratio > 0) {
      _heroAspect = (1 / ratio).clamp(_kMinHeroAspect, _kMaxHeroAspect);
      _heroSized = true;
    } else {
      _pendingTimer = Timer(_kHeroPendingMax, () {
        if (mounted && !_heroSized) {
          setState(() => _heroSized = true);
        }
      });
      _measureThumb(widget.fallbackThumbUrl);
    }
    _load();
  }

  @override
  void dispose() {
    _pendingTimer?.cancel();
    super.dispose();
  }

  /// 比例还没定时先量缩略图（已在缓存里，通常同步就回来），量到即定版式。
  void _measureThumb(String url) {
    if (_heroSized || url.isEmpty || url == _measuredThumb) {
      return;
    }
    _measuredThumb = url;
    final stream = CachedNetworkImageProvider(url).resolve(const ImageConfiguration());
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (image, synchronousCall) {
        stream.removeListener(listener);
        final w = image.image.width.toDouble();
        final h = image.image.height.toDouble();
        if (w <= 0 || h <= 0) {
          return;
        }
        final aspect = (h / w).clamp(_kMinHeroAspect, _kMaxHeroAspect);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_heroSized) {
            _pendingTimer?.cancel();
            setState(() {
              _heroAspect = aspect;
              _heroSized = true;
            });
          }
        });
      },
      onError: (error, stackTrace) => stream.removeListener(listener),
    );
    stream.addListener(listener);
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
      setState(() {
        _detail = detail;
        _loading = false;
      });
      // 直接进详情（列表没交缩略图）：比例还没定时用详情给的缩略图先量、先铺
      _measureThumb(detail.thumbUrl);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _loading = false);
      AppToast.warn(context, AppL10n.of(context).galleryLoadFailed);
    }
  }

  /// 量出大图真实比例（后端不下发宽高，只能从解码后的图上取）。
  ///
  /// ⚠️ 与瀑布流那处同样的两个坑：图若已在缓存里，监听会**同步**触发，直接 setState
  /// 就是「build 期间 setState」；同一张量过一次就够，别在每次 build 里再挂监听。
  void _measureHero(String url) {
    if (url.isEmpty || url == _measuredUrl) {
      return;
    }
    _measuredUrl = url;
    final stream = CachedNetworkImageProvider(
      url,
    ).resolve(const ImageConfiguration());
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (image, synchronousCall) {
        stream.removeListener(listener);
        final w = image.image.width.toDouble();
        final h = image.image.height.toDouble();
        // 原图解码完：撤掉「加载中」角标；比例没定的这时一并定下（读不到尺寸就保持当前比例）
        final aspect = w > 0 && h > 0
            ? (h / w).clamp(_kMinHeroAspect, _kMaxHeroAspect)
            : _heroAspect;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) {
            return;
          }
          _pendingTimer?.cancel();
          setState(() {
            _heroAspect = aspect;
            _heroSized = true;
            _heroLoaded = true;
          });
        });
      },
      onError: (error, stackTrace) {
        stream.removeListener(listener);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) {
            return;
          }
          _pendingTimer?.cancel();
          setState(() {
            _heroSized = true;
            _heroFailed = true;
          });
        });
      },
    );
    stream.addListener(listener);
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
    final size = MediaQuery.of(context).size;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    _measureHero(_imageUrl);
    // 大图**不裁**（2026-08-13，两端一致）：原来是「宽满屏 + 写死 58% 屏高 + cover」，
    // 两个比例对不上时 cover 会放大填满再把多出来的裁掉——横图裁上下、竖图裁左右，
    // 正是反馈里的「图片被压缩了」。现在盒子比例＝图片比例，一个像素都裁不掉。
    //
    // 2026-09-01 再封一次顶：大图占的是固定的一栏，越过「屏高 − 底部文字区」的部分谁也看不到，
    // 与其让长图的下半截落在屏幕外，不如把整张图缩进框里（配 BoxFit.contain）。
    // math.max 兜一手：窗口比底部文字区还矮时（桌面端把窗口拖到很小）差值会是负数，
    // 负高度会让 SizedBox 直接断言崩掉。
    final maxHeroHeight = math.max(
      0.0,
      size.height - (_kCardMinHeight + bottomInset),
    );
    final heroHeight = math.min(size.width * _heroAspect, maxHeroHeight);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F5EF),
      body: Stack(
        children: [
          // 大图与白卡是**上下分栏**（2026-09-02），不是「白卡浮在大图上」：
          // 大图占 heroHeight，白卡 Expanded 吃掉剩下的全部高度、正好从大图下沿接起
          //（原来那两笔 spacerHeight / cardMinHeight 的账现在由 Column 自己算，算不错）。
          // ⚠️ 别改回整页 SingleChildScrollView：那样白卡能被滑上来盖住大图，而大图是不滚的，
          // 被盖住的部分就永远看不到 —— 产品要的「下面的文字不要挡住图片」正是这一条。
          // 文字长了只滚白卡**内部**（见下面那个 SingleChildScrollView），大图一像素都盖不到。
          Positioned.fill(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: heroHeight,
                  // 底色兜在外层：封顶时 contain 会在两侧留出空档，露出的是这层灰
                  //（与小程序 `.detail-hero { background: #dfe3e9 }` 同色），不是页面的米色。
                  child: ColoredBox(
                    color: const Color(0xFFDFE3E9),
                    // 2026-12-09：原图到之前先铺缩略图（列表交来的、已在缓存里）+「加载中」角标，
                    // 原图解码完淡入盖上、角标撤掉；盒子大小不变。原图失败保留缩略图，角标改失败提示。
                    // 缩略图一直垫在下面（不在原图到时撤掉）：原图有 500ms 淡入，撤早了中间会闪一下灰底。
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_thumbUrl.isNotEmpty)
                          CachedNetworkImage(
                            imageUrl: _thumbUrl,
                            fit: BoxFit.contain,
                            fadeInDuration: Duration.zero,
                            placeholder: (context, url) => const SizedBox.expand(),
                            errorWidget: (context, url, error) => const SizedBox.expand(),
                          ),
                        if (_imageUrl.isNotEmpty)
                          CachedNetworkImage(
                            imageUrl: _imageUrl,
                            // ⚠️ 不能用 cover：盒子被 maxHeroHeight 压矮后比例不再等于图片比例，
                            // cover 会放大填满再裁掉两边。contain 在没被压矮时与 cover 逐像素相同。
                            fit: BoxFit.contain,
                            placeholder: (context, url) => const SizedBox.expand(),
                            errorWidget: (context, url, error) =>
                                const SizedBox.expand(),
                          ),
                        if (!_heroLoaded)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 12,
                            child: Center(
                              child: _HeroLoadingBadge(
                                label: _heroFailed ? l10n.galleryLoadFailed : l10n.galleryLoading,
                                loading: !_heroFailed,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                // 白卡吃掉剩余高度（＝小程序 `.detail-body{min-height:100%}` + `.detail-card{flex:1}`）：
                // 横图（图矮）时它一路铺到屏幕底部，底下不会露出一条页面米色。
                Expanded(
                  // 白卡不切圆角（2026-09-02 反馈）：大图与白卡是硬邻接的上下两栏，
                  // 顶部两个圆角会在大图下沿两侧各露一小块页面米色，看着像没对齐。
                  child: ColoredBox(
                    color: Colors.white,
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
          // 2026-12-09：比例还没定（缩略图没加载完就点进来 / 直接打开）时整块盖住、只转圈，
          // 定了一次性亮出来——屏上看不到大图先按 3:4 撑高再缩回去（最多等 _kHeroPendingMax）。
          // 顶栏写在它后面，返回键照常可点。
          if (!_heroSized)
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0xFFF8F5EF),
                child: Center(
                  child: SizedBox(
                    width: 30,
                    height: 30,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: Color(0xFFEB5F1B),
                    ),
                  ),
                ),
              ),
            ),
          // 顶栏压在大图上（沉浸式：只留返回键，标题白字会被浅色天空糊掉，索性不放标题）
          Positioned(
            top: MediaQuery.of(context).padding.top,
            left: 0,
            right: 0,
            child: const FigmaTopBar(title: '', showBack: true),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 20 + MediaQuery.of(context).padding.bottom,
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

/// 大图下沿居中的「加载中 / 图片加载失败」角标（2026-12-09，同小程序 `.detail-hero-loading`）。
class _HeroLoadingBadge extends StatelessWidget {
  const _HeroLoadingBadge({required this.label, required this.loading});

  final String label;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0x731E1D1B),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (loading) ...[
            const SizedBox(
              width: 11,
              height: 11,
              child: CircularProgressIndicator(strokeWidth: 1.5, color: Colors.white),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.45),
          ),
        ],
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
