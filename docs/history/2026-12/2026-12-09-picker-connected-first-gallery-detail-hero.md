# 选择投屏设备已连接的排前面；官方图库详情首屏即最终版式（main）

> 类型：Historical Implementation Record
> 日期：2026-12-09；环境：远程 SSH 服务器；分支：main
> 依据：产品需求，两端同改（小程序同日 `picker-devices.connectedFirst`、图库详情 `heroSized`）。

## 需求

1. 官方图库详情「开始投屏」与 AI 生图点投屏弹出的「选择投屏设备」，已连接的设备排在前面。
2. 官方图库横图点进详情有时加载很久；加载过程中大图先变得很高，加载完又缩回去。不要这种交互，直接展示最终效果，必要时给 loading。

## 1. 选择投屏设备

两处都调 `showDevicePickerSheet`（`lib/src/shared/widgets/device_picker_sheet.dart`），排序加在这里：

- 新增 `pickerConnectedFirst(devices, isReady:)`：`isReady` 为真的排前面，两组内部保持原顺序，不过滤；
- `showDevicePickerSheet` 的 `isReady`：WiFi 版看 `WifiStatusStore` 是否 `online`（调用方弹之前已 `refreshPickerWifiStatuses`），蓝牙版看 `bleConnected`（没传时用 `device.connected`）；
- 仍不默认选中，投屏前的在线 / 连接校验不变。

## 2. 官方图库详情

### 原因

后端列表 / 详情都不给图片宽高，详情大图首屏按 3:4 竖图兜底（`_heroAspect = 1 / kDefaultRatio`），原图解码完才按真实比例校正。横图因此先被撑成竖图那么高、原图到了再缩回去；原图越大这一段越长。列表用的是缩略图，详情等的是原图。

### 改法

- `OfficialGalleryDetailPage` 新增 `fallbackThumbUrl`、`fallbackRatio`（宽/高，0＝没量到）；图库列表与我的收藏打开详情时传 `photo.thumbUrl` 与已量到的比例（`photo.ratio`，没有再查 `_ratios`）。
- `OfficialPhotoDetail` 多解析 `imgThumb` → `thumbUrl`（直接进详情时用）。
- 详情页：
  - 有比例：`initState` 就按真实比例定 `_heroAspect`，`_heroSized = true`，首屏即最终版式；
  - 大图那一栏改为 `Stack`：缩略图（`fadeInDuration: zero`，一直垫在下面，避免原图 500ms 淡入时闪灰底）→ 原图 → 原图解码完之前下沿居中的「加载中…」角标（`_HeroLoadingBadge`，文案复用 `galleryLoading` / 失败用 `galleryLoadFailed`）；
  - 没比例：先量缩略图（`_measureThumb`，列表的缩略图已在缓存里，通常同步回来；直接进详情等接口给 `thumbUrl` 再量），量到之前整块盖一层页面底色 + 转圈（顶栏在它上面，返回键可点），最多等 3 秒（`_kHeroPendingMax`）就按当前比例显示；
  - 原图解码完（`_measureHero` 的监听）：定比例、`_heroLoaded`；加载失败：`_heroFailed`，保留缩略图、角标改失败提示。
- 大图封顶、`BoxFit.contain`、上下分栏这些原有口径不变。

## 验证

- 新增 `test/device_picker_order_test.dart`（已连接在前、组内保持原顺序、不过滤、不改原列表）。
- 详情页涉及网络图片与缓存插件，未写 widget 测试。
- 服务器无 Flutter，`flutter analyze` / `flutter test` 未运行，未在真机核对。

## 待确认

- 横图原图的实际体积 / 分辨率（图库接口要登录，本机没核）：若远大于屏幕需要，建议后台另存一份按屏宽压缩的展示图（详情展示用、投屏仍用原图）；本次只解决等原图期间的观感。
