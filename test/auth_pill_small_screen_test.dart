import 'package:BoltStar/src/app/app_theme.dart';
import 'package:BoltStar/src/features/account/presentation/auth_widgets.dart';
import 'package:BoltStar/src/shared/l10n/app_l10n.dart';
import 'package:BoltStar/src/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// 2026-12-10：登录 / 注册胶囊输入框兼容小屏。
///
/// 起因是注册页密码行「请设置6-12位数字加英文密码」在 360dp 一类窄屏上被截成省略号。
/// 这里锁三件事：① 图标—文字间距统一 10；② 胶囊窄于 [AuthPillTextField.compactBelowWidth]
/// 时左右内边距收到 18；③ 占位提示放不下时缩字号到一行放下，**不出省略号**（判据看真实渲染的
/// RenderParagraph，测试字体与真机字形宽度不同，所以不写死缩到几号）。
void main() {
  const iconKey = ValueKey('pill-icon');
  const pillKey = ValueKey('pill');

  Future<void> pumpPill(
    WidgetTester tester, {
    required double width,
    required String hint,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 400);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              key: pillKey,
              width: width,
              height: 56,
              child: AuthPillTextField(
                controller: controller,
                hintText: hint,
                icon: const SizedBox(key: iconKey, width: 24, height: 24),
                keyboardType: TextInputType.visiblePassword,
                textInputAction: TextInputAction.next,
                showError: false,
                obscureText: true,
                // 同注册页密码行：尾部带眼睛按钮（36 宽）。
                trailing: AuthEyeButton(
                  visible: false,
                  onPressed: () {},
                  showTooltip: 'show',
                  hideTooltip: 'hide',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  double hintFontSize(WidgetTester tester) =>
      tester
          .widget<TextField>(find.byType(TextField))
          .decoration!
          .hintStyle!
          .fontSize!;

  bool hintTruncated(WidgetTester tester, String hint) =>
      tester.renderObject<RenderParagraph>(find.text(hint)).didExceedMaxLines;

  double iconInset(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(iconKey)).dx -
      tester.getTopLeft(find.byKey(pillKey)).dx;

  testWidgets('宽胶囊：提示原样 14 号、不截断，图标内边距 24、图标—文字间距 10', (
    tester,
  ) async {
    const hint = 'Short hint';
    await pumpPill(tester, width: 600, hint: hint);

    expect(hintFontSize(tester), AuthTextStyles.inputHint.fontSize);
    expect(hintTruncated(tester, hint), isFalse);
    expect(iconInset(tester), 24);

    final iconRight = tester.getTopRight(find.byKey(iconKey)).dx;
    final inputLeft = tester.getTopLeft(find.byType(TextField)).dx;
    expect(inputLeft - iconRight, AuthPillTextField.iconGap);
    expect(AuthPillTextField.iconGap, 10);
  });

  testWidgets('窄胶囊（360dp 屏一类）走紧凑内边距 18', (tester) async {
    await pumpPill(
      tester,
      width: AuthPillTextField.compactBelowWidth - 12,
      hint: 'x',
    );
    expect(iconInset(tester), 18);
  });

  testWidgets('提示放不下时缩字号到一行放下，不出省略号', (tester) async {
    // 测试字体每个字形 1em 宽，14 个字母在 14 号下约 203 宽，放不进 300 宽胶囊的输入区。
    const hint = 'ABCDEFGHIJKLMN';
    await pumpPill(tester, width: 300, hint: hint);

    final size = hintFontSize(tester);
    expect(size, lessThan(AuthTextStyles.inputHint.fontSize!));
    expect(size, greaterThanOrEqualTo(AuthPillTextField.minHintFontSize));
    expect(hintTruncated(tester, hint), isFalse);
  });

  testWidgets('缩到下限仍放不下时停在下限（照旧省略号，不再往下缩）', (tester) async {
    final hint = 'W' * 60;
    await pumpPill(tester, width: 300, hint: hint);

    expect(hintFontSize(tester), AuthPillTextField.minHintFontSize);
  });

  test('密码规则提示：中文改为「请设置」，繁体随转换', () {
    expect(
      const AppL10n(AppLanguage.zh).accPasswordRuleHint,
      '请设置6-12位数字加英文密码',
    );
    expect(const AppL10n(AppLanguage.zhHant).accPasswordRuleHint, contains('設'));
    expect(
      const AppL10n(AppLanguage.en).accPasswordRuleHint,
      '6-12 chars, letters/numbers',
    );
  });
}
