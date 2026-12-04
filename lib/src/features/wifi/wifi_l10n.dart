import '../../shared/l10n/app_l10n.dart';

/// WiFi 版设备（搜索标签、配网三页、我的设备分组、WiFi 设备详情、WiFi 投屏结果）的文案。
///
/// 简中原文与小程序 main-wifi 分支逐字一致；繁中由简中自动转换（同 [AppL10n.pick]）。
/// 单独成文件而不并进 [AppL10n]：这批文案跟着 WiFi 版对接文档一起演进，混进主目录不好找。
extension WifiL10n on AppL10n {
  // ── 通信类型标签 / 信号 ──
  String get wifiBadge => pick('WiFi版', 'Wi-Fi', 'WiFi版');
  String get bleBadge => pick('蓝牙版', 'Bluetooth', 'Bluetooth版');
  String get wifiSignal => pick('信号', 'Signal', '信号');

  // ── 搜索设备页 ──
  String get wifiProvisionNow => pick('立即配网', 'Set up Wi-Fi', 'Wi-Fiを設定');
  String get wifiUnknownDevice => pick('未知设备', 'Unknown device', '不明なデバイス');
  String get wifiUnknownDeviceTip => pick(
    '未知设备，请联系客服开通',
    'Unknown device. Please contact customer service to activate it.',
    '不明なデバイスです。カスタマーサービスに開通をご依頼ください',
  );
  String get wifiLookingUp => pick(
    '正在查询设备信息，请稍候',
    'Checking device information, please wait',
    'デバイス情報を確認しています。しばらくお待ちください',
  );
  String get wifiConnectDeviceFailed => pick(
    '连接设备失败，请靠近设备后重试',
    'Failed to connect to the device. Move closer and try again.',
    'デバイスに接続できませんでした。デバイスに近づいて再度お試しください',
  );

  // ── 选择 WiFi 页 ──
  String get wifiListTitle => pick('选择WiFi', 'Choose Wi-Fi', 'Wi-Fiを選択');
  String get wifiOnly24G => pick(
    '设备仅支持 2.4G WiFi 配网',
    'The device only supports 2.4 GHz Wi-Fi',
    'デバイスは2.4GHzのWi-Fiのみ対応しています',
  );
  String get wifiManualHint => pick(
    '若搜索不到您的wifi，请手动输入',
    "Can't find your Wi-Fi? Enter it manually",
    'Wi-Fiが見つからない場合は手動で入力してください',
  );
  // 2026-11-05 去掉 2.4G 限制（同小程序）：标题与搜不到提示不再写 2.4G
  /// 手动输入入口下的频段建议（2026-11-30，同小程序 .wifi-band-hint）。
  String get wifiBandHint => pick(
    '建议优先连接 2.4GHz Wi-Fi',
    'We recommend connecting to 2.4 GHz Wi-Fi',
    '2.4GHzのWi-Fiへの接続をおすすめします',
  );
  String get wifiListHead => pick('设备附近的WiFi', 'Wi-Fi near the device', 'デバイス付近のWi-Fi');
  /// 名称后的标签（2026-11-30）：同名 2.4G / 5G 都扫到 = 双频合一；手机当前连接的 WiFi。
  String get wifiTagDualBand => pick('双频', 'Dual-band', 'デュアルバンド');
  String get wifiTagConnected => pick('当前连接', 'Connected', '接続中');
  /// 列表末尾展开收起的 5G（2026-11-30）。
  String get wifiShowMore => pick('查看更多', 'Show more', 'もっと見る');
  String get wifiRescan => pick('重新搜索', 'Search again', '再検索');
  String get wifiConnectingDevice => pick('正在连接设备...', 'Connecting to device...', 'デバイスに接続中...');
  String get wifiSearchingNetwork => pick('正在搜索网络...', 'Searching for networks...', 'ネットワークを検索中...');
  String get wifiManualInput => pick('手动输入WiFi名称', 'Enter Wi-Fi name manually', 'Wi-Fi名を手動入力');
  String get wifiTargetExpired => pick(
    '设备信息已失效，请返回重新搜索设备',
    'Device information has expired. Go back and search again.',
    'デバイス情報が無効になりました。戻って再検索してください',
  );
  String get wifiListConnectFailed => pick(
    '连接设备失败，请将手机靠近设备后重新搜索',
    'Failed to connect to the device. Move your phone closer and search again.',
    'デバイスに接続できませんでした。スマートフォンを近づけて再検索してください',
  );
  String wifiScanDeviceError(String message) => pick(
    '$message，请重新搜索或手动输入WiFi名称',
    'The device reported an error. Search again or enter the Wi-Fi name manually.',
    'デバイスでエラーが発生しました。再検索するか、Wi-Fi名を手動で入力してください',
  );
  String get wifiScanSendFailed => pick(
    '发送扫描指令失败，请重新搜索或手动输入WiFi名称',
    'Failed to start the scan. Search again or enter the Wi-Fi name manually.',
    'スキャンを開始できませんでした。再検索するか、Wi-Fi名を手動で入力してください',
  );
  String get wifiScanNoList => pick(
    '设备未返回WiFi列表（可能没扫到网络或设备不支持），请重新搜索或手动输入WiFi名称',
    'The device returned no Wi-Fi list. Search again or enter the Wi-Fi name manually.',
    'デバイスからWi-Fi一覧が返されませんでした。再検索するか、Wi-Fi名を手動で入力してください',
  );
  String get wifiScanNo24G => pick(
    '设备附近没有搜到WiFi，请重新搜索或手动输入WiFi名称',
    'No Wi-Fi found near the device. Search again or enter the name manually.',
    'デバイス付近にWi-Fiが見つかりません。再検索するか、手動で入力してください',
  );

  // ── WiFi 账号密码页 ──
  String get wifiConfigTitle => pick('WiFi 配网', 'Wi-Fi setup', 'Wi-Fi設定');
  String get wifiSsidLabel => pick('WiFi名称', 'Wi-Fi name', 'Wi-Fi名');
  String get wifiSsidHint => pick('请输入或选择WiFi名称', 'Enter or choose a Wi-Fi name', 'Wi-Fi名を入力または選択');
  String get wifiPasswordLabel => pick('WiFi密码', 'Wi-Fi password', 'Wi-Fiパスワード');
  String get wifiPasswordHint => pick('请输入WiFi密码', 'Enter the Wi-Fi password', 'Wi-Fiパスワードを入力');
  String get wifiNext => pick('下一步', 'Next', '次へ');
  String get wifiConfigTargetExpired => pick(
    '设备信息已失效，请返回重新搜索',
    'Device information has expired. Go back and search again.',
    'デバイス情報が無効になりました。戻って再検索してください',
  );

  // ── 配网状态页 ──
  String get wifiProvisionTitle => pick('设备配网', 'Device setup', 'デバイス設定');
  String get wifiProvisionRunning => pick('设备正在进行配网', 'Setting up the device', 'デバイスを設定しています');
  String get wifiProvisionSuccess => pick('设备入网成功', 'Device is online', 'デバイスがネットワークに接続しました');
  String get wifiProvisionHint => pick(
    '请将手机靠近设备，保持网络连接稳定',
    'Keep your phone close to the device and stay connected',
    'スマートフォンをデバイスに近づけ、安定した接続を保ってください',
  );
  List<String> get wifiProvisionSteps => [
    pick('手机网络正常', 'Phone network OK', 'スマートフォンのネットワーク正常'),
    pick('设备网络配置已完成', 'Device network configured', 'デバイスのネットワーク設定完了'),
    pick('设备正在连接Wi-Fi', 'Device connecting to Wi-Fi', 'デバイスがWi-Fiに接続中'),
    pick('设备正在连接云端', 'Device connecting to the cloud', 'デバイスがクラウドに接続中'),
  ];
  String get wifiTryNow => pick('立即体验', 'Start using', '今すぐ使う');
  String get wifiRetryProvision => pick('重新配网', 'Try again', '再設定');
  String get wifiCancel => pick('取消', 'Cancel', 'キャンセル');
  String get wifiJobExpired => pick(
    '配网信息已失效，请返回重新配网',
    'Setup information has expired. Go back and try again.',
    '設定情報が無効になりました。戻って再設定してください',
  );
  String get wifiErrPhoneNetwork => pick(
    '手机网络不可用，请检查网络后重试',
    'Your phone has no network. Check it and try again.',
    'スマートフォンのネットワークが利用できません。確認して再度お試しください',
  );
  String get wifiErrRelogin => pick(
    '登录已失效，请重新登录',
    'Your session has expired. Please sign in again.',
    'ログインの有効期限が切れました。再度ログインしてください',
  );
  String get wifiErrMqtt => pick(
    '获取设备网络配置失败，请稍后重试',
    'Failed to get the device network configuration. Please try again later.',
    'デバイスのネットワーク設定を取得できませんでした。しばらくしてからお試しください',
  );
  String get wifiErrConnect => pick(
    '连接设备失败，请将手机靠近设备后重试',
    'Failed to connect to the device. Move your phone closer and try again.',
    'デバイスに接続できませんでした。スマートフォンを近づけて再度お試しください',
  );
  String get wifiErrSta => pick(
    '设备网络配置下发失败，请靠近设备后重试',
    'Failed to send the network settings. Move closer and try again.',
    'ネットワーク設定を送信できませんでした。デバイスに近づいて再度お試しください',
  );
  String get wifiErrMqttNoAck => pick(
    '设备未响应网络配置，请重试',
    'The device did not respond to the network settings. Please try again.',
    'デバイスがネットワーク設定に応答しませんでした。再度お試しください',
  );
  String wifiErrMqttResult(Object? code) => pick(
    '设备网络配置失败（错误码 $code）',
    'Device network configuration failed (code $code)',
    'デバイスのネットワーク設定に失敗しました（エラーコード $code）',
  );
  String wifiErrBind(String message) => pick(
    '设备绑定失败：$message',
    'Failed to bind the device: $message',
    'デバイスのバインドに失敗しました：$message',
  );
  String get wifiErrBindRetry => pick('请稍后重试', 'Please try again later', 'しばらくしてからお試しください');
  String get wifiErrServiceUnavailable => pick(
    '服务暂时不可用，请稍后重试',
    'Service temporarily unavailable. Please try again later.',
    'サービスが一時的に利用できません。しばらくしてからお試しください',
  );
  String get wifiErrOnlineTimeout => pick(
    '设备联网超时，请检查WiFi密码或信号后重试',
    'The device timed out going online. Check the Wi-Fi password or signal and try again.',
    'デバイスのネットワーク接続がタイムアウトしました。Wi-Fiのパスワードや電波を確認して再度お試しください',
  );
  String get wifiErrCancelled => pick('已取消配网', 'Setup cancelled', '設定をキャンセルしました');
  String get wifiErrProvisionFailed => pick('配网失败，请重试', 'Setup failed. Please try again.', '設定に失敗しました。再度お試しください');

  // ── 云端状态（我的设备 / 首页 / 详情） ──
  String get wifiStatusLoading => pick('查询中', 'Checking', '確認中');
  String get wifiStatusOnline => pick('在线', 'Online', 'オンライン');
  String get wifiStatusOffline => pick('离线', 'Offline', 'オフライン');
  String get wifiStatusSleeping => pick('休眠中', 'Sleeping', 'スリープ中');
  String get wifiStatusShutdown => pick('已关机', 'Powered off', '電源オフ');
  String get wifiStatusUnknown => pick('状态未知', 'Status unknown', '状態不明');
  String get wifiStatusLocal => pick('本地模式', 'Local mode', 'ローカルモード');
  String get wifiRefreshStatus => pick('刷新状态', 'Refresh', '状態を更新');
  String get wifiSleepingTip => pick(
    '设备休眠中，唤醒后可操作',
    'The device is sleeping. Try again after it wakes up.',
    'デバイスはスリープ中です。起動後に操作してください',
  );
  String get wifiShutdownTip => pick(
    '设备已关机，开机后可操作',
    'The device is powered off. Try again after turning it on.',
    'デバイスの電源がオフです。電源を入れてから操作してください',
  );
  String get wifiLocalTip => pick(
    '当前设备状态：本地模式，请恢复设备网络再试',
    'The device is in local mode. Restore its network and try again.',
    'デバイスはローカルモードです。ネットワークを復旧してから再度お試しください',
  );
  String get wifiNotOnlineTip => pick('设备不在线', 'The device is not online', 'デバイスがオンラインではありません');
  String get wifiNoPickableDevice => pick(
    '暂无可投屏的电子纸设备',
    'No frame is available for casting',
    'キャストできるフォトフレームがありません',
  );
  String get wifiOfflineTip => pick(
    '设备已离线，请检查设备网络',
    'The device is offline. Please check its network.',
    'デバイスがオフラインです。デバイスのネットワークをご確認ください',
  );

  // ── 设备状态弹框（2026-12-04，同小程序 utils/wifi-state-dialog.js）：离线「我知道了 / 重新联网」、已关机只有「我知道了」 ──
  String get wifiStateOfflineTitle => pick('设备已离线', 'Device offline', 'デバイスがオフラインです');
  String get wifiStateOfflineMessage => pick(
    '当前设备已离线，请检查网络。如果设备网络环境已更换，请重新为设备配网。',
    "The device is offline. Please check the network. If the device's network has changed, set up its network again.",
    'デバイスがオフラインです。ネットワークをご確認ください。デバイスのネットワーク環境が変わった場合は、ネットワークを再設定してください。',
  );
  String get wifiStateReconnect => pick('重新联网', 'Reconnect', '再接続');
  String get wifiStateShutdownTitle => pick('设备已关机', 'Device powered off', 'デバイスの電源がオフです');
  String get wifiStateShutdownMessage => pick(
    '设备已关机，请长按button3秒，开机后可继续操作。',
    'The device is powered off. Press and hold the button for 3 seconds to turn it on, then try again.',
    'デバイスの電源がオフです。ボタンを3秒間長押しして電源を入れてから操作してください。',
  );

  // ── 连接准备页（离线弹框「重新联网」进入，2026-12-04 同小程序 subpackages/device/wifi-reconnect） ──
  String get wifiReconnectTitle => pick('连接准备', 'Get ready', '接続の準備');
  String get wifiReconnectHeading => pick('让设备进入联网模式', 'Put the device in network setup mode', 'デバイスをネットワーク設定モードにします');
  String get wifiReconnectSubheading => pick('按照以下步骤操作设备', 'Follow these steps on the device', '以下の手順でデバイスを操作してください');
  String get wifiReconnectFigureCaption => pick('设备示意图', 'Device diagram', 'デバイスの図');
  String get wifiReconnectLabelLed => pick('指示灯', 'Indicator', 'インジケーター');
  String get wifiReconnectLabelButton => pick('按钮', 'Button', 'ボタン');
  String get wifiReconnectLabelReset => pick('重置', 'Reset', 'リセット');
  String get wifiReconnectPressTwice => pick('连按两次', 'Press twice', '2回押す');
  String get wifiReconnectStep1Title => pick('快速连按设备按钮两次', 'Quickly press the device button twice', 'デバイスのボタンを素早く2回押す');
  String get wifiReconnectStep1Desc => pick(
    '2 秒内连按设备底部的 BUTTON 按钮两次',
    'Press the BUTTON on the bottom of the device twice within 2 seconds',
    '2秒以内にデバイス底面の BUTTON を2回押してください',
  );
  String get wifiReconnectStep2Title => pick(
    '确认设备已进入联网模式',
    'Check that the device is in network setup mode',
    'デバイスがネットワーク設定モードになったことを確認',
  );

  /// 第 2 步说明分五段：[前文, 蓝色强调, 中间, 橙色强调, 后文]（「指示灯**蓝色缓慢闪烁**，屏幕刷新为**配网指引图**」）。
  List<String> get wifiReconnectStep2Parts => [
    pick('指示灯', 'The indicator ', 'インジケーターが'),
    pick('蓝色缓慢闪烁', 'slowly blinks blue', '青色でゆっくり点滅'),
    pick('，屏幕刷新为', ' and the screen shows the ', 'し、画面が'),
    pick('配网指引图', 'network setup guide', 'ネットワーク設定ガイド'),
    pick('', '', 'に切り替わります'),
  ];
  String get wifiReconnectHelpTitle => pick('设备没有进入联网模式？', 'Device not in network setup mode?', 'ネットワーク設定モードにならない場合');
  List<String> get wifiReconnectHelpItems => [
    pick('① 确认设备电量充足', '① Make sure the device has enough battery', '① バッテリー残量が十分か確認してください'),
    pick(
      '② 设备未开机时，先长按按钮 3 秒开机',
      '② If the device is off, press and hold the button for 3 seconds to turn it on',
      '② 電源が入っていない場合は、ボタンを3秒間長押しして電源を入れてください',
    ),
    pick('③ 再次快速连按设备按钮两次', '③ Quickly press the device button twice again', '③ もう一度ボタンを素早く2回押してください'),
  ];
  String get wifiReconnectNext => pick('下一步', 'Next', '次へ');

  // ── WiFi 设备详情 ──
  String get wifiDetailTitle => pick('设备详情', 'Device details', 'デバイス詳細');
  String get wifiRowBattery => pick('电量', 'Battery', 'バッテリー');
  String get wifiRowSignal => pick('WiFi信号', 'Wi-Fi signal', 'Wi-Fi信号');
  String get wifiRowName => pick('WiFi名称', 'Wi-Fi name', 'Wi-Fi名');
  String get wifiRowVersion => pick('固件版本', 'Firmware version', 'ファームウェアバージョン');
  String get wifiRowTf => pick('TF卡', 'TF card', 'TFカード');
  String get wifiRowCountry => pick('国家码', 'Country code', '国コード');
  String get wifiRowLastOnline => pick('最后上线', 'Last online', '最終オンライン');
  String get wifiRowLastHeart => pick('最后心跳', 'Last heartbeat', '最終ハートビート');
  String get wifiTfAbsent => pick('未插卡', 'No card', '未挿入');
  String get wifiTfPresent => pick('已插卡', 'Inserted', '挿入済み');
  String wifiTfUsage(num used, num total) => pick(
    '已用 ${used}MB / 共 ${total}MB',
    '$used MB used / $total MB',
    '使用 ${used}MB / 合計 ${total}MB',
  );
  String get wifiCountryWorld => pick('世界通用模式', 'Worldwide mode', 'ワールドワイドモード');
  String get wifiScreenSize => pick('屏幕尺寸', 'Screen size', '画面サイズ');

  // ── WiFi 投屏结果页 ──
  String get wifiCastTitle => pick('投屏', 'Cast', 'キャスト');
  String get wifiCastPrepare => pick('准备投屏', 'Preparing', '準備中');
  String get wifiCastWaiting => pick('等待投屏', 'Waiting', '待機中');
  String get wifiCastInProgress => pick('投屏中', 'Casting', 'キャスト中');
  // 逐张列表文案跟着进度条阶段（2026-11-06 同小程序）
  String get wifiCastItemUploading => pick('上传中', 'Uploading', 'アップロード中');
  String get wifiCastItemProcessing => pick('处理中', 'Processing', '処理中');
  String wifiCastPageIndex(int current, int total) =>
      pick('第 $current / $total 张', '$current / $total', '$current / $total 枚目');
  String wifiCastItemNo(int index) => pick('第 $index 张', 'Photo $index', '$index 枚目');
  String get wifiCastNote => pick(
    '进度含图片上传与处理；发送后设备会自行下载并刷新屏幕，多张时只在最后一张刷屏',
    'Progress covers uploading and processing. After sending, the device downloads and refreshes the screen; with several photos it refreshes only on the last one.',
    '進捗にはアップロードと処理が含まれます。送信後、デバイスがダウンロードして画面を更新します。複数枚の場合は最後の1枚でのみ更新します',
  );
  String get wifiCastRetryFailed => pick('重试未成功的', 'Retry unsuccessful', '失敗分を再試行');
  String get wifiCastDone => pick('完成', 'Done', '完了');
  String wifiCastPartial(int success, int failed) => pick(
    '成功 $success 张，$failed 张未成功',
    '$success succeeded, $failed not',
    '$success 枚成功、$failed 枚未完了',
  );
  String get wifiCastInfoExpired => pick(
    '投屏信息已失效，请返回重新选择',
    'Cast information has expired. Go back and choose again.',
    'キャスト情報が無効になりました。戻って選び直してください',
  );
  String get wifiCastDownloadFailed => pick('原图下载失败', 'Failed to download the original image', '元画像のダウンロードに失敗しました');
  String get wifiCastFailedGeneric => pick('投屏失败，请稍后重试', 'Cast failed. Please try again later.', 'キャストに失敗しました。しばらくしてからお試しください');

  /// 投屏阶段 / 终态文案（服务端只给状态码，文案由 App 维护，文档 1.4 文案对照表 + 评审回复 SENT 口径）。
  String wifiCastStage(String stage) => switch (stage) {
    'UPLOADING' => pick('图片上传中', 'Uploading image', '画像をアップロード中'),
    'PROCESSING' => pick('图片处理中', 'Processing image', '画像を処理中'),
    'SENT' => pick('已发送，屏幕即将刷新', 'Sent. The screen will refresh soon.', '送信しました。まもなく画面が更新されます'),
    'UPLOADED' => pick('已上传', 'Uploaded', 'アップロード済み'),
    'DOWNLOADING' => pick('屏幕即将刷新', 'Screen will refresh soon', 'まもなく画面が更新されます'),
    'FLASHING' => pick('设备刷屏中', 'Refreshing the screen', '画面を更新中'),
    'SUCCESS' => pick('投屏成功', 'Cast succeeded', 'キャスト成功'),
    'FAILED' => pick('投屏失败', 'Cast failed', 'キャスト失敗'),
    'TIMEOUT' => pick('投屏超时', 'Cast timed out', 'キャストがタイムアウトしました'),
    'CANCELLED' => pick('已取消', 'Cancelled', 'キャンセルしました'),
    'EXPIRED' => pick('任务已过期，结果未知', 'Task expired, result unknown', 'タスクの期限切れ、結果不明'),
    _ => pick('结果未知，请稍后查看设备', 'Result unknown, check the device later', '結果不明です。後でデバイスをご確認ください'),
  };

  /// 失败原因（play.result / 状态查询的 reason，评审回复 14.1）；认不得返回空串。
  String wifiCastReason(String reason) => switch (reason) {
    'PLAY_DOWNLOAD_FAILED' => pick('设备下载图片失败', 'The device failed to download the image', 'デバイスが画像をダウンロードできませんでした'),
    'PLAY_STORAGE_ERROR' => pick('设备存储异常', 'Device storage error', 'デバイスのストレージエラー'),
    'PLAY_FAILED' => pick('设备处理失败', 'The device failed to process it', 'デバイスの処理に失敗しました'),
    _ => '',
  };

  // ── WiFi 投屏结果页（V1.4：写我的相册、同时加入轮播；投屏日志面板 2026-11-12 已去掉） ──
  String wifiCastAllSent(int total) => pick(
    '已发送 $total 张，屏幕即将刷新',
    '$total photos sent. The screen will refresh soon.',
    '$total 枚送信しました。まもなく画面が更新されます',
  );
  String get wifiCastSavingAlbum => pick('正在存入我的上传', 'Saving to My Uploads', 'マイアップロードに保存中');
  String wifiCastAlbumNotSaved(String text) =>
      pick('$text（未存入我的上传）', '$text (not saved to My Uploads)', '$text（マイアップロードに未保存）');
  String get wifiCarouselAddFailed => pick(
    '未成功加入轮播，请前往轮播设置添加',
    'Not added to the slideshow. Add it in Slideshow settings.',
    'スライドショーに追加できませんでした。スライドショー設定で追加してください',
  );
  String get wifiAddToCarousel => pick('同时加入轮播', 'Also add to slideshow', 'スライドショーにも追加');

  // ── 我的相册：WiFi 版照片删除（V1.4 更新说明九、反馈追加内容第三节） ──
  String get wifiDeleteMayNeedSwitch => pick(
    '删除后相框可能需手动切换才会更新。',
    'The frame may need to be switched manually to update after deletion.',
    '削除後、フォトフレームの表示を更新するには手動で切り替える必要がある場合があります。',
  );
  String get wifiDeleteDoneMaySwitch => pick(
    '已删除；若相框未更新，请手动切换或重新设置轮播',
    'Deleted. If the frame does not update, switch manually or set up the slideshow again.',
    '削除しました。フォトフレームが更新されない場合は、手動で切り替えるかスライドショーを再設定してください',
  );
  String get wifiDeleteRestoredBuiltin => pick(
    '已删除，相框将恢复显示内置图片',
    'Deleted. The frame will go back to its built-in images.',
    '削除しました。フォトフレームは内蔵画像の表示に戻ります',
  );
  String get wifiDeleteSwitched => pick(
    '已删除，相框已切换到下一张',
    'Deleted. The frame has switched to the next photo.',
    '削除しました。フォトフレームは次の写真に切り替わりました',
  );
  String get wifiDeleteOffline => pick(
    '已删除；设备离线，相框换图将在设备联网后进行',
    'Deleted. The device is offline; the frame will update once it is back online.',
    '削除しました。デバイスがオフラインのため、オンラインになってから表示を更新します',
  );
  String wifiDeletePartial(int deleted, int failed) => pick(
    '已删除 $deleted 张，$failed 张未删除成功，请稍后重试',
    '$deleted deleted, $failed failed. Please try again later.',
    '$deleted 枚削除、$failed 枚は削除できませんでした。しばらくしてからお試しください',
  );
  String wifiDeleteCloudFailed(String reason) => pick(
    '照片已从我的上传删除，相框播放列表更新失败：$reason',
    'Removed from My Uploads, but updating the frame playlist failed: $reason',
    'マイアップロードから削除しましたが、再生リストの更新に失敗しました：$reason',
  );
  String get wifiCloudDeleteFailed => pick('云端删除失败', 'Cloud deletion failed', 'クラウドでの削除に失敗しました');
  String get wifiDeleteFailed => pick('删除失败，请稍后重试', 'Deletion failed. Please try again later.', '削除に失敗しました。しばらくしてからお試しください');

  // ── 设置页通用 ──
  String get wifiSave => pick('保存', 'Save', '保存');
  String get wifiSaving => pick('保存中…', 'Saving…', '保存中…');
  String get wifiSaveFailed => pick('保存失败，请稍后重试', 'Save failed. Please try again later.', '保存に失敗しました。しばらくしてからお試しください');
  String wifiSaveFailedWith(String reason) => pick('保存失败：$reason', 'Save failed: $reason', '保存に失敗しました：$reason');
  String wifiLastSet(String time) => pick('最后设置 $time', 'Last set $time', '最終設定 $time');
  String wifiNextDay(String time) => pick('次日 $time', 'Next day $time', '翌日 $time');
  String wifiMinutes(int n) => pick('$n 分钟', '$n min', '$n 分');
  String wifiHours(int n) => pick('$n 小时', '$n h', '$n 時間');
  String wifiDays(int n) => pick('$n 天', '$n day${n == 1 ? '' : 's'}', '$n 日');
  String get wifiLoadFailed => pick('加载失败', 'Failed to load', '読み込みに失敗しました');
  String get wifiLoadFailedRetry => pick('加载失败，请稍后重试', 'Failed to load. Please try again later.', '読み込みに失敗しました。しばらくしてからお試しください');
  String get wifiReload => pick('重新加载', 'Reload', '再読み込み');
  String get wifiLoadingMore => pick('加载中…', 'Loading…', '読み込み中…');
  String get wifiLoadMoreFailed => pick('加载失败，点击重试', 'Failed to load. Tap to retry.', '読み込みに失敗しました。タップして再試行');
  String get wifiPullUpMore => pick('上拉加载更多', 'Scroll up to load more', '上にスクロールしてさらに読み込む');
  String get wifiNoMore => pick('没有更多了', 'No more', 'これ以上ありません');

  // ── 轮播设置（V1.4 更新说明 1.5 / 第五节、实现报告反馈六、反馈追加内容第一节） ──
  String get wifiSlideshowSettings => pick('轮播设置', 'Slideshow', 'スライドショー設定');
  String get wifiSlideState => pick('轮播状态', 'Slideshow status', 'スライドショーの状態');
  String get wifiSlideRunning => pick('轮播中', 'Playing', '再生中');
  String get wifiSlidePaused => pick('已暂停', 'Paused', '一時停止中');
  String get wifiSlideNotSet => pick('未设置', 'Not set', '未設定');
  String get wifiSlideMode => pick('轮播方式', 'Mode', '再生方式');
  String get wifiSlideInterval => pick('间隔时间', 'Interval', '間隔');
  String get wifiSlideFixed => pick('固定时间', 'Fixed times', '固定時刻');
  String get wifiSlideBegin => pick('开始时间', 'Start time', '開始時刻');
  String get wifiSlideEnd => pick('结束时间', 'End time', '終了時刻');
  String get wifiSlideEvery => pick('每隔', 'Every', '間隔');
  String wifiSlideEveryValue(String interval) => pick('$interval 换一张', 'Next photo every $interval', '$interval ごとに切り替え');
  String get wifiSlideUpdateTime => pick('更新时间', 'Update times', '更新時刻');
  String get wifiSlideAddTime => pick('+ 添加', '+ Add', '+ 追加');
  String get wifiSlideOrder => pick('播放顺序', 'Order', '再生順');
  String get wifiSlideSequential => pick('顺序播放', 'In order', '順番に再生');
  String get wifiSlideRandom => pick('随机播放', 'Shuffle', 'シャッフル再生');
  String get wifiSlideIdle => pick('轮播后休眠', 'Sleep after each change', '切り替え後にスリープ');
  String get wifiSlidePhotos => pick('轮播照片', 'Slideshow photos', 'スライドショーの写真');
  String get wifiSlideSelectAll => pick('全选', 'Select all', 'すべて選択');
  String get wifiSlideUnselectAll => pick('取消全选', 'Deselect all', '選択解除');
  String wifiSlidePhotosDesc(int max) => pick(
    '从「我的上传」选择，按选择顺序轮播；全选即轮播全部照片（含之后新上传的）。最多 $max 张',
    'Choose from My Uploads; photos play in the order selected. Select all to play every photo (including future uploads). Up to $max.',
    'マイアップロードから選択し、選んだ順に再生します。すべて選択すると今後のアップロードも含めて再生します。最大 $max 枚',
  );
  String wifiSlideSelectedCount(int count, int max) => pick('已选 $count/$max', 'Selected $count/$max', '選択中 $count/$max');
  String get wifiSlidePhotosFailed => pick('「我的上传」加载失败，请返回重试', 'Failed to load My Uploads. Go back and try again.', 'マイアップロードを読み込めませんでした。戻って再度お試しください');
  String get wifiSlidePhotosEmpty => pick('还没有可轮播的照片，先投屏几张吧', 'No photos to play yet. Cast a few first.', 'スライドショーにできる写真がありません。まず何枚かキャストしてください');
  String get wifiSlideQueryFailed => pick('轮播配置查询失败，以下为默认设置', 'Failed to load slideshow settings. Showing defaults.', 'スライドショー設定を取得できませんでした。既定値を表示しています');
  String get wifiSlideAllDeleted => pick('之前选择的照片已全部删除，请重新选择', 'All previously selected photos were deleted. Please choose again.', '以前選んだ写真はすべて削除されました。選び直してください');
  String get wifiSlideNotInAlbum => pick('之前选择的照片已不在「我的上传」中', 'Previously selected photos are no longer in My Uploads', '以前選んだ写真はマイアップロードにありません');
  String wifiSlideSomeDeleted(int n) => pick('之前选择的照片有 $n 张已删除', '$n previously selected photos were deleted', '以前選んだ写真のうち $n 枚が削除されました');
  String wifiSlideWholeAlbumOverLimit(int max) => pick(
    '当前轮播全部照片；最多选择 $max 张，已选前 $max 张，保存后只轮播所选',
    'Currently playing all photos. Up to $max can be selected, so the first $max are selected; after saving only these will play.',
    '現在すべての写真を再生中です。選択は最大 $max 枚のため先頭 $max 枚を選択しました。保存後は選択した写真のみ再生します',
  );
  String wifiSlideFull(int max) => pick(
    '最多选择 $max 张，请先取消部分照片',
    'Up to $max photos. Deselect some first.',
    '最大 $max 枚です。先にいくつか選択を解除してください',
  );
  String wifiSlideMax(int max) => pick('最多选择 $max 张', 'Up to $max photos', '最大 $max 枚まで');
  String wifiSlideOverLimit(int max) => wifiSlideFull(max);
  String wifiSlideSaveOverLimit(int max) => pick(
    '轮播照片最多 $max 张，请先取消部分照片后再保存',
    'The slideshow allows up to $max photos. Deselect some and save again.',
    'スライドショーは最大 $max 枚です。いくつか選択を解除してから保存してください',
  );
  String get wifiSlideSaveInvalid => pick('保存失败：轮播设置有误，请检查后重试', 'Save failed: the slideshow settings are invalid. Please check and try again.', '保存に失敗しました：設定に誤りがあります。確認して再度お試しください');
  String get wifiSlideNeedTimes => pick('请选择轮播开始和结束时间', 'Choose the start and end times', '開始時刻と終了時刻を選択してください');
  String get wifiSlideNeedInterval => pick('请选择轮播间隔', 'Choose an interval', '間隔を選択してください');
  // 每 N 天 1~30（2026-11-05 对接文档 20261105-1，原 1~365）
  String wifiSlideDaysRange(int max) => pick(
    '每隔天数需在 1~$max 之间，请调整播放频率',
    'The number of days must be between 1 and $max. Please adjust the frequency.',
    '日数は1〜$maxの範囲で指定してください。再生頻度を調整してください',
  );
  String get wifiSlideNeedTimePoint => pick('请至少添加一个时间点', 'Add at least one time', '時刻を1つ以上追加してください');
  String get wifiSlideNeedPhoto => pick('请至少选择一张照片', 'Select at least one photo', '写真を1枚以上選択してください');
  String get wifiSlideTimeExists => pick('这个时间点已添加', 'This time has already been added', 'この時刻は追加済みです');
  String wifiSlideTimeMax(int max) => pick('最多添加 $max 个时间点', 'Up to $max times', '最大 $max 個まで追加できます');
  String get wifiSlideSaveStart => pick('保存并开始轮播', 'Save and start', '保存して開始');
  String get wifiSlideStop => pick('暂停轮播', 'Pause slideshow', 'スライドショーを一時停止');
  String get wifiSlideStopping => pick('暂停中…', 'Pausing…', '一時停止中…');
  String get wifiSlideStopped => pick('已暂停轮播', 'Slideshow paused', 'スライドショーを一時停止しました');
  String get wifiSlideStopFailed => pick('暂停失败，请稍后重试', 'Failed to pause. Please try again later.', '一時停止に失敗しました。しばらくしてからお試しください');
  String get wifiSlideSwitching => pick('正在切到第一张…', 'Switching to the first photo…', '最初の写真に切り替え中…');
  String wifiSlideSavedSome(int n) => pick('已保存，轮播所选 $n 张', 'Saved. Playing $n selected photos', '保存しました。選択した $n 枚を再生します');
  String get wifiSlideSavedAll => pick('已保存，轮播全部照片', 'Saved. Playing all photos', '保存しました。すべての写真を再生します');
  String wifiSlideSavedPlaying(String saved) => pick('$saved，屏幕即将切到第一张', '$saved. The screen will switch to the first photo.', '$saved。まもなく最初の写真に切り替わります');
  String get wifiSlideFirstNoImage => pick('第一张照片缺少原图，等下一个轮播周期再切换', 'The first photo has no original image; it will switch at the next cycle', '最初の写真に元画像がないため、次の周期で切り替わります');
  String get wifiSlideFirstDownloadFailed => pick('第一张照片下载失败，等下一个轮播周期再切换', 'Failed to download the first photo; it will switch at the next cycle', '最初の写真をダウンロードできなかったため、次の周期で切り替わります');
  String wifiSlideFirstFailed(String reason) => pick('切换第一张失败：$reason', 'Failed to switch to the first photo: $reason', '最初の写真への切り替えに失敗しました：$reason');

  // ── 轮播服务端化（2026-11-05 对接文档 20261105 / 20261105-1，同小程序） ──
  String get wifiSlideTimeZone => pick('时区', 'Time zone', 'タイムゾーン');
  String get wifiSlideTimeZoneTitle => pick('选择时区', 'Choose time zone', 'タイムゾーンを選択');
  String get wifiSlideTimeZoneSearch => pick('搜索国家或城市，如 东京 / Tokyo', 'Search country or city, e.g. Tokyo', '国や都市を検索（例：東京 / Tokyo）');
  String get wifiSlideTimeZoneEmpty => pick('没有匹配的时区', 'No matching time zone', '一致するタイムゾーンがありません');
  String get wifiSlideClose => pick('关闭', 'Close', '閉じる');
  String wifiSlideSetAt(String time) => pick('设置时间：$time', 'Set at: $time', '設定日時：$time');
  String wifiSlideNextRefresh(String text) => pick('下次刷新：$text', 'Next refresh: $text', '次回更新：$text');
  String get wifiSlideSimple => pick('简单模式', 'Simple mode', 'シンプルモード');
  String get wifiSlideSimpleOff => pick(
    '已关闭：简单模式的时间与照片不会保存，需至少启用一张高级卡片（工作日 / 周末 / 纪念日）',
    'Off: simple-mode times and photos will not be saved. Enable at least one advanced card (weekdays / weekends / anniversary).',
    'オフ：シンプルモードの時刻と写真は保存されません。詳細カード（平日 / 週末 / 記念日）を1つ以上有効にしてください',
  );
  String get wifiSlidePlayFreq => pick('播放频率', 'Frequency', '再生頻度');
  String get wifiSlidePlayTime => pick('播放时间', 'Play times', '再生時刻');
  String get wifiSlidePickPhotos => pick('选择照片', 'Choose photos', '写真を選択');
  String wifiSlidePickedCount(int n) => pick('已选 $n 张', '$n selected', '$n 枚選択');
  String get wifiSlideAdvanced => pick('高级设置', 'Advanced settings', '詳細設定');
  String wifiSlideAdvancedCount(int n) => pick('高级设置（$n 项）', 'Advanced settings ($n)', '詳細設定（$n 件）');
  String get wifiSlideAdvancedCollapse => pick('收起高级设置', 'Hide advanced settings', '詳細設定を閉じる');
  String get wifiSlideWeekday => pick('工作日', 'Weekdays', '平日');
  String get wifiSlideWeekend => pick('周末', 'Weekends', '週末');
  String get wifiSlideAnniversary => pick('纪念日', 'Anniversary', '記念日');
  String get wifiSlideWeekdayDesc => pick(
    '周一至周五按这张卡片轮播，启用后简单模式在工作日不生效',
    'Monday to Friday use this card; when on, simple mode does not apply on weekdays.',
    '月〜金はこのカードで再生します。有効にすると平日はシンプルモードが適用されません',
  );
  String get wifiSlideWeekendDesc => pick(
    '周六、周日按这张卡片轮播，启用后简单模式在周末不生效',
    'Saturday and Sunday use this card; when on, simple mode does not apply on weekends.',
    '土・日はこのカードで再生します。有効にすると週末はシンプルモードが適用されません',
  );
  String get wifiSlideAnnivTag => pick('当天独占', 'Whole day', '当日専用');
  String get wifiSlideAnnivDesc => pick(
    '纪念日当天只按该纪念日卡片轮播，工作日 / 周末 / 简单模式当天都不执行；只支持公历，只选月和日',
    'On an anniversary only its card plays; weekday / weekend / simple mode are skipped that day. Gregorian month and day only.',
    '記念日当日はその記念日カードのみ再生し、平日 / 週末 / シンプルモードは実行しません。西暦の月日のみ',
  );
  String get wifiSlideAddAnniversary => pick('+ 添加纪念日', '+ Add anniversary', '+ 記念日を追加');
  String get wifiSlideDelete => pick('删除', 'Delete', '削除');
  String get wifiSlideDeleteAnnivTitle => pick('删除纪念日', 'Delete anniversary', '記念日を削除');
  String wifiSlideDeleteAnnivMessage(String date) => pick(
    '删除「$date」的纪念日轮播？保存后生效',
    'Delete the anniversary slideshow for "$date"? Takes effect after saving.',
    '「$date」の記念日スライドショーを削除しますか？保存後に反映されます',
  );
  String get wifiSlideAnnivTaken => pick('这个日期已添加纪念日', 'An anniversary already exists for this date', 'この日付の記念日は追加済みです');
  String wifiSlideMonthDay(int month, int day) {
    final mm = month.toString().padLeft(2, '0');
    final dd = day.toString().padLeft(2, '0');
    return pick('$mm月$dd日', '$mm/$dd', '$mm月$dd日');
  }

  String wifiSlideMonthLabel(int month) => pick('${month.toString().padLeft(2, '0')}月', month.toString().padLeft(2, '0'), '${month.toString().padLeft(2, '0')}月');
  String wifiSlideDayLabel(int day) => pick('${day.toString().padLeft(2, '0')}日', day.toString().padLeft(2, '0'), '${day.toString().padLeft(2, '0')}日');
  String get wifiSlideBaseHintBoth => pick(
    '工作日与周末均已启用，简单模式将不会生效',
    'Weekdays and weekends are both on, so simple mode will not apply.',
    '平日と週末がどちらも有効のため、シンプルモードは適用されません',
  );
  String get wifiSlideBaseHintWeekday => pick(
    '工作日已启用独立配置，简单模式在工作日不生效',
    'Weekdays have their own card, so simple mode does not apply on weekdays.',
    '平日は個別設定が有効のため、平日はシンプルモードが適用されません',
  );
  String get wifiSlideBaseHintWeekend => pick(
    '周末已启用独立配置，简单模式在周末不生效',
    'Weekends have their own card, so simple mode does not apply on weekends.',
    '週末は個別設定が有効のため、週末はシンプルモードが適用されません',
  );
  String wifiSlideDaysOver(int days, int max) => pick(
    '当前播放频率为每 $days 天，已超过 $max 天上限，请调整后再保存',
    'The current frequency is every $days days, over the $max-day limit. Adjust it before saving.',
    '現在の再生頻度は $days 日ごとで、上限の $max 日を超えています。調整してから保存してください',
  );
  String get wifiSlideSameBeginEnd => pick('开始和结束时间不能相同', 'Start and end times cannot be the same', '開始時刻と終了時刻を同じにはできません');
  String get wifiSlideIntervalRange => pick(
    '轮播间隔需在 10 分钟到 24 小时之间',
    'The interval must be between 10 minutes and 24 hours',
    '間隔は10分〜24時間の範囲で指定してください',
  );
  String get wifiSlideAnnivNeedDate => pick('请选择纪念日日期', 'Choose the anniversary date', '記念日の日付を選択してください');
  String wifiSlideCardError(String name, String error) => pick('$name：$error', '$name: $error', '$name：$error');
  String wifiSlideAnnivDuplicate(String date) => pick(
    '纪念日 $date 重复，请修改日期',
    'Anniversary $date is duplicated. Please change the date.',
    '記念日 $date が重複しています。日付を変更してください',
  );
  String get wifiSlideNeedTimeZone => pick('请选择时区', 'Choose a time zone', 'タイムゾーンを選択してください');
  String get wifiSlideNeedAnyConfig => pick('至少配置一项', 'Configure at least one item', '少なくとも1項目を設定してください');
  String get wifiSlideEveryDay => pick('每天', 'Daily', '毎日');
  String wifiSlideEveryNDays(int n) => pick('每 $n 天', 'Every $n days', '$n 日ごと');
  String wifiSlideEveryNHours(int n) => pick('每 $n 小时', 'Every $n h', '$n 時間ごと');
  String wifiSlideEveryNMinutes(int n) => pick('每 $n 分钟', 'Every $n min', '$n 分ごと');
  String wifiSlideSheetTitle(String card) => pick('$card · 轮播照片', '$card · Photos', '$card · 写真');
  String wifiSlideSheetCount(int count, int max) => pick(
    '已选 $count/$max（至少 1 张，按选择顺序轮播）',
    '$count/$max selected (at least 1; plays in the order selected)',
    '$count/$max 枚選択（1枚以上、選んだ順に再生）',
  );
  String get wifiSlideSaved => pick('已保存', 'Saved', '保存しました');
  String wifiSlideSavedRefresh(String saved) => pick('$saved，屏幕即将刷新', '$saved. The screen will refresh soon.', '$saved。まもなく画面が更新されます');

  // ── 休眠设置（实现报告反馈第二节） ──
  String get wifiSleepSettings => pick('休眠设置', 'Sleep settings', 'スリープ設定');
  String get wifiSleepCurrent => pick('当前设置', 'Current setting', '現在の設定');
  String get wifiSleepNotSet => pick('未开启休眠', 'Sleep is not enabled', 'スリープは未設定です');
  String get wifiSleepClosed => pick('已关闭休眠', 'Sleep is off', 'スリープはオフです');
  String get wifiSleepQueryFailed => pick('当前设置查询失败', 'Failed to load the current setting', '現在の設定を取得できませんでした');
  String wifiSleepDailySummary(String sleep, String wake, bool crossDay) => pick(
    '周期休眠：每天 $sleep ~ ${crossDay ? '次日 ' : ''}$wake',
    'Daily sleep: $sleep – ${crossDay ? 'next day ' : ''}$wake',
    '毎日スリープ：$sleep 〜 ${crossDay ? '翌日 ' : ''}$wake',
  );
  String wifiSleepOnceSummary(String begin, String end) =>
      pick('一次性休眠：$begin ~ $end', 'One-time sleep: $begin – $end', '1回のみスリープ：$begin 〜 $end');
  String get wifiSleepMode => pick('休眠方式', 'Sleep mode', 'スリープ方式');
  String get wifiSleepModeOff => pick('关闭', 'Off', 'オフ');
  String get wifiSleepModeDaily => pick('周期', 'Daily', '毎日');
  String get wifiSleepModeOnce => pick('一次性', 'One-time', '1回のみ');
  String get wifiSleepDailySleep => pick('每天休眠', 'Sleep at', 'スリープ時刻');
  String get wifiSleepDailyWake => pick('每天唤醒', 'Wake at', '起動時刻');
  String get wifiSleepCrossDayTip => pick(
    '唤醒时间早于休眠时间时按次日唤醒（跨午夜）',
    'If the wake time is earlier than the sleep time, it wakes the next day (past midnight).',
    '起動時刻がスリープ時刻より早い場合は翌日に起動します（日付をまたぐ）',
  );
  String get wifiSleepBegin => pick('开始', 'Start', '開始');
  String get wifiSleepEnd => pick('结束', 'End', '終了');
  String get wifiSleepOnceTip => pick('只休眠这一次，开始时间需早于结束时间', 'Sleeps just once; the start must be earlier than the end.', 'この1回だけスリープします。開始は終了より前にしてください');
  String get wifiSleepOffTip => pick('关闭后设备保持联网，不按计划休眠', 'When off, the device stays online and does not sleep on a schedule.', 'オフの場合、デバイスはオンラインのままでスケジュールによるスリープは行いません');
  String get wifiSleepNote => pick('设置时设备需要在线；时间按手机本地时间填写', 'The device must be online. Times use your phone’s local time.', '設定時はデバイスがオンラインである必要があります。時刻はスマートフォンの現地時間です');
  String get wifiSleepNeedTimes => pick('请选择休眠时间和唤醒时间', 'Choose the sleep and wake times', 'スリープ時刻と起動時刻を選択してください');
  String get wifiSleepSameTime => pick('休眠时间和唤醒时间不能相同', 'The sleep and wake times cannot be the same', 'スリープ時刻と起動時刻を同じにすることはできません');
  String get wifiSleepNeedDateTimes => pick('请选择开始和结束的日期与时间', 'Choose the start and end dates and times', '開始と終了の日付・時刻を選択してください');
  String get wifiSleepBeginBeforeEnd => pick('开始时间必须早于结束时间', 'The start must be earlier than the end', '開始は終了より前にしてください');
  String get wifiSleepEndPassed => pick('结束时间已过，请重新选择', 'The end time has passed. Please choose again.', '終了時刻を過ぎています。選び直してください');
  String get wifiSleepCloseTitle => pick('关闭休眠', 'Turn off sleep', 'スリープをオフ');
  String get wifiSleepCloseConfirm => pick(
    '关闭后设备将保持联网，不再按计划休眠，确认关闭吗？',
    'The device will stay online and stop sleeping on a schedule. Turn it off?',
    'オフにするとデバイスはオンラインのままになり、スケジュールによるスリープを行いません。オフにしますか？',
  );
  String get wifiSleepClosedToast => pick('已关闭休眠', 'Sleep turned off', 'スリープをオフにしました');
  String get wifiSleepSaved => pick('休眠设置已保存', 'Sleep settings saved', 'スリープ設定を保存しました');

  // ── 消息中心（实现报告反馈第三节、对接文档第八节） ──
  String get wifiMessageCenter => pick('消息中心', 'Messages', 'メッセージ');
  String get wifiMsgUnreadOnly => pick('只看未读', 'Unread only', '未読のみ');
  String wifiMsgReadAll(int unread) => pick(
    unread > 0 ? '全部已读（$unread）' : '全部已读',
    unread > 0 ? 'Mark all read ($unread)' : 'Mark all read',
    unread > 0 ? 'すべて既読（$unread）' : 'すべて既読',
  );
  String get wifiMsgAllRead => pick('已全部标记为已读', 'All marked as read', 'すべて既読にしました');
  String get wifiMsgEmpty => pick('暂无消息', 'No messages', 'メッセージはありません');
  String get wifiMsgNoUnread => pick('没有未读消息', 'No unread messages', '未読メッセージはありません');
  String get wifiMsgEmptyDesc => pick(
    '设备上下线、电量、投屏结果等消息会出现在这里（保留 90 天）',
    'Messages about the device going online/offline, battery, cast results, etc. appear here (kept for 90 days).',
    'デバイスのオンライン/オフライン、バッテリー、キャスト結果などのメッセージがここに表示されます（90日間保存）',
  );
  String get wifiMsgNoPermission => pick('没有查看该设备消息的权限', 'No permission to view this device’s messages', 'このデバイスのメッセージを表示する権限がありません');
  String get wifiMsgSeparator => pick('，', ', ', '、');
  String wifiMsgCarouselNotSent(String at) => at.isNotEmpty
      ? pick(
          '$at 的轮播图片未发送成功，请检查设备网络状态',
          'The slideshow photo for $at was not sent. Please check the device network.',
          '$at のスライドショー画像を送信できませんでした。デバイスのネットワークを確認してください',
        )
      : pick(
          '轮播图片未发送成功，请检查设备网络状态',
          'The slideshow photo was not sent. Please check the device network.',
          'スライドショー画像を送信できませんでした。デバイスのネットワークを確認してください',
        );
  String wifiMsgSignalLevel(String level) => pick('信号等级 $level', 'Signal level $level', '信号レベル $level');
  String wifiMsgBatteryLevel(String level) => pick('电量等级 $level', 'Battery level $level', 'バッテリーレベル $level');
  String wifiMsgBattery(String battery) => pick('电量 $battery%', 'Battery $battery%', 'バッテリー $battery%');
  String wifiMsgRssi(String rssi) => pick('信号 ${rssi}dBm', 'Signal ${rssi}dBm', '信号 ${rssi}dBm');
  String wifiMsgResultCode(String code) => pick('设备返回码 $code', 'Device code $code', 'デバイスの応答コード $code');
  String get wifiMsgCorrected => pick('设备超时后才返回成功', 'The device reported success after the timeout', 'タイムアウト後にデバイスが成功を報告しました');

  /// 消息标题（服务端只给短码 type，文案由 App 维护）；未知 type 显示通用文案。
  String wifiMessageTitle(String type) => switch (type) {
    'DEVICE_ONLINE' => pick('设备已上线', 'Device online', 'デバイスがオンラインになりました'),
    'DEVICE_OFFLINE' => pick('设备已离线', 'Device offline', 'デバイスがオフラインになりました'),
    'LOW_BATTERY' => pick('设备电量低', 'Low battery', 'バッテリー残量低下'),
    'WIFI_WEAK' => pick('设备 WiFi 信号弱', 'Weak Wi-Fi signal', 'Wi-Fi信号が弱い'),
    'TF_FULL' => pick('TF 卡容量将满', 'TF card almost full', 'TFカードの容量がまもなくいっぱいです'),
    'TF_LOCAL_MODE' => pick('设备已进入本地模式', 'Device entered local mode', 'デバイスがローカルモードになりました'),
    'PLAY_SUCCESS' => pick('投屏成功', 'Cast succeeded', 'キャスト成功'),
    'PLAY_DOWNLOAD_FAILED' => pick('投屏失败：设备下载图片失败', 'Cast failed: the device could not download the image', 'キャスト失敗：デバイスが画像をダウンロードできませんでした'),
    'PLAY_STORAGE_ERROR' => pick('投屏失败：设备存储异常', 'Cast failed: device storage error', 'キャスト失敗：デバイスのストレージエラー'),
    'PLAY_FAILED' => pick('投屏失败', 'Cast failed', 'キャスト失敗'),
    // 2026-11-02（前端对接文档 20261031 第四节）：只在设备重启后服务端确认版本时发
    'OTA_SUCCESS' => pick('固件升级成功', 'Firmware updated', 'ファームウェアを更新しました'),
    'OTA_FAILED' => pick('固件升级失败', 'Firmware update failed', 'ファームウェアの更新に失敗しました'),
    // 2026-11-05（对接文档 20261105 10.2，同小程序）：到点该推轮播但设备不在线 / 下发失败
    'CAROUSEL_NOT_SENT' => pick('轮播未发送成功', 'Slideshow not sent', 'スライドショーを送信できませんでした'),
    'EXCEPTION_UP_PARSE' => pick('设备上报数据解析失败', 'Failed to parse device data', 'デバイスのデータを解析できませんでした'),
    'EXCEPTION_UNKNOWN_ACTION' => pick('设备上报了未知指令', 'The device reported an unknown command', 'デバイスが不明なコマンドを報告しました'),
    'EXCEPTION_COMMAND_BUILD' => pick('平台下发指令构造失败', 'Failed to build the command', 'コマンドの作成に失敗しました'),
    _ => pick(
      type.isNotEmpty ? '设备消息（$type）' : '设备消息',
      type.isNotEmpty ? 'Device message ($type)' : 'Device message',
      type.isNotEmpty ? 'デバイスメッセージ（$type）' : 'デバイスメッセージ',
    ),
  };

  // ── WiFi 版固件升级（2026-11-02，同小程序 wifi-ota）──
  String get wifiOtaTitle => pick('固件升级', 'Firmware update', 'ファームウェア更新');
  String get wifiOtaInProgress => pick('升级中', 'Updating', '更新中');
  String get wifiOtaChecking => pick('检测版本中', 'Checking version', 'バージョンを確認中');
  String get wifiOtaCheckingHint => pick('正在检查固件版本，请稍候…', 'Checking the firmware version…', 'ファームウェアのバージョンを確認しています…');
  String get wifiOtaCheckFailed => pick('检查失败', 'Check failed', '確認に失敗しました');
  String get wifiOtaDeviceLoadFailed =>
      pick('设备信息加载失败，请稍后重试', 'Failed to load the device. Please try again later.', 'デバイス情報を読み込めませんでした。しばらくしてから再試行してください。');
  String get wifiOtaNoDeviceNo =>
      pick('缺少设备编号，无法检查固件版本', 'Missing device ID. Cannot check the firmware.', 'デバイスIDがないため、ファームウェアを確認できません');
  String wifiOtaNewVersion(String version) => pick('发现新版本 $version', 'New version $version', '新しいバージョン $version');
  String get wifiOtaAvailableHint => pick(
    '升级期间设备会自动重启，请保持设备通电和网络连接',
    'The device restarts during the update. Keep it powered on and connected.',
    '更新中にデバイスが再起動します。電源とネットワークを維持してください。',
  );
  String get wifiOtaUnknownTitle => pick('暂时无法判断是否有新版本', 'Unable to check for updates', '更新の有無を判断できません');
  String get wifiOtaUnknownHint => pick(
    '设备尚未上报当前固件版本，请确认设备在线后重新检查',
    'The device has not reported its firmware version. Make sure it is online and check again.',
    'デバイスがファームウェアバージョンを報告していません。オンラインを確認して再確認してください。',
  );
  String get wifiOtaInvalidHint => pick(
    '升级包信息不完整，暂时无法升级，请稍后再试',
    'The update package is incomplete. Please try again later.',
    '更新パッケージの情報が不完全です。しばらくしてから再試行してください。',
  );
  String get wifiOtaLatest => pick('已是最新版本', 'Up to date', '最新バージョンです');
  String wifiOtaCurrentVersionHint(String version) =>
      pick('当前固件版本 $version', 'Current firmware $version', '現在のファームウェア $version');
  String get wifiOtaNoUpdateHint => pick('当前没有可用的固件更新', 'No firmware update available', '利用可能な更新はありません');
  String get wifiOtaCurrentVersion => pick('当前版本', 'Current version', '現在のバージョン');
  String get wifiOtaLatestVersion => pick('最新版本', 'Latest version', '最新バージョン');
  List<String> get wifiOtaSteps => [
    pick('已下发，等待设备响应', 'Sent, waiting for the device', '送信済み、デバイスの応答待ち'),
    pick('设备下载固件中', 'Device downloading firmware', 'デバイスがファームウェアをダウンロード中'),
    pick('设备写入固件中', 'Device writing firmware', 'デバイスがファームウェアを書き込み中'),
    pick('升级完成', 'Update complete', '更新完了'),
  ];
  String get wifiOtaRunningTitle => pick('设备正在升级', 'Device updating', 'デバイスを更新中');
  String get wifiOtaRunningHint => pick(
    '升级期间请保持设备通电和网络连接，可离开本页，进度不受影响',
    'Keep the device powered on and connected. You can leave this page; the update continues.',
    '電源とネットワークを維持してください。このページを離れても更新は続きます。',
  );
  String wifiOtaElapsed(int minutes, int seconds) => minutes > 0
      ? pick('已进行 $minutes 分 $seconds 秒', '$minutes min $seconds s elapsed', '$minutes 分 $seconds 秒経過')
      : pick('已进行 $seconds 秒', '$seconds s elapsed', '$seconds 秒経過');
  String get wifiOtaFailed => pick('升级失败', 'Update failed', '更新に失敗しました');
  String get wifiOtaTimeout => pick('升级超时', 'Update timed out', '更新がタイムアウトしました');
  String get wifiOtaFailHint => pick(
    '请确认设备在线、网络稳定后重新升级',
    'Make sure the device is online with a stable network, then try again.',
    'デバイスがオンラインでネットワークが安定していることを確認して、再度更新してください。',
  );
  String get wifiOtaDone => pick('升级完成', 'Update complete', '更新完了');
  String get wifiOtaWaitReboot => pick('等待设备重启', 'Waiting for the device to restart', 'デバイスの再起動待ち');
  String get wifiOtaWaitRebootTitle => pick('升级完成 · 等待设备重启', 'Update complete · Waiting for restart', '更新完了・再起動待ち');
  String get wifiOtaWaitRebootHint => pick(
    '设备重启后会确认升级结果，并通过消息中心通知您',
    'The result will be confirmed after the device restarts and sent to the message center.',
    '再起動後に結果を確認し、メッセージセンターでお知らせします。',
  );
  String get wifiOtaVerifyingHint => pick(
    '等待设备重启，结果将通过消息中心通知您',
    'Waiting for the device to restart. The result will be sent to the message center.',
    'デバイスの再起動待ちです。結果はメッセージセンターでお知らせします。',
  );
  String get wifiOtaSuccessHint => pick('设备已重启，固件升级成功', 'The device restarted. Firmware updated.', 'デバイスが再起動し、ファームウェアを更新しました');
  String get wifiOtaBusyTip => pick('设备正在升级，请稍候', 'The device is updating. Please wait.', 'デバイスを更新中です。しばらくお待ちください。');
  String get wifiOtaBusyHint => pick(
    '设备已有进行中的升级任务，结果将通过消息中心通知您',
    'An update is already in progress. The result will be sent to the message center.',
    '更新が進行中です。結果はメッセージセンターでお知らせします。',
  );
  String get wifiOtaUpgradeNow => pick('立即升级', 'Update now', '今すぐ更新');
  String get wifiOtaRetry => pick('重新升级', 'Try again', '再度更新');
  String get wifiOtaRecheck => pick('重新检查', 'Check again', '再確認');
  String get wifiOtaFinish => pick('完成', 'Done', '完了');
  String wifiOtaConfirm(String version) => pick(
    '将升级到 $version，升级期间设备会自动重启，请保持设备通电和网络连接',
    'Update to $version? The device restarts during the update. Keep it powered on and connected.',
    '$version に更新します。更新中にデバイスが再起動します。電源とネットワークを維持してください。',
  );
  String get wifiOtaSending => pick('下发中', 'Sending', '送信中');
  String get wifiOtaSendFailed => pick('升级指令下发失败，请重试', 'Failed to send the update. Please try again.', '更新指示を送信できませんでした。再試行してください。');
  String wifiOtaVersionChange(String from, String to) => '$from → $to';
  String wifiOtaTargetVersion(String version) => pick('目标版本 $version', 'Target $version', '目標バージョン $version');

  String wifiMessageCategory(String category) => switch (category) {
    'DEVICE' => pick('设备', 'Device', 'デバイス'),
    'ALARM' => pick('告警', 'Alert', 'アラート'),
    'EXCEPTION' => pick('异常', 'Error', '異常'),
    'BUSINESS' => pick('业务', 'Activity', '利用'),
    _ => pick('消息', 'Message', 'メッセージ'),
  };

  // ── WiFi 设备详情改版（2026-10-29）：功能栏、设备信息、解绑 / 删除 ──
  String get wifiDeviceInfo => pick('设备信息', 'Device info', 'デバイス情報');
  String get wifiShareDevice => pick('分享设备', 'Share device', 'デバイスを共有');
  /// 详情页入口与共享设备页标题（2026-11-05，同小程序）：所有者与接收者都能进；底部按钮仍用 [wifiShareDevice]。
  String get wifiSharedDevice => pick('共享设备', 'Device sharing', 'デバイス共有');
  String get wifiUnbindMessage => pick(
    '解除绑定后，照片将保留，您可以稍后重新绑定电子纸设备。',
    'After unbinding, your photos are kept and you can bind the frame again later.',
    'バインド解除後も写真は保持され、後でフォトフレームを再バインドできます。',
  );
  String get wifiDeleteDeviceMessage => pick(
    '删除设备将清空该设备的云端照片及小程序/APP内的照片，防止隐私泄露；已分享的成员也将同时失去这台设备及其照片。是否确认删除设备？',
    "Deleting the device clears its cloud photos and the photos in the mini program/app to protect your privacy. Members you shared it with also lose the device and its photos. Delete the device?",
    'デバイスを削除すると、プライバシー保護のためクラウドとミニプログラム/アプリ内の写真が消去されます。共有したメンバーもこのデバイスと写真を利用できなくなります。削除しますか？',
  );
  // 原与上面的 getter 同名（10-29 引入，扩展内重名编译不过），2026-11-10 改名
  String wifiCloudPhotosDeleteFailed(String reason) => pick(
    '云端照片删除失败：$reason',
    'Failed to delete cloud photos: $reason',
    'クラウドの写真を削除できませんでした：$reason',
  );
  String wifiRestoreBuiltinFailed(String reason) => pick(
    '恢复内置图片失败：${reason.isNotEmpty ? reason : '无该设备操作权限'}',
    'Failed to restore the built-in images: ${reason.isNotEmpty ? reason : 'no permission for this device'}',
    '内蔵画像を復元できませんでした：${reason.isNotEmpty ? reason : 'このデバイスの操作権限がありません'}',
  );
  // 一键清空（2026-11-09，同小程序 wifi-detail；WiFi 版清的是云端照片并恢复设备内置图片）
  String get wifiClearStep1Message => pick(
    '将清空该设备的云端照片并恢复设备内置图片，同时清空小程序/APP的图库，请谨慎选择是否继续。',
    "This clears the device's cloud photos, restores its built-in images, and also clears the gallery in the Mini Program / App. Please continue with care.",
    'このデバイスのクラウド写真を消去して内蔵画像に戻し、ミニプログラム／アプリのギャラリーも消去します。続行するかどうか慎重にご判断ください。',
  );
  String get wifiClearStep2Message => pick(
    '我已阅读并了解此操作的结果，确认继续。',
    'I have read and understood the consequences and want to continue.',
    'この操作の結果を理解した上で、続行します。',
  );

  // ── TF 卡设置（2026-10-29） ──
  String get wifiTfSettingsTitle => pick('TF卡设置', 'TF card settings', 'TFカード設定');
  String get wifiTfCapacity => pick('TF卡容量', 'TF card storage', 'TFカード容量');
  String get wifiTfPlay => pick('TF卡播放', 'Play from TF card', 'TFカード再生');
  String get wifiTfTip => pick(
    '开启后设备将进入本地模式，无法进行APP投屏和取消本地模式，如需恢复请将设备重新入网。',
    'Once enabled, the device enters local mode: you cannot cast from the app or turn local mode off here. To restore it, set up the device network again.',
    '有効にするとデバイスはローカルモードになり、アプリからのキャストやローカルモードの解除はできません。復旧するにはデバイスのネットワークを再設定してください。',
  );
  String get wifiTfConfirmTitle => pick('开启TF卡播放', 'Play from TF card', 'TFカード再生を有効にする');
  String get wifiTfConfirmMessage => pick(
    '开启后设备将断开网络进入本地模式，无法进行APP投屏，也无法在APP取消本地模式；如需恢复，请在设备上重新入网。确认开启？',
    'The device will disconnect and enter local mode. You cannot cast from the app or turn local mode off in the app; to restore, set up the network on the device again. Enable it?',
    'デバイスはネットワークから切断されローカルモードになります。アプリからのキャストやアプリでの解除はできません。復旧するにはデバイスでネットワークを再設定してください。有効にしますか？',
  );
  String get wifiTfOpen => pick('开启', 'Enable', '有効にする');
  String get wifiTfChecking => pick('检查设备', 'Checking device', 'デバイスを確認中');
  String get wifiTfSwitching => pick('切换中', 'Switching', '切り替え中');
  String get wifiTfNoCard => pick('设备未插TF卡，无法开启', 'No TF card in the device', 'TFカードが挿入されていないため有効にできません');
  String get wifiTfUnknownCard => pick('未检测到TF卡，请稍后重试', 'No TF card detected. Please try again later.', 'TFカードを検出できません。しばらくしてからお試しください');
  String get wifiTfNotOnline => pick('设备不在线，无法开启', 'The device is not online', 'デバイスがオンラインでないため有効にできません');
  String get wifiTfUpgrading => pick('设备升级中，请稍后', 'The device is upgrading. Please wait.', 'デバイスはアップグレード中です。しばらくお待ちください');
  String get wifiTfNoPermission => pick('无该设备操作权限', 'No permission for this device', 'このデバイスを操作する権限がありません');
  String get wifiTfOpenFailed => pick('开启失败，请稍后重试', 'Failed to enable. Please try again later.', '有効にできませんでした。しばらくしてからお試しください');
  String get wifiTfAccepted => pick('设备已切换，即将进入本地模式', 'Switched. The device is entering local mode.', '切り替えました。まもなくローカルモードになります');
  String wifiTfRejected(Object? result) => pick('设备拒绝切换（result=$result）', 'The device refused (result=$result)', 'デバイスが拒否しました（result=$result）');
  String get wifiTfNoResponse => pick('设备未响应，请稍后重试', 'The device did not respond. Please try again later.', 'デバイスが応答しません。しばらくしてからお試しください');
  String get wifiTfRestoreHint => pick(
    '如需恢复联网，请在设备上重新入网',
    'To go back online, set up the network on the device again',
    'オンラインに戻すには、デバイスでネットワークを再設定してください',
  );

  // ── 分享设备（2026-10-29，简化版：微信小程序卡片） ──
  String get wifiShareOwner => pick('所有者', 'Owner', 'オーナー');
  String get wifiShareShared => pick('已分享', 'Shared with', '共有中');
  String get wifiShareEmpty => pick('暂未分享给其他人', 'Not shared with anyone yet', 'まだ誰とも共有していません');
  String wifiShareJoinedAt(String time) => pick('加入时间 $time', 'Joined $time', '参加日時 $time');
  String get wifiShareRemove => pick('移除', 'Remove', '削除');
  String get wifiShareRemoveTitle => pick('移除成员', 'Remove member', 'メンバーを削除');
  String wifiShareRemoveMessage(String name) => pick(
    '移除后「$name」将不能再使用这台设备，确认移除？',
    '"$name" will no longer be able to use this device. Remove?',
    '「$name」はこのデバイスを使用できなくなります。削除しますか？',
  );
  String get wifiShareRemoveSelfMessage => pick(
    '移除后你将不能再使用这台设备，确认移除？',
    'You will no longer be able to use this device. Remove?',
    '削除するとこのデバイスを使用できなくなります。削除しますか？',
  );
  String get wifiShareMe => pick('我', 'Me', '自分');
  // 分享卡片封面（2026-11-04 同小程序 share-card）
  String get wifiShareCardTag => pick('设备共享邀请', 'Device sharing invite', 'デバイス共有の招待');
  String get wifiShareCardButton => pick('点击接受邀请', 'Tap to accept', 'タップして招待を承認');
  String get wifiShareRemoved => pick('已移除', 'Removed', '削除しました');
  String get wifiShareRemoving => pick('移除中', 'Removing', '削除中');
  String get wifiShareUnavailable => pick('暂时无法分享，请稍后重试', 'Sharing is not available right now. Please try again later.', '現在共有できません。しばらくしてからお試しください');
  String get wifiShareTip => pick(
    '把链接发给对方，对方用 BoltStar App 打开并接受后即可共用这台设备',
    'Send the link. Once they open it with the BoltStar app and accept, they can use this device too.',
    'リンクを送信し、相手が BoltStar アプリで開いて承認するとこのデバイスを共用できます',
  );
  String wifiShareCardTitle(String owner, String device) => pick(
    '${owner.isNotEmpty ? owner : '好友'}邀请你共用电子纸设备「$device」',
    '${owner.isNotEmpty ? owner : 'A friend'} invited you to share the frame "$device"',
    '${owner.isNotEmpty ? owner : '友だち'}がフォトフレーム「$device」の共用に招待しています',
  );
  String get wifiShareFailed => pick('分享失败，请稍后重试', 'Sharing failed. Please try again later.', '共有に失敗しました。しばらくしてからお試しください');

  // ── 分享链接（2026-11-12：分享改发 H5 链接，接受在 App 里完成） ──
  /// Android 系统分享选择器标题（2026-11-12 起点「分享设备」直接调系统分享面板）
  String get wifiShareSheetTitle => pick('分享设备', 'Share device', 'デバイスを共有');
  String get wifiAcceptPageTitle => pick('设备分享', 'Device sharing', 'デバイス共有');
  String get wifiAcceptInvalid => pick('分享链接无效', 'Invalid sharing link', '共有リンクが無効です');
  String get wifiAcceptExpired => pick('分享链接已过期', 'Sharing link expired', '共有リンクの有効期限が切れています');
  String get wifiAcceptReshare => pick('请让对方重新分享设备给你。', 'Please ask the owner to share the device again.', 'オーナーにもう一度共有してもらってください。');
  String wifiAcceptDesc(String owner) => pick(
    '${owner.isNotEmpty ? owner : '好友'} 邀请你共用这台电子纸设备，接受后可在设备列表中直接使用，无需配网。',
    '${owner.isNotEmpty ? owner : 'A friend'} invited you to share this frame. After accepting, it appears in your device list. No setup needed.',
    '${owner.isNotEmpty ? owner : '友だち'}からこのフォトフレームの共用に招待されました。承認するとデバイス一覧ですぐに使えます（ネットワーク設定不要）。',
  );
  String get wifiAcceptButton => pick('接受', 'Accept', '承認');
  String get wifiAcceptChecking => pick('校验中…', 'Checking…', '確認中…');
  String get wifiAcceptProcessing => pick('处理中…', 'Processing…', '処理中…');
  String get wifiAcceptLater => pick('暂不接受', 'Not now', '今はしない');
  String get wifiAcceptBackHome => pick('返回首页', 'Back to home', 'ホームに戻る');
  String get wifiAcceptCheckFailed => pick('暂时无法校验分享链接，请稍后重试', 'Unable to verify the link right now. Please try again later.', '現在リンクを確認できません。しばらくしてからお試しください');
  String get wifiAcceptOwn => pick('这是你分享出去的设备', 'This is a device you shared', 'これはあなたが共有したデバイスです');
  String get wifiAcceptExists => pick('设备已在你的设备列表中', 'This device is already in your list', 'このデバイスはすでに一覧にあります');
  String get wifiAcceptDone => pick('已加入，可以使用这台设备了', 'Joined. You can use this device now.', '参加しました。このデバイスを使えます');
  String get wifiAcceptFailed => pick('加入失败，请稍后重试', 'Failed to join. Please try again later.', '参加に失敗しました。しばらくしてからお試しください');

  // ── 优雅刷新升级（2026-11-13，原名渲染固件管理；同小程序 wifi-fpga / wifi-ota?mode=fpga）──
  String get wifiFpgaManage => pick('优雅刷新升级', 'Smooth refresh update', 'スムーズリフレッシュ更新');
  String get wifiFpgaNone => pick('暂无可用的优雅刷新版本', 'No smooth refresh update available', '利用できるスムーズリフレッシュ更新はありません');
  String get wifiFpgaNoneHint => pick('后台发布新版本后会在这里提醒您', "You'll be notified here when a new version is released.", '新しいバージョンが公開されるとここでお知らせします。');
  String get wifiFpgaInvalidUrl => pick('该版本固件地址无效，暂时无法安装', 'This version has an invalid firmware address', 'このバージョンのファームウェアアドレスが無効です');
  String get wifiFpgaTitle => pick('优雅刷新升级', 'Smooth refresh update', 'スムーズリフレッシュ更新');
  String wifiFpgaInstallTitle(String version) => pick('安装优雅刷新固件 $version', 'Install smooth refresh firmware $version', 'スムーズリフレッシュファームウェア $version をインストール');
  String get wifiFpgaAvailableHint => pick(
    '安装期间设备会自动重启，请保持设备通电和网络连接',
    'The device restarts during installation. Keep it powered on and connected.',
    'インストール中にデバイスが再起動します。電源とネットワークを維持してください。',
  );
  String get wifiFpgaRunningTitle => pick('设备正在安装优雅刷新固件', 'Installing smooth refresh firmware', 'スムーズリフレッシュファームウェアをインストール中');
  String get wifiFpgaRunningHint => pick(
    '安装期间请保持设备通电和网络连接，可离开本页，进度不受影响',
    'Keep the device powered on and connected. You can leave this page; installation continues.',
    'インストール中は電源とネットワークを維持してください。このページを離れても進行します。',
  );
  String get wifiFpgaDone => pick('安装完成', 'Installation complete', 'インストール完了');
  String get wifiFpgaFailed => pick('安装失败', 'Installation failed', 'インストール失敗');
  String get wifiFpgaTimeout => pick('安装超时', 'Installation timed out', 'インストールがタイムアウトしました');
  String get wifiFpgaInstallNow => pick('立即安装', 'Install now', '今すぐインストール');
  String get wifiFpgaRetry => pick('重新安装', 'Install again', '再インストール');
  String get wifiFpgaIntro => pick('版本简介', 'Description', 'バージョン説明');
  String wifiFpgaConfirm(String version) => pick(
    '将安装优雅刷新固件 $version，安装期间设备会自动重启，请保持设备通电和网络连接',
    'Install smooth refresh firmware $version? The device restarts during installation. Keep it powered on and connected.',
    'スムーズリフレッシュファームウェア $version をインストールします。インストール中にデバイスが再起動します。',
  );
  String get wifiFpgaSuccessHint => pick('设备已重启，优雅刷新固件安装成功', 'The device restarted. Smooth refresh firmware installed.', 'デバイスが再起動し、インストールに成功しました');
  String get wifiFpgaWaitRebootTitle => pick('安装完成 · 等待设备重启', 'Installed · Waiting for restart', 'インストール完了・再起動待ち');
  String get wifiFpgaWaitRebootHint => pick(
    '设备重启后会确认安装结果，并通过消息中心通知您',
    'The result will be confirmed after the device restarts and sent to the message center.',
    'デバイスの再起動後に結果を確認し、メッセージセンターでお知らせします。',
  );
  /// 4047：POST /api/device/ota（type=fpga）当日升级次数用完。
  String get wifiFpgaLimit => pick('今日升级次数已达上限', "You've reached today's upgrade limit", '本日のアップデート回数の上限に達しました', '今日升級次數已達上限');
}
