# 官方图库详情：同步小程序 12-09 最终版——70% 图片框不裁不压、居中转圈、点图看大图（main）

> 类型：Historical Implementation Record
> 日期：2026-12-10；环境：远程 SSH 服务器；分支：main
> 依据：用户要求把小程序 2026-12-09 下午官方图库详情的改动同步到 APP。对照小程序 `subpackages/gallery/detail`
> 与其 changes 记录（大图占首屏四分之三六轮、点图片看大图）。

## 小程序那边的最终口径

六轮改下来，前几轮（75vh 铺满裁切、横图贴白卡 / 上下居中）都已被后一轮取代，最终是：

- 白卡上沿 = 70vh；图片框 = 导航栏下沿 ~ 白卡上沿，宽满屏、透明底；
- 大图与缩略图一律 aspectFit：不裁不压，横图上下留白、长竖图左右留白；导航不沉浸，普通深色标题「图片详情」；
- 原图到之前缩略图 + 正中转圈（圆形半透明底 + 白圈），失败保留缩略图、下沿「原图加载失败」；
- 本页按钮离底 60rpx → 40rpx；
- 点图片全屏预览（默认原图，失败 / 没拿到原图退缩略图），防连点单独一把锁。

## APP 改法

`lib/src/features/gallery/official/official_gallery_detail_page.dart`：

- 新增 `GalleryDetailHeroLayout`（纯函数）：白卡上沿 = `min(屏高 × 0.7, 屏高 − 底部安全区 − 210)`，图片框高 = 白卡上沿 − 顶部安全区 − 顶栏 56（不小于 0）。
- 顶栏不再浮在图上：`Column` 里依次是状态栏占位、`FigmaTopBar(title: galleryDetailTitle)`、图片框、白卡。
- 图片框透明底（去掉灰底 `#DFE3E9`），缩略图垫底、原图在上，都是 `BoxFit.contain`。
- 删掉按比例定版的全部逻辑：`_heroAspect`、比例钳位、量缩略图、`_heroSized` 与 3 秒等待的整页转圈、`fallbackRatio` 参数。原图监听只剩「解码完撤转圈 / 失败换提示」（`_watchHero`，URL 换了状态从头算）；详情接口失败又没有原图地址时按失败处理，不一直转圈。
- 加载态：`_HeroSpinner`（36 圆、`0x611E1D1B` 底、18 白圈）居中；失败：`_HeroFailedBadge` 下沿「原图加载失败」。原 `_HeroLoadingBadge`（下沿「加载中…」文字角标）删除。
- 点图片框（含留白处）→ `_previewHero`：黑底对话框 + `InteractiveViewer` 双指缩放、点一下关闭，写法同 AI 对话页 `_previewImage`；默认原图，原图失败 / 没地址时看缩略图，原图下载中先垫缩略图；`TapGuard.run(this, 'preview', …)`，与投屏的 `projection` 锁分开。
- 按钮离底：小程序改到 40rpx（约 20px），APP 本来就是 20，不动。

`official_gallery_page.dart` / `official_gallery_favorites_page.dart`：不再传 `fallbackRatio`（瀑布流自己的 `_ratios` 不动），缩略图照传。

`app_l10n.dart`：新增 `galleryDetailTitle`（图片详情）、`galleryOriginalLoadFailed`（原图加载失败）、`galleryViewFullImage`（查看大图，读屏用），中英日 + 繁体转换。

## 与小程序有意不同

- ~~**白卡只滚内部、不盖图**：小程序白卡随整页上滑会盖到图上；APP 保持 2026-09-02 的上下分栏（「下面的文字不要挡住图片」），没改回整页滚动。~~ 同日已按用户要求改为与小程序一致，见文末「补充三」。
- ~~**矮屏白卡至少 210**~~：同日已按用户要求撤掉，矮屏也按 70%，见文末「补充二」。（原文：矮屏白卡至少 210：小程序是 rpx，小屏上字号和按钮跟着屏宽缩，70vh 在 SE 上仍有约 13px 间距；APP 是固定 dp，iPhone SE 2/3（667）、SE 1（568）按 70% 会让按钮压住简介，所以白卡托底 210，白卡上沿分别为 457 / 358（70% 是 467 / 398）。iPhone 13、大屏安卓仍是 70%。）
- ~~**白卡不切圆角**：沿用 09-02 反馈，没加小程序的 32rpx 圆角。~~ 同日已按用户要求改为与小程序一致，见文末「补充」。
- ~~**大图预览**：没有小程序 `wx.previewImage` 的长按菜单（与 APP 的 AI 对话页一致）。~~ 同日补了长按「保存图片」，见「补充三」。

## 版式核对

| 机型（屏高 / 顶部 / 底部安全区） | 白卡上沿 | 图片框高 | 两行简介到按钮顶 |
| --- | --- | --- | --- |
| iPhone 13（844 / 47 / 34） | 590.8（70%） | 487.8 | 约 35 |
| iPhone SE 2/3（667 / 20 / 0） | 457（托底） | 381 | 约 26 |
| iPhone SE 1（568 / 20 / 0） | 358（托底） | 282 | 约 26 |
| 大屏安卓（915 / 24 / 24） | 640.5（70%） | 560.5 | 约 67 |

## 测试

新增 `test/gallery_detail_hero_layout_test.dart`：四个机型的白卡上沿 / 图片框高、矮屏托底 210、两行简介到按钮 ≥ 12、极矮窗口不出负高度；源码核对 contain、不再出现 cover / 比例定版字段 / Timer，列表与收藏页不传比例，顶栏标题、`preview` 锁、`InteractiveViewer`、转圈与失败提示；三条新文案。`test/low_battery_entries_test.dart` 的入口核对不受影响（投屏链路未改）。

## 验证

本机无 Flutter：未运行测试、未 analyze、未编译、未真机。需要看：横图 / 长竖图 / 方图的留白，原图慢时缩略图 + 转圈，点图预览缩放与关闭，矮屏按钮与简介的间距。

## 补充（同日）：白卡加圆角，与小程序一致

- 需求（用户）：白卡加上圆角，和小程序保持一致。
- 改法：白卡由 `ColoredBox` 改为 `Container`（白底、`BorderRadius.vertical(top: Radius.circular(16))`、`clipBehavior: Clip.antiAlias`），对应小程序 `.detail-card { border-radius: 32rpx 32rpx 0 0 }`（rpx ÷ 2，同本页其它换算）。两角露出的是页面米色，图片框本身也是透明底露米色，观感与小程序相同。取代 2026-09-02「白卡不切圆角」（当时图片框是灰底，圆角露米色像没对齐）。
- clip 只是兜底：白卡内容左右内边距 24 大于圆角 16，内部滚动时文字本来也画不到角上。
- 测试：`test/gallery_detail_hero_layout_test.dart` 加一条源码核对（顶部圆角 16 + 裁切）。
- 验证：本机无 Flutter，未运行测试、未 analyze、未编译、未真机。

## 补充二（同日）：矮屏也按 70%，与小程序一致

- 需求（用户）：矮屏也按 70%，和小程序保持一致。
- 改法：`GalleryDetailHeroLayout` 去掉 `cardMinHeight` 托底，`cardTop` = 屏高 × 0.7（不再需要底部安全区参数），`heroHeight` 仍兜到 0。
- 代价（已告知用户）：App 是固定 dp，小程序 rpx 随屏宽缩。iPhone SE 2/3（667）两行简介到按钮仍约 16；iPhone SE 1（568）「开始投屏」压住简介第二行约 13，靠白卡内部上滑看全。

| 机型 | 白卡上沿 | 图片框高 | 两行简介到按钮顶 |
| --- | --- | --- | --- |
| iPhone 13 | 590.8 | 487.8 | 约 35 |
| iPhone SE 2/3 | 466.9 | 390.9 | 约 16 |
| iPhone SE 1 | 397.6 | 321.6 | 约 −13（压住） |
| 大屏安卓 | 640.5 | 560.5 | 约 67 |

- 测试：版式用例改为所有机型都是 70%；≥ 12 判据只对 iPhone 13 / SE 2/3 / 大屏安卓；SE 1 单独一条写明压住约 13 是用户定的取舍。
- 验证：本机无 Flutter，未运行测试、未 analyze、未编译、未真机。

## 补充三（同日）：白卡随整页上滑盖住图片；其余简单交互一并对齐小程序

- 需求（用户）：白卡也随整页上滑盖住图片，和小程序保持一致；能实现、不复杂的交互都按小程序的交互和样式实现，保证一致性，比较复杂的提出来。
- 版式：图片框改为 `Stack` 最底层的 `Positioned`（顶栏下沿起、高 = 图片框高），不跟着滚；顶栏下面是 `CustomScrollView`（`ClampingScrollPhysics`）：先是与图片框同高的透明留白（`SliverToBoxAdapter`，点它看大图，= `.detail-spacer`），再是白卡（`SliverFillRemaining(hasScrollBody: false)`，内容不足一屏时吃满剩余高度、整页不动，= `.detail-body{min-height:100%}` + `.detail-card{flex:1}`）。内容长时整页上滑，白卡盖到图上。取代 2026-09-02「上下分栏、白卡只滚内部」。显式 Clamping：不写时主滚动视图默认内容不满也能拖，iOS 上白卡会被拖得弹起、底下露米色。
- 逐项对照小程序本页后一并对齐的简单项：
  - 大图预览底色 87% 黑 → 纯黑（同 `wx.previewImage`；AI 对话页那处没动）；
  - 预览长按弹「保存图片 / 取消」菜单，保存走已有的 `RecastDownload.toTempFile` + `NativeDeviceApi.saveImageToGallery`，提示语同 AI 对话页「下载」；
  - 加载转圈：Material 伸缩转圈 → 浅白底环 + 顶部四分之一白边、0.8 秒匀速一圈（`_SpinnerRingPainter`，= `.detail-hero-spinner`）；
  - 投屏准备中：按钮由「灰底 + 白转圈」改为文字「准备中…」+ 整枚 55% 透明、不可点（= `.cta-button--disabled`）；下载原图蒙层文字「准备照片中」→「准备投屏」（= `wx.showLoading`）；
  - 详情拿不到：下架原来立刻退、接口失败原来留在页面上 → 都是提示后 1.2 秒退回（= `loadDetail` 的 `toast.show` + `setTimeout(navigateBack, 1200)`），提示改用普通吐司（小程序这里是 `toast.show`）；
  - 没有已绑定设备的提示中文改为小程序原话「暂无已绑定电子纸设备，请先绑定电子纸设备」。
- 新增文案：`galleryPreparing`（准备中…）、`galleryPreparingCast`（准备投屏）、`gallerySaveImage`（保存图片）。
- 没对齐、需要另定的（较复杂）：预览长按菜单里微信的「发送给朋友 / 收藏 / 识别图中二维码」——App 现有分享通道只能发文字，发图片要新增原生分享文件的能力；收藏、识别二维码是微信自身功能。
- 没动的全局样式：贴底按钮用全站 `FigmaPrimaryButton`（竖向渐变 #FF8B3D→#FF641F），小程序本页 `.cta-button` 是横向 #FF8338→#FF621F；顶栏用全站 `FigmaTopBar`。这两处改了会影响全 App，不在本页范围。
- 测试：`test/gallery_detail_hero_layout_test.dart` 加两条源码核对（整页滚动结构、留白接点击；纯黑预览 + 长按保存、准备中半透明、1.2 秒退回、匀速转圈）与新文案；SE 1 那条改为「靠整页上滑看全」。
- 验证：本机无 Flutter，未运行测试、未 analyze、未编译、未真机。
