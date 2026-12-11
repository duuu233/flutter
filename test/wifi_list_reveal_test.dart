import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 选择 WiFi 页「搜一个显示一个」（2026-11-11，同小程序 `subpackages/device/wifi-list`）。
///
/// 缺陷：设备分批回 WiFi 列表时页面边收边显示，但转圈要等最后一批后再静默 5 秒才收，
/// 列表已经出来了头部还挂着「正在搜索网络...」；整批一次性出现，不像搜索设备页那样一个一个出来。
/// 现在：只在一条都没有时转圈；列表出来后头部即「重新搜索」（旧一轮结果作废）、底部手动输入同时出现；
/// 每批按信号从强到弱逐条亮出、新行淡入；扫描结束时没亮完的一次补齐。
///
/// ⚠️ 只做源码静态核对（读源码、剥注释），逐条节奏与观感仍需真机回归。
void main() {
  final page = File('lib/src/features/wifi/presentation/wifi_list_page.dart')
      .readAsStringSync()
      .replaceAll(RegExp(r'//[^\n]*'), '');

  test('列表出来后头部不再转圈，重新搜索与手动输入同时出现', () {
    expect(page, contains('if (_scanning && _list.isEmpty)'),
        reason: '只在一条都还没收到时转圈');
    expect(RegExp(r'if \(!_scanning \|\| _list\.isNotEmpty\)').allMatches(page).length, 3,
        reason: '头部「重新搜索」、底部「手动输入」与 _rescan 守卫同一条件：列表出来后即可用');
    expect(page, contains('onTap: _rescan'));
    expect(page, contains('else if (!_scanning && _tip.isNotEmpty)'));
  });

  // 2026-11-30 起列表整理挪到 wifi_scan_list.dart 的 buildWifiScanList（带频段、手机当前 WiFi），每批经 _apply
  // 整理后再交给 _reveal，收尾按「当前该显示的」(_visible) 补齐：原「_reveal(_toList(all))」「_list = items」
  // 两处查询随之挪到新写法上，守的仍是「每批逐条亮出、不整批 setState」「收尾先清定时器再补齐」。
  // 2026-12-11 去掉「查看更多」（只显示 2.4G）：_showMoreWifi、_visible 不再有，_apply 的截取终点挪到紧随其后的
  // _reveal，收尾补齐回到「_list = items」，守的判据不变。
  test('每批交给逐条亮出，旧一轮作废，收尾补齐', () {
    expect(page, contains('_apply(all);'), reason: '每批不再整批 setState');
    final apply = page.substring(page.indexOf('void _apply('), page.indexOf('void _reveal('));
    expect(apply, contains('_reveal(all);'), reason: '扫描中交给逐条亮出');
    expect(page, isNot(contains('setState(() => _list = buildWifiScanList(all))')));
    expect(page, contains('_scanSeq == seq'), reason: '重新搜索后旧一轮的批次 / 结果作废');
    expect(page, contains('Timer(_revealInterval, _revealNext)'));
    final tail = page.substring(page.indexOf('final items = buildWifiScanList(list, phoneSsid: _phoneSsid);'));
    expect(tail.indexOf('_resetReveal();'), lessThan(tail.indexOf('_list = items;')),
        reason: '结束时清掉定时器、没亮完的一次补齐');
    expect(page, contains('_revealTimer?.cancel();'));
  });

  test('新行淡入，按 ssid 作 key 不重播', () {
    expect(page, contains('_WifiRowFadeIn('));
    expect(page, contains('key: ValueKey<String>(_list[i].ssid)'));
    expect(page, contains('TweenAnimationBuilder<double>('));
  });
}
