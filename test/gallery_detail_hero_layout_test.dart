import 'dart:io';

import 'package:BoltStar/src/features/gallery/official/official_gallery_detail_page.dart';
import 'package:BoltStar/src/shared/l10n/app_l10n.dart';
import 'package:BoltStar/src/state.dart';
import 'package:flutter_test/flutter_test.dart';

/// 官方图库详情（2026-12-10 同步小程序 2026-12-09 下午的最终版）：
/// 白卡上沿 70% 屏高、图片框 = 顶栏下沿 ~ 白卡上沿、contain 不裁不压、居中转圈、点图看大图。
///
/// ⚠️ 有意改口径：12-09 上午「按列表比例首屏定版、定版前整块转圈」与 09-01「封顶」作废，
/// 盒子不再跟图片比例走。下面按机型核对版式数字，再做源码核对。
void main() {
  /// 机型：屏高、顶部安全区（状态栏 / 刘海）、底部安全区。
  const devices = <String, (double, double, double)>{
    'iPhone 13': (844.0, 47.0, 34.0),
    'iPhone SE 2/3': (667.0, 20.0, 0.0),
    'iPhone SE 1': (568.0, 20.0, 0.0),
    '大屏安卓': (915.0, 24.0, 24.0),
  };

  group('首屏版式', () {
    test('所有屏白卡上沿都是 70% 屏高（= 小程序 --hero-h: 70vh，矮屏也一样）', () {
      for (final entry in devices.entries) {
        final (h, top, _) = entry.value;
        expect(
          GalleryDetailHeroLayout.cardTop(screenHeight: h),
          closeTo(h * 0.7, 0.001),
          reason: entry.key,
        );
        expect(
          GalleryDetailHeroLayout.heroHeight(screenHeight: h, topInset: top),
          closeTo(h * 0.7 - top - 56, 0.001),
          reason: '${entry.key}：图片框从顶栏下沿算起',
        );
      }
    });

    // 与页面写法同源：白卡上内边距 16、标题 / 收藏行 36、简介间距 11、14 号 × 1.6 行高两行；
    // 按钮 56 高、离底 20 + 底部安全区。
    const textBlock = 16 + 36 + 11 + 14 * 1.6 * 2;
    double gap(String name) {
      final (h, _, bottom) = devices[name]!;
      final cardTop = GalleryDetailHeroLayout.cardTop(screenHeight: h);
      final buttonTop = h - bottom - 20 - 56;
      return buttonTop - (cardTop + textBlock);
    }

    test('标题行 + 两行简介下沿到「开始投屏」顶 ≥ 12（同小程序第二轮判据）', () {
      for (final name in ['iPhone 13', 'iPhone SE 2/3', '大屏安卓']) {
        expect(gap(name), greaterThanOrEqualTo(12), reason: name);
      }
    });

    test('iPhone SE 1 按钮压住简介第二行约 13：用户 2026-12-10 定矮屏也按 70%，靠整页上滑看全', () {
      // App 是固定 dp，小程序 rpx 会随屏宽缩（小程序 SE 上仍有约 13px 间距），这是两端唯一的版式差。
      // 改托底 / 比例前先找用户确认，不要为了让这条变绿悄悄加回「白卡至少 210」。
      expect(gap('iPhone SE 1'), closeTo(-13.4, 0.1));
    });

    test('窗口极矮时图片框高度兜到 0，不出负数', () {
      expect(
        GalleryDetailHeroLayout.heroHeight(screenHeight: 100, topInset: 0),
        0,
      );
    });
  });

  group('源码核对', () {
    /// 剥掉注释：注释里讲来龙去脉时会提到已经撤掉的写法。
    String code(String path) => File(path)
        .readAsStringSync()
        .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
        .replaceAll(RegExp(r'^\s*///?.*$', multiLine: true), '');

    final detail = code(
      'lib/src/features/gallery/official/official_gallery_detail_page.dart',
    );

    test('原图与缩略图都是 contain，不再裁切、不再按比例定版', () {
      // 缩略图 + 原图两处（收藏按钮的心形图标也是 contain，所以只卡下限）
      expect(
        RegExp(r'fit: BoxFit\.contain').allMatches(detail).length,
        greaterThanOrEqualTo(2),
      );
      expect(detail.contains('BoxFit.cover'), isFalse);
      for (final gone in ['_heroSized', '_heroAspect', 'fallbackRatio', 'Timer(']) {
        expect(detail.contains(gone), isFalse, reason: gone);
      }
    });

    test('列表 / 收藏页不再交比例', () {
      for (final path in [
        'lib/src/features/gallery/official/official_gallery_page.dart',
        'lib/src/features/gallery/official/official_gallery_favorites_page.dart',
      ]) {
        expect(code(path).contains('fallbackRatio'), isFalse, reason: path);
        expect(code(path).contains('fallbackThumbUrl:'), isTrue, reason: path);
      }
    });

    test('顶栏不沉浸、带标题；点图片框看大图且有防连点锁', () {
      expect(detail.contains('FigmaTopBar(title: l10n.galleryDetailTitle'), isTrue);
      expect(detail.contains("TapGuard.run(this, 'preview', _previewHero)"), isTrue);
      expect(detail.contains('InteractiveViewer('), isTrue);
      expect(detail.contains('_HeroSpinner('), isTrue);
      expect(detail.contains('galleryOriginalLoadFailed'), isTrue);
    });

    test('白卡随整页上滑盖到图上：图片框垫底不滚，滚动区是透明留白 + 吃满剩余的白卡（2026-12-10）', () {
      expect(detail.contains('SliverFillRemaining('), isTrue);
      expect(detail.contains('hasScrollBody: false'), isTrue);
      // 内容不足一屏时整页不动（不写 physics 会被当成主滚动视图、iOS 上空拖也会弹）
      expect(detail.contains('physics: const ClampingScrollPhysics()'), isTrue);
      // 09-02 那套「白卡只滚内部」的 SingleChildScrollView 已撤掉
      expect(detail.contains('SingleChildScrollView('), isFalse);
      // 点击挂在滚动区的留白上（图片框在滚动层下面收不到点击）
      expect(
        RegExp(
          r'SliverToBoxAdapter\([\s\S]*?TapGuard\.run\(this, .preview., _previewHero\)[\s\S]*?SizedBox\(height: heroHeight\)',
        ).hasMatch(detail),
        isTrue,
      );
    });

    test('其余交互对齐小程序：纯黑预览 + 长按保存、准备中半透明、拿不到详情 1.2 秒退回', () {
      expect(detail.contains('barrierColor: Colors.black,'), isTrue);
      expect(detail.contains('onLongPress: () => _onPreviewLongPress('), isTrue);
      expect(detail.contains('NativeDeviceApi.saveImageToGallery('), isTrue);
      expect(detail.contains('l10n.galleryPreparing'), isTrue);
      expect(detail.contains('opacity: _projecting ? 0.55 : 1'), isTrue);
      expect(detail.contains('l10n.galleryPreparingCast'), isTrue);
      expect(detail.contains('Duration(milliseconds: 1200)'), isTrue);
      // 转圈是匀速转的四分之一白边（同 `.detail-hero-spinner`），不是 Material 的伸缩转圈
      expect(detail.contains('_SpinnerRingPainter'), isTrue);
      expect(detail.contains('Duration(milliseconds: 800)'), isTrue);
    });

    test('白卡顶部两角圆角 16，同小程序 32rpx（2026-12-10）', () {
      expect(
        RegExp(
          r'BorderRadius\.vertical\(\s*top:\s*Radius\.circular\(16\)',
        ).hasMatch(detail),
        isTrue,
      );
      expect(detail.contains('clipBehavior: Clip.antiAlias'), isTrue);
    });
  });

  test('新增文案四个语种都有', () {
    const zh = AppL10n(AppLanguage.zh);
    expect(zh.galleryDetailTitle, '图片详情');
    expect(zh.galleryOriginalLoadFailed, '原图加载失败');
    expect(zh.galleryViewFullImage, '查看大图');
    expect(zh.galleryPreparing, '准备中…');
    expect(zh.galleryPreparingCast, '准备投屏');
    expect(zh.gallerySaveImage, '保存图片');
    expect(zh.galleryNoBoundDevice, '暂无已绑定电子纸设备，请先绑定电子纸设备');
    final han = RegExp(r'[㐀-鿿]');
    for (final lang in [AppLanguage.en, AppLanguage.ja, AppLanguage.zhHant]) {
      final l10n = AppL10n(lang);
      for (final text in [
        l10n.galleryDetailTitle,
        l10n.galleryOriginalLoadFailed,
        l10n.galleryViewFullImage,
        l10n.galleryPreparing,
        l10n.galleryPreparingCast,
        l10n.gallerySaveImage,
      ]) {
        expect(text, isNotEmpty);
        if (lang == AppLanguage.en) {
          expect(han.hasMatch(text), isFalse, reason: text);
        }
      }
    }
  });
}
