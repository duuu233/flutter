import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:BoltStar/src/features/wifi/wifi_l10n.dart';
import 'package:BoltStar/src/shared/l10n/app_l10n.dart';
import 'package:BoltStar/src/state.dart' show AppLanguage;

/// 2026-12-11 产品反馈一批界面调整（同小程序同日改动，见 docs/history/2026-12/2026-12-11-ui-batch-device-detail.md）。
/// 「我的设备」一个列表 / 首页设备卡进详情见 `my_devices_single_list_test.dart`，
/// WiFi 投屏页版式见 `wifi_projection_progress_test.dart`；这里钉其余几项。
///
/// ⚠️ 只做源码静态核对与文案断言（读源码、剥注释），版式效果需真机看。
void main() {
  String code(String path) => File(path).readAsStringSync().replaceAll(RegExp(r'//[^\n]*'), '');
  const zh = AppL10n(AppLanguage.zh);
  const en = AppL10n(AppLanguage.en);

  test('密码 6-20 位：注册 / 忘记密码 / 修改密码三处同一规则', () {
    for (final path in [
      'lib/src/features/account/presentation/register_page.dart',
      'lib/src/features/account/presentation/forgot_password.dart',
      'lib/src/features/account/presentation/modify_password.dart',
    ]) {
      final source = code(path);
      expect(source.contains(r"r'^(?=.*[A-Za-z])(?=.*[0-9])[A-Za-z0-9]{6,20}$'"), isTrue, reason: path);
      expect(source.contains('{6,12}'), isFalse, reason: path);
    }
    final rule = RegExp(r'^(?=.*[A-Za-z])(?=.*[0-9])[A-Za-z0-9]{6,20}$');
    expect(rule.hasMatch('abc123'), isTrue, reason: '6 位');
    expect(rule.hasMatch('abcdefghij1234567890'), isTrue, reason: '20 位');
    expect(rule.hasMatch('abcdefghij12345678901'), isFalse, reason: '21 位');
    expect(rule.hasMatch('abc12'), isFalse, reason: '5 位');
    expect(zh.accPasswordRuleHint, '请设置6-20位数字加英文密码');
    expect(zh.accPasswordRuleError, contains('6-20'));
  });

  test('登录页：协议勾选在密码框正下方，英文统一 Log in', () {
    final page = code('lib/src/features/account/presentation/auth_page.dart');
    final column = page.substring(page.indexOf('Widget _buildColumn('));
    final password = column.indexOf('controller: passwordController,');
    final agreement = column.indexOf('AuthAgreementRow(');
    final forgot = column.indexOf('accForgotPasswordLink');
    final login = column.indexOf('accLoginButton');
    expect(password < agreement && agreement < forgot && forgot < login, isTrue,
        reason: '密码框 → 协议勾选 → 忘记密码 → 登录按钮');
    expect('AuthAgreementRow('.allMatches(column).length, 1, reason: '底部不再有第二份协议行');
    expect(column.indexOf('_WeChatLoginButton(') > agreement, isTrue);
    // 英文里不再出现 Sign in（含 signing in / signed in / sign-in），Sign up 不动
    final signIn = RegExp(r'\b[Ss]ign(?:ing|ed)?[ -]in\b');
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        final source = code(entity.path);
        expect(signIn.hasMatch(source), isFalse, reason: '${entity.path} 还有 Sign in');
      }
    }
    expect(en.accWechatLogin, 'Log in with WeChat');
    expect(en.accLoginButton, 'Log In');
  });

  test('设备详情（蓝牙版）：连接状态行、两颗独立按钮、三张带标题的卡、正常大小的删除按钮', () {
    final page = code('lib/src/features/devices/presentation/device_details_page.dart');
    final body = page.substring(page.indexOf('class DeviceDetailsBody'), page.indexOf('class _ActionPill'));
    final status = body.indexOf('l10n.devConnectionStatus');
    final actions = body.indexOf('_ActionPill(');
    final display = body.indexOf('title: l10n.devSectionDisplayPlayback');
    final info = body.indexOf('title: l10n.devSectionInfo');
    final manage = body.indexOf('title: l10n.devSectionManage');
    final delete = body.indexOf('_DeleteDeviceButton(');
    expect([status, actions, display, info, manage, delete].every((i) => i > 0), isTrue);
    expect(status < actions && actions < display && display < info && info < manage && manage < delete, isTrue,
        reason: '设备卡（含连接状态）→ 投屏 / 断开 → 显示与播放设置 → 设备信息 → 设备管理 → 删除设备');
    expect('_ActionPill('.allMatches(body).length, 2, reason: '投屏、连接 / 断开各自一颗');
    final displayCard = body.substring(display, info);
    expect(displayCard.contains('l10n.devCarouselSetting'), isTrue, reason: '轮播设置单独一张卡');
    final infoCard = body.substring(info, manage);
    for (final key in ['l10n.devDeviceId', 'l10n.devScreenSize', 'l10n.devMaxPhotoCount']) {
      expect(infoCard.contains(key), isTrue, reason: key);
    }
    final manageCard = body.substring(manage, delete);
    for (final key in ['l10n.devOtaUpgrade', 'l10n.devClearAll', 'l10n.devUnbindDevice']) {
      expect(manageCard.contains(key), isTrue, reason: key);
    }
    expect(zh.devSectionDisplayPlayback, '显示与播放设置');
    expect(zh.devSectionInfo, '设备信息');
    expect(zh.devSectionManage, '设备管理');
    expect(zh.devConnectionStatus, '设备连接状态');
    expect(zh.devMaxPhotoCount, '照片存储');
    final button = page.substring(page.indexOf('class _DeleteDeviceButton'));
    expect(button.contains('color: danger.withValues(alpha: 0.08)'), isTrue, reason: '淡红底');
    expect(button.contains('height: 44'), isTrue, reason: '正常大小，与上面的按钮同高');
  });

  test('一键清空 / 解除绑定右侧说明去掉（蓝牙版、WiFi 版都改）', () {
    final app = File('lib/src/shared/l10n/app_l10n.dart').readAsStringSync();
    expect(app.contains('String get devClearAllValue'), isFalse);
    expect(app.contains('String get devUnbindDeviceValue'), isFalse);
    final wifi = code('lib/src/features/wifi/presentation/wifi_device_detail_page.dart');
    final actions = wifi.substring(wifi.indexOf('Widget _buildActions('));
    expect("value: '',".allMatches(actions).length >= 2, isTrue);
  });

  test('「固件升级」改名「版本升级」', () {
    expect(zh.devOtaUpgrade, '版本升级');
    expect(zh.otaFirmwareUpgrade, '版本升级');
    expect(zh.wifiOtaTitle, '版本升级');
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        expect(code(entity.path).contains('固件升级'), isFalse, reason: '${entity.path} 还有「固件升级」');
      }
    }
  });

  test('协议页首日期各占一行（不再左右排在一个 Row 里溢出）', () {
    final view = code('lib/src/features/settings/presentation/legal_document_view.dart');
    final header = view.substring(view.indexOf('setUpdatedDate') - 200, view.indexOf('setEffectiveDate') + 100);
    expect(header.contains('MainAxisAlignment.spaceBetween'), isFalse);
    expect(header.contains('Row('), isFalse);
  });

  // 2026-12-14 产品追加两点，本条按新口径改写（12-11 原判据「结果页有官方图库」保留）：
  // ① 官方图库那一行的右侧箭头改用与「拍照」同一张，不再借首页官方图库徽标 home-icon15；
  // ② 我的设备、蓝牙 / WiFi 设备详情的「投屏」弹层也加官方图库（原来断言「设备列表不加」，作废），
  //    弹层不再分带不带官方图库两种，`withGallery` 与旧的 `chooseSource` 删掉。
  test('「选择投屏方式」弹层都有官方图库，箭头与拍照同一张', () {
    final picker = code('lib/src/features/cast/cast_photo_picker.dart');
    expect(picker.contains('enum CastSheetChoice { camera, album, gallery }'), isTrue);
    expect(picker.contains('withGallery'), isFalse);
    expect(picker.contains('static Future<ImageSourceType?> chooseSource('), isFalse);
    expect(picker.contains("'assets/images/home-icon05.png'"), isTrue);
    expect(picker.contains("'assets/images/home-icon15.png'"), isFalse);
    final galleryRow = picker.substring(picker.indexOf('title: l10n.cresMethodGallery'));
    final galleryArrow = galleryRow.substring(0, galleryRow.indexOf('CastSheetChoice.gallery'));
    expect(galleryArrow.contains("arrowAsset: 'assets/images/home-camera-card-right-icon.png'"), isTrue);
    // 两张结果页是流程终点，选官方图库后替换当前页
    for (final path in [
      'lib/src/features/cast/presentation/casting_progress_page.dart',
      'lib/src/features/wifi/presentation/wifi_cast_result_page.dart',
    ]) {
      final page = code(path);
      expect(page.contains('CastPhotoPicker.chooseSourceOrGallery(context)'), isTrue, reason: path);
      expect(page.contains('AppRoutes.officialGallery'), isTrue, reason: path);
    }
    // 我的设备（蓝牙版）/ 蓝牙详情 / WiFi 版入口（我的设备卡片与 WiFi 详情共用）：选官方图库后 push 图库，返回仍回本页
    for (final path in [
      'lib/src/features/devices/presentation/devices_page.dart',
      'lib/src/features/devices/presentation/device_details_page.dart',
      'lib/src/features/wifi/wifi_cast_entry.dart',
    ]) {
      final page = code(path);
      expect(page.contains('CastPhotoPicker.chooseSourceOrGallery(context)'), isTrue, reason: path);
      expect(page.contains('openOfficialGallery(context)'), isTrue, reason: path);
    }
    expect(zh.cresMethodGallery, '官方图库');
  });

  test('星宝形象与默认头像换成产品给的图', () {
    expect(File('assets/images/ai-logo.png').existsSync(), isTrue);
    expect(File('assets/images/default-avatar.png').existsSync(), isTrue);
    expect(File('assets/images/ai-welcome-star.png').existsSync(), isFalse);
    expect(File('assets/images/mine-header.jpg').existsSync(), isFalse);
    expect(code('lib/src/features/ai/presentation/ai_chat_page.dart').contains("AiIcon('assets/images/ai-logo.png', size: 105)"), isTrue);
  });
}
