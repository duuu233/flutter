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
    test('高屏白卡上沿就是 70% 屏高（= 小程序 --hero-h: 70vh）', () {
      for (final name in ['iPhone 13', '大屏安卓']) {
        final (h, top, bottom) = devices[name]!;
        expect(
          GalleryDetailHeroLayout.cardTop(screenHeight: h, bottomInset: bottom),
          closeTo(h * 0.7, 0.001),
          reason: name,
        );
        expect(
          GalleryDetailHeroLayout.heroHeight(
            screenHeight: h,
            topInset: top,
            bottomInset: bottom,
          ),
          closeTo(h * 0.7 - top - 56, 0.001),
          reason: '$name：图片框从顶栏下沿算起',
        );
      }
    });

    test('矮屏白卡至少留 210（App 是固定 dp，不像 rpx 跟着屏宽缩）', () {
      for (final name in ['iPhone SE 2/3', 'iPhone SE 1']) {
        final (h, _, bottom) = devices[name]!;
        final cardTop = GalleryDetailHeroLayout.cardTop(
          screenHeight: h,
          bottomInset: bottom,
        );
        expect(cardTop, lessThan(h * 0.7), reason: name);
        expect(h - bottom - cardTop, closeTo(210, 0.001), reason: name);
      }
    });

    test('标题行 + 两行简介下沿到「开始投屏」顶 ≥ 12（同小程序第二轮判据）', () {
      // 与页面写法同源：白卡上内边距 16、标题 / 收藏行 36、简介间距 11、14 号 × 1.6 行高两行；
      // 按钮 56 高、离底 20 + 底部安全区。
      const textBlock = 16 + 36 + 11 + 14 * 1.6 * 2;
      for (final entry in devices.entries) {
        final (h, _, bottom) = entry.value;
        final cardTop = GalleryDetailHeroLayout.cardTop(
          screenHeight: h,
          bottomInset: bottom,
        );
        final buttonTop = h - bottom - 20 - 56;
        expect(
          buttonTop - (cardTop + textBlock),
          greaterThanOrEqualTo(12),
          reason: entry.key,
        );
      }
    });

    test('窗口极矮时图片框高度兜到 0，不出负数', () {
      expect(
        GalleryDetailHeroLayout.heroHeight(
          screenHeight: 100,
          topInset: 0,
          bottomInset: 0,
        ),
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
    final han = RegExp(r'[㐀-鿿]');
    for (final lang in [AppLanguage.en, AppLanguage.ja, AppLanguage.zhHant]) {
      final l10n = AppL10n(lang);
      for (final text in [
        l10n.galleryDetailTitle,
        l10n.galleryOriginalLoadFailed,
        l10n.galleryViewFullImage,
      ]) {
        expect(text, isNotEmpty);
        if (lang == AppLanguage.en) {
          expect(han.hasMatch(text), isFalse, reason: text);
        }
      }
    }
  });
}
