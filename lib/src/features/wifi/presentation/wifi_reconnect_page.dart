import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../routes/app_routes.dart';
import '../../../shared/l10n/app_l10n.dart';
import '../../../shared/widgets/figma_common.dart';
import '../../../shared/widgets/home_figma_common.dart';
import '../wifi_l10n.dart';

/// WiFi 版设备重新联网 · 连接准备（2026-12-04，同小程序 `subpackages/device/wifi-reconnect`）。
///
/// 入口：WiFi 版设备离线时各处操作弹「设备已离线」框（`wifi_state_dialog.dart`），点「重新联网」进本页。
/// 本页只做引导：设备示意图标出 LED 指示灯 / BUTTON 按钮 / RESET 重置三处，教用户让设备进入联网模式——
/// 产品规格书：BUTTON 2 秒内双击重新进入配网模式，设备屏幕刷新为配网页面；配网模式下蓝灯亮 3 秒灭 3 秒（缓慢闪烁）；
/// 长按 BUTTON 3 秒开关机；RESET 为恢复出厂设置，重新联网用不到。
/// 「下一步」进搜索设备页，之后与新设备配网同一套流程（选设备 → 选 WiFi → 填密码 → 配网）；
/// 已绑定的设备在配网第 3 步复用当前用户自己的绑定记录（`PhotoFrameState.bindWifiDevice`），不会重复绑定。
class WifiReconnectPage extends StatefulWidget {
  const WifiReconnectPage({super.key});

  @override
  State<WifiReconnectPage> createState() => _WifiReconnectPageState();
}

class _WifiReconnectPageState extends State<WifiReconnectPage> {
  /// 「设备没有进入联网模式？」默认展开。
  bool _helpOpen = true;

  /// 搜索设备页还开着时不再重复进（挡住转场期间的连点）。
  bool _searching = false;

  Future<void> _goSearch() async {
    if (_searching) {
      return;
    }
    _searching = true;
    try {
      await Navigator.of(context).pushNamed<void>(AppRoutes.figmaBindDeviceSearching);
    } finally {
      _searching = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final parts = l10n.wifiReconnectStep2Parts;
    return FigmaScreen(
      title: l10n.wifiReconnectTitle,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Text(
            l10n.wifiReconnectHeading,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF2A2D32), fontSize: 20, fontWeight: FontWeight.w700, height: 1.3),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.wifiReconnectSubheading,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF8B9098), fontSize: 13),
          ),
          const SizedBox(height: 20),
          const _ReconnectFigure(),
          const SizedBox(height: 22),
          _ReconnectStep(
            number: 1,
            title: l10n.wifiReconnectStep1Title,
            description: Text(l10n.wifiReconnectStep1Desc, style: _ReconnectStep.descStyle),
          ),
          const SizedBox(height: 16),
          _ReconnectStep(
            number: 2,
            title: l10n.wifiReconnectStep2Title,
            description: Text.rich(
              TextSpan(
                style: _ReconnectStep.descStyle,
                children: [
                  TextSpan(text: parts[0]),
                  TextSpan(text: parts[1], style: const TextStyle(color: Color(0xFF3B82F6))),
                  TextSpan(text: parts[2]),
                  TextSpan(text: parts[3], style: const TextStyle(color: Color(0xFFFF621F))),
                  TextSpan(text: parts[4]),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          FigmaGlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _helpOpen = !_helpOpen),
                  child: SizedBox(
                    height: 48,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.wifiReconnectHelpTitle,
                            style: const TextStyle(color: Color(0xFF2A2D32), fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                        ),
                        Icon(
                          _helpOpen ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: const Color(0xFF8B9098),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_helpOpen)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final item in l10n.wifiReconnectHelpItems)
                          Text(item, style: const TextStyle(color: Color(0xFF6F7782), fontSize: 13, height: 1.9)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
      bottom: FigmaHomePrimaryButton(
        label: l10n.wifiReconnectNext,
        fontWeight: FontWeight.w700,
        onPressed: _goSearch,
      ),
    );
  }
}

/// 一步说明：橙色渐变序号圆（同配网状态页「通过」圆圈）+ 标题 + 说明。
class _ReconnectStep extends StatelessWidget {
  const _ReconnectStep({required this.number, required this.title, required this.description});

  final int number;
  final String title;
  final Widget description;

  static const TextStyle descStyle = TextStyle(color: Color(0xFF6F7782), fontSize: 12, height: 1.5);

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFF8338), Color(0xFFFF621F)],
            ),
            boxShadow: [BoxShadow(color: Color(0x33FF621F), blurRadius: 8, offset: Offset(0, 4))],
          ),
          child: Text(
            '$number',
            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700, height: 1),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: Color(0xFF2A2D32), fontSize: 15, fontWeight: FontWeight.w700, height: 1.3),
                ),
                const SizedBox(height: 4),
                description,
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 设备示意图：相框背面下半部分（上半截出画，卡片圆角把它裁齐），按键与指示灯在底边斜面上；
/// 只画大致结构，只标 LED / BUTTON / RESET 三处。坐标与小程序 `assets/images/wifi-reconnect-device.svg`
/// 相同（600×300 设计稿，按宽度等比缩放）；标注是文字组件，按设计稿坐标定位，不画进图里。
class _ReconnectFigure extends StatelessWidget {
  const _ReconnectFigure();

  static const double designWidth = 600;
  static const double designHeight = 300;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return FigmaGlassCard(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = width * designHeight / designWidth;
            final scale = width / designWidth;
            Widget at(double x, double y, Widget child) => Positioned(
              left: x * scale,
              top: y * scale,
              child: FractionalTranslation(translation: const Offset(-0.5, -0.5), child: child),
            );
            return SizedBox(
              width: width,
              height: height,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  const Positioned.fill(child: CustomPaint(painter: _ReconnectDevicePainter())),
                  // 序号与下方步骤对应：① 按 BUTTON，② 看 LED
                  at(134, 128, _FigureLabel(number: 2, primary: 'LED', secondary: l10n.wifiReconnectLabelLed)),
                  at(312, 78, _FigureLabel(number: 1, primary: 'BUTTON', secondary: l10n.wifiReconnectLabelButton)),
                  at(474, 128, _FigureLabel(primary: 'RESET', secondary: l10n.wifiReconnectLabelReset)),
                  at(
                    312,
                    264,
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0x1AFF621F),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l10n.wifiReconnectPressTwice,
                        style: const TextStyle(color: Color(0xFFFF621F), fontSize: 10, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    bottom: 9,
                    child: Text(
                      l10n.wifiReconnectFigureCaption,
                      style: const TextStyle(color: Color(0xFF8B9098), fontSize: 11),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 示意图上的标注：白底小卡片，可带橙色序号；英文键名在上、本地化说明在下（二者相同时只显示键名）。
class _FigureLabel extends StatelessWidget {
  const _FigureLabel({this.number, required this.primary, required this.secondary});

  final int? number;
  final String primary;
  final String secondary;

  @override
  Widget build(BuildContext context) {
    final showSecondary = secondary.trim().isNotEmpty && secondary.trim().toUpperCase() != primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: const Color(0xFFECEFF3), width: 0.5),
        boxShadow: const [BoxShadow(color: Color(0x297991B2), blurRadius: 8, offset: Offset(0, 3))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (number != null) ...[
            Container(
              width: 15,
              height: 15,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFFF8338), Color(0xFFFF621F)],
                ),
              ),
              child: Text(
                '$number',
                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700, height: 1),
              ),
            ),
            const SizedBox(width: 4),
          ],
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                primary,
                style: const TextStyle(color: Color(0xFF2A2D32), fontSize: 11, fontWeight: FontWeight.w700, height: 1.2),
              ),
              if (showSecondary)
                Text(secondary, style: const TextStyle(color: Color(0xFF8B9098), fontSize: 10, height: 1.2)),
            ],
          ),
        ],
      ),
    );
  }
}

/// 示意图本体（600×300 设计稿坐标，按宽度等比缩放；与小程序 SVG 同一套图形）。
class _ReconnectDevicePainter extends CustomPainter {
  const _ReconnectDevicePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / _ReconnectFigure.designWidth);
    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()..style = PaintingStyle.stroke;

    // 外框与背壳（上半截出画）
    canvas.drawRRect(RRect.fromLTRBR(56, -80, 544, 240, const Radius.circular(18)), fill..color = const Color(0xFF34383E));
    canvas.drawRRect(RRect.fromLTRBR(64, -80, 536, 232, const Radius.circular(12)), fill..color = Colors.white);

    // 背面圆形挂孔区、螺丝
    canvas.drawCircle(const Offset(300, 16), 50, fill..color = const Color(0xFFF6F7F9));
    canvas.drawCircle(
      const Offset(300, 16),
      50,
      stroke
        ..color = const Color(0xFFE4E7EC)
        ..strokeWidth = 3,
    );
    fill.color = const Color(0xFFC3C8D0);
    canvas.drawCircle(const Offset(112, 60), 6, fill);
    canvas.drawCircle(const Offset(488, 60), 6, fill);

    // 底边斜面
    final bevel = Path()
      ..moveTo(140, 164)
      ..lineTo(460, 164)
      ..lineTo(528, 232)
      ..lineTo(72, 232)
      ..close();
    canvas.drawPath(bevel, fill..color = const Color(0xFFF1F3F6));
    stroke
      ..color = const Color(0xFFD5DAE1)
      ..strokeWidth = 2;
    canvas.drawLine(const Offset(140, 164), const Offset(460, 164), stroke);
    canvas.drawLine(const Offset(140, 164), const Offset(72, 232), stroke);
    canvas.drawLine(const Offset(460, 164), const Offset(528, 232), stroke);

    // 标注引线（虚线）
    _dashed(canvas, const [Offset(236, 174), Offset(236, 128), Offset(192, 128)], const Color(0xFFB8BEC7));
    _dashed(canvas, const [Offset(312, 170), Offset(312, 104)], const Color(0xFFFF8A4C));
    _dashed(canvas, const [Offset(380, 190), Offset(380, 128), Offset(428, 128)], const Color(0xFFB8BEC7));

    // LED 指示灯：蓝色光晕
    canvas.drawCircle(const Offset(236, 200), 26, fill..color = const Color(0x1A3B82F6));
    canvas.drawCircle(const Offset(236, 200), 16, fill..color = const Color(0x2E3B82F6));
    canvas.drawRRect(RRect.fromLTRBR(229, 196, 243, 204, const Radius.circular(3)), fill..color = const Color(0xFF3B82F6));

    // BUTTON 按钮：橙色描边 + 点按波纹
    stroke.strokeWidth = 2;
    canvas.drawRRect(RRect.fromLTRBR(268, 172, 356, 228, const Radius.circular(28)), stroke..color = const Color(0x29FF621F));
    canvas.drawRRect(RRect.fromLTRBR(278, 182, 346, 218, const Radius.circular(18)), stroke..color = const Color(0x5CFF621F));
    final button = RRect.fromLTRBR(288, 192, 336, 208, const Radius.circular(8));
    canvas.drawRRect(button, fill..color = Colors.white);
    canvas.drawRRect(
      button,
      stroke
        ..color = const Color(0xFFFF621F)
        ..strokeWidth = 3,
    );

    // RESET 重置孔
    canvas.drawCircle(const Offset(380, 200), 8, fill..color = Colors.white);
    canvas.drawCircle(
      const Offset(380, 200),
      8,
      stroke
        ..color = const Color(0xFFC3C8D0)
        ..strokeWidth = 2,
    );
    canvas.drawCircle(const Offset(380, 200), 3.5, fill..color = const Color(0xFF6F7782));
  }

  /// 折线画成虚线（实 5、空 5，同 SVG stroke-dasharray="5 5"）。
  static void _dashed(Canvas canvas, List<Offset> points, Color color) {
    const dash = 5.0;
    const gap = 5.0;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    for (var i = 0; i < points.length - 1; i++) {
      final from = points[i];
      final delta = points[i + 1] - from;
      final length = delta.distance;
      if (length == 0) {
        continue;
      }
      final direction = delta / length;
      for (var t = 0.0; t < length; t += dash + gap) {
        canvas.drawLine(from + direction * t, from + direction * math.min(t + dash, length), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ReconnectDevicePainter oldDelegate) => false;
}
