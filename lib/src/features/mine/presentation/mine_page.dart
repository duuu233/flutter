import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../routes/app_routes.dart';
import '../../../shared/l10n/app_l10n.dart';
import '../../../shared/widgets/new_ui.dart';
import '../../../state.dart';
import '../../star/star_coin_api.dart';

/// 「我的」页：对照微信小程序 `photo-album/pages/mine` 精准还原。
///
/// 尺寸取设计稿（375 宽）的数值，由全局的 `NuiDesignScale` 按屏宽等比缩放。
/// 所有卡片与分区标题左右边距都是 18，与首页设备卡、宫格同一条线。
class MinePage extends StatefulWidget {
  const MinePage({super.key, required this.state, required this.onOpenHome});

  final PhotoFrameState state;
  final VoidCallback onOpenHome;

  @override
  State<MinePage> createState() => _MinePageState();
}

class _MinePageState extends State<MinePage> with RouteAware {
  static const _inset = EdgeInsets.symmetric(horizontal: 18);

  @override
  void initState() {
    super.initState();
    // 对齐小程序 mine.onShow：刷新用户资料 + 设备数 + 「我的相册」张数。
    // 不再判 isLoggedIn —— App 是强制登录的（见 bolt_star_app.dart），
    // 本页挂载时必然已登录，加判断只会让下面的 loaded 标记有翻不了身的风险。
    _reload();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 图库/设备/投屏都是 push 到**根** Navigator 的，盖在本页之上，本页不会被卸载；
    // 只有订阅路由事件才能在它们 pop 回来时重新拉数（见 didPopNext）。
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

  /// 被覆盖的页 pop 回来（如投屏/上传完再返回）：重新拉数，等价小程序 mine.onShow。
  ///
  /// 这是「上传图片后回我的，数字不更新」的根因：两张卡的数字取的都是 `getUserInfo` 的
  /// `productCount` / `imgCount`（账号级总数），别的接口**不会**更新这两个字段——
  /// 不重新打 `getUserInfo` 就永远是旧值。
  @override
  void didPopNext() {
    _reload();
  }

  void _reload() {
    // 只打一个接口：refreshCurrentUser（`GET /Client/User/getUserInfo`）——
    // 头像/昵称/ID、星币余额，以及**两张卡的数字**（设备数 `productCount`、
    // 上传数 `imgCount`）都在这一份出参里（2026-08-24 起，对齐小程序 mine.js）。
    //
    // 原先并发的另两个请求已去掉：`refreshDevices` 只是 productCount 缺失时的设备数兜底，
    // `refreshMineCastSuccessCount` 只是「我的相册」张数的老口径（投屏成功记录条数）。
    // 两个数字现在都只认后端这一份，进/回本页少打两个请求。
    widget.state.refreshCurrentUser().then((_) => _ensureStarBalance());
  }

  /// 「星币管理」行右侧的余额（对齐小程序 `mine.js` 的 `tokenBalance`）。
  ///
  /// 2026-08-11 接口对账起 `getUserInfo` 的出参已带 `availableToken`，本页**不再固定**
  /// 多打一次 `/Client/Order/getUserAccount`；只有该字段缺失（老后端灰度期不下发，
  /// 注意 0 是合法余额、不算缺失）才回退查一次账户。
  int? get _starBalance =>
      widget.state.currentUser.availableToken ?? _starBalanceFallback;

  /// 回退查到的余额。查失败就一直是 null，行里显示 `--`：
  /// 余额是次要信息，取不到不该弹错、更不该把整页打成加载失败。
  int? _starBalanceFallback;

  Future<void> _ensureStarBalance() async {
    // 每次进/回本页都重查一次（同小程序 onShow 口径）：余额会被 AI 生图消耗掉，
    // 缓存住第一次的数字会让用户以为星币没扣。只在 availableToken 缺失时才走到这里，
    // 所以正常后端下这条请求根本不会发出。
    //
    // iOS 屏蔽星币管理后这一行压根不画，这个兜底请求也就没有意义了，顺手省掉。
    if (StarPayType.moduleHiddenOnThisApp) {
      return;
    }
    if (!mounted || widget.state.currentUser.availableToken != null) {
      return;
    }
    try {
      final account = await StarCoinApi.fetchAccount();
      if (!mounted) {
        return;
      }
      setState(() => _starBalanceFallback = account.balance);
    } catch (_) {
      // 静默：见上。
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final onOpenHome = widget.onOpenHome;
    return Stack(
      fit: StackFit.expand,
      children: [
        const NuiPageBackground(),
        SafeArea(
          // 底栏要压进手势条那段安全区，底部距离在下面单独留
          bottom: false,
          // 竖向结构与首页 [_HomeMainView] 一致：
          //   Expanded(滚动区) + 底部 Tab 栏（固定，永远在视口内）。
          // 2026-08-19 修：原来整页（含底栏）都塞在同一个 SingleChildScrollView 里，
          // 底栏只是被 `Spacer()` 顶到列末尾——屏幕够高时看着像固定在底部，一旦内容
          // 高过视口（iOS 刘海/灵动岛机型安全区吃掉一截、或系统字号放大），底栏就跟着
          // 内容一起滚，正是反馈的「底部 tabber 栏和页面滚动融合到一起」。
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 顶部居中标题（page-nav title="我的"）。
                            // 高度与二级页顶栏（FigmaTopBar）一致，切换页面时标题不上下跳。
                            SizedBox(
                              height: 56,
                              child: Center(
                                child: Text(
                                  AppL10n.of(context).tabMine,
                                  key: const Key('mine-page-title'),
                                  textAlign: TextAlign.center,
                                  style: _MineTextStyles.navTitle,
                                ),
                              ),
                            ),
                            const SizedBox(height: 22),
                            Padding(
                              padding: _inset,
                              child: _ProfileCard(
                                // 强制登录下不存在游客态，昵称为空只意味着 getUserInfo 还没回来，
                                // 用 `--` 占位（同下面的统计数字），不要写「未登录」。
                                nickName: state.currentUser.nickname.isNotEmpty
                                    ? state.currentUser.nickname
                                    : '--',
                                userId: state.currentUser.id,
                                avatarUrl: state.currentUser.avatarUrl,
                                // 点资料卡进个人资料页（原来还有个「未登录则进登录页」的分支，
                                // 强制登录后已不可达）。
                                onTap: () => Navigator.of(
                                  context,
                                ).pushNamed<void>(AppRoutes.profile),
                              ),
                            ),
                            // 「常用功能」标题按产品要求不要，间距由这里承担（90rpx）。
                            const SizedBox(height: 45),
                            // 2026-08-04：原「设备照片」「投屏管理」两张卡合并为「我的相册」，
                            // 宫格由三卡变两卡。卡片改为**等分剩余宽度**（原来是 102 定宽 +
                            // space-evenly，两卡时中间会空出一大块），中缝 21rpx≈10.5，
                            // 与小程序 `.quick-grid { gap: 21rpx } .quick-card { flex: 1 1 0 }` 同口径。
                            Padding(
                              padding: _inset,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _FeatureCard(
                                      iconAsset: 'assets/images/mine-icon07.png',
                                      fallbackIcon: Icons.devices_other_outlined,
                                      fallbackColor: const Color(0xFF4A98FF),
                                      title: AppL10n.of(context).mineMyDevices,
                                      subtitle: AppL10n.of(context)
                                          .mineDeviceCountText(
                                            // 数字只来自 getUserInfo，所以「已出结果」
                                            // 只看 userLoaded（原先还看设备列表兜底）。
                                            state.userLoaded,
                                            state.mineDeviceCount,
                                          ),
                                      onTap: () {
                                        Navigator.of(
                                          context,
                                        ).pushNamed<void>(AppRoutes.figmaMyDevices);
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 10.5),
                                  Expanded(
                                    child: _FeatureCard(
                                      iconAsset: 'assets/images/mine-icon06.png',
                                      fallbackIcon:
                                          Icons.photo_size_select_actual_outlined,
                                      fallbackColor: const Color(0xFFFF6A24),
                                      title: AppL10n.of(context).mineMyUploads,
                                      subtitle: AppL10n.of(context)
                                          .minePhotoCountText(
                                            // 同上：2026-08-24 起张数取 getUserInfo 的
                                            // imgCount，不再等投屏记录计数出结果。
                                            state.userLoaded,
                                            state.minePhotoCount,
                                          ),
                                      onTap: () {
                                        Navigator.of(
                                          context,
                                        ).pushNamed<void>(AppRoutes.figmaGallery);
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // 服务与帮助：margin-top 86rpx(=43)。
                            const SizedBox(height: 43),
                            Padding(
                              padding: _inset,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  AppL10n.of(context).mineServiceHelp,
                                  style: _MineTextStyles.sectionTitle,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            // 与小程序 `pages/mine/mine.wxml` 的 `.service-list` 逐行对齐：
                            // **星币管理 → 操作指南 → 设置**，三行不多不少。
                            // ⚠️ 2026-09-18 起 **iOS 只有后两行**：星币管理整块先屏蔽。
                            // ⚠️ 「官方图库」2026-08-19 已挪到底栏第三格、「我的收藏」小程序
                            // 2026-08-12 起常驻在图库页分类条右端 —— 这两行都**不要**在这里
                            // 加回来：两个入口指同一个页面只会让人犹豫点哪个。
                            // iOS 先整体屏蔽星币管理（2026-09-18 用户口径），
                            // 开关见 [StarPayType.moduleHiddenOnThisApp]。
                            // 连同下面那 12 的间距一起不画 —— 只藏行不藏间距，
                            // 「操作指南」上面会多出一段空当。
                            if (!StarPayType.moduleHiddenOnThisApp) ...<Widget>[
                              Padding(
                                padding: _inset,
                                child: _ServiceRow(
                                  iconAsset: 'assets/images/token-coin.png',
                                  iconSize: const Size(45, 32),
                                  fallbackIcon: Icons.toll_outlined,
                                  title: AppL10n.of(context).starCoinTitle,
                                  // 右侧余额（小程序 `.service-value`「剩余N星币」）。
                                  value: AppL10n.of(
                                    context,
                                  ).mineStarBalanceText(_starBalance),
                                  onTap: () {
                                    Navigator.of(
                                      context,
                                    ).pushNamed<void>(AppRoutes.starCoin);
                                  },
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            Padding(
                              padding: _inset,
                              child: _ServiceRow(
                                iconAsset: 'assets/images/mine-icon05.png',
                                fallbackIcon: Icons.menu_book_outlined,
                                title: AppL10n.of(context).mineGuide,
                                onTap: () {
                                  Navigator.of(
                                    context,
                                  ).pushNamed<void>(AppRoutes.guide);
                                },
                              ),
                            ),
                            const SizedBox(height: 12),
                            Padding(
                              padding: _inset,
                              // App 有新版本时亮红点（2026-11-14）：随版本检查结果刷新
                              child: ListenableBuilder(
                                listenable: widget.state,
                                builder: (context, _) => _ServiceRow(
                                  iconAsset: 'assets/images/mine-icon04.png',
                                  fallbackIcon: Icons.settings_outlined,
                                  title: AppL10n.of(context).mineSettings,
                                  dot: widget.state.appUpdateDot,
                                  onTap: () {
                                    Navigator.of(
                                      context,
                                    ).pushNamed<void>(AppRoutes.settings);
                                  },
                                ),
                              ),
                            ),
                            // 滚动区末尾留一段：内容顶到底时不会贴着下面的固定底栏。
                            const SizedBox(height: 13),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              // 底部 Tab 栏固定在滚动区外，与首页同一个组件：内容再高，底栏也始终停在视口底部。
              NuiTabBar(
                active: NuiTab.mine,
                homeLabel: AppL10n.of(context).tabHome,
                mineLabel: AppL10n.of(context).tabMine,
                onSelect: (_) => onOpenHome(),
              ),
              SizedBox(height: NuiTabBar.bottomInset(context)),
            ],
          ),
        ),
      ],
    );
  }
}

/// 个人资料卡（小程序 `.profile-card`，高 122）：新版白卡 + 头像 + 昵称/ID + 右侧细箭头。
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.nickName,
    required this.userId,
    required this.onTap,
    this.avatarUrl = '',
  });

  final String nickName;
  final String userId;
  final String avatarUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: NuiCard(
        height: 122,
        padding: const EdgeInsets.fromLTRB(26, 0, 31, 0),
        child: Row(
          children: [
            _Avatar(avatarUrl: avatarUrl),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nickName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _MineTextStyles.profileName,
                  ),
                  if (userId.isNotEmpty) ...[
                    const SizedBox(height: 9),
                    Text(
                      AppL10n.of(context).mineUserId(userId),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _MineTextStyles.profileId,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            const NuiChevron(size: 10, strokeWidth: 2),
          ],
        ),
      ),
    );
  }
}

/// 个人资料卡头像（默认 `default-avatar.png`，2026-12-11 换成产品给的星宝默认头像；112rpx≈56 圆形）。
class _Avatar extends StatelessWidget {
  const _Avatar({this.avatarUrl = ''});

  /// 后端头像地址（真实用户数据，非静态资源）；为空或加载失败回退本地默认头像。
  final String avatarUrl;

  /// 头像直径。小程序 `.profile-avatar` 是 160rpx = 80；
  /// App 这边原来写的 56 明显小一圈，2026-08-28 对齐过来。
  static const double _size = 80;

  @override
  Widget build(BuildContext context) {
    final image = avatarUrl.isNotEmpty
        ? CachedNetworkImage(
            imageUrl: avatarUrl,
            fit: BoxFit.cover,
            // 圆形头像按物理像素解码，避免原图全尺寸位图进内存。
            memCacheWidth: (_size * MediaQuery.devicePixelRatioOf(context))
                .round(),
            errorWidget: (context, url, error) => _defaultAvatar(),
          )
        : _defaultAvatar();
    // 投影画在裁剪之外，所以外层只管投影、内层裁圆
    return Container(
      width: _size,
      height: _size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color(0x523E3452),
            blurRadius: 13,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: ClipOval(child: SizedBox.expand(child: image)),
    );
  }

  Widget _defaultAvatar() {
    return Image.asset(
      'assets/images/default-avatar.png',
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFFF7D36),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.person_rounded, color: Colors.white),
        );
      },
    );
  }
}

/// 「我的设备 / 我的上传」卡片（小程序 `.quick-card`，高 148）：新版白卡，图标在上、标题与数量在下。
/// 宽度由外层 [Expanded] 等分决定。
class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.iconAsset,
    required this.fallbackIcon,
    required this.fallbackColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String iconAsset;
  final IconData fallbackIcon;
  final Color fallbackColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: NuiCard(
        height: 148,
        // 设计稿里图标与文字整组比卡片中线低 6
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              iconAsset,
              width: 38,
              height: 38,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
                  Icon(fallbackIcon, color: fallbackColor, size: 32),
            ),
            const SizedBox(height: 17),
            Text(title, style: _MineTextStyles.cardTitle),
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(subtitle, style: _MineTextStyles.cardSubtitle),
            ],
          ],
        ),
      ),
    );
  }
}

/// 服务与帮助行（小程序 `.service-row`，高 53）：图标 + 文案 + 箭头。
class _ServiceRow extends StatelessWidget {
  const _ServiceRow({
    required this.iconAsset,
    required this.fallbackIcon,
    required this.title,
    required this.onTap,
    this.value,
    this.dot = false,
    this.iconSize = const Size.square(33),
  });

  /// 图标一列定宽，几行的文字才能左对齐。
  static const double _iconColumn = 45;

  final String iconAsset;
  final Size iconSize;
  final IconData fallbackIcon;
  final String title;

  /// 箭头前的红点（目前只有「设置」在 App 有新版本时用）。
  final bool dot;

  /// 右侧数值（小程序 `.service-value`，目前只有「星币管理」用）。null＝不画。
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: NuiCard(
        height: 53,
        radius: NuiCard.smallRadius,
        padding: const EdgeInsets.fromLTRB(8, 0, 22, 0),
        child: Row(
          children: [
            SizedBox(
              width: _iconColumn,
              child: Center(
                child: Image.asset(
                  iconAsset,
                  width: iconSize.width,
                  height: iconSize.height,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => Icon(
                    fallbackIcon,
                    color: const Color(0xFF4A98FF),
                    size: 24,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 13),
            // 标题与数值同处一个 Expanded 里（2026-08-28 修「星币管理行的箭头没和上下对齐」）：
            // 原来是外层 Row 直接放 `Expanded(标题) + Flexible(数值) + 箭头`，两个 flex 子节点
            // 各分到一半余宽，而 Flexible 是 loose——数值只占自己那点宽，**没用完的那半**
            // 不会还给标题，Row 的 MainAxisAlignment.start 把它甩到最后，箭头因此被顶得
            // 离右边缘还差二三十像素，与没有数值的「操作指南 / 设置」两行对不齐。
            // 改成：外层只有一个 Expanded 吃满余宽，箭头必然贴在右内边距上（三行同一条线）；
            // 标题与数值在内层 Row 里 spaceBetween 分居两端，多余空隙落在两者之间。
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: Text(title, style: _MineTextStyles.rowTitle)),
                  if (value != null)
                    // 与小程序同款取舍：数值**过长时省略**（余额位数多、英文「stars left」更长），
                    // 而不是把标题或右侧箭头顶出行外。左右留白 24rpx/16rpx(=12/8)。
                    Flexible(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 12, right: 15),
                        child: Text(
                          value!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: _MineTextStyles.rowValue,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (dot) ...[
              Container(
                key: const ValueKey('mine-settings-update-dot'),
                width: 8,
                height: 8,
                decoration: const BoxDecoration(color: Color(0xFFE5533D), shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
            ],
            const NuiChevron(strokeWidth: 2),
          ],
        ),
      ),
    );
  }
}

class _MineTextStyles {
  const _MineTextStyles._();

  // page-nav theme="nui" → 32rpx(=16) / 700 / #2d2d2d
  static const navTitle = TextStyle(
    color: Color(0xFF2D2D2D),
    fontSize: 16,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  // .profile-name → 31rpx(=15.5) / 700 / #2d2d2d
  static const profileName = TextStyle(
    color: Color(0xFF2D2D2D),
    fontSize: 15.5,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  // .profile-id → 24rpx(=12) / #7d7e83
  static const profileId = TextStyle(
    color: Color(0xFF7D7E83),
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1,
  );

  // .section-title → 31rpx(=15.5) / 700 / #2d2d2d
  static const sectionTitle = TextStyle(
    color: Color(0xFF2D2D2D),
    fontSize: 15.5,
    fontWeight: FontWeight.w700,
    height: 1,
  );

  // .quick-title → 29rpx(=14.5) / 700 / #2d2d2d
  static const cardTitle = TextStyle(
    color: Color(0xFF2D2D2D),
    fontSize: 14.5,
    fontWeight: FontWeight.w700,
    height: 1,
  );

  // .quick-desc → 21rpx(=10.5) / #7d7e83
  static const cardSubtitle = TextStyle(
    color: Color(0xFF7D7E83),
    fontSize: 10.5,
    fontWeight: FontWeight.w400,
    height: 1,
  );

  // .service-row text → 29rpx(=14.5) / 700 / #2d2d2d
  static const rowTitle = TextStyle(
    color: Color(0xFF2D2D2D),
    fontSize: 14.5,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  // .service-row .service-value → 24rpx(=12) / #78787a
  static const rowValue = TextStyle(
    color: Color(0xFF78787A),
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.2,
  );
}
