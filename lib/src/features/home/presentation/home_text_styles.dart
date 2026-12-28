part of 'home_page.dart';

/// 首页相关页面统一的文字样式表。
///
/// 各场景共用：`slogan` 用于标语，`deviceCardTitle`/`deviceMeta`/`deviceBattery`/`unboundHint` 用于设备卡，
/// `entryTitle` 用于入口宫格，`navTitle`/`sectionTitle`/`bindTitle`/`bindSubtitle`/`orangeLink` 用于绑定流程，
/// `sheet*`/`help*` 用于底部弹层。
class _HomeTextStyles {
  const _HomeTextStyles._();

  static const navTitle = TextStyle(
    color: Color(0xFF2A2B2B),
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );

  // .hero-title → 48rpx(=24) / 700 / #111526
  static const slogan = TextStyle(
    color: Color(0xFF111526),
    fontSize: 24,
    fontWeight: FontWeight.w700,
    height: 1.04,
    letterSpacing: -0.5,
  );

  // .entry-name → 32rpx(=16) / 700 / #111526。这是上限，实际字号由 [_HomeEntryGrid] 按最长标题算。
  static const entryTitle = TextStyle(
    color: Color(0xFF111526),
    fontSize: 16,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  // .device-title → 34rpx(=17) / 700 / #111526
  static const deviceCardTitle = TextStyle(
    color: Color(0xFF111526),
    fontSize: 17,
    fontWeight: FontWeight.w700,
    height: 1.18,
  );

  // .device-status → 22rpx(=11) / #333748
  static const deviceMeta = TextStyle(
    color: Color(0xFF333748),
    fontSize: 11,
    fontWeight: FontWeight.w400,
    height: 1.27,
  );

  // .battery-row → 28rpx(=14) / 700 / #111526
  static const deviceBattery = TextStyle(
    color: Color(0xFF111526),
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 1,
  );

  // .empty-hint → 24rpx(=12) / #656b83
  static const unboundHint = TextStyle(
    color: Color(0xFF656B83),
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  // 绑定流程「附近设备」标题
  static const sectionTitle = TextStyle(
    color: Color(0xFF2A2D32),
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );

  // .scan-title → 40rpx(=20) / weight 700 / #2a2d32
  static const bindTitle = TextStyle(
    color: Color(0xFF2A2D32),
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1,
  );

  // .scan-desc → 24rpx(=12) / #737a84
  static const bindSubtitle = TextStyle(
    color: Color(0xFF737A84),
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.2,
  );

  static const orangeLink = TextStyle(
    color: Color(0xFFFF6A24),
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.2,
  );

  static const sheetTitle = TextStyle(
    color: Color(0xFF2A2B2B),
    fontSize: 22,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );

  static const sheetBody = TextStyle(
    color: Color(0xCC2A2B2B),
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.2,
  );

  static const helpTitle = TextStyle(
    color: Color(0xFF2A2B2B),
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.5,
  );

  static const helpBody = TextStyle(
    color: Color(0xCC2A2B2B),
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.55,
  );
}
