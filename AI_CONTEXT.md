# Project Context

> Audience: future AI assistants working on this repository.
>
> Last verified: 2026-07-30
>
> Evidence rule: use source code and CodeGraph for current implementation facts, Active documents
> for product/protocol/manual decisions, and Historical documents only for traceability. Anything not
> established by repository evidence is marked 「待确认」.

## Project Overview

BoltStar is a Flutter mobile application for operating smart photo frames. The current repository is
connected to the real BoltFox backend and real BLE devices; it is not a local-data prototype.

The product currently covers:

- email registration/login, WeChat mobile login, profile maintenance, logout, and account deletion;
- frame discovery, binding, identity verification, connection, slideshow settings, storage clearing,
  unbinding, and OTA;
- camera/gallery selection, multi-image preview and editing, server-side six-color frame conversion,
  BLE image transfer, and backend record updates;
- gallery, casting history, FAQ/operation guides, and Simplified Chinese, Traditional Chinese,
  English, and Japanese content;
- BLE engineering diagnostics, an in-app iOS transfer performance self-test, and Android crash
  evidence capture;
- an implemented AI chat/image-enhancement subsystem with per-user AI-service consent and a
  multilingual legal page; since 2026-08-19 its production entry is open (`kAiEntryEnabled=true`,
  matching the mini program), with the flag kept only for staged rollback and the debug entry kept
  for debug builds;
- an official-gallery module (categories, waterfall list, detail, favorites) whose entry also moved
  into the bottom tab bar on 2026-08-19 (`kGalleryEntryEnabled=true`), replacing the former row
  under "Mine -> Services and help".

The declared product release targets are Android and iOS. The Web, Windows, macOS, and Linux
directories are Flutter-generated shells and are not current product release targets.
OpenHarmony/HAP is not integrated.

## Tech Stack

### Application

- Flutter application with Dart SDK constraint `^3.11.5`.
- Package/application name: `BoltStar`; repository version: `1.0.0+1`.
- Flutter channel recorded by `.metadata`: `stable`.
- Maintained toolchain: Flutter 3.44.6 stable / Dart 3.12.2. On 2026-10-19, the five SDK-pinned lock versions drifted by `960d2f3` are intentionally restored to the approved `a84ea3f` resolution; 127 locked packages pass enforced resolution and Android release compilation. Keep exact lock versions, not a deleted or widened lockfile; see `docs/runbooks/BUILD_RELEASE.md` section 〇.6a for verification and remaining test/iOS limits.
- `android/build/` is generated output ignored by `android/.gitignore`; its HTML problems report is no longer versioned. Keep generated reports and APKs local, not in source commits.
- State is owned at the application root through the shared `PhotoFrameState` and `BleController`;
  the project does not declare a third-party state-management framework.
- UI uses Flutter Material/Cupertino components and `flutter_localizations`.
- Static analysis uses `flutter_lints ^6.0.0`.

### Main Dart dependencies

| Dependency | Declared version | Purpose |
| --- | --- | --- |
| `flutter_blue_plus` | `^2.3.8` | BLE scanning, GATT connection, MTU, writes, and notifications |
| `http` | `^1.2.2` | BoltFox (including dithering frames) and AI HTTP calls |
| `http_parser` | `^4.0.2` | Explicit multipart media types |
| `crypto` | `^3.0.6` | Lowercase 32-character MD5 for password-compatible requests |
| `image_picker` | `^1.1.2` | Camera and gallery source selection |
| `image_picker_android` | `^0.8.13+17` | Enables Android system Photo Picker for all gallery entry points |
| `image_picker_platform_interface` | `^2.11.1` | Access to the registered picker implementation during startup configuration |
| `image` | `4.9.1` | Isolate-side crop/resize and JPEG encoding |
| `cached_network_image` | `^3.4.1` | Memory/disk-backed network image display |
| `flutter_cache_manager` | `^3.4.1` | Explicit disk cache cleanup |
| `shared_preferences` | `^2.3.2` | Lightweight local settings and BLE tuning persistence |
| `fluwx` | `^6.0.0` | WeChat mobile-app authorization |
| `package_info_plus` | `^10.2.1` | Installed application version |
| `url_launcher` | `^6.3.0` | Browser/store navigation |
| `image_cropper` | `^12.2.1` | Still declared and registered natively, but not used by the current cast preview flow |

`pubspec.lock` currently resolves packages through `https://pub.flutter-io.cn`.

### Android

- Application ID and namespace: `com.boltfox.boltstar`.
- Android Gradle Plugin `8.11.1`, Kotlin Android plugin `2.2.20`, Gradle `8.14`.
- Java/Kotlin JVM target: 17.
- `compileSdk`, `minSdk`, and `targetSdk` are inherited from the installed Flutter toolchain rather
  than fixed to numeric values in the repository.
- Native code is Kotlin. It provides the Flutter device method channel, a BLE connected-device
  foreground service, wake-lock lifetime handling, and Android crash logging.
- `BleNativeProbe.kt` and its one-line `MainActivity` registration are **temporary**: a native
  versus `flutter_blue_plus` connection A/B probe reachable only from the hidden performance
  self-test page. It is not part of the production connection path and is deleted together with
  `lib/src/device/ble/ble_ab_benchmark.dart` and the self-test page card once the comparison is
  decided. Removal checklist: `docs/history/2026-07/2026-07-30-安卓原生连接AB对比.md`.
- The main manifest declares version-specific Bluetooth permissions, camera, network,
  foreground-service, wake-lock, and notification permissions. It deliberately does not declare
  `READ_MEDIA_IMAGES`, `READ_MEDIA_VISUAL_USER_SELECTED`, or `READ_EXTERNAL_STORAGE`.
- `main()` enables `ImagePickerAndroid.useAndroidPhotoPicker` before `runApp()`. Gallery and avatar
  selection receive URI access only for user-selected images and must not be preceded by a
  photo-library permission request.
- The Android renderer is deliberately kept on a compatibility path:
  `EnableImpeller=false` plus `ImpellerBackend=opengles`, due to recorded Vulkan-driver crashes on
  some devices. Do not remove these flags without release-device regression evidence.

### iOS

- Deployment target: iOS 13.0.
- CocoaPods-based Flutter integration; native code is Swift.
- The device method channel is also implemented by `Runner/AppDelegate.swift`.
- Runner Bundle ID: `com.boltfox.boltstar` in Debug/Profile/Release.
- iOS star purchases use the original StoreKit bridge and traditional Base64 app receipts.
  `features/star/apple_iap.dart` coordinates persistent pending transactions and account isolation;
  verification submits receiptData/orderNo/transactionId; finish follows matching receipt, paid
  business order and balance delivery checks. The latest Swagger request/response DTO is verified;
  delivery semantics,
  idempotency and iOS sandbox testing remain to be confirmed. Current contract:
  `docs/integration/IOS_IN_APP_PURCHASE.md`. Product preflight diagnostics print the selected SKU,
  runtime bundle ID/payment permission, StoreKit returned/invalid product IDs and sanitized native
  error domain/code/message. The confirmation page shows/copies the current query and full redacted
  error at its bottom in debug/profile builds; since 2026-10-22 release builds (store and
  TestFlight) hide the whole diagnostics panel (including sandbox reset and the receiptData switch)
  and the controller keeps no diagnostic lines. Console printing is debug-only. Since 2026-10-16, the same panel also shows current-user purchase/receipt/verification/
  delivery diagnostics (160-entry in-memory bound, cleared on account changes, no UUID/login
  payloads). Verification stages retain raw receipt/response data for integration; since 2026-10-22
  a default-off receiptData switch controls page display and copying without altering submitted bytes.
  The panel lists newest entries first; copy takes only the newest entries up to 8,000 characters
  (newest always whole) and says how many were copied.
  Clipboard failures/timeouts show feedback. Verification-scoped HTTP diagnostics show host/path,
  status/retCode, transport failure and duration without query/headers/body. Since 2026-10-22 the
  delivery order-query line also carries the raw getPayQuery payState/payNo/exceptionMsg, or the
  query error type/code/message, with unchanged paid rule (payState=1). Passive local receipt
  reads are bounded; only explicit manual retry may refresh a missing receipt once. A queued manual
  retry retains its intent and is cleared on account changes. Pending purchases always have a verification-only retry action; since 2026-10-23 the purchase page
  greys the button as “处理中…” while processing and only unlocks “重新确认支付” after 15 s without a
  result, with one stable note per state, and the success dialog is driven by
  `unannouncedCredit/takeCredit()` (credited in this process, shown once) instead of `phase`. Likewise, when the Apple
  payment sheet started in this process comes back canceled/failed (user closed it, Face ID / password failed), the page
  shows a “支付失败，请重新支付” dialog once via `unannouncedFailure/takeFailure()` (zh/zh-Hant/en/ja) and stays open. Since 2026-10-23 the purchase
  page no longer shows the new-order note or button; `buy(newOrder: true)` and its guard remain in
  the controller with no UI entry. A new order is blocked by any native queued/requested entry
  or local transaction/verification evidence; unmatched unverified records are retained with
  supersededBy and can recover late transactions without completing the new order's UI. Failed
  price queries explicitly display price unavailable. The new behavior and Swift changes still
  require iOS compilation and device acceptance; screenshots establish an earlier sandbox purchase
  success, not successful backend delivery or the cause of the current incomplete order.
- Since 2026-10-20, the purchase diagnostics panel has a confirmation-gated sandbox reset
  action in all build modes, enabled only for a native sandboxReceipt location. It discards
  eligible current-product test transactions and local placeholders, archives the current
  user's recovery mappings, and protects known other-account transactions. Production/unknown
  environments and active/deferred payments are refused. Success requires an empty native queue
  and saved local archive; it does not grant stars or delete backend orders. Ordinary purchases
  now check the queue before order creation. Source/state diagnostics distinguish StoreKit,
  request placeholders and retained failures. Swift compilation and device acceptance remain
  pending; see docs/history/2026-10/2026-10-20-ios-iap-sandbox-reset.md.
- `UIBackgroundModes` contains `bluetooth-central`.
- Bluetooth, photo-library, camera, and location usage descriptions are present.
- The WeChat URL Scheme and mobile AppID are fixed to `wx4cf0c5f38a70d0bc`; the Universal Link
  remains a build/external-platform input. See the setup and release runbooks.
- `Runner/SceneDelegate.swift` overrides `scene:openURLContexts:` and forwards the URLs back to the
  `UIApplicationDelegate` chain: fluwx declares `FlutterSceneLifeCycleDelegate` conformance but only
  implements the Universal Link scene event, and the engine's app-delegate fallback deliberately
  skips scene-conforming plugins — so the WeChat URL Scheme callback reaches neither chain.
  `Info.plist` sets `FlutterDeepLinkingEnabled=false` for the same reason: this app routes only
  named routes through `AppRoutes.onGenerateRoute` and must not receive external URLs as route
  names. See `docs/integration/WECHAT_LOGIN_SETUP.md` §9.5.
- Android-style persistent crash-file capture is not implemented on iOS. BLE performance diagnostics
  keep a bounded in-memory log for the hidden self-test page.

### Environment status

- **Toolchain baseline: Flutter 3.44.6 stable (Dart 3.12.2). Do not upgrade Flutter, dependencies,
  or build environment settings unless proven necessary, and never commit changes a local toolchain
  produced on its own** (project owner, 2026-09-21). Rules and procedure:
  `docs/runbooks/BUILD_RELEASE.md` §〇.6–〇.7; agent rule in `AGENTS.md`.
- **2026-09-18 upgrade, being rolled back:** `219ad59` (iOS build configuration, done on Flutter 3.47)
  added `dependency_overrides: objective_c: 9.6.0`, re-resolved the lock (`meta 1.19.0`), raised the
  iOS deployment target 13.0 → 15.0 and set `enable-swift-package-manager: false`, which made `main`
  need 3.47 (`objective_c 9.6.0 → code_assets ^2.0.0 → hooks 2.2.0 → record_use ^1.0.0 →
  meta ^1.19.0` vs 3.44's `flutter_test` pin `meta 1.18.0`). Verified 2026-09-21 that none of it was
  necessary (the pin only dodged `objective_c 9.6.1` — non-existent `Architecture.arm64e`, broke all
  iOS/macOS builds, dart-lang/native#3640, since retracted — which only a 3.47 machine could select;
  every pod needs iOS ≤ 13.0; SwiftPM is on by default in 3.44; July's iOS release builds used 3.44
  with `objective_c 9.4.1`). **Dependency part rolled back in `a84ea3f`** (override removed, lock
  restored to `meta 1.18.0` / `objective_c 9.4.1`; the 14 SDK-pinned packages match 3.44.6). **iOS part
  (deployment target 13.0, SwiftPM switch, `pod install`, device check) pending, assigned to ltt**, who
  must switch to 3.44.6 before pulling. The Windows `Could not delete …flutter_tools\gradle\build\
  kotlin\compileKotlin\cacheable\caches-jvm` build failure is a machine-side file lock (leftover
  Kotlin/Gradle daemon, IDE or antivirus); fix per runbook「一、Android」, not in the project.
- Android/iOS signing material, the WeChat AppSecret, and the iOS Universal Link are intentionally
  external to source control. The non-secret mobile AppID is fixed in source.

## Architecture Overview

BoltStar uses a feature-first Flutter layout with small cross-cutting application, state, network,
device, route, localization, and shared-infrastructure layers.

```text
main.dart
  -> BoltStarApp
       -> PhotoFrameState
       -> BleController
       -> lifecycle / routing / localization
       -> AppShell
            |-> HomePage
            `-> MinePage

UI / PhotoFrameState
  |-> BoltFoxApi -> ApiClient -> BoltFox backend
  |-> DitheringApi -> ApiClient -> BoltFox /Client/Basic/imageDitheringBinDownload (six-color frame)
  |-> BoltStarAiApi ----------> independent AI service
  `-> BleController
        -> FrameBleClient
          -> FrameProtocol / FrameDeviceProtocol
            -> flutter_blue_plus / platform-native support
```

Architectural boundaries:

- `BoltStarApp` creates and owns the shared state/controller and observes application lifecycle.
- `PhotoFrameState` is the UI-facing business facade for session, profile, devices, gallery, casting
  records, FAQ, and stateful backend actions.
- `BleController` is the only shared physical-device session facade. Pages must not create their own
  long-lived `FrameBleClient`.
- `FrameBleClient` owns GATT discovery, notifications, command serialization, MTU/chunk sizing,
  image packet windows, cumulative ACK handling, retries, and transfer telemetry.
- `ServerImageProjectionService` coordinates backend record upload, dithering-frame conversion, BLE transfer,
  rollback, and result reporting.
- Named routes live in `AppRoutes`; parameter-heavy flows may use `AppPageRoute` directly. Routing
  should dispatch pages, not absorb connection, deletion, permission, or OTA business rules.
- BoltFox and BoltStar AI have different authentication and response contracts and must remain
  separate service abstractions. Since 2026-10-23 dithering is a BoltFox endpoint returning a binary
  body, reached through `ApiClient.postMultipartForBytes` (same common params and user token).

## Directory Structure

```text
.
|-- AI_CONTEXT.md             # This AI-oriented current-context document
|-- AGENTS.md                 # Repository-level AI execution and CodeGraph rules
|-- lib/
|   |-- main.dart             # Process entry and early cache/tuning initialization
|   `-- src/
|       |-- app/              # Root app widget and theme
|       |-- device/           # BLE controller, client, protocol, identity, lease, OTA
|       |-- features/         # Product domains and their presentation/flow code
|       |-- network/          # HTTP clients, APIs, DTO parsing, session, exceptions
|       |-- routes/           # Route registration
|       |-- shared/           # Localization, reusable widgets, permissions, caches, temp files
|       |-- native_device_api.dart
|       `-- state.dart        # Shared application/business state facade
|-- assets/                   # Product images and battery assets
|-- test/                     # Dart/Flutter unit and widget tests
|-- android/                  # Android host, permissions, signing, service, and crash logging
|-- ios/                      # iOS host, CocoaPods, entitlements, URL schemes, and permissions
|-- web/ windows/ macos/ linux/
|                             # Generated shells, not current release targets
`-- docs/
    |-- README.md             # Documentation index, lifecycle, and maintenance policy
    |-- PROJECT_OVERVIEW.md   # Human-readable active project overview
    |-- architecture/         # Current architecture/protocol decisions
    |-- integration/          # External and cross-client integration knowledge
    |-- runbooks/             # Build, release, and diagnostic procedures
    |-- content/              # User-facing multilingual source content
    |-- generated/            # Generated/platform-provided documentation
    `-- history/YYYY-MM/      # Frozen audits, ledgers, and change records
```

Inside `lib/src/features/`, the current domains are `account`, `ai`, `cast`, `devices`, `gallery`,
`guide`, `home`, `mine`, `settings`, and `shell`. There is no separate `features/album` or
`features/demo` domain.

## Core Modules

| Module | Responsibility | Key files |
| --- | --- | --- |
| Bootstrap and app root | Early initialization, splash/root transition, session restoration, lifecycle observation, shared state/controller ownership, theme, force-update and crash prompts | `lib/main.dart`, `lib/src/app/bolt_star_app.dart`, `lib/src/app/app_theme.dart` |
| Shared business state | Session/profile, devices, selected target, gallery, casting records, FAQ, user actions, API error mapping, session-expiry reset | `lib/src/state.dart` |
| Routing and shell | Named route dispatch and two-tab Home/Mine shell. Since 2026-08-19 each tab draws a four-slot bottom bar (Home / AI / Official Gallery / Mine); only Home and Mine are tabs, the middle two push routes | `lib/src/routes/app_routes.dart`, `lib/src/features/shell/presentation/` |
| Network core | Common BoltFox parameters, token/session state, response parsing, uploads, exceptions, API row parsing | `lib/src/network/api_client.dart`, `api_session.dart`, `api_rows.dart`, `api_exception.dart` |
| BoltFox API | Account, product, user-device, gallery, casting-record, version, and upload endpoints | `lib/src/network/boltfox_api.dart` |
| Dithering and AI | Binary dithering frames from BoltFox `/Client/Basic/imageDitheringBinDownload` (third-party seekink and `getXTYUserToken` retired 2026-10-23) and independent BoltStar AI calls | `lib/src/network/dithering_api.dart`, `lib/src/network/boltstar_ai_api.dart` |
| BLE session and protocol | Permissions, scan, one-session ownership, full-ID verification, GATT commands, image transfer, ACK/retry behavior, connection lease, performance tuning, OTA | `lib/src/device/ble_controller.dart`, `lib/src/device/ble/device_ble.dart`, `lib/src/device/ble/frame_protocol.dart`, `lib/src/device/frame_device_protocol.dart`, `lib/src/device/serial_match.dart`, `lib/src/device/device_identity_registry.dart`, `lib/src/device/ble_connection_lease.dart`, `lib/src/device/ble/ota_ble.dart` |
| Device feature | Bind/search/found/not-found flows, list/detail, carousel, clear, unbind, OTA, BLE debug, and performance diagnostics | `lib/src/features/devices/` |
| Cast feature | Source selection, persistent preview editor, strict device-resolution export, backend conversion, BLE projection, progress/results, recast | `lib/src/features/cast/` |
| Account feature | Email/WeChat auth, registration, password/email/profile maintenance, local email history | `lib/src/features/account/` |
| Gallery feature ("My Album") | Successfully cast photos grouped by device (source: cast records with `deviceUploadState:1`), device filtering, batch recast, and delete (device slot + album record + source cast record). Merged from the former "Device Photos" and "Casting" entries on 2026-08-04 | `lib/src/features/gallery/` |
| Home and Mine | Primary product entry points, selected-device summary, account statistics, navigation cards | `lib/src/features/home/`, `lib/src/features/mine/` |
| Settings and guide | Language, legal documents, version/update, logout/deletion, FAQ pagination and HTML-subset rendering | `lib/src/features/settings/`, `lib/src/features/guide/`, `lib/src/shared/l10n/` |
| AI feature | Sessions, chat history, up to four public image URLs, image compression/upload/enhancement, localized error mapping, and per-user/version consent gating before requests | `lib/src/features/ai/`, `lib/src/network/boltstar_ai_api.dart`, `lib/src/shared/ai_service_consent.dart` |
| WiFi version (`main-wifi` branch only) | WiFi frames never talk to the phone after provisioning. Bound records are WiFi vs BLE **only** by the API field `versionType` (1 = BLE, 2 = WiFi; `DeviceItem.isWifi`, 2026-11-14, see `docs/history/2026-11/2026-11-14-wifi-by-version-type.md`), never by product `broadcastId`. Search lists them next to BLE frames (`IJ_*` broadcast templates), BluFi provisioning (FFFF/FF01/FF02) hands the device Wi-Fi + MQTT settings, then status, projection and push go through the separate IoT service (`{code,msg,data}`, 503 never logs out). Since 2026-10-28 (protocol V1.4 + server feedback): projection ends when the upload returns (`refresh=false` for all but the last photo, album record written per photo, optional add-to-slideshow), plus slideshow (max 100 photos), sleep, message-center pages, sleeping/shutdown states and page-level `device.status` subscriptions (`WifiWatch`). Since 2026-10-29: `LOCAL_TF` local mode (TF card playback via `play-tf` + WS `command.result`, remote actions only toast), unknown status values degrade to unknown, cast pickers drop offline/local/unknown Wi-Fi frames (AI chat now casts to Wi-Fi frames), redesigned detail page (device info page, TF card page, owner-only share list and delete; delete clears cloud photos then the record), owner flags on `addUserProduct`, and a simplified share that sends a WeChat mini-program card (needs `WECHAT_MINI_PROGRAM_USERNAME`). Mirrors the mini program `main-wifi`; see `docs/history/2026-10/2026-10-27-wifi-version-sync.md`, `docs/history/2026-10/2026-10-28-wifi-v14-sync.md` , `docs/history/2026-10/2026-10-29-wifi-tf-local-detail-share-sync.md` and `docs/history/2026-10/2026-10-29-wifi-full-alignment.md` (projection `type` from the product `screenType`, Wi-Fi `renderMode`, processing-phase progress, keep-screen-on while provisioning, background unsubscribe; only the mini program's dev-only IoT debug card is not ported; the log overlay was ported on 2026-11-12, see below). Since 2026-11-03 (`docs/history/2026-11/2026-11-03-wifi-ota-and-mini-sync.md`): Wi-Fi firmware OTA (`wifi_ota.dart` + `WifiOtaPage`, detail-page entry with red dot / 「升级中」, local `ota_inflight:{deviceNo}` record, 3 s polling + WS `ota.result`), slideshow-running badge (`WifiSlideshowStore`), device ID / screen size rows in the detail menu, gallery records filtered by `deviceId` when a device is selected, share `joinTime`, OTA messages. Since 2026-11-04 (`docs/history/2026-11/2026-11-04-wifi-share-link-expiry.md`): the share card carries `t` = server timestamp from `getCurrentTime`, fetched at share time (no timestamp → no share); the mini-program accept page validates it with `chkTimeValid` and treats cards without `t` as invalid. Since 2026-11-10 (`docs/history/2026-11/2026-11-10-wifi-mini-sync-1104-1109.md`, mini program 11-04~11-09): slideshow is server-driven (`timeZone` required, `wifi_time_zone.dart` guesses from the UTC offset, simple-mode toggle, weekday / weekend / anniversary cards, photo picker sheet, no play-first after save); delete device calls `restore-builtin` and the detail page gains owner-only 一键清空 (sleep entry hidden); messages send `lang` and show server title / content; share members honour `isCanDel`, receivers see「我」, the WeChat card gets a drawn cover (`wifi_share_card.dart`); Wi-Fi / BLE result pages get continue / retry + back-home buttons and per-photo status lists (BLE via `onItemStage`); cast pickers list every bound device with status; `shared/tap_guard.dart` debounces cast entries; My Devices uses Wi-Fi / BLE tabs (removed 2026-12-11: one list, online first); gallery pages 21 records at a time and attributes shared-member photos to the current device. Since 2026-11-10 (`docs/history/2026-11/2026-11-10-wifi-restore-builtin-scene.md`): `restore-builtin` takes an optional `scene`; 一键清空 sends `DELETE_ALL_PHOTOS` (delete device sends none), and the gallery calls it with `DELETE_ALL_PHOTOS` after deleting every Wi-Fi photo of the device (all loaded and selected, records and cloud both succeeded). Since 2026-11-10 (`docs/history/2026-11/2026-11-10-bind-radar-fixed-size.md`): the bind flow radar keeps the searching page's 280×280 box in every state (found page no longer shrinks it for the list after scanning stops), and found / not-found use the mini program's `device_found_art.png` / `device_not_found_art.png` instead of painted radars. Since 2026-11-12 (`docs/history/2026-11/2026-11-12-device-tab-share-debug-log.md`): tapping a home device card opens My Devices on that device's Wi-Fi / BLE tab (`MyDevicesTab` route argument, treated as user-chosen; since 2026-12-11 the card opens the device detail directly and the tabs are gone); a global debug-log overlay (`shared/debug_log.dart` hooks `debugPrint`, 500 lines in memory, secrets redacted; `shared/widgets/debug_log_overlay.dart` on `MaterialApp.builder`, bottom-left 「日志 N」 pill with copy / clear) plus `[IoT]` / `[WS]` trace lines and `[HTTP]` logs whenever it is on — gate `APP_DEBUG_TOOLS`, default on since 2026-11-12 including release / TestFlight builds (store builds must pass `APP_DEBUG_TOOLS=false`; test builds also append the share-blocking reason to the toast); the share button is greyed whenever the build lacks `WECHAT_MINI_PROGRAM_USERNAME` (front-end config, not backend), and the share page logs the blocking reasons. Since 2026-11-12 (`docs/history/2026-11/2026-11-12-wifi-share-h5-app-side.md`): sharing sends the H5 invite link `https://iot.boltfox.cn/h5/share.html?d&p&u&n&o&t` (`WifiShareLink.h5Url`; no mini-program ID needed, `wifi_share_card.dart` removed); the page opens `boltstar://share/accept`, received by Android `ShareLinkActivity` / iOS `SceneDelegate` (`ShareLinkStore`) and read via `consumeShareLink` into `WifiShareInbox`, and the root app opens `WifiShareAcceptPage` (chkTimeValid, own-share / already-bound checks, `addUserProduct` isToHave=0 + shareUserId) once logged in; the share page takes `productId` / `deviceId` from `getUserProductDetail` (the device list does not deliver `productId`, so the cached device is always 0), falling back to the cache only when the detail lacks them (`docs/history/2026-11/2026-11-12-wifi-share-product-id-from-detail.md`); tapping Share opens the native system share sheet directly (`NativeDeviceApi.shareText`: Android `ACTION_SEND` chooser / iOS `UIActivityViewController`; invite text + link as plain text, so WeChat, WhatsApp, LINE, copy etc. all come from the system sheet; the custom sheet and the fluwx web-page card `wifi_wechat_share.dart` are gone, see `docs/history/2026-11/2026-11-12-wifi-share-system-sheet.md`); the Wi-Fi cast result page shows a four-step card under the progress bar (prepare / uploading / processing / sent, reusing `WifiStepIcon`, failure crosses the step it stopped at; replaced on 2026-12-11 by the BLE page's layout and two tips) and no longer has the black on-page cast log (lines go to `debugPrint` / the log overlay); the Wi-Fi OTA page shows a progress bar above the steps driven by the optional `progress` of `ota/status` / WS `ota.result` (20/40/60/80, 100 at VERIFYING, null when firmware does not report): the bar moves 1% per 200 ms up to a cap — 19 before any report, P+19 after P (max 98), 98 for DOWNLOADING without progress or FLASHING, 100 at VERIFYING, frozen on failure (`otaProgressCap`; max progress stored in the `ota_inflight` record; `docs/history/2026-11/2026-11-12-wifi-cast-steps-ota-progress.md`). Since 2026-11-30 (`docs/history/2026-11/2026-11-30-wifi-list-band-password.md`, mirrors the mini program): the Wi-Fi list groups by channel (`wifi_scan_list.dart` `buildWifiScanList`: 2.4G / 5G / dual-band / unknown), shows only non-5G (since 2026-12-11 5G-only networks are dropped entirely and the 「查看更多」 row is gone, `docs/history/2026-12/2026-12-11-wifi-list-24g-only.md`), tags dual-band 「双频」 and the phone's current Wi-Fi 「当前连接」 (pinned; `PhoneWifi` requests location then native `getCurrentWifiSsid` — Android now declares FINE + COARSE location on all versions plus `ACCESS_WIFI_STATE`, iOS uses `NEHotspotNetwork` with the `wifi-info` entitlement), shows the orange top tip 「选择2.4GHz Wi-Fi网络为设备配网」 (`WifiTipRow`, restored 2026-12-11; the 11-30 grey hint 「建议优先连接 2.4GHz Wi-Fi」 was removed) and an empty-list tip that says 2.4G, never auto-fills the Wi-Fi name, and remembers passwords after a successful provisioning (`WifiPasswords`, shared_preferences, 10 entries) to fill them on the config page. Since 2026-12-04 (`docs/history/2026-12/2026-12-04-wifi-offline-shutdown-dialog.md`, mirrors the mini program): when a Wi-Fi frame is definitely offline or shut down, every blocked action shows a dialog instead of a toast — `wifi_state_dialog.dart` (`showWifiStateDialog`, reuses `showAppConfirmDialog` / `showAppNoticeDialog`, one at a time, no dependency on status code): offline = 「我知道了 / 重新联网」, 重新联网 opens `WifiReconnectPage` (CustomPainter device diagram labelling only LED / BUTTON / RESET, two steps, 「下一步」 → `figmaBindDeviceSearching` and the normal provisioning, which reuses the user's own bound record incl. share members); shutdown = only 「我知道了」. `wifi_status.dart` only decides: `requireWifiOnline` / `ensureWifiDeviceOnline` go through `notifyWifiBlocked`, pages that hold a tip call `offerWifiStateDialog` (offline / shutdown tips only), `wifiProjectBlockedTip` now returns the offline tip for offline; sleeping / local / unknown tips and online flows are unchanged. Since 2026-12-04 (`docs/history/2026-12/2026-12-04-my-devices-tabs-when-both.md`; superseded 2026-12-11, tabs removed): My Devices shows the Wi-Fi / BLE tabs only when both kinds exist; with one kind it lists that kind directly (a chosen / home-card tab yields to it, `_resolveWifiTab`; the chosen tab is kept in `_chosenWifiTab` and restored once both exist), and the empty state appears only with no devices, titled 「暂无设备」. Since 2026-12-07 (`docs/history/2026-12/2026-12-07-wifi-slideshow-interval-preset.md`, mirrors the mini program): the slideshow interval picker starts at 1 hour (`intervalOptions` 1/2/3/6/12/24 h, `minTimingSeconds` 3600; stored values under 1 hour show as 1 hour); the slideshow page also fetches `getUserProductDetail` and, when its `carouselInterval` (minutes, product config) is non-zero (`WifiStrategy.presetIntervalMinutes`), hides the start / end time and interval rows in the simple-mode and advanced cards and saves 00:00–24:00 + `carouselInterval × 60` s via `buildPayload(presetMinutes:)` (not bound by the 1-hour floor); zero / missing keeps the pickers | `lib/src/device/wifi/`, `lib/src/network/iot/`, `lib/src/features/wifi/` |
| Resource/native infrastructure | Image-cache privacy cleanup, temporary-file cold-start sweep, permission/native bridge, Android foreground service and crash capture | `lib/src/shared/image_cache_cleanup.dart`, `lib/src/shared/temp_cache_sweeper.dart`, `lib/src/native_device_api.dart`, `android/app/src/main/kotlin/com/boltfox/boltstar/`, `ios/Runner/AppDelegate.swift` |

Legal pages are not uniformly multilingual. Since 2026-09-10 the **user agreement and privacy policy bodies are fixed English**
(compile-time constants `UserAgreementPage.userAgreementSections` / `PrivacyPolicyPage.privacyPolicySections`, deliberately not
routed through `AppL10n.pick`): legal counsel issues Simplified Chinese and English only, the App takes English and the mini
program takes Simplified Chinese, and machine-translating a legal text would be worse than showing English. Only the page titles
still follow the language setting. The **AI service agreement is still multilingual** (`l10n.pick`, zh/en/ja) because it is not
part of the counsel-issued document set. See `docs/history/2026-09/2026-09-10-协议换法务20260909全文.md`.

**Traditional Chinese is generated, not translated.** Almost all zhHant text comes from the Simplified source through
`toTraditionalChinese` (`lib/src/shared/l10n/chinese_script.dart`: a phrase map applied first, then a single-character table).
Only `AiI18n` (error codes / one-click messages) carries hand-written zhHant. Consequences: any Simplified character missing from
the table silently stays Simplified, and characters with several Traditional forms (注/註, 复/復/複, 里/裡, 余/餘, 松/鬆…) must be
added as **phrases**, never as single characters. On 2026-09-14 every Simplified source string (`_pick`/`pick`/`tr`, the retMsg
fallback table, OTA failure details — 919 strings) was diffed against OpenCC `s2tw`: 180 of 772 UI strings (34 of 112 in the AI
module) still showed Simplified characters. 48 characters and 26 phrases were added and three wrong entries fixed (浏→濟 and
赞→賞 code-point typos, 复制→復制); 了解/发布/公布 are intentionally kept. **When adding copy with
uncommon characters, rerun that diff** (method in `docs/history/2026-09/2026-09-14-繁体中文转换表补齐.md`). iOS permission prompts
are localized since 2026-11-05 (App Review Guideline 4 rejection of 1.0.1(2): prompts must match the app's language):
`ios/Runner/{en,zh-Hans,zh-Hant,ja}.lproj/InfoPlist.strings`, registered as the `InfoPlist.strings` variant group in
`project.pbxproj`; `Info.plist` holds English fallbacks plus `CFBundleLocalizations`. Prompts follow the **system** language,
not the in-app language setting. **When adding or changing a permission key, update all four files.**

## Data Flow

### 1. Startup and session restoration

```text
main()
  -> configure Flutter image-cache limits
  -> sweep registered cast/recast temporary-file prefixes
  -> load persisted BleTuning values
  -> configure BLE plugin logging
  -> run BoltStarApp
       -> create shared PhotoFrameState and BleController
       -> show splash for the configured 1.8 seconds
       -> restore language/session in parallel
       -> root login gate selects authenticated or unauthenticated UI
       -> check crash evidence and required application update
```

Session-expiry handling is idempotent. A BoltFox 401/406 clears the API session, resets user-owned
state, clears image caches, and lets the root login gate return the user to authentication.

### 2. BoltFox request flow

```text
Page
  -> PhotoFrameState action
  -> BoltFoxApi method
  -> ApiClient
       -> inject device / terminal / language / userToken
       -> HTTP request or multipart upload
       -> parse retCode / retMsg / retData
  -> map DTO rows into UI models
  -> notify shared-state listeners
```

`terminal` is Android `1`, iOS `2`, and mini-program `3`. Password-compatible requests use lowercase
32-character MD5. AI requests do not pass through this response wrapper.

### 3. Device binding

```text
Permission gate
  -> load product/broadcast information
  -> BLE scan and incrementally display candidates
  -> user selects a ScanResult (default UI choice is strongest RSSI)
  -> BleController establishes the persistent physical session
  -> read device core information and require a valid 0x01 six-byte identity
  -> resolve required productId from product model/screen/scan data
  -> BoltFoxApi.addUserProduct(productId, name, canonical full identity)
  -> refresh bound-device list
```

Binding aborts if `productId` cannot be resolved or the complete six-byte identity is unavailable;
it must not send an incomplete backend request. Broadcast short IDs and BLE `remoteId` values must
never be used as binding persistence fallbacks.
The scan-session `remoteId`, user-visible broadcast device ID, editable device name, and protocol
full device ID are different concepts.

### 4. Connecting to an already-bound device

```text
Snapshot the user-selected backend device record
  -> reuse only an active session whose verified full ID and screen type match
  -> otherwise request permission and end any different active session
  -> fast path 1: a frame candidate already held by the system connected-device list
  -> fast path 2: the locally cached remoteId, connected with a short probe timeout
  -> otherwise scan up to the bounded candidate limit
  -> filter by anchored short-ID compatibility and screen type
  -> connect GATT and read command 0x01 full identity
  |    -> match: register verified session and read device state
  `    -> mismatch: disconnect, exclude remoteId, continue scanning
```

Neither fast path carries broadcast manufacturer data, so identity still comes solely from the
0x01 full ID — the same measure the scan path uses. Any fast-path failure must fall back silently
to the full scan without changing failure semantics or error text. Android connect-attempt ladders
are chosen from the candidate's raw RSSI (normal, weak, and a very-weak tier that skips ordinary
`connectGatt` entirely and spends the whole budget on `autoConnect`), and every failed attempt
waits for the disconnect to actually land before retrying. Values and rationale live in
`docs/architecture/BLE_CONNECTION_AND_IDENTITY.md`.

Current code limits same-short-ID verification to four candidates and uses 12-second scan windows.
An editable device name is never identity evidence. Backend records with an old four-byte ID,
all-zero/all-F identity, or invalid format are not compatible records: connecting them must fail
with a rebind instruction.

That identity gate runs before any scan, so the completion chain must run first: the record's own
full ID, then the previous local snapshot, then `DeviceIdentityRegistry`
(`lib/src/device/device_identity_registry.dart`, keyed by backend record id, persisted). A record
that is momentarily missing `deviceId` in one list response is not a device without an identity;
rejecting it there reports a healthy device as "delete and rebind". The registry only ever fills a
gap — it never overrides a fresher backend value, and it only stores complete six-byte IDs.

### 5. Device battery refresh

```text
Connected, fully verified device
  -> show the last valid reading immediately, if one exists
  -> reuse it while younger than 15 seconds
  -> after expiry, issue command 0x04 in the background
  -> merge concurrent refreshes for the same full device ID
  -> valid 0..100 response: update in place
  -> failure/invalid response: retain the old value
  -> no successful reading yet: show `--`
```

Battery display is connected-only. Command `0x01` is not a page-battery source; using both `0x01`
and `0x04` would allow competing values and break the cache contract. A real `0%` is valid and must
not be treated as “missing”.

The device-details "firmware update" row follows the same connected-only placeholder contract
(2026-08-20, mirrors the mini-program): the right-hand side shows the version the device is actually
running (`0x03 GET_SW_VER`), falling back to `--`, and "a new version exists" is expressed by a red
dot next to the chevron. **Disconnected means `--` and no dot** — with no version evidence the row
must not raise an alarm. Tapping the row still checks the backend and falls back to `isUpdate`, so
"check the version without Bluetooth" survives; the dot is simply more conservative than the tap.
⚠️ `DeviceItem.firmwareVersion` is **sticky** on the App side (never cleared on disconnect, unlike
the mini-program), so this row must gate on the live session — reading the field directly would show
the version left over from the previous connection as "the current version".

WiFi click entries require online (2026-11-14, mirrors the mini-program `requireOnline`): `requireWifiOnline` in
`wifi_status.dart` blocks known offline / sleeping / shutdown / local states, passes known online, and otherwise (loading /
unknown / `fresh`) queries `IotApi.getDeviceOnline` once and only passes online. Used by cast and slideshow (`wifi_cast_entry.dart`),
the WiFi detail OTA row and the device-info smooth-refresh entry (fresh), the home camera / album entry and the WiFi cast result
"continue" (fresh, no cached status). The TF switch already checks; clear / unbind / delete do not. BLE flows are untouched.

Firmware upgrade reminder (2026-11-13, product revision; mirrors the mini-program `utils/firmware-gate.js`)
lives in `lib/src/features/devices/firmware_gate.dart`. **Force upgrade was removed entirely**: no
feature button, My Devices entry or home entry is gated, and there is no loading re-query or local cache.
Only the remind type pops: `DeviceItem.updateType` (detail field `compulsory` first) 2 = remind
(legacy 1 = force is treated as remind; the admin hides that option), 3 = weak / 4 = none only light
the red dot. Device details pages (BLE and WiFi) check once on entry, only when a WiFi frame is online
or a BLE frame is connected and the OTA row's red dot is lit. Cancel → no more prompt for that device
until the App restarts (`FirmwareRemindSession`, in memory); "upgrade now" opens the OTA page. See
`docs/history/2026-11/2026-11-13-firmware-remind-only.md`.

WiFi smooth refresh update (优雅刷新升级, FPGA, 2026-11-13, formerly 渲染固件管理; mirrors the mini-program):
only devices whose product `renderMode` is `fpga16` show the entry on the device info page, which opens
`WifiOtaPage(fpga: true)` directly. The latest version and its description come from the device detail
(`DeviceItem.fpgaVersionNo / fpgaDownloadPath / fpgaUpgradeTips` = `newVersionNoFpga / downloadPathFpga /
upgradeTipsFpga`); there is no version list. No red dots (removed 2026-11-14 at product's request, together with the seen-version
cache); the entry shows as soon as the page opens, using the render mode the detail page already resolved. Installing posts `/api/device/ota` with `type=fpga`; progress, steps and the
in-flight record are shared with firmware OTA (`WifiOtaRecord.otaType`). Devices don't report their FPGA
version, so none is shown; code 4047 means today's upgrade limit is reached (`isWifiFpgaLimitError`).

### 6. Image selection, editing, and projection

```text
Camera/gallery selection
  -> Android gallery uses system Photo Picker without broad media permission
  -> CastPreviewPage persistent editor
       -> pan / zoom / rotate / portrait-landscape viewport
       -> bake edited canvas at exact device pixel dimensions
       -> or center-cover crop an unedited source to exact device dimensions
       -> encode JPEG at quality 92 in an isolate
  -> CastingProgressPage snapshots target device identity
  -> reconnect that exact target if necessary
  -> ServerImageProjectionService
       -> wait for device transfer state to become idle when busy/pending
       -> obtain backend image record/original upload and dithering-endpoint six-color 4bpp frame
       -> select a free physical image slot
       -> FrameBleClient sends windowed BLE packets and waits for cumulative ACKs
       -> on success, update backend record with the real imgIndex
       -> on a later per-image failure, attempt device-side slot rollback
  -> when the whole batch ends (all sent, one image failed, or the user aborted),
     send exactly one 0x24 display refresh pointing at the FIRST slot written
     successfully in this batch; never mid-batch (some firmware drops the BLE link
     on 0x24, which would fail every remaining image)
  -> refresh connected-device capacity/mask
  -> on overall success, refresh account image count
```

The progress bar is per current image; `current/total` represents the batch. Busy/command-pending
device state is retried for up to 12 seconds at 800 ms intervals before becoming a user-visible
failure. Failure classification uses `FrameBleErrorKind`; it must not depend on matching translated
message substrings.

### 7. Gallery deletion and device refresh

- The backend gallery response is already user-scoped by `userToken`; state must not re-filter it by
  a concurrently refreshed local owner ID.
- Gallery ordering is newest-first, with numeric `uProductImgId` as a deterministic tie-breaker when
  timestamps are absent/equal.
- Delete (`0x12`) and display refresh (`0x24`) resolve the physical slot through the same logic:
  prefer a valid real `imgIndex` that is occupied in the device mask; only legacy records without an
  index may use constrained inference.
- Slot `0` is valid. Missing/invalid slot is represented by `-1`, never by truthiness.
- 2026-08-11 (mirrors the mini-program's 2026-08-10 product rule): deletion means "gone from **my
  album**", device side is best-effort. Slots that the mask says are already empty (another phone
  deleted them) are **skipped** rather than pushed into the `0x12` mask — one empty slot used to make
  the firmware reject the **whole batch** with `0x07`. Only result codes `0x05`/`0x07` are waved
  through (`FrameProtocol.skippableDeleteResults`); busy `0x0B`, flash-write `0x04`, aborted transfer
  `0x09`, disconnects and timeouts count as "the device probably did **not** delete it".
- 2026-08-20 (mirrors the mini-program the same day): the two halves **never block each other**.
  A real device-side failure no longer aborts — it is carried out in
  `DevicePhotoDeleteOutcome.deviceError` and the cast records are deleted anyway; conversely a failing
  record API never rolls the device back. The caller merges both halves into one toast (both ok /
  device failed / records failed / both failed). The accepted cost: when the device really did not
  delete, the record is gone first and that image becomes a ghost on the frame, clearable only via
  "clear all". The **connect precondition is deliberately kept** (`DevicePhotoDeleteOutcome.blocked`):
  if we cannot reach that device, neither half runs — no `0x12` was ever sent, so dropping records
  would lose them without the user touching the device. A failing `0x01` mask read is likewise
  non-blocking: it is only an optimisation, its failure must not take the record half down with it.
- 2026-12-28 (sizes follow the Figma design). The whole App is laid out at the 375 design width and
  scaled by `NuiDesignScale` (`new_ui.dart`, 0.85–1.2), applied once in `MaterialApp.builder` above
  the Navigator, so pages, dialogs, sheets and toasts are all covered. Write design values directly;
  do not multiply by screen width and do not wrap pages again. The splash logo divides the scale out
  to match the native launch image. Not yet run through analyze/test or a real device. See
  [Figma size alignment](docs/history/2026-12/2026-12-28-figma-size-alignment.md).
- 2026-12-24 (new UI, mirrors the mini program). Shared skin lives in
  `lib/src/shared/widgets/new_ui.dart`: page background (painted, no image), cards, section titles,
  back button and the tab bar used by both Home and Mine. Do not draw per-page copies. The native
  launch images are generated from the same ribbon data by `tools/page-bg/gen_page_bg.py`; change
  both together. Home entries are Upload Photo / AI / Official Gallery / My Devices; Upload Photo
  checks the device first, then opens the shared cast-method sheet. `DeviceThumb` picks WiFi frames
  first, by `sizeModel`. Not yet run through analyze/test or a real device. See
  [New UI sync](docs/history/2026-12/2026-12-24-new-ui-sync.md).
- 2026-12-17 (My Uploads, both frame types). A record deletion timeout or connection failure leaves
  the outcome unconfirmed. Keep the affected record IDs for the latest batch on this page. Show
  a refresh action even on cached thumbnails. Other failed thumbnails offer the same read-only
  refresh without implying deletion. Keep BLE errors and WiFi playlist failures visible.
  See [My Uploads deletion feedback](docs/history/2026-12/2026-12-17-my-uploads-delete-status.md).
- 2026-08-24 (mirrors the mini-program the same day; protocol doc rule): **device busy `0x0B` is the
  one exception and aborts the whole batch again.** Wherever it is caught — the `0x01` mask read or
  the `0x12` ack — `deleteDevicePhotoSlots` returns it as `DevicePhotoDeleteOutcome.blockedMessage`
  ("当前电子纸设备繁忙，请稍后重试"), so the caller toasts it and returns: **no cast record is
  deleted, the list is not reloaded, the selection is kept** for an immediate retry. Rationale: busy
  means the frame **actively refused** and never executed the command (spec v1.5 §6.6.1, a few
  seconds of e-ink refresh / flash write), so there is no "half deleted" state and a retry really
  works — deleting the record first would only leave a ghost image for nothing. `0x04`/`0x09`/
  disconnect/timeout keep the 2026-08-20 behaviour (records deleted anyway) because they really may
  have deleted part of the batch. The predicate is `FrameBleException.isBusy` (result code first,
  message fallback — the ack interceptor throws busy **without** a `resultCode`); it deliberately
  ignores `FrameBleErrorKind.busy`, which the local image-transfer latch reuses.
- If the `0x01` mask read fails, **nothing** may be classified as "already gone" (that would delete
  records while images stay on the frame) — the selected slots are sent as-is and the benign result
  codes are the safety net. An all-zero mask is a *valid* mask and does mean "device has no images".
- `FrameBleClient.deleteImage` now throws on a non-zero `RESULT` with `FrameBleException.resultCode`
  attached. It previously parsed only the mask, so a firmware rejection read as success and the
  backend record was deleted anyway.
- 2026-09-21 (mirrors the mini-program the same day): **"clear all" no longer waits blindly for the
  `0x12` ack.** The firmware acks a delete-all only after erasing everything, so the ack budget is
  per image (2 s each, 6 s–180 s); when that one ack arrives late or is lost the spinner used to run
  the whole budget while the frame already showed its default image. `clearDeviceMemory` now goes
  through `ClearWatch.deleteAll` (`device/ble/clear_watch.dart`): from 5 s after sending `0x12` it
  reads `0x01` every 3 s (`readTransferInfo`, no `0x03`); an empty mask finishes as success and
  `FrameBleClient.cancelPending(cmdDeleteImg)` drops the stale wait (otherwise it would hold `0x12`
  until timeout and reject the next delete as "command pending"). A failed/busy read just waits for
  the next tick; if the `0x12` ack itself comes back first, it wins and the old verify path is
  unchanged. Legal per spec v1.5 §6.6.1: a busy device answers new commands with `0x0B`, and acks are
  matched per command byte.

### 8. BLE/application lifecycle

```text
Connected foreground session
  -> start Android connected-device foreground service
  -> active connect/transfer/OTA task protects the lease
  -> app leaves foreground:
       screen on  -> 15-minute grace period
       screen off -> 30-minute grace period
  -> lease expiry
       -> disconnect GATT
       -> cancel notifications/session state
       -> stop foreground service and release wake lock
```

The lease is swept every 60 seconds. Returning to foreground reconciles memory state with the real
BLE connection because background disconnect callbacks may have been missed.

### 9. AI consent and request flow

```text
Enter AI page
  -> AiServiceConsent checks SharedPreferences by agreement version + raw user ID
       accepted    -> continue
       not accepted -> show localized agree/disagree dialog
  -> check bound-device prerequisite
  -> every send/style-generation path checks consent again
       declined -> keep input/pending images and make no AI request
       accepted -> create session when needed -> BoltStarAiApi -> render response

Logout / successful account deletion / session expiry
  -> capture current user ID
  -> remove that user's AI consent key
  -> clear the rest of the session
```

## Important Design Decisions

1. **One shared state and one BLE session.** Pages consume the root-owned `PhotoFrameState` and
   `BleController`; competing page-owned clients would corrupt session identity and callbacks.
2. **Physical identity is always a complete protocol identity.** Backend records, binding,
   deduplication, and active-session ownership require the valid six-byte ID returned by command
   `0x01`. Broadcast short ID and screen type only select candidates; old short-ID backend records
   must be removed and rebound.
   Since 2026-10-22 (synced with the mini program) advertising carries only the 6-byte ID in
   original order; an unknown screen type (EB-169 reports 0x04) no longer drops the ID, and the
   search list shows `--` instead of falling back to `remoteId`. Device records keep
   `productId/broadcastId/shapeType`; `DeviceItem.screenCode` is 0 for non-legacy sizes so new
   models skip the model veto. Since 2026-10-23 `sameScreenCode` only vetoes between the sized
   legacy codes 0x01/0x02 (new/unknown codes and 0x03 pass), and post-connect verification checks
   only the complete 6-byte ID, like the mini program (EC-370 could not connect before). Projection and preview take width/height from the device list
   (`features/cast/projection_device.dart`). Capacity comes from `FrameProtocol.capacityOf`: model
   (broadcastId, spec v1.6 §5.2: EF6-370 95, EF6-589 51, EB-169 25, EC-370 11; EC-370 shares screen
   code 0x01 with EF6-370) first, then screen code (0x04→25); device details show `--` when unknown
   instead of the constant 32; still-unknown capacity uses the IMG_MASK slot limit, and
   size/identity configuration errors are no longer reported as "not connected". Device images
   come from `device/device_thumb.dart` (EB-169 round, EC-370 rectangle, others default). Since
   2026-11-14 `getUserProductList` returns `productId` / `broadcastId` directly, so `refreshDevices`
   uses the record's own `broadcastId` (no product-list wait, no per-device `getUserProductDetail`;
   the 2026-10-23 `_fillBroadcastIds` / `ProductBroadcastId.resolve` fallback was removed, see
   `docs/history/2026-11/2026-11-14-device-list-product-fields.md`). The device-details "screen size" row shows the product's
   `sizeModel` (e.g. 3.6寸, from the device list/detail APIs, 2026-10-23) as configured in the admin
   console; it is no longer derived from screen code or width/height, and the row (with its divider)
   is hidden when empty. The bind search list matches the scan's broadcast name against product
   `broadcastId` (`ProductBroadcastId.sizeModelOfScan`, same rule as the mini program) and shows that
   product's `sizeModel`, or `--寸` when unmatched/unconfigured (2026-10-27; previously nothing). For
   `shapeType == 1` the cast preview clips the photo and edit frame to a circle and disables the
   portrait/landscape buttons; export and rotation are unchanged.
3. **The selected target is immutable during an async operation.** Connection, projection, delete,
   clear, and OTA flows snapshot the backend device ID and must not silently switch when UI selection
   changes.
4. **Only one active physical connection is supported.** Connecting another device first tears down
   the old GATT/session state.
5. **Two HTTP services keep separate contracts.** BoltFox and BoltStar AI do not share a
   response model merely because both use HTTP.
6. **Dithering uses the user's own session.** Since 2026-10-23 frames come from BoltFox
   `/Client/Basic/imageDitheringBinDownload` with the normal common params/userToken; a 401/406 is a
   normal session expiry (no separate third-party token, no forced re-login retry). Since 2026-11-02 the
   base URL is not fixed: `GET https://iot.boltfox.cn/api/device/download-endpoint` (header `userToken`,
   `{ code: 0, data: { region, endpoint } }`; `data.endpoint` is the base, e.g. `https://apirp.boltstar.net`;
   a plain string `data` is still accepted) is called first and
   the frame request goes to base (trailing `/` stripped) + the same path; any failure falls back to
   `ApiConfig.baseUrl` (not cached), success is cached for 10 minutes.
7. **Real device slot is persisted.** Successful projection records the device's physical
   `imgIndex`; `0` is valid, `-1` means unknown, and device mask validation protects destructive
   commands.
8. **Current preview editing is canvas-based.** Edited output is baked in a persistent custom editor;
   unedited images are center-cover cropped. Both paths export exact device pixels as JPEG quality
   92. The native `image_cropper` path is legacy for this flow.
9. **Horizontal output follows the established 270-degree rule.** Do not change rotation direction
   without comparing actual frame output and the mini-program baseline.
10. **Resource cleanup is part of privacy.** Logout, successful account deletion, and session expiry
    clear decoded-memory and disk image caches. Cast temporary files are swept at cold start because
    their final consumer cannot be identified reliably during a live flow.
11. **BLE tuning values are diagnostic runtime controls.** Defaults remain pace `3 ms`, floor
    `0 ms`, window `10`, automatic platform transfer interval, unacknowledged writes. Experiments
    persist across launches and must be reset after testing.
12. **Android renderer compatibility flags are intentional.** They represent a device-crash
    mitigation, not template noise.
13. **The mini-program is a behavioral baseline, not an instruction to erase platform differences.**
    Current intentional App differences are documented in `docs/integration/APP_VS_MINIPROGRAM.md`.
14. **Documentation has lifecycle semantics.** Active documents define current long-lived knowledge;
    Historical documents are frozen evidence; Superseded documents cannot be used as current rules.
15. **Android gallery access is selection-scoped.** `main()` globally enables the system Photo
    Picker for `image_picker`. Projection, AI, home-avatar, and profile-avatar flows must not request
    broad photo-library access or reintroduce Android media-read permissions.
16. **Adaptive page skeleton lives in `FigmaScreen`, not per page.** (2026-08-05) The fold/split/
    landscape/large-font contract is: fixed top bar + scrollable content + fixed bottom slot.
    `scrollable: true` (default) covers ordinary pages; `fillViewport: true` covers pages that lay
    themselves out with `Spacer` for one screen (content fills the viewport when short, scrolls when
    tall). Pages whose body already contains an unbounded scrollable keep `scrollable: false` and
    must not enable `fillViewport` (`IntrinsicHeight` cannot measure them). Mirrors the mini-program
    `styles/fold-adapt.wxss`. The home page (`_HomeMainView`, not a `FigmaScreen`) follows the same
    contract by hand: `_HomeTabBar` sits **outside** the scroll area, and its pure-whitespace gaps use
    `_CollapsibleGap` (zero intrinsic height) so a short window shrinks the whitespace first and only
    scrolls once it is fully collapsed — never `Flexible(child: SizedBox(...))`, whose intrinsic height
    makes `IntrinsicHeight` jump straight to scrolling (2026-08-05 home-page regression).
17. **Both "Mine" cards read the user-info API.** (2026-08-24, replacing the 2026-08-05 rule)
    `minePhotoCount` = `UserProfile.imgCount` and `mineDeviceCount` = `UserProfile.productCount`,
    both straight from `GET /Client/User/getUserInfo` (`refreshCurrentUser`), so `MinePage._reload()`
    fires that **single** request — no device list (the old device-count fallback) and no
    `refreshMineCastSuccessCount()` (the old photo-count source). "Loaded" for both subtitles is
    `userLoaded`. This is a deliberate revert of 2026-08-05: the card is now labelled "我的上传"
    (uploads), so counting uploads — failed casts and images since deleted from the frame included —
    is the intended meaning; it was never going to match the success-record list, so do not "fix" it
    back. `refreshMineCastSuccessCount()` / `mineCastSuccessCount` are kept unused for reuse.
    The card title moved with it: `AppL10n.mineMyGallery` was renamed to `mineMyUploads`
    ("我的上传" / "My Uploads" / "マイアップロード"), matching the mini program. Its copy duplicates
    `homeEntryUploadsTitle` on purpose — home grid and this card are two separate product surfaces.
    The destination is unchanged (`AppRoutes.figmaGallery`, the cast-success list).
18. **AI-service consent is versioned and user-scoped.** `AiServiceConsent` stores acceptance under
    agreement version plus raw login user ID. A missing cache blocks requests, account switching
    never inherits another user's choice, and logout/deletion/session expiry remove the current
    user's key before identity is cleared.
19. **BLE carousel interval: backend minutes win, seconds everywhere.** (2026-12-07, catching up with
    the mini program's 2026-08-03 change that never landed here) `getUserProductDetail`'s
    `carouselInterval` is in **minutes** (may be fractional or a string);
    `PhotoFrameState.carouselSecondsFromMinutes` converts it to seconds (×60, rounded, min 1; 0 when
    missing). It is stored separately in `DeviceItem.serverCarouselSeconds` (detail merge only when the
    key is present; list refreshes keep the previous value) because `carouselIntervalSeconds` is
    overwritten by the 0x01 read-back after connecting. `setDeviceCarousel` sends
    `carouselIntervalForWrite`: backend value first, then the read-back, then the 2 h default — same
    as the mini program's `resolveCarouselIntervalSeconds`. `CarouselSettingsPage` silently refetches
    the detail on entry. See `docs/history/2026-12/2026-12-07-ble-carousel-interval-minutes.md`.
20. **Cast picker order and gallery detail first frame.** (2026-12-09, mirrors the mini program)
    `showDevicePickerSheet` lists connected devices first (`pickerConnectedFirst`: BLE connected /
    Wi-Fi `online` in `WifiStatusStore`, stable within each group, nothing filtered) for both the
    official gallery and AI casting. See `docs/history/2026-12/2026-12-09-picker-connected-first-gallery-detail-hero.md`.
    **Gallery detail layout since 2026-12-10** (mirrors the mini program's final 2026-12-09 version; the
    morning's ratio-based first frame, `fallbackRatio` and the 3 s pending overlay are gone): non-immersive
    `FigmaTopBar` titled `galleryDetailTitle`; the white card's top sits at 70% of the screen height on
    every screen (`GalleryDetailHeroLayout`; the user chose no short-screen floor, so on a 568-high
    iPhone SE 1 the cast button overlaps the description's second line by ~13 and the page scrolls); the
    hero box spans top-bar bottom to card top, transparent, thumbnail (from the list or
    detail `imgThumb`) under the original, both `BoxFit.contain` (never cropped); a centred spinner until
    the original decodes, `galleryOriginalLoadFailed` badge on failure; tapping the box opens a full-screen
    `InteractiveViewer` dialog (solid black, original with thumbnail fallback, long-press 「保存图片」 via
    `NativeDeviceApi.saveImageToGallery`) under `TapGuard` key `preview`. Like the mini program, the hero
    stays fixed underneath and the page scrolls: a transparent spacer of the hero's height (it takes the
    tap) followed by the white card in `SliverFillRemaining(hasScrollBody: false)` with
    `ClampingScrollPhysics` (no scrolling when content fits), so the card slides up over the image — this
    replaces the 2026-09-02 split layout where only the card scrolled. The card has 16 top corners
    (mini program 32rpx). While preparing a cast the button reads 「准备中…」 at 55% opacity; a missing
    detail toasts and pops after 1.2 s; the spinner is a uniformly rotating quarter ring (0.8 s).
    See `docs/history/2026-12/2026-12-10-gallery-detail-contain-preview.md`.
21. **Login / register pill fields adapt to narrow screens.** (2026-12-10) `AuthPillTextField` uses one
    icon–text gap for both pages (`iconGap` = 10; the per-page parameter and `registerIconGap` are
    gone). Below `compactBelowWidth` (320 pill width, roughly < 372dp screens) the paddings tighten
    (18 / gap 8 / trailing 4); a hint that still overflows has only its font size stepped down
    (0.5 steps, min 10, measured with the theme `bodyLarge` merged and the current text scaler).
    The input area uses `LayoutBuilder`, which relies on the callers' `SizedBox(height: 56)` to
    answer `IntrinsicHeight` — keep it. `accPasswordRuleHint` zh is now 「请设置6-20位数字加英文密码」 (6-12 until 2026-12-11).
    See `docs/history/2026-12/2026-12-10-auth-pill-small-screen.md`.
22. **2026-12-11 UI batch (mirrors the mini program).** Passwords are 6-20 letters+digits on register / forgot / modify.
    My Devices has no Wi-Fi / BLE tabs any more (`MyDevicesTab` removed): one list ordered BLE-connected → Wi-Fi online →
    recently bound → API order (replaced 2026-12-14, see item 24). Tapping a home device card opens that device's detail directly. The BLE device detail is
    regrouped: connection-status row under the summary, separate cast / connect buttons, titled cards 「显示与播放设置」 /
    「设备信息」(ID, size, 「照片存储」) / 「设备管理」(版本升级, clear, unbind), and a normal light-red 「删除设备」 button; the
    clear / unbind rows on both detail pages lost their right-hand hints. 「固件升级」 is 「版本升级」 everywhere in the UI. The login
    page shows the agreement row under the password field; English uses "Log in", never "Sign in". The cast result pages'
    「继续投屏」 sheet adds 「官方图库」 (`CastPhotoPicker.chooseSourceOrGallery`; since 2026-12-14 every cast sheet has it, see item 25). `WifiCastResultPage` uses the BLE page's
    shared widgets (no four-step card; two tips). Legal pages show the updated / effective dates on separate lines.
    New images: `ai-logo.png` (AI welcome) and `default-avatar.png` (default user avatar).
    See `docs/history/2026-12/2026-12-11-ui-batch-device-detail.md`.
23. **BLE scan readiness is layered (2026-12-12, mirrors the mini program's four layers).** Before scanning /
    connecting, `DevicePermissionStatus.scanBlock` decides: layer 1 system switches (Bluetooth; plus the
    location service on Android 6–11, where BLE scans silently return nothing with it off), layer 2 system
    permissions for BoltStar (Bluetooth / "Nearby devices", plus location on Android 6–11). The mini program's
    layer 3 (WeChat → mini program) and layer 4 (no network, no coordinates) do not exist in the app — it never
    fetches coordinates. Bluetooth "off" is only reported when permission is granted (iOS reports unavailable
    when unauthorized). `PermissionGate.ensureBleReady` and the bind flow share `showBleScanBlockGuide`.
    See `docs/history/2026-12/2026-12-12-ble-scan-permission-layers.md`.
24. **My Devices order (2026-12-14, confirmed by product, mirrors the mini program).** `sortMyDevices`
    (`features/devices/my_devices_order.dart`): BLE connected → Wi-Fi online → BLE not connected → Wi-Fi not online
    (offline / sleeping / shutdown / local / unknown / still loading). Within each group by add time, oldest first:
    the list API has no add time, so `userProductId` (`DeviceItem.id`) ascending; non-numeric ids go last, then API order.
    `RecentlyBoundDevice` (recently bound first) was removed. Direction (oldest first) and `userProductId` as add order
    are assumptions noted in `docs/history/2026-12/2026-12-14-my-devices-order.md`.
25. **Every 「选择投屏方式」 sheet has 「官方图库」 (2026-12-14, mirrors the mini program).** `CastPhotoPicker.chooseSourceOrGallery`
    is the only sheet (camera / album / gallery; the gallery-less `chooseSource` and `withGallery` are gone). My Devices,
    the BLE detail and the Wi-Fi entry (`startWifiCast`) push the gallery with `openOfficialGallery`; the two cast result
    pages replace themselves with it. The gallery row's arrow is the camera row's `home-camera-card-right-icon.png`
    (`home-icon15` is parked again). See `docs/history/2026-12/2026-12-14-cast-sheet-gallery-everywhere.md`.

## Development Rules

1. Read `AGENTS.md` before work. This repository is used from office, home, and remote environments;
   Git is the only shared source of truth.
2. If `.codegraph/` exists, use CodeGraph before grep/manual file traversal for architecture,
   call-chain, dependency, impact, or unfamiliar-code questions.
3. Run `codegraph sync` after pulling changes. Never commit `.codegraph/`; it is a per-machine,
   reproducible cache.
4. For current code location/callers, trust source plus CodeGraph. For product, protocol, release, and
   manual decisions, use the relevant Active document. Never treat `docs/history/` as current truth.
5. Preserve the root-owned `PhotoFrameState` and `BleController` boundaries. UI pages should not
   create replacement business-state or long-lived BLE-client instances.
6. Never use device name as physical identity. Preserve full-ID verification, screen-type conflict
   checks, wrong-candidate disconnect, candidate exclusion behavior, and the rejection of
   incomplete backend records.
7. Preserve target-device snapshots through asynchronous business flows.
8. Handle `imgIndex` with explicit numeric comparisons. `0` is a valid slot; unknown is `-1`.
9. Keep BoltFox and AI authentication/response handling separate. Do not display AI
   service `detail` directly to users.
10. Keep page battery reads on command `0x04` through `DeviceBatteryCache`. Preserve the 15-second
    TTL, in-flight deduplication, valid `0%`, old-value fallback, and `--` unknown state.
11. User-visible text belongs in `AppL10n`. Engineering-only debug pages may be explicitly exempt.
    Product-name wording (2026-08-04 rule, shared with the mini-program): **short UI labels** — page
    titles, buttons, menu rows, dialog titles, field names, placeholders, default device names — stay
    「设备」/ `device` / `デバイス`; **full sentences** — toasts, dialog bodies, empty states,
    loading/error feedback, help text — that refer to the product hardware use 「电子纸设备」/
    `e-paper device` / `電子ペーパー`. Address the user as 「您」, never 「你」. Deliberate exceptions:
    OS permission names (「附近设备」), text that actually means the user's phone (say 「手机」), and
    the privacy policy's running-terminal wording (「终端信息」, not 「设备信息」).
    **BoltStar AI pushes hard-coded Simplified Chinese** even though its contract says copy is
    client-side and requests carry no language: the new-session title 「新对话」, the first `pre_text`
    placeholder 「星宝努力思考中」, and `progress.message`. Localize them on the client and resolve at
    build time, never store the resolved string: `AppL10n.isNewChatTitle`,
    `AppL10n.isThinkingPlaceholder` (exact match, any language), and `aiProgressLabel` in
    `ai_chat_page.dart` (server `message` only for zh/zhHant; en/ja use `stage` →
    `AppL10n.aiProgress*`). LLM-written replies/pre-descriptions follow the user's input language and
    are shown as-is. (2026-09-11 title, 2026-09-14 progress/placeholder.)
12. New cast/recast temporary-file prefixes must be registered in `TempCacheSweeper` and documented
    in `docs/architecture/RESOURCE_LIFECYCLE.md`.
13. Do not change BLE pacing, window, MTU/chunk, ACK, connection-interval, or timeout values as a
    cosmetic refactor. Use the iOS performance runbook and real hardware evidence.
14. Restore `BleTuning` defaults after diagnostics; saved experimental values affect ordinary casts.
15. Do not remove Android foreground-service/wake-lock or renderer configuration without verifying
    lifecycle deadlines and affected release devices.
16. Keep Android gallery access on the system Photo Picker. Do not add `READ_MEDIA_IMAGES`,
    `READ_MEDIA_VISUAL_USER_SELECTED`, `READ_EXTERNAL_STORAGE`, or a pre-gallery
    `requestPhotoPermission` gate unless the product gains a real full-library use case and the
    privacy/release decision is revisited.
17. Preserve the AI-service consent gate before session creation, draft clearing, image upload, and
    every BoltStar AI request path. User-visible dialog and agreement text must remain localized.
18. Regular project documentation belongs under `docs/`. `AGENTS.md` and this explicitly requested
    `AI_CONTEXT.md` are root-level AI control/context exceptions.
19. Update the Active owner document when a change alters architecture, API contracts, BLE identity,
    slot semantics, resource lifecycle, cross-client behavior, platform setup, release steps, or
    user-facing multilingual content.
20. Normal validation is:

    ```bash
    dart analyze lib test
    flutter test
    ```

    BLE transfer, connection intervals, OTA, camera/gallery, WeChat login, background behavior, and
    release-only platform configuration require real-device validation.
21. Android debug/profile/release artifacts all use the same release certificate and require complete
    `android/key.properties`; do not add signing secrets to Git. iOS release setup and the WeChat
    Universal Link remain external build inputs.

## Known Risks

- **Critical integration paths have limited automated coverage.** CodeGraph reports no direct tests
  covering `ServerImageProjectionService.castImages`, bound-device connection orchestration,
  `PhotoFrameState.bindDevice`, or the BLE debug/performance pages. Existing tests focus on protocol
  parsing, serial matching, connection leases, API rows, localization/widgets, and auth UI.
- **Same-short-ID devices can cross-connect if identity rules regress.** The full-ID verification and
  wrong-candidate exclusion path is safety-critical.
- **Historical short-ID backend records are intentionally blocked.** They cannot be safely mapped
  to one physical frame. Product/support migration must delete and rebind them; restoring a
  short-ID compatibility path would reintroduce cross-device ownership.
- **The mini-program OTA document currently contradicts both implementations.**
  `photo-album/docs/protocols/ota-dfu.md` disagrees with the current mini-program
  `utils/ota-ble.js` and Flutter `ota_ble.dart` about DATA sequence bytes, the direction of `0xF3`,
  and minimum firmware size. Do not change Flutter OTA from that document until the mini-program
  owner corrects the source-of-truth conflict and real-device behavior is reconfirmed.
- **Backend slot uniqueness is not confirmed.** If two records for one device can retain the same
  `imgIndex`, an old "ghost" record may point at a newly reused physical slot and delete/display the
  wrong image. The client mask check cannot distinguish this case.
- **Partial projection failures can leave split state.** Backend record creation, binary conversion,
  BLE storage, backend success update, and device rollback cross three systems; rollback failure can
  leave orphaned device slots or records.
- **iOS BLE performance still contains hardware/firmware-dependent unknowns.** Actual connection
  interval acceptance, firmware parameter ranges, ten-packet receive buffering, and
  `writeWithoutResponse` backpressure require real-device measurement.
- **BLE background behavior is platform-sensitive.** Android depends on a foreground service and
  wake lock; iOS depends on CoreBluetooth restoration/runtime behavior. Simulators cannot validate
  the product BLE flow.
- **Runtime Flutter version is not repository-pinned.** Flutter-managed Android SDK defaults can
  change when developers use different stable releases.
- **Legacy cropper configuration remains.** `image_cropper` and Android `UCropActivity` are still
  declared although current cast editing does not use them. Removing or reviving them requires an
  explicit dependency/configuration audit.
- **Android renderer flags are a compatibility workaround.** A future Flutter engine may ignore the
  Skia fallback, and removing the GLES fallback may reintroduce vendor-GPU crashes.
- **WeChat iOS scene callback behavior needs release-device regression.** The runbook records a
  possible scene-lifecycle compatibility issue if authorization callbacks disappear.
- **iOS diagnostic persistence is limited.** Android has crash-file capture; iOS BLE diagnostics are
  in memory unless collected through platform tooling.
- **The BoltFox user token is currently included in query parameters.** This follows the backend
  contract but creates log-redaction risk.
- **Firmware downloads have no confirmed hash field.** Client-side integrity verification is not
  available until the backend supplies MD5/SHA-256 metadata.
- **FAQ and gallery have non-obvious loading semantics.** FAQ must paginate by
  `recordCount/pageCount`; an empty response must replace the old language. Gallery must not
  re-filter backend-scoped rows by a concurrently changing local user ID.
- **AI is present but production-disabled.** Enabling it requires contract, session, error-code,
  image-message, privacy, and release-entry validation, not only changing the feature flag.
- **Documentation governance currently says `AGENTS.md` is the only root Markdown exception.**
  This file was created at the root by explicit user instruction, so `docs/README.md` should be
  reconciled in a later documentation-only change.
- **The current working tree may contain unrelated documentation moves and `.gitignore` changes.**
  Future assistants must inspect `git status` and preserve user changes instead of normalizing or
  reverting them.

## Documentation Map

### Root AI documents

| Document | Role |
| --- | --- |
| `AGENTS.md` | Mandatory repository execution rules, multi-machine assumptions, and CodeGraph policy |
| `AI_CONTEXT.md` | Fast current project context for future AI assistants; not a user README |

### Active project knowledge

| Document | Role |
| --- | --- |
| `docs/README.md` | Documentation index, lifecycle, source-of-truth rules, update triggers, and maintenance rhythm |
| `docs/PROJECT_OVERVIEW.md` | Human-readable product scope, release targets, capabilities, and basic commands |
| `docs/architecture/PROJECT_STRUCTURE.md` | Current code/module/state/route/network/BLE/cast/test architecture |
| `docs/architecture/API_INTEGRATION.md` | BoltFox (including dithering) and BoltStar AI contracts and service boundaries |
| `docs/architecture/BLE_CONNECTION_AND_IDENTITY.md` | Single-session, candidate selection, full-ID verification, battery, and lifecycle invariants |
| `docs/architecture/IMAGE_SLOT_INDEX.md` | Physical `imgIndex` persistence, parsing, lookup, fallback, and known consistency gaps |
| `docs/architecture/RESOURCE_LIFECYCLE.md` | Image cache, account isolation, temp files, memory pressure, BLE lease, and process reclamation |
| `docs/integration/APP_VS_MINIPROGRAM.md` | Current App/mini-program capability matrix and intentional platform differences |
| `docs/integration/WECHAT_LOGIN_SETUP.md` | WeChat Open Platform app registration and native Android/iOS configuration |
| `docs/runbooks/BUILD_RELEASE.md` | Android/iOS build, signing, placeholders, release regression, and store checks |
| `docs/runbooks/IOS_BLE_PERFORMANCE.md` | In-app/self-hosted BLE diagnostics, metrics, controls, and real-device decision tree |
| `docs/content/操作手册与常见问题-四语种.md` | Multilingual FAQ/manual source content for operations/backend entry |
| `docs/generated/IOS_LAUNCH_IMAGE.md` | Centralized generated/platform launch-image asset notes |

### Historical knowledge

`docs/history/2026-07/` contains implementation ledgers, audits, past comparisons, and snapshots.
Use these only to understand why a current decision exists. The Active replacement must be consulted
before applying any historical conclusion.

Current history groups include:

- legacy project/API/cross-client snapshots;
- 2026-07-17 optimization and performance analysis;
- 2026-07-19 bug-fix and FAQ rounds;
- 2026-07-20 resource and single-connection audits;
- 2026-07-22 iOS projection-performance changes;
- 2026-07-27 device-identity/battery review;
- 2026-07-28 strict device-identity and `0x04` battery-cache synchronization;
- the July runbook change digest;
- `docs/history/2026-08/` August change records, including 2026-08-04 "My Album" module merge plus
  fold-screen review and 2026-08-05 cast-success count + `FigmaScreen.fillViewport`.

## AI Working Notes

1. Re-run `codegraph status` instead of relying on copied counts; the index changes with source.
2. High-value first CodeGraph queries:
   - `main.dart BoltStarApp PhotoFrameState AppShell AppRoutes`
   - `BleController FrameBleClient serial_match connectBoundDevice`
   - `ServerImageProjectionService CastingProgressPage CastImageEditor`
   - the exact symbol being changed plus its page/state/API caller
3. CodeGraph answers current symbol/call-path questions; it does not replace compiler, tests, release
   builds, or physical-device validation.
4. Re-check `codegraph status` after pulling or substantial edits. The index is local and can lag a
   filesystem write briefly.
5. For an unfamiliar task, read in this order:
   `AGENTS.md` -> this file -> `docs/README.md` -> the relevant Active owner document -> CodeGraph
   source/call path. Read Historical files only when the reason/sequence of a decision is necessary.
6. Avoid copying volatile source listings into Markdown. Record stable constraints, external
   contracts, rationale, runbooks, and unresolved decisions; leave symbol locations/callers to
   CodeGraph.
7. If code contradicts an Active architecture document:
   - use source plus CodeGraph for what executes now;
   - do not silently discard the documented product/protocol intent;
   - identify whether the code or the document is stale, then update the correct owner artifact in
     the authorized scope.
8. Preserve unrelated worktree changes. This repository may be edited from multiple machines, and
   local state is not shared until committed/pushed through Git.

## Information Sources

### CodeGraph

- Current index status from `codegraph status`.
- Entry/state/route call graph: `main.dart`, `BoltStarApp`, `PhotoFrameState`, `AppShell`,
  `AppRoutes`.
- Network/service relationships: `ApiClient`, `BoltFoxApi`, `DitheringApi`, `BoltStarAiApi`.
- BLE identity and lifecycle: `BleController`, `FrameBleClient`, `BleConnectionLease`,
  `serial_match.dart`, `battery_cache.dart`.
- Projection call path: `CastingProgressPage`, `ServerImageProjectionService.castImages`,
  `CastImageEditor`, transfer information/rollback paths.
- Binding call path: `BindDeviceFlowPage`, `PhotoFrameState.bindDevice`,
  `BoltFoxApi.addUserProduct`.
- Battery call path: page refresh -> `PhotoFrameState.refreshConnectedDeviceInfo` /
  `_refreshDeviceBattery` -> `DeviceBatteryCache` -> `FrameBleClient.readBattery`.

### Source and configuration

- `pubspec.yaml`, `pubspec.lock`, `.metadata`, `analysis_options.yaml`.
- `lib/main.dart`, `lib/src/app/`, `lib/src/state.dart`, `lib/src/routes/`.
- `lib/src/network/`, `lib/src/device/`, and the feature directories listed above.
- `android/settings.gradle.kts`, `android/app/build.gradle.kts`,
  `android/app/src/main/AndroidManifest.xml`, and Android Kotlin host code.
- `ios/Podfile`, `ios/Runner/Info.plist`, `ios/Runner.xcodeproj/project.pbxproj`,
  `ios/Runner/AppDelegate.swift`.
- Existing files under `test/`.

### Active Markdown

- `docs/README.md` and `docs/PROJECT_OVERVIEW.md`.
- All five documents under `docs/architecture/`.
- Both documents under `docs/integration/`.
- Both documents under `docs/runbooks/`.
- The documentation index entries for `docs/content/` and `docs/generated/`.

## Unconfirmed Items

- 「待确认」 The exact Flutter release all development and build machines are expected to use.
- 「待确认」 The numeric Android `minSdk`, `compileSdk`, and `targetSdk` after resolution by the
  agreed Flutter toolchain.
- Dithering `type` keeps its original values (0 = 5.8-inch large device 680×960, 1 = 3.7-inch small device 480×720; a frame strategy, not a rotation). Swagger once described it as rotation; the owner confirmed on 2026-10-23 that the backend will align. 「待确认」 Real-device frames after the backend switch.
- 「待确认」 Whether the backend enforces one active record per device plus physical `imgIndex`.
- 「待确认」 Whether the latest deployed BoltStar AI API still matches current session creation,
  error codes, and image-message structures.
- 「待确认」 Whether firmware builds in production accept the requested iOS connection interval,
  use Apple-compatible min/max ranges, and are limited to a ten-packet receive buffer.
- 「待确认」 Whether the installed iOS BLE plugin path provides effective backpressure for every
  `writeWithoutResponse` device/runtime combination.
- 「待确认」 Production signing credentials, WeChat App ID/universal link/associated-domain state,
  and store-account configuration; these are external and must not be inferred.
- 「待确认」 Current real-device release results for login, WeChat callbacks, BLE scan/connect,
  multi-image projection, OTA, background/lock-screen behavior, and iOS throughput.
- 「待确认」 Whether `99999@qq.com` in the release checklist is the actual customer-service address.
- 「待确认」 Whether `image_cropper`/uCrop can now be removed, or remains reserved for a planned
  non-cast flow.
- 「待确认」 Whether the build runbook's CocoaPods lockfile warning is still current on every build
  machine.

## Follow-up Recommendations

1. Reconcile `docs/README.md` so its root-Markdown exception list includes this explicitly requested
   `AI_CONTEXT.md`.
2. Pin the Flutter SDK version across office/home/CI environments, then replace the related
   「待确认」 items with exact resolved Android SDK values.
3. Add orchestration tests around projection success/partial failure/rollback, bound-device
   connection candidate exclusion, binding `productId` resolution, and session-expiry cleanup.
4. Close the backend `device + imgIndex` uniqueness question; document the enforced rule and add a
   regression test for slot reuse/ghost records.
5. Run and record the iOS BLE A/B/C self-test on representative hardware, including MTU, chunk,
   retries, throughput, and connection-interval evidence.
6. Audit the unused `image_cropper` dependency and `UCropActivity` registration as one explicit
   change; do not remove only one side.
7. Treat this file as a concise current-context snapshot: update it when product scope, top-level
   architecture, critical invariants, platform targets, or major unresolved risks change. Keep
   detailed contracts and runbooks in their existing Active owner documents rather than duplicating
   them here.
