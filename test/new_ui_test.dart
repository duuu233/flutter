import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:BoltStar/src/features/devices/presentation/my_devices_page.dart';
import 'package:BoltStar/src/features/wifi/wifi_status.dart';
import 'package:BoltStar/src/shared/l10n/app_l10n.dart';
import 'package:BoltStar/src/shared/widgets/figma_common.dart';
import 'package:BoltStar/src/shared/widgets/new_ui.dart';
import 'package:BoltStar/src/state.dart' show AppLanguage;

/// 新版 UI（2026-12-24 从小程序同步）：背景与返回键全站统一、底栏两页共用、首页宫格四项、我的设备在窄屏不溢出。
void main() {
  String code(String path) =>
      File(path).readAsStringSync().replaceAll(RegExp(r'//[^\n]*'), '');

  Widget app(Widget child, {AppLanguage language = AppLanguage.zh}) =>
      AppLocalizationsScope(
        language: language,
        child: MaterialApp(home: child),
      );

  void useSize(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
  }

  test('全站背景统一：没有页面再引用旧背景图', () {
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        expect(
          code(entity.path).contains('assets/images/bg02.jpg'),
          isFalse,
          reason: entity.path,
        );
      }
    }
    expect(
      code('lib/src/features/shell/presentation/splash_page.dart'),
      contains('const NuiPageBackground()'),
      reason: '闪屏与原生启动图同一套背景',
    );
    for (final path in [
      'android/app/src/main/res/drawable-nodpi/splash_bg.png',
      'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@3x.png',
    ]) {
      expect(File(path).existsSync(), isTrue, reason: path);
    }
  });

  test('首页宫格：上传照片 / AI创作 / 官方图库 / 我的设备，上传先检查设备再选投屏方式', () {
    final main = code(
      'lib/src/features/home/presentation/home_main_view.dart',
    );
    final order = [
      'icon-image-add.png',
      'icon-magic-wand.png',
      'icon-gallery.png',
      'icon-trend.png',
    ].map(main.indexOf).toList();
    expect(order.every((i) => i > 0), isTrue);
    expect(order, [...order]..sort());
    final page = code('lib/src/features/home/presentation/home_page.dart');
    expect(page, contains("TapGuard.run(this, 'projection', _startUpload)"));
    final upload = page.substring(page.indexOf('Future<void> _startUpload()'));
    expect(
      upload.indexOf('_ensureConnected(activeDevice.id)'),
      lessThan(upload.indexOf('CastPhotoPicker.chooseSourceOrGallery(context)')),
    );
    expect(const AppL10n(AppLanguage.zh).homeEntryUploadTitle, '上传照片');
  });

  testWidgets('背景铺满可用区域，返回键可点、有语义标签', (tester) async {
    useSize(tester, const Size(360, 640));
    var tapped = 0;
    await tester.pumpWidget(
      app(
        Stack(
          fit: StackFit.expand,
          children: [
            const NuiPageBackground(),
            Center(child: FigmaBackButton(onTap: () => tapped++)),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byType(NuiPageBackground)), const Size(360, 640));
    await tester.tap(find.byType(FigmaBackButton));
    expect(tapped, 1);
    expect(tester.takeException(), isNull);
  });

  test('整页缩放比例：按 375 设计宽，窄屏缩、宽屏放，平板封顶，矮窗口不放大', () {
    expect(NuiDesignScale.scaleFor(const Size(375, 812)), 1);
    expect(NuiDesignScale.scaleFor(const Size(360, 800)), closeTo(0.96, 0.001));
    expect(NuiDesignScale.scaleFor(const Size(412, 915)), closeTo(1.0987, 0.001));
    expect(NuiDesignScale.scaleFor(const Size(800, 1280)), NuiDesignScale.maxScale);
    expect(NuiDesignScale.scaleFor(const Size(844, 390)), 1);
    expect(NuiDesignScale.scaleFor(Size.zero), 1);
  });

  testWidgets('整页缩放：页面按 375 排版，显示铺满屏宽，安全区一起换算，点击位置正确', (tester) async {
    useSize(tester, const Size(412.5, 893.2));
    late MediaQueryData media;
    var tapped = 0;
    await tester.pumpWidget(
      app(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(412.5, 893.2),
            devicePixelRatio: 2,
            padding: EdgeInsets.only(top: 44),
          ),
          child: NuiDesignScale(
            child: Builder(
              builder: (context) {
                media = MediaQuery.of(context);
                return Align(
                  alignment: Alignment.bottomRight,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => tapped++,
                    child: const SizedBox(
                      key: Key('box'),
                      width: 100,
                      height: 50,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    expect(media.size.width, closeTo(375, 0.01));
    expect(media.padding.top, closeTo(40, 0.01));
    expect(media.devicePixelRatio, closeTo(2.2, 0.001));
    final box = tester.getRect(find.byKey(const Key('box')));
    expect(box.right, closeTo(412.5, 0.01));
    expect(box.width, closeTo(110, 0.01));
    await tester.tapAt(box.topLeft + const Offset(2, 2));
    expect(tapped, 1);
  });

  test('整页缩放只在 App 根部包一次，在 Navigator 之上；闪屏 LOGO 抵消缩放', () {
    final users = [
      for (final entity in Directory('lib').listSync(recursive: true))
        if (entity is File &&
            entity.path.endsWith('.dart') &&
            !entity.path.endsWith('new_ui.dart') &&
            code(entity.path).contains('NuiDesignScale('))
          entity.path.replaceAll('\\', '/'),
    ];
    expect(users, ['lib/src/app/bolt_star_app.dart'], reason: '嵌套会重复缩放');
    expect(
      code('lib/src/features/shell/presentation/splash_page.dart'),
      contains('_kSplashLogoWidth / NuiDesignScale.of(context)'),
      reason: '与原生启动图同为 210dp',
    );
  });

  testWidgets('整页缩放：弹窗也在缩放范围内', (tester) async {
    useSize(tester, const Size(412.5, 893.2));
    late BuildContext page;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => NuiDesignScale(child: child!),
        home: Builder(
          builder: (context) {
            page = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    expect(NuiDesignScale.of(page), closeTo(1.1, 0.001));
    showDialog<void>(
      context: page,
      builder: (_) => const Center(
        child: SizedBox(key: Key('dialog'), width: 200, height: 100),
      ),
    );
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byKey(const Key('dialog')));
    expect(rect.width, closeTo(220, 0.01));
    expect(rect.center.dx, closeTo(412.5 / 2, 0.01));
  });

  testWidgets('顶栏：返回键与右侧按钮左右对称，标题居中', (tester) async {
    useSize(tester, const Size(375, 812));
    await tester.pumpWidget(
      app(
        const Scaffold(
          body: FigmaTopBar(
            title: '标题',
            trailing: SizedBox(key: Key('trailing'), width: 32, height: 32),
          ),
        ),
      ),
    );
    final back = tester.getCenter(find.byType(NuiBackCircle));
    final trailing = tester.getCenter(find.byKey(const Key('trailing')));
    expect(back.dx, closeTo(375 - trailing.dx, 0.1));
    expect(back.dy, closeTo(trailing.dy, 0.1));
    expect(tester.getCenter(find.text('标题')).dx, closeTo(187.5, 0.1));
  });

  testWidgets('我的设备卡片：文字整组与设备图一起上下居中，两种卡片等高', (tester) async {
    useSize(tester, const Size(375, 812));
    await tester.pumpWidget(
      app(
        MyDevicesPage(
          devices: [
            MyDeviceOverview(
              id: '1',
              name: '蓝牙相框',
              connected: false,
              battery: '',
            ),
            MyDeviceOverview(
              id: '2',
              name: 'WiFi',
              connected: false,
              battery: '',
              wifi: true,
              wifiStatus: const WifiDeviceStatus(WifiOnlineStatus.online),
            ),
          ],
        ),
      ),
    );
    final cards = find.byType(NuiCard);
    final card = tester.getRect(cards.first);
    expect(tester.getRect(cards.at(1)).height, closeTo(card.height, 0.1));
    const upper = 102.0;
    final name = tester.getRect(find.text('蓝牙相框'));
    final status = tester.getRect(
      find.text(const AppL10n(AppLanguage.zh).devDisconnected),
    );
    final image = tester.getRect(
      find.descendant(of: cards.first, matching: find.byType(Image)).first,
    );
    expect(image.center.dy - card.top, closeTo(upper / 2, 1));
    expect((name.top + status.bottom) / 2, closeTo(image.center.dy, 1.5));
  });

  testWidgets('底栏到屏幕底边：全面屏固定 20，三键导航和矮屏在安全区上留 8', (tester) async {
    Future<double> inset(Size size, double safeBottom) async {
      late double value;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: size,
            padding: EdgeInsets.only(bottom: safeBottom),
          ),
          child: Builder(
            builder: (context) {
              value = NuiTabBar.bottomInset(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return value;
    }

    expect(await inset(const Size(375, 812), 34), 20);
    expect(await inset(const Size(375, 833), 0), 20);
    expect(await inset(const Size(375, 833), 48), 56);
    expect(await inset(const Size(375, 667), 0), 8);
  });

  testWidgets('底栏：点未选中的一项才回调', (tester) async {
    final selected = <NuiTab>[];
    await tester.pumpWidget(
      app(
        Scaffold(
          body: NuiTabBar(
            active: NuiTab.home,
            homeLabel: '首页',
            mineLabel: '我的',
            onSelect: selected.add,
          ),
        ),
      ),
    );
    await tester.tap(find.text('首页'), warnIfMissed: false);
    expect(selected, isEmpty);
    await tester.tap(find.text('我的'));
    expect(selected, [NuiTab.mine]);
  });

  for (final language in [AppLanguage.zh, AppLanguage.en, AppLanguage.ja]) {
    testWidgets('我的设备：320 宽、长名称不溢出（$language）', (tester) async {
      useSize(tester, const Size(320, 900));
      var opened = 0;
      var cast = 0;
      await tester.pumpWidget(
        app(
          language: language,
          MyDevicesPage(
            devices: [
              MyDeviceOverview(
                id: '1',
                name: '客厅里名字特别特别长的一台电子纸相框',
                connected: true,
                battery: '87%',
                sizeModel: '5.89寸',
                serialNumber: '37:0B:00:D0:44:5A',
              ),
              MyDeviceOverview(
                id: '2',
                name: 'WiFi',
                connected: false,
                battery: '',
                wifi: true,
                wifiStatus: const WifiDeviceStatus(
                  WifiOnlineStatus.online,
                  signalBars: 3,
                  battery: 64,
                ),
              ),
            ],
            onOpenDetail: (_) => opened++,
            onCast: (_) => cast++,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(AppL10n(language).devCast).first);
      expect(cast, 1);
      expect(opened, 0, reason: '点投屏不能进详情');
    });
  }
}
