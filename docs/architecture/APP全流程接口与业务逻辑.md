# APP 全流程：接口调用与业务逻辑

> 状态：Active
> 核对日期：2026-12-24，依据 `main` 当前源码；接口字段参考线上 Swagger（2026-11-04 版本）
> 相关文档：[接口清单](APP接口清单.md)（逐个接口查参数）、[开放平台方案](../integration/开放平台方案.md)

本文按用户使用顺序，说明 APP 从登录到注销的每一步调了什么接口、怎么判断、失败怎么办。标「待后端确认」的地方，是从 APP 源码看不出服务端行为的。

## 1. 总览

### 1.1 APP 对接的四个服务

| 服务 | 地址 | 负责什么 | 鉴权 | 成功标志 |
| --- | --- | --- | --- | --- |
| BoltFox 业务服务 | `https://api.boltfox.cn` | 账号、产品、设备绑定、投屏记录、图库、星币与支付 | `userToken` | `retCode = 200` |
| IoT 服务 | `https://iot.boltfox.cn` | WiFi 版设备的状态、投屏、轮播、升级、消息 | 同一个 `userToken` | `code = 0` |
| IoT 推送 | `wss://iot.boltfox.cn/ws/push` | 设备状态、升级、消息的实时推送 | 握手 Header `userToken` | 连接成功后按设备订阅 |
| AI 服务 | 阿里云函数网关（独立域名） | 星宝对话、生图、语音识别 | `jwtToken` | `success = true` |

另有一个动态地址：图片转设备帧（抖动出帧）的域名由 IoT 服务的 `/api/device/download-endpoint` 下发，取不到就用 BoltFox 域名。

### 1.2 两种设备，两条路

**设备分蓝牙版和 WiFi 版，几乎所有设备功能都分成两套实现。** 判断依据只有一个：设备列表 / 详情接口的 `versionType`（1 = 蓝牙版，2 = WiFi 版）。

| 功能 | 蓝牙版 | WiFi 版 |
| --- | --- | --- |
| 控制通道 | 手机直接连设备（BLE） | 手机 → IoT 服务 → 设备（MQTT） |
| 使用条件 | 手机在设备旁边、蓝牙已连 | 设备在线即可，手机可以不在旁边 |
| 投屏 | 手机取回设备帧，经蓝牙传给设备 | 上传图片，服务端转换后下发 |
| 照片存在哪 | 设备内部存储，有槽位和容量上限 | 云端，设备按需下载 |
| 状态、电量 | 连上后读设备 | 查 IoT 接口，状态变化有推送 |
| 能否由服务端控制 | **不能** | 能 |

### 1.3 全流程图

```mermaid
flowchart TD
  A[启动：恢复登录态] -->|有效| D[首页]
  A -->|无| B[登录 / 注册]
  B --> D
  D --> E{有设备?}
  E -->|没有| F[搜索并绑定]
  F -->|蓝牙版| G[连接 → 读设备ID → 绑定]
  F -->|WiFi 版| H[蓝牙配网 → 绑定 → 等设备上线]
  G --> I[设备管理]
  H --> I
  E -->|有| I
  I --> J[投屏：拍照 / 相册 / 官方图库 / AI 图]
  J --> K[我的上传：再次投屏 / 删除]
  I --> L[轮播 / 升级 / 清空 / 共享 / 解绑]
  D --> M[AI 创作] --> N[星币购买]
  M --> J
  D --> O[我的：资料 / 设置] --> P[退出 / 注销]
```

## 2. 启动与登录态

### 2.1 冷启动

1. iOS 先发一次 `HEAD https://api.boltfox.cn`，只为触发系统的联网授权框，失败不影响使用。
2. 展示闪屏 1.8 秒，同时从本地读 `userToken` 和 `jwtToken`。**两个都有才算已登录**，只有一个会被清掉。
3. 有登录态先进首页，后台调 `getUserInfo` 校验；返回 401/406 就清掉登录态、回登录页。
4. 登录后查一次版本 `getLastVersion`：`isUpdate = 1` 且 `compulsory = 1` 时弹出不能关闭的升级框。查询失败或没有下载地址时放行，不把用户锁在外面。

### 2.2 两个 token 的分工

| | `userToken` | `jwtToken` |
| --- | --- | --- |
| 来源 | 登录接口同时返回 | 登录接口同时返回 |
| 用在 | BoltFox、IoT、WebSocket | AI 网关（`Authentication: Bearer`），BoltFox 请求也会带上 |
| BoltFox 怎么带 | URL query 和 Header 都带；**服务端按 query 里的鉴权** | Header |

APP 没有刷新 token 的机制，失效后只能重新登录。

### 2.3 公共参数

每个 `/Client/` 请求都带：`terminal`（安卓 1、iOS 2、小程序 3）、`language`（英 1、简中 2、繁中 3、日 4）、`device`（手机型号，可空）、`userToken`（登录后）。

### 2.4 登录失效的统一处理

触发条件：HTTP 401、`retCode` 401/406，或 IoT 返回 401。处理顺序：

断开蓝牙 → 清 AI 协议同意记录 → 清 token → 断开 WebSocket → 清设备、记录、图片缓存 → 回登录页。

会话编号会加一，旧会话里还没返回的请求结果全部丢弃，避免换账号后串数据。多个接口同时报失效只处理一次。

## 3. 登录与账号

### 3.1 邮箱注册与登录

```mermaid
sequenceDiagram
  participant U as 用户
  participant A as APP
  participant S as BoltFox
  U->>A: 填邮箱，点获取验证码
  A->>S: POST Basic/sendEmail（sendType=1）
  U->>A: 填验证码、密码
  A->>S: POST User/userRegister（密码 MD5）
  A->>S: POST User/userLogin
  S-->>A: userToken、jwtToken、用户资料
  A->>A: 保存两个 token，进首页
```

- 注册接口不返回登录态，所以注册成功后自动再登录一次。
- 密码规则：6–20 位，必须同时有字母和数字，只能是字母和数字。传输前做 32 位小写 MD5。
- `sendType`：1 注册、2 找回 / 修改密码、3 绑定 / 修改邮箱。验证码 10 分钟有效。
- 发验证码超时**不自动重试**：可能已经发出，重试会让先到的验证码作废。
- 登录返回缺少任何一个 token 都按登录失败处理。

### 3.2 微信登录

1. 调微信 SDK 授权，拿到一次性 `code`。
2. `POST User/setWechatAuthorizLogin`，提交 `code`、`terminal`、`language`、`device`。
3. 服务端用 `code` 换微信身份，返回两个 token。

`code` 只能用一次，所以这个接口**关闭全部自动重试**，APP 也会拒绝重复提交同一个 `code`。换 token 用的 AppSecret 只在服务端。

### 3.3 账号维护

| 操作 | 流程 |
| --- | --- |
| 忘记密码（未登录） | `sendEmail(2)` → `resetPassword` |
| 修改密码（已登录） | `sendEmail(2)` → `changePassword`；按 `userToken` 定位账号，不传邮箱 |
| 绑定 / 修改邮箱 | `sendEmail(3)` → `changeUserEmail`；密码留空表示只换邮箱 |
| 修改昵称 | `changeNickName` |
| 修改头像 | 本地压缩 → `Basic/setFileUpload` 取地址 → `changeAvatar` |

### 3.4 退出与注销

- **退出**：断开蓝牙 → `User/loginOut` → 清本地。接口失败也照样清本地。
- **注销**：`User/userOff` **成功后**才清本地；失败则保留登录态并提示。

## 4. 首页与「我的」

| 位置 | 接口 | 说明 |
| --- | --- | --- |
| 首页设备卡 | `UserProduct/getUserProductList` | 每次 100 条；以服务端返回为准，返回空就显示未绑定 |
| 首页 WiFi 设备状态 | IoT `GET /api/device/info` | 每台单独查；同时订阅 WebSocket，收到推送再重查那一台 |
| 我的 | `User/getUserInfo` | 设备数 `productCount`、上传数 `imgCount`、星币 `availableToken` 都来自这一个接口 |
| 我的（兜底） | `Order/getUserAccount` | 只在上面没返回 `availableToken` 时调 |

首页四个入口：上传照片、AI创作、官方图库、我的设备。点「上传照片」先检查设备（未绑定引导绑定；蓝牙版未连接自动连接；WiFi 版查在线），再选拍照、相册或官方图库。

## 5. 绑定设备

### 5.1 搜索

1. 检查蓝牙开关、定位开关（安卓 6–11）和系统授权，缺哪个就引导开哪个。
2. 同时进行三件事：
   - 蓝牙扫描 20 秒，搜到一台显示一台。蓝牙版按产品列表的 `broadcastId` 识别，WiFi 版按广播名模板识别，并从中取出 12 位设备号；
   - `Product/getProductList`：取尺寸等信息；
   - `UserProduct/getUserProductList`：已绑定过的设备显示用户起的名字。
3. WiFi 版每搜到一台，调一次 `Product/getProductByDevice` 查规格。查不到显示「未知设备」，**不允许配网**。

### 5.2 绑定蓝牙版

```mermaid
sequenceDiagram
  participant A as APP
  participant D as 设备
  participant S as BoltFox
  A->>A: 停止扫描
  A->>D: 蓝牙连接
  A->>D: 读设备信息（0x01）
  D-->>A: 完整 6 字节设备ID
  A->>S: 刷新设备列表，检查是否已绑定
  alt 已绑定
    A->>A: 直接选中，结束
  else 未绑定
    A->>S: getProductList，匹配产品
    A->>S: addUserProduct
    A->>S: 刷新列表，取 userProductId
    A->>A: 弹命名框（可跳过）→ editUserProduct
  end
```

- **设备身份只认连上后读到的完整 6 字节 ID**。广播里的 ID 可以伪造，只用来筛选；设备名可以改，不参与判断。
- 产品匹配按打分：广播名包含产品 `broadcastId` 加 10 分，名称、型号、尺寸各加 1 分，取最高分。取不到产品就中止，不会硬绑。
- 以前解绑过的设备重新绑定时，服务端会带回旧名字，以服务端为准。

### 5.3 绑定 WiFi 版（配网）

```mermaid
sequenceDiagram
  participant A as APP
  participant D as 设备（蓝牙）
  participant I as IoT
  participant S as BoltFox
  A->>D: BluFi 蓝牙连接
  D-->>A: 附近 WiFi 列表（只留 2.4G）
  Note over A: 用户选 WiFi、输密码
  A->>I: GET /api/device/provisioning/mqtt
  A->>D: ① WiFi 名称和密码
  A->>D: ② mqtt_config，等设备确认
  A->>D: ③ 国家码（失败不阻塞）
  A->>D: 开始连接 WiFi，随后断开蓝牙
  A->>S: addUserProduct（先绑定）
  loop 每 2 秒，最多 120 秒
    A->>I: GET /api/device/online（since=本次开始时间）
  end
  I-->>A: online=true，配网成功
```

- **必须先绑定再查在线**：IoT 每次都会向 BoltFox 校验绑定关系，未绑定返回 403。
- `since` 用来排除旧连接造成的误判。
- 轮询时遇到 503、403、断网都继续等，只有 401 立即停止。
- 取不到 MQTT 参数就停住，不给设备下发半套配置。
- MQTT 密码不落盘、不进日志。WiFi 密码在配网成功后保存在本机，下次自动带出。

### 5.4 接受共享（仅 WiFi 版）

1. 所有者在「共享设备」点分享：`UserProduct/getCurrentTime` 取服务器时间，拼成 H5 链接，用系统分享面板发出。
2. 对方打开链接，网页拉起 APP。未登录会先登录再继续。
3. APP 调 `chkTimeValid` 检查是否过期。
4. 检查不是自己分享的、也没有绑过，然后调 `addUserProduct`，传 `isToHave=0`、`shareUserId=所有者ID`。

成员列表来自 `getShareUserProductList`。能否移除由服务端的 `isCanDel` 决定，移除用 `delUserProduct`。

## 6. 设备管理

### 6.1 我的设备与详情

- 排序：已连接的蓝牙版 → 在线的 WiFi 版 → 未连接的蓝牙版 → 不在线的 WiFi 版；组内按绑定先后。
- 改名：`editUserProduct(productName)`，最多 20 个字符。
- 详情：`getUserProductDetail`，带上当前固件版本 `productVersionNo`，服务端据此返回 `isUpdate`、`newVersionNo`、`downloadPath`。

WiFi 版设备状态：

| 状态 | 含义 | 能否操作 |
| --- | --- | --- |
| `ONLINE` | 在线 | 能 |
| `SLEEPING` | 休眠中 | 不能，提示唤醒 |
| `SHUTDOWN` | 已关机 | 不能，弹框提示 |
| `LOCAL_TF` | 本地模式（播放 TF 卡） | 不能，需在设备端恢复网络 |
| `OFFLINE` | 离线 | 不能，可引导重新联网 |
| 其他 / 查询失败 | 未知 | 投屏、轮播、升级入口会现查一次，不在线不放行 |

### 6.2 蓝牙连接（蓝牙版）

- 同一时间只连一台。连另一台前先断开当前的。
- 顺序：复用当前连接 → 系统已连接的设备 → 上次的直连记录（3 秒）→ 完整扫描。
- 连上后读完整设备 ID 核对，不一致就断开继续找。
- 电量用单独的指令读，缓存 15 秒。10% 以下、主动操作时提醒一次。
- 切到后台保留连接 15 分钟，息屏 30 分钟。

### 6.3 轮播

| | 蓝牙版 | WiFi 版 |
| --- | --- | --- |
| 设置方式 | 蓝牙指令 `0x10`：模式 + 间隔 | `POST /api/device/strategy` |
| 间隔 | 服务端 `carouselInterval`（分钟）优先，其次设备当前值，最后默认 2 小时 | 按间隔，或按固定时间点 |
| 选图 | 设备里的全部照片 | 可选最多 100 张；不选表示全部 |
| 关闭 | 蓝牙指令 | `POST /api/device/strategy/stop` |

WiFi 版只有**写进「我的上传」记录、并带有设备文件地址 `imgBle`** 的照片能参加轮播，因为设备拉的播放列表读的就是这份记录。

### 6.4 固件升级

- **蓝牙版**：详情接口拿下载地址 → 下载固件 → 校验包头、面板、版本 → 经独立的 OTA 蓝牙服务（FF10）分包发送 → 设备确认后重启。没收到设备最终确认就按失败处理。目前不向服务端回报升级结果。
- **WiFi 版**：`POST /api/device/ota` 下发 → 每 3 秒查 `GET /api/device/ota/status`，同时听推送。状态依次为 `SENT` → `DOWNLOADING` → `FLASHING` → `VERIFYING` → `SUCCESS`，失败为 `FAILED` / `TIMEOUT`。任务编号存本地，退出再进能接着看；服务端只保留 2 小时。
- **提醒**：`compulsory` 为 1 或 2 时，进详情页弹一次提醒；3 只显示红点。

### 6.5 清空、解绑、删除

| 操作 | 蓝牙版 | WiFi 版 |
| --- | --- | --- |
| 一键清空 | 必须已连接：删设备照片（`0x12`）→ `clearUserProductImg` | 仅所有者：`clearUserProductImg` → IoT `photo/delete(all)` → `restore-builtin` |
| 解除绑定 | `delUserProduct`，设备上照片保留 | `delUserProduct`，照片保留 |
| 删除设备 | 先清空，成功后再解绑 | 先清空，再解绑 |

清空失败会停下，不继续解绑，避免照片留在一台管不到的设备上。

### 6.6 WiFi 版其他功能

- **消息中心**：`/api/notification/list`、`unread-count`、`read`。收到 `notification.new` 推送后重查未读数。类型有上线、离线、低电量、信号弱、投屏结果、升级结果、轮播未发送。
- **切到 TF 卡播放**：先查在线和是否插卡 → `POST /api/device/play-tf` → 等推送 `command.result`。HTTP 成功只表示已下发。
- **定时休眠**：接口和页面都在，入口按产品要求隐藏。

## 7. 投屏

### 7.1 选图到预览（两种设备相同）

1. 图片来源：拍照、相册、官方图库、AI 生成图、「我的上传」再次投屏。网络图片先下载到本地。
2. 一次最多 10 张；内部白名单账号 100 张。
3. 预览页可以缩放、移动、旋转、切换横竖构图。
4. APP 按设备像素导出成品图。横竖向的旋转角来自设备的 `rotationDegree`（没有则 270°）和 `verticalRotation`（没有则 0°）。

**裁剪、旋转、缩放全部在 APP 完成**，服务端收到的已经是设备尺寸的图。这一点对开放平台很关键。

### 7.2 蓝牙版投屏

```mermaid
sequenceDiagram
  participant A as APP
  participant S as BoltFox
  participant T as 出帧服务
  participant D as 设备
  A->>D: 读设备信息：已用槽位
  par 每张图并行
    A->>S: setUserProductUpload（原图，状态=未成功）
    S-->>A: taskId
  and
    A->>T: imageDitheringBinDownload（成品图）
    T-->>A: 设备帧 .bin
  end
  A->>A: 校验字节数 = 宽×高÷2
  A->>D: 蓝牙分包写入空闲槽位
  D-->>A: 写入完成
  A->>S: editUserProductImgRecord（taskId，状态=成功，槽位）
  A->>D: 全部传完后刷新屏幕一次
```

- 传第 N 张时，后台同时准备第 N+1 张。
- 字节数不对就不发给设备。
- 单张失败：删掉设备上刚写的这张，并停止后面的。**已成功 1 张以上按部分成功处理**。
- 全部结束后只刷一次屏，显示本批第一张成功的照片。
- 记录回写在后台进行。失败时照片在设备上，但「我的上传」看不到。
- 出帧参数 `type` 优先用产品的 `screenType`，没有才按尺寸推算。

### 7.3 WiFi 版投屏

```mermaid
sequenceDiagram
  participant A as APP
  participant I as IoT
  participant D as 设备
  participant S as BoltFox
  loop 每张图
    A->>I: POST /api/device/play（图片，refresh=是否最后一张）
    I->>I: 转成设备文件并存云端
    I-->>A: binUrl、msgid、status
    A->>S: setFileUpload（原图）
    A->>S: addUserProductImgRecord（img，imgBle=binUrl）
  end
  I->>D: 最后一张下发刷屏
  D->>I: 结果
  I-->>A: 写入消息中心
```

- 前面几张 `refresh=false` 只上传，最后一张才刷屏。
- **接口返回 `SENT` 就算完成**，不等设备刷屏。真实结果看消息中心。
- 每张图带一个 `Idempotency-Key`，服务端 10 分钟内去重；点「重试未成功的」会复用。
- **相册记录由 APP 写**，不是 IoT 写。写失败不影响投屏，但这张不会出现在「我的上传」，也不能参加轮播。
- 设备正在轮播时，可以选「同时加入轮播」。

## 8. 我的上传

- 列表是投屏成功的记录：`getUserProductImgRecordList`，`deviceUploadState=1`，每页 21 条。选了具体设备就带 `deviceId`，能看到这台设备上所有成员的上传。
- 进页查 `getUserProductClearImg`。照片在别处被清空过时提醒重新上传，确认后用 `editUserProduct(isClearImg=0)` 复位。
- 再次投屏：下载原图，走完整投屏流程，产生一条**新记录**。

删除逻辑：

| | 蓝牙版 | WiFi 版 |
| --- | --- | --- |
| 前提 | 连上这台设备 | 不要求在线 |
| 顺序 | 删设备照片（`0x12`）→ 删记录 | 删记录 → 删云端文件（每批 200） |
| 定位照片 | 记录里的槽位 `imgIndex`；任何一张缺槽位就整批不删 | 记录里的 `imgBle` |
| 部分失败 | 两边互不阻断，分别提示；设备繁忙时整批不删 | 两边互不回滚 |
| 删光 | 设备自动显示空屏 | 再调 `restore-builtin` 恢复内置图 |

槽位 `0` 是合法的第一个位置，判断时不能当成空值。

## 9. 官方图库

`getImgCategory`（「全部」由 APP 自己加）→ `getProductImgList` 分页 → `getProductImgDetail`。收藏和取消收藏是同一个接口 `setImgCollected`，返回值含义没有定义，APP 按当前状态取反。投屏时选设备 → 连接或查在线 → 下载图片 → 进预览页。

## 10. AI 创作

1. 首次使用必须同意 AI 服务协议。同意记录按「协议版本 + 用户」存本机，退出登录后清除。
2. 每次发送前调 `Order/chkAiDialogue`：返回 200 放行；**`retCode = 403` 表示星币不足**，提示购买；其他错误放行，由 AI 服务再判断。
3. 没有会话先 `POST /session/new`；最多 20 个会话。
4. 用户图片压到约 100KB，经 `Basic/setFileUpload` 取地址，一次最多 5 张。
5. `POST /chat` 流式返回，事件有 `init`、`pre_text`、`progress`、`image`、`text`、`done`、`error`。
6. **扣费在服务端**，APP 只在结束后重新查余额。
7. 语音：iOS 用系统识别；安卓录音后传 `POST /speech/recognize`。
8. 生成的图可以下载或投屏，投屏走第 7 节的流程。

中途断开时保留已生成的内容，且不给重试入口，避免重复扣费。

## 11. 星币购买

| | 安卓 | iOS |
| --- | --- | --- |
| 渠道 | PayPal（`payType=3`） | Apple 内购（`payType=2`） |
| 套餐 | `getGoodsList` | `getGoodsList` 的 `appleProductId` + StoreKit 查价 |
| 建单 | `addOrder` → `setCreatePay` | `addOrder` |
| 付款 | 外部浏览器打开授权页 | StoreKit 付款 |
| 付款后 | 回跳网页调 `getPayPalNotify` 触发扣款，再拉起 APP；网页没调成功才由 APP 补调。同一单不能调两次 | `setApplePayVerifyReceipt` 提交收据 |
| 确认到账 | 轮询余额，超时再查 `getPayQuery` | 查订单 + 余额，确认后才结束交易 |

**到账只以服务端余额变多为准**，不以「跳回来了」为准。查不清时提示「结果确认中」，不说失败。

## 12. 通用规则

### 12.1 超时与重试

| 类型 | 超时 | 自动重试 |
| --- | --- | --- |
| BoltFox 普通请求 | 10 秒 | 网络失败重试 2 次，间隔 0.5 秒 |
| BoltFox 上传 | 20 秒 | 不重试 |
| 抖动出帧 | 20 秒 | 网络失败共试 3 次，间隔 0.8 秒 |
| IoT 查询 | 10 秒 | 网络失败重试 2 次 |
| IoT 操作 | 10 秒（投屏 60 秒） | 不重试 |
| AI 普通请求 | 15 秒 | 不重试 |
| AI 流式对话 | 等响应 60 秒，中途静默 120 秒 | 不重试 |

业务错误一律不重试。超时后不重试的接口：发验证码、绑定设备、新增投屏记录、创建支付。超时和断线都不重试的：微信登录、PayPal 扣款、苹果验单、按设备号查产品。

### 12.2 实时推送

一个 APP 只有一条 WebSocket，有 WiFi 版设备时才连。每 30 秒发心跳，断线后按 1、2、4 秒递增重连，最长 30 秒。**断线期间的推送会丢，重连后必须用接口补查。**

APP 使用的推送：`device.status`、`notification.new`、`ota.result`、`command.result`。`play.result` 服务端会推，APP 目前不用。

## 13. 梳理中发现的问题

以下是对着源码核对时看到的，按影响排序。前三项涉及安全或资金，建议先处理。

| # | 问题 | 影响 | 建议 |
| --- | --- | --- | --- |
| 1 | 共享链接的设备号、所有者 ID、时间戳都是明文，没有签名。接受时由客户端直接提交 `isToHave=0` 和 `shareUserId` | 如果服务端没有另外校验，知道设备号和所有者 ID 的人可以自己拼链接加入设备。**待后端确认** | 改为服务端签发一次性邀请码 |
| 2 | PayPal 扣款由回跳网页或 APP 调 `getPayPalNotify` 触发 | 用户同意付款后在网页打开前关掉浏览器，就不会扣款也不到账，除非服务端已有兜底。**待后端确认** | 服务端接 PayPal webhook |
| 3 | `userToken` 放在 URL 里 | 会进网关日志和代理日志 | 服务端支持只从 Header 读，再逐步去掉 query |
| 4 | WiFi 升级时固件地址由客户端传入 | 如果服务端不限制域名，设备可能被刷入任意固件。**待后端确认是否已加白名单** | 服务端按设备和版本自己取地址 |
| 5 | WiFi 版投屏后由 APP 写相册记录 | 中途退出或断网会丢记录，照片不能轮播 | 由服务端在投屏成功后写 |
| 6 | 账号冻结码 405、409 没有专门处理 | 冻结用户停留在页面里，每个操作都报错 | APP 按登录失效处理并说明原因 |
| 7 | 同一设备的 `imgIndex` 没有唯一约束 | 极端情况下会删错照片 | 服务端写入新记录时清掉同槽位的旧记录 |
| 8 | iOS 内购的发币时机和 `payState` 取值没有定义 | 到账确认只能靠余额变化推断 | 见 [iOS 内购对照](../integration/IOS_IAP_BACKEND_ALIGNMENT.md) |
| 9 | 没有 token 刷新机制 | 失效后只能重新登录 | 随开放平台一起补，见方案第 5 节 |
