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
