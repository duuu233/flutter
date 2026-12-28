import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// 新版 UI 共用皮肤（同小程序 `styles/new-ui.wxss`、`components/page-nav`、`components/custom-tabbar`）：
/// 页面背景、卡片、分区标题、细箭头、返回键、底栏都在这里，页面不要各画一份。
/// 小程序 rpx ÷ 2 = 这里的逻辑像素。

/// 按设计稿宽度（375）等比缩放整个 App：页面里的尺寸直接写设计稿数值，更宽或更窄的手机一起放大缩小，
/// 各部分比例与设计稿一致（作用同小程序的 rpx）。
///
/// 只在 `MaterialApp.builder` 里包一次（在 Navigator 之上），页面、弹窗、底部弹层、吐司都生效；页面不要再包。
/// 平板、折叠屏展开时最多放大到 [maxScale]，多出的宽度照常由页面自适应；横屏、分屏等矮窗口不放大。
class NuiDesignScale extends StatelessWidget {
  const NuiDesignScale({super.key, required this.child});

  static const double designWidth = 375;
  static const double minScale = 0.85;
  static const double maxScale = 1.2;

  /// 窗口矮于它时不放大，否则一屏能看到的内容太少。
  static const double _minHeightToEnlarge = 600;

  final Widget child;

  /// 当前缩放比例。只有要与系统原生界面逐点对齐时才用（如闪屏 LOGO），普通尺寸不要自己乘除。
  static double of(BuildContext context) =>
      MediaQuery.devicePixelRatioOf(context) /
      View.of(context).devicePixelRatio;

  static double scaleFor(Size size) {
    if (size.isEmpty) {
      return 1;
    }
    final scale = (size.width / designWidth).clamp(minScale, maxScale);
    return scale > 1 && size.height < _minHeightToEnlarge ? 1 : scale;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final scale = scaleFor(size);
        // 页面拿到的是缩放前的坐标系，屏幕尺寸、安全区、键盘高度要一起换算；像素密度反向换算，图片按实际显示大小解码
        return FittedBox(
          fit: BoxFit.fill,
          child: SizedBox(
            width: size.width / scale,
            height: size.height / scale,
            child: MediaQuery(
              data: media.copyWith(
                size: media.size / scale,
                devicePixelRatio: media.devicePixelRatio * scale,
                padding: media.padding / scale,
                viewPadding: media.viewPadding / scale,
                viewInsets: media.viewInsets / scale,
                systemGestureInsets: media.systemGestureInsets / scale,
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// 页面底色（飘带之下）。
const Color kNuiPageColor = Color(0xFFFBFDFF);

/// 卡片底色。
const Color kNuiCardColor = Color(0xFFFAFDFF);

/// 卡片、底栏、返回键共用的投影（小程序 `0 2rpx 12rpx rgba(34,34,34,.26)`）。
const List<BoxShadow> kNuiShadow = [
  BoxShadow(color: Color(0x42222222), blurRadius: 6, offset: Offset(0, 1)),
];

/// 图片按比例完整显示时，留白露出的底色。「我的上传」照片格、WiFi 轮播「选择照片」、官方图库详情图片区同一个色。
const Color kNuiPhotoBackdrop = Color(0xFFF8F5EF);

/// 全站页面背景：浅底加上下两组很淡的飘带，飘带宽度跟屏宽走、分别贴顶和贴底。
///
/// 飘带数据由 `tools/page-bg/gen_page_bg.py --dart` 从 SVG 转出；原生启动图也用同一脚本生成，改飘带要一起更新。
class NuiPageBackground extends StatelessWidget {
  const NuiPageBackground({super.key});

  @override
  Widget build(BuildContext context) {
    // 背景不随内容变化，单独成层，内容滚动时不重画
    return const RepaintBoundary(
      child: CustomPaint(
        painter: _PageBackgroundPainter(),
        child: SizedBox.expand(),
      ),
    );
  }
}

class _PageBackgroundPainter extends CustomPainter {
  const _PageBackgroundPainter();

  static const double _designWidth = 375;

  /// `ribbon-bottom.svg` 视图盒的下沿（670 + 148）。
  static const double _bottomEdge = 818;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = kNuiPageColor);
    if (size.isEmpty) {
      return;
    }
    final scale = size.width / _designWidth;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    for (final ribbon in _kRibbons) {
      canvas.save();
      if (ribbon.bottom) {
        canvas.translate(0, size.height / scale - _bottomEdge);
      }
      canvas.drawPath(ribbon.toPath(), ribbon.toPaint());
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 一条飘带：[path] 首项是起点，之后 2 个数为直线、6 个数为三次贝塞尔；[from] → [to] 是渐变方向。
class _Ribbon {
  const _Ribbon({
    required this.bottom,
    required this.from,
    required this.to,
    required this.colors,
    required this.stops,
    required this.path,
  });

  final bool bottom;
  final Offset from;
  final Offset to;
  final List<Color> colors;
  final List<double> stops;
  final List<List<double>> path;

  Path toPath() {
    final result = Path()..fillType = PathFillType.evenOdd;
    result.moveTo(path.first[0], path.first[1]);
    for (final p in path.skip(1)) {
      if (p.length == 2) {
        result.lineTo(p[0], p[1]);
      } else {
        result.cubicTo(p[0], p[1], p[2], p[3], p[4], p[5]);
      }
    }
    return result..close();
  }

  Paint toPaint() => Paint()
    ..shader = ui.Gradient.linear(from, to, colors, stops);
}

const List<_Ribbon> _kRibbons = [
  _Ribbon(
    bottom: false,
    from: Offset(0, 0),
    to: Offset(0, 1),
    colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF)],
    stops: [0, 1],
    path: [
      [209.261, 106.877],
      [269.49, 53.821, 279.162, 20.66, 352.579, 1.206],
      [347.743, 1.206],
      [279.162, 21.987, 268.171, 54.263, 209.261, 108.645],
      [209.261, 106.877],
    ],
  ),
  _Ribbon(
    bottom: false,
    from: Offset(187.5, 311.5),
    to: Offset(187.5, 104.5),
    colors: [Color(0x00DAC1FF), Color(0x1CF7EDFF)],
    stops: [0, 1],
    path: [
      [0, 165.74],
      [88.804, 181.657, 152.989, 111.357, 247.069, 134.791],
      [313.453, 151.592, 314.332, 109.147, 375, 104.283],
      [375, 311.531],
      [0, 311.531],
      [0, 165.74],
    ],
  ),
  _Ribbon(
    bottom: false,
    from: Offset(191.5, 194.5),
    to: Offset(183.5, 104.5),
    colors: [Color(0x0FFFE7F0), Color(0x0FFFC799), Color(0x0FFFF8EE)],
    stops: [0, 0.5, 1],
    path: [
      [0, 146.728],
      [60.229, 134.349, 120.018, 178.562, 206.624, 174.141],
      [293.23, 171.93, 313.453, 108.263, 375, 104.283],
      [375, 135.233],
      [312.573, 141.423, 288.833, 191.384, 213.218, 193.595],
      [109.906, 200.227, 70.78, 154.687, 0, 183.868],
      [0, 146.728],
    ],
  ),
  _Ribbon(
    bottom: false,
    from: Offset(0, 0),
    to: Offset(0, 1),
    colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF)],
    stops: [0, 1],
    path: [
      [0, 146.728],
      [60.229, 134.349, 120.018, 178.562, 206.624, 174.141],
      [293.23, 171.93, 313.453, 108.263, 375, 104.283],
      [375, 105.61],
      [313.013, 110.916, 293.669, 174.141, 206.624, 175.467],
      [120.018, 179.889, 60.229, 135.675, 0, 148.055],
      [0, 146.728],
    ],
  ),
  _Ribbon(
    bottom: true,
    from: Offset(215.5, 738.5),
    to: Offset(215.5, 681.5),
    colors: [Color(0x14FFE7F1), Color(0x14FFC69F), Color(0x14FFFFFF)],
    stops: [0, 0.5, 1],
    path: [
      [56.712, 732.057],
      [142.439, 730.731, 178.488, 683.422, 288.833, 707.74],
      [322.685, 715.698, 344.226, 686.517, 375, 681.211],
      [375, 711.277],
      [309.936, 753.721, 253.664, 705.971, 186.841, 726.309],
      [121.776, 746.205, 87.925, 738.247, 56.712, 732.057],
    ],
  ),
  _Ribbon(
    bottom: true,
    from: Offset(298.5, 740.5),
    to: Offset(298.5, 670.5),
    colors: [Color(0x21CBA0FF), Color(0x21FFE5F0)],
    stops: [0, 1],
    path: [
      [221.131, 740.457],
      [297.626, 714.814, 300.264, 677.232, 375, 670.6],
      [375, 683.422],
      [317.849, 695.802, 294.988, 722.33, 221.131, 740.457],
    ],
  ),
  _Ribbon(
    bottom: true,
    from: Offset(67.5, 817.5),
    to: Offset(67.5, 789.5),
    colors: [Color(0x29FFC295), Color(0x29FFE5EF)],
    stops: [0, 1],
    path: [
      [0, 789.977],
      [51.876, 785.997, 61.108, 824.021, 134.086, 816.505],
      [0, 816.505],
      [0, 789.977],
    ],
  ),
  _Ribbon(
    bottom: true,
    from: Offset(110.5, 816.5),
    to: Offset(110.5, 800.5),
    colors: [Color(0x29D5A7FC), Color(0x29F0D9FF)],
    stops: [0, 1],
    path: [
      [58.031, 806.778],
      [98.476, 792.187, 119.578, 804.567, 162.221, 816.505],
      [85.727, 816.505],
      [58.031, 806.778],
    ],
  ),
];

/// 新版白卡（小程序 `.nui-card`）。大卡圆角 20（默认），小卡用 [NuiCard.smallRadius]。
class NuiCard extends StatelessWidget {
  const NuiCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = 20,
    this.height,
  });

  static const double smallRadius = 10;

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: kNuiCardColor,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: kNuiShadow,
      ),
      child: child,
    );
  }
}

/// 分区标题（小程序 `.nui-section-title`）：左侧橙色短条 + 粗体字。
class NuiSectionTitle extends StatelessWidget {
  const NuiSectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 14,
          decoration: BoxDecoration(
            color: const Color(0xFFEB5F1B),
            borderRadius: BorderRadius.circular(1.5),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF1A1A1A),
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ),
      ],
    );
  }
}

/// 卡片里的横向分隔线（小程序 `.nui-divider`）。
class NuiDivider extends StatelessWidget {
  const NuiDivider({super.key});

  @override
  Widget build(BuildContext context) =>
      const SizedBox(height: 0.5, child: ColoredBox(color: Color(0x809A9A9A)));
}

/// 朝右的细箭头（小程序 `.nui-chevron`：方块的上、右两条边转 45°）。[size] 是方块边长。
class NuiChevron extends StatelessWidget {
  const NuiChevron({
    super.key,
    this.size = 6,
    this.strokeWidth = 1,
    this.color = const Color(0xFF838486),
  });

  final double size;
  final double strokeWidth;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size * 0.71 + strokeWidth, size * 1.42 + strokeWidth),
      painter: _ChevronPainter(color, strokeWidth),
    );
  }
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter(this.color, this.strokeWidth);

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = strokeWidth / 2;
    canvas.drawPath(
      Path()
        ..moveTo(inset, inset)
        ..lineTo(size.width - inset, size.height / 2)
        ..lineTo(inset, size.height - inset),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ChevronPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

/// 返回键的圆钮（小程序 `.nav-back-circle` + `nav-back-arrow.svg`）：浅灰圆底、投影、中间细箭头。
/// 只管外观，点击区与语义在 `FigmaBackButton`。
class NuiBackCircle extends StatelessWidget {
  const NuiBackCircle({super.key});

  static const double size = 29;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Color(0xFFF7F7F5),
        shape: BoxShape.circle,
        boxShadow: kNuiShadow,
      ),
      child: const CustomPaint(
        size: Size.square(14),
        painter: _BackArrowPainter(),
      ),
    );
  }
}

class _BackArrowPainter extends CustomPainter {
  const _BackArrowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // 坐标照抄 nav-back-arrow.svg（14×14 视图盒）
    canvas.scale(size.width / 14);
    canvas.drawPath(
      Path()
        ..moveTo(6.2, 1.6)
        ..lineTo(1.2, 7)
        ..lineTo(6.2, 12.4)
        ..moveTo(1.2, 7)
        ..lineTo(12.8, 7),
      Paint()
        ..color = const Color(0xFF5D5C5D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 底栏的两个 Tab。
enum NuiTab { home, mine }

/// 首页与「我的」共用的底栏（小程序 `custom-tabbar`）：白色胶囊、线性图标，选中项文字下垫浅橙小胶囊。
/// 设计稿里的「内容」「商城」按产品要求不做。
class NuiTabBar extends StatelessWidget {
  const NuiTabBar({
    super.key,
    required this.active,
    required this.homeLabel,
    required this.mineLabel,
    required this.onSelect,
  });

  static const double height = 55;

  /// 底栏下沿到屏幕底边的距离，放在底栏下面；页面的 [SafeArea] 要关掉 bottom，否则会多留一份。
  /// 全面屏统一 20（2026-12-28 产品要求比设计稿的 30 再低一点），手势条在底栏下方、不会被盖住；
  /// 三键导航栏较高、或屏幕较矮时，在安全区上再留 8。
  static double bottomInset(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    if (safeBottom > 36 || MediaQuery.sizeOf(context).height < 700) {
      return safeBottom + 8;
    }
    return 20;
  }

  final NuiTab active;
  final String homeLabel;
  final String mineLabel;

  /// 点了未选中的那一项。
  final ValueChanged<NuiTab> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(height / 2),
        boxShadow: kNuiShadow,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _item(NuiTab.home, homeLabel)),
          Expanded(child: _item(NuiTab.mine, mineLabel)),
        ],
      ),
    );
  }

  Widget _item(NuiTab tab, String label) {
    final selected = tab == active;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: selected ? null : () => onSelect(tab),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CustomPaint(
              size: const Size.square(19),
              painter: _TabIconPainter(
                tab,
                selected ? const Color(0xFFFF7919) : const Color(0xFF4C5267),
              ),
            ),
            const SizedBox(height: 4),
            Container(
              height: 13,
              constraints: const BoxConstraints(minWidth: 35),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: selected
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(6.5),
                      gradient: const LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [Color(0xFFFFE1CF), Color(0xFFFFEAE3)],
                      ),
                    )
                  : null,
              // 固定 13 高：系统字号调大时等比缩回来，不撑破底栏
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: selected
                        ? const Color(0xFFFF7919)
                        : const Color(0xFF3C4153),
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    height: 1.1,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 坐标照抄小程序 `tabbar-home-line.svg` / `tabbar-mine-line.svg`（20×20 视图盒）。
class _TabIconPainter extends CustomPainter {
  const _TabIconPainter(this.tab, this.color);

  final NuiTab tab;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 20);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (tab) {
      case NuiTab.home:
        canvas.drawPath(
          Path()
            ..moveTo(2.2, 8.6)
            ..lineTo(10, 1.8)
            ..lineTo(17.8, 8.6)
            ..moveTo(4, 7.2)
            ..lineTo(4, 17.2)
            ..lineTo(8.1, 17.2)
            ..lineTo(8.1, 12.2)
            ..lineTo(11.9, 12.2)
            ..lineTo(11.9, 17.2)
            ..lineTo(16, 17.2)
            ..lineTo(16, 7.2),
          paint,
        );
      case NuiTab.mine:
        canvas.drawCircle(const Offset(10, 5.6), 3.6, paint);
        canvas.drawPath(
          Path()
            ..moveTo(2.6, 18.2)
            ..cubicTo(2.6, 14.2, 5.9, 11.4, 10, 11.4)
            ..cubicTo(14.1, 11.4, 17.4, 14.2, 17.4, 18.2)
            ..close(),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(_TabIconPainter oldDelegate) =>
      oldDelegate.tab != tab || oldDelegate.color != color;
}
