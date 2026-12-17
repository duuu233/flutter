import 'dart:async';

import 'package:BoltStar/src/features/gallery/presentation/gallery_page.dart';
import 'package:BoltStar/src/network/api_exception.dart';
import 'package:BoltStar/src/shared/l10n/app_l10n.dart';
import 'package:BoltStar/src/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const zh = AppL10n(AppLanguage.zh);
const ok = ActionFeedback(success: true, message: '');

class _Device extends Fake implements DeviceItem {
  @override
  String get id => 'frame';
  @override
  String get serialNumber => '112233445566';
  @override
  String get name => 'test frame';
  @override
  bool get isPlaceholder => false;
  @override
  bool isWifi = false;
}

class _GalleryState extends Fake
    with ChangeNotifier
    implements PhotoFrameState {
  final device = _Device();
  bool cleared = false;
  int reads = 0;
  int deletes = 0;
  int slotDeletes = 0;
  Completer<ActionFeedback>? refresh;
  DevicePhotoDeleteOutcome outcome = const DevicePhotoDeleteOutcome();
  @override
  List<DeviceItem> get devices => [device];
  @override
  DeviceItem deviceById(String deviceId) => device;
  @override
  bool isDeviceActuallyConnected(String deviceId) => true;
  @override
  Future<int?> batteryForActionTip(String deviceId) async => 80;
  @override
  bool get devicesLoaded => true;
  @override
  bool get castRecordsLoadError => false;
  @override
  bool get devicesLoadError => false;
  @override
  bool get castRecordsHasMore => false;
  @override
  int get castRecordsTotal => castRecords.length;
  @override
  final castRecords = [
    CastRecord(
      id: 'r1',
      title: '',
      deviceId: 'frame',
      ownerUserId: '',
      status: CastStatus.success,
      source: ImageSourceType.album,
      color: Colors.grey,
      width: 100,
      height: 100,
      message: '',
      createdAt: DateTime.utc(2026),
      imageIndex: 0,
      imgBle: 'https://example.invalid/p.bin',
    ),
  ];
  @override
  Future<ActionFeedback> refreshDevices() async => ok;
  @override
  Future<bool?> fetchDeviceClearImgStatus(String userProductId) async =>
      cleared;
  @override
  Future<void> resetDeviceClearImgFlag(String userProductId) async {
    cleared = false;
  }

  @override
  Future<ActionFeedback> refreshCastRecords({
    String? userProductId,
    int? deviceUploadState,
    String? deviceId,
    int pageIndex = 1,
    int pageSize = 100,
    bool append = false,
    bool Function()? discardIf,
  }) async {
    reads++;
    expect(userProductId, 'frame');
    expect(deviceId, '11:22:33:44:55:66');
    expect(deviceUploadState, 1);
    expect(pageSize, 21);
    return refresh == null ? ok : await refresh!.future;
  }

  @override
  Future<DevicePhotoDeleteOutcome> deleteDevicePhotoSlots({
    required String deviceId,
    required List<int> slots,
  }) async {
    slotDeletes++;
    expect(slots, [0]);
    return outcome;
  }

  @override
  Future<CastRecordDeleteResult> deleteCastRecords(
    Iterable<String> recordIds, {
    String logTag = '',
  }) async {
    deletes++;
    expect(recordIds, ['r1']);
    return CastRecordDeleteResult(1, {'r1': RecordDeleteFailure.timeout});
  }
}

Future<void> _open(WidgetTester tester, _GalleryState state) async {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('com.boltfox.boltstar/device_api'),
    (call) async => {
      'bluetoothPermissionGranted': true,
      'bluetoothEnabled': true,
    },
  );
  await tester.pumpWidget(MaterialApp(home: GalleryPage(state: state)));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

Future<void> confirmDelete(WidgetTester tester) async {
  await tap(tester, zh.galSelectAll);
  await tester.tap(find.bySemanticsLabel(zh.galDeletePhotos));
  await tester.pumpAndSettle();
  await tap(tester, zh.galConfirm);
}

void main() {
  test('只标记超时与连接错误，业务失败不凭文案推断', () {
    final result = CastRecordDeleteResult(4, {
      'a': RecordDeleteFailure.fromError(ApiException('NETWORK_TIMEOUT', '')),
      'b': RecordDeleteFailure.fromError(
        ApiException('NETWORK_UNREACHABLE', ''),
      ),
      'c': RecordDeleteFailure.fromError(ApiException(403, '网络超时')),
    });
    expect(result.failed, 3);
    expect(result.pendingIds, {'a', 'b'});
    final text = zh.galDeleteUnconfirmed(
      result,
      device: const DevicePhotoDeleteOutcome(deviceError: '设备失败'),
    );
    for (final part in ['设备失败', '请求超时', '网络连接失败', '未确认', '另有 1 条']) {
      expect(text, contains(part));
    }
    expect(text, isNot(contains('照片已处理')));
    expect(
      zh.galDeleteUnconfirmed(result, cloudError: '云端失败'),
      contains('云端失败'),
    );
  });

  test('仅断网时不显示超时，蓝牙补刷屏告警也保留', () {
    final result = CastRecordDeleteResult(1, {
      'r1': RecordDeleteFailure.connection,
    });
    final message = zh.galDeleteUnconfirmed(
      result,
      device: const DevicePhotoDeleteOutcome(refreshWarn: '屏幕未切换'),
    );
    expect(message, contains('屏幕未切换'));
    expect(message, contains('网络连接失败，上传记录删除结果未确认，请稍后刷新列表'));
    expect(message, isNot(contains('超时')));
    expect(zh.galDeleteUnconfirmed(result), isNot(contains('照片已处理')));
  });

  testWidgets('清空提示在确认后才复位', (tester) async {
    final state = _GalleryState()..cleared = true;
    await _open(tester, state);
    expect(find.text('照片已清空，请重新上传图片'), findsOneWidget);
    expect(state.cleared, isTrue);
    await tap(tester, zh.galConfirm);
    expect(state.cleared, isFalse);
  });

  for (final wifi in [false, true]) {
    testWidgets('${wifi ? "WiFi" : "蓝牙"} 删除超时后刷新只查记录，已消失的行不再显示', (
      tester,
    ) async {
      final state = _GalleryState();
      state.device.isWifi = wifi;
      await _open(tester, state);
      expect(find.text('图片加载失败'), findsOneWidget);
      expect(find.text('删除结果待确认'), findsNothing);
      await confirmDelete(tester);
      expect(find.text('删除结果待确认'), findsOneWidget);
      expect(
        find.text('${wifi ? "" : "电子纸设备上的照片已处理，"}上传记录删除请求超时，请稍后刷新列表'),
        findsOneWidget,
      );
      expect(state.reads, 2);
      state.refresh = Completer<ActionFeedback>();
      await tester.tap(find.text('刷新列表'));
      await tester.tap(find.text('刷新列表'));
      expect(state.reads, 3);
      state.castRecords.clear();
      state.refresh!.complete(ok);
      await tester.pumpAndSettle();
      expect(find.text('删除结果待确认'), findsNothing);
      expect(state.deletes, 1);
      expect(state.slotDeletes, wifi ? 0 : 1);
      await tester.pump(const Duration(seconds: 4));
    });
  }

  testWidgets('普通图片失败时刷新失败保留列表和已选项', (tester) async {
    final state = _GalleryState();
    await _open(tester, state);
    await tap(tester, zh.galSelectAll);
    state.refresh = Completer<ActionFeedback>()
      ..complete(const ActionFeedback(success: false, message: ''));
    await tap(tester, zh.galRefreshList);
    expect(find.text(zh.galRefreshFailed), findsOneWidget);
    expect(find.bySemanticsLabel(zh.galDeletePhotos), findsOneWidget);
    expect(find.text(zh.galleryLoadFailed), findsOneWidget);
    expect(state.deletes, 0);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('蓝牙繁忙时不删记录、不刷新、保留选中', (tester) async {
    final state = _GalleryState()
      ..outcome = const DevicePhotoDeleteOutcome(blockedMessage: '繁忙');
    await _open(tester, state);
    await confirmDelete(tester);
    expect(find.text('繁忙'), findsOneWidget);
    expect(find.bySemanticsLabel(zh.galDeletePhotos), findsOneWidget);
    expect(state.deletes, 0);
    expect(state.reads, 1);
    await tester.pump(const Duration(seconds: 4));
  });
}
