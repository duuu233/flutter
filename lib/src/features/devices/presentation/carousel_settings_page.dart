import 'dart:async';

import 'package:flutter/material.dart';

import 'package:BoltStar/src/shared/widgets/app_widgets.dart';
import 'package:BoltStar/src/shared/widgets/figma_common.dart';
import '../../../device/frame_device_protocol.dart';
import '../../../shared/l10n/app_l10n.dart';
import '../../../shared/widgets/low_battery_tip.dart';
import '../../../state.dart';

/// 轮播设置页：开启/关闭轮播 + 选择轮播方式（顺序 / 随机）。
///
/// 对照微信小程序 `photo-album/subpackages/device/slideshow`：切换开关/方式时先确保目标设备已连接，
/// 断线则自动扫连，再走真实 BLE `setPlayback`（见 [PhotoFrameState.setDeviceCarousel]）；
/// 未开启轮播时「轮播方式」置灰不可选（对齐小程序 `is-disabled`）。
/// 下发的间隔以后端 `carouselInterval`（分钟）为准，后端没配才用真机读回值（[PhotoFrameState.carouselIntervalForWrite]）；
/// 进页静默再拉一次设备详情刷新它（同小程序 `loadDevice → getDeviceDetail`，2026-12-07）。
class CarouselSettingsPage extends StatefulWidget {
  const CarouselSettingsPage({
    super.key,
    required this.state,
    required this.deviceId,
  });

  final PhotoFrameState state;
  final String deviceId;

  @override
  State<CarouselSettingsPage> createState() => _CarouselSettingsPageState();
}

class _CarouselSettingsPageState extends State<CarouselSettingsPage> {
  late bool _enabled;
  late FramePlaybackMode _mode;
  bool _busy = false;

  // .setting-title / .mode-title → 30rpx(=15) / weight 700 / #33373d
  static const _titleStyle = TextStyle(
    color: Color(0xFF33373D),
    fontSize: 15,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );

  @override
  void initState() {
    super.initState();
    final device = widget.state.deviceById(widget.deviceId);
    // 连接才可信：未连接一律按「未开启」展示（对齐小程序 computeCarouselOn / 连接前不允许开启）。
    _enabled =
        widget.state.isDeviceActuallyConnected(device.id) &&
        device.carouselEnabled;
    _mode = device.playbackMode == FramePlaybackMode.manual
        ? FramePlaybackMode.sequence
        : device.playbackMode;
    // 后端轮播间隔只在设备详情里：详情页进页拉过，但它排在 BLE 读信息之后，点得快可能还没回来；
    // 这里静默再拉一次（失败不提示，下发时按真机读回值兜底）。
    unawaited(widget.state.fetchDeviceFirmwareInfo(widget.deviceId));
  }

  Future<void> _apply({
    required bool enabled,
    required FramePlaybackMode mode,
  }) async {
    if (_busy) {
      return;
    }
    // 闸先上再弹提醒：提醒是个 await，不先锁住的话弹窗停留期间还能再点一次开关。
    setState(() => _busy = true);
    // 主动改轮播开关/方式 = 一次设备操作：先提醒电量，再进「保存中」蒙层
    // （对齐小程序 slideshow.js `applyPlayback` 走的 ensureConnectedForAction，
    //  2026-08-27 补齐 08-21 那轮遗留的入口）。
    // ⚠️ 本页入口已由详情页判过「已连接」才放进来，断线后 setDeviceCarousel 内部还会自动扫连；
    // 那一支重连发生在提醒之后、端上此刻读不到电量 → 不弹（没有判据就不报警）。
    await showLowBatteryTipIfNeeded(context, widget.state, widget.deviceId);
    if (!mounted) {
      return;
    }
    AppLoadingDialog.show(context, AppL10n.of(context).saving);
    // hide 放 finally 且不做 mounted 门控（hide 不依赖 context）：页面在 await
    // 期间被卸载时也要收掉 root 栈上 canPop:false 的蒙层。
    final ActionFeedback feedback;
    try {
      feedback = await widget.state.setDeviceCarousel(
        widget.deviceId,
        enabled: enabled,
        mode: mode,
      );
    } finally {
      AppLoadingDialog.hide(context);
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      if (feedback.success) {
        _enabled = enabled;
        _mode = mode;
      }
      // 失败：状态不变，开关按当前 _enabled 自动还原（对齐小程序 applyPlayback 失败还原开关）。
    });
    if (!feedback.success) {
      _showSnack(feedback.message);
    } else if (enabled) {
      AppToast.show(
        context,
        AppL10n.of(context).carouselEnabledSuccess,
        duration: const Duration(seconds: 3),
      );
    }
  }

  void _showSnack(String message) {
    AppToast.warn(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final modeDisabled = !_enabled || _busy;
    return FigmaScreen(
      title: AppL10n.of(context).carouselTitle,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          FigmaGlassCard(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 开启轮播开关。
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppL10n.of(context).carouselEnable,
                        style: _titleStyle,
                      ),
                    ),
                    Switch.adaptive(
                      value: _enabled,
                      activeThumbColor: Colors.white,
                      activeTrackColor: const Color(0xFFFF6A20),
                      onChanged: _busy
                          ? null
                          : (value) => _apply(enabled: value, mode: _mode),
                    ),
                  ],
                ),
                // 提示行：圆圈「i」+ 说明。
                Padding(
                  padding: const EdgeInsets.only(top: 9, bottom: 13),
                  child: Row(
                    children: [
                      const _InfoBadge(),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          AppL10n.of(context).carouselTip,
                          style: const TextStyle(
                            color: Color(0xFF8A9099),
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: 1,
                  color: const Color(0xFF2A2B2B).withValues(alpha: 0.08),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 22, bottom: 12),
                  child: Text(
                    AppL10n.of(context).carouselMode,
                    style: _titleStyle.copyWith(
                      color: modeDisabled
                          ? const Color(0xFFB6BBC3)
                          : const Color(0xFF33373D),
                    ),
                  ),
                ),
                _CarouselOption(
                  label: AppL10n.of(context).carouselSequence,
                  selected: _mode == FramePlaybackMode.sequence,
                  disabled: modeDisabled,
                  onTap: () =>
                      _apply(enabled: true, mode: FramePlaybackMode.sequence),
                ),
                const SizedBox(height: 12),
                _CarouselOption(
                  label: AppL10n.of(context).carouselRandom,
                  selected: _mode == FramePlaybackMode.random,
                  disabled: modeDisabled,
                  onTap: () =>
                      _apply(enabled: true, mode: FramePlaybackMode.random),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 提示前的圆圈「i」图标（小程序 `.tip-icon`）。
class _InfoBadge extends StatelessWidget {
  const _InfoBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF7F8995)),
      ),
      child: const Text(
        'i',
        style: TextStyle(
          color: Color(0xFF7F8995),
          fontSize: 9,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}

/// 轮播方式单选项（小程序 `.mode-option`）：胶囊行 + 自定义圆点；[disabled] 时置灰不可点。
class _CarouselOption extends StatelessWidget {
  const _CarouselOption({
    required this.label,
    required this.selected,
    required this.onTap,
    this.disabled = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final accent = disabled ? const Color(0xFFC2C6CD) : const Color(0xFFFF6A20);
    return Opacity(
      opacity: disabled ? 0.55 : 1,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: disabled ? null : onTap,
        child: Container(
          height: 47,
          padding: const EdgeInsets.symmetric(horizontal: 17),
          decoration: BoxDecoration(
            color: selected
                ? Colors.white.withValues(alpha: 0.1)
                : const Color(0xFFEEEEEE).withValues(alpha: 0.84),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? accent : Colors.transparent),
          ),
          child: Row(
            children: [
              // 自定义单选圆点：未选空心环，选中橙环 + 实心点。
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? accent : const Color(0xFF7E858F),
                    width: selected ? 2 : 1,
                  ),
                ),
                child: selected
                    ? Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 14),
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF2A2D32),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
