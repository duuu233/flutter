# BoltStar 接口与服务集成

> 文档类型：Integration Architecture  
> 状态：Active  
> 最后核验：2026-10-23\
> 维护责任：网络层、账号、设备、投屏与 AI 模块维护者  
> 事实来源：`lib/src/network/`、后端 Swagger、跨端对齐结论

> 2026-12-24 起，全部接口（含 WiFi 版的 IoT 服务）以 [APP 接口清单](APP接口清单.md) 为准，流程见 [APP 全流程](APP全流程接口与业务逻辑.md)。本文保留支付、AI、出帧的细节与沿革，个别旧描述（如 AI 超时、入口位置、语音占位）已过时。

## 1. 服务边界

BoltStar 当前使用两套不同的远端服务（2026-10-23 起抖动出帧并入 BoltFox，第三方 seekink 停用）：

| 服务 | 客户端入口 | 用途 | 响应/鉴权 |
| --- | --- | --- | --- |
| BoltFox API | `BoltFoxApi` / `ApiClient` | 账号、产品、设备、图库、投屏记录、版本、文件上传 | `retCode/retMsg/retData`；业务 token |
| BoltFox 抖动出帧 | `DitheringApi` → `ApiClient.postMultipartForBytes` | 原图转设备六色 `.bin` 帧（`POST /Client/Basic/imageDitheringBinDownload`） | 公共参数与用户自己的 userToken 同其它 `/Client/` 接口；成功响应体是二进制，报错回 `retCode/retMsg` |
| BoltStar AI | `BoltStarAiApi` | 星宝会话、图文对话、图片增强 | 独立 `{success,code,data,params,detail}`；不走 `ApiClient` |

两套服务不得因为“都是 HTTP”而合并响应模型。特别是 AI 的 `detail` 只允许写工程日志，不能直接
展示给用户。

## 2. BoltFox 公共规则

- Base URL：`https://api.boltfox.cn`
- 客户端封装：`lib/src/network/api_client.dart`
- 业务接口：`lib/src/network/boltfox_api.dart`
- `retCode=200` 表示成功；鉴权失效由 `ApiException.isAuthError` 识别 401/406。
- 公共参数 `device`、`terminal`、`language`、`userToken` 由网络层注入。
- `terminal`：Android=1、iOS=2、小程序=3。
- App 保留版本检查和 Android 下载接口；`userOffPC` 仅 PC 使用，App 跳过。
- 密码在客户端使用小写 32 位 MD5；服务端参数名仍以 Swagger DTO 为准。

## 3. BoltFox 当前接口

### 基础能力

| 能力 | 接口 | 客户端方法 | 关键规则 |
| --- | --- | --- | --- |
| 邮箱验证码 | `POST /Client/Basic/sendEmail` | `sendEmail` | sendType：1 注册、2 找回/改密、3 改邮箱 |
| 版本检查 | `GET /Client/Basic/getLastVersion` | `getLastVersion` | Android/iOS 均使用 |
| Android 下载 | `GET /Client/Basic/getAndroidDownload` | `getAndroidDownload` | 仅 Android 安装引导 |
| 基础数据 | `GET /Client/Basic/getBasicData` | `getBasicData` | 配置/字典 |
| 图片抖动出帧 | `POST /Client/Basic/imageDitheringBinDownload` | `DitheringApi.requestFrameBin` | form-data：`color=BWRYGB`、`imageDitheringModes=2`、`type`、`file`；返回 .bin 二进制（2026-10-23 替代第三方接口与 `getXTYUserToken`）；2026-11-02 起基地址先 `GET https://iot.boltfox.cn/api/device/download-endpoint`（Header `userToken`，返回 `{ code: 0, msg, data: { region, endpoint } }`，`data.endpoint` 为基地址如 `https://apirp.boltstar.net`）取得，再拼本路径，参数不变；取不到回落 `ApiConfig.baseUrl` |
| 通用文件上传 | `POST /Client/Basic/setFileUpload` | `setFileUpload` | form-data 字段 `fileParam` |
| 投屏原图上传 | `POST /Client/Basic/setUserProductUpload` | `setUserProductUpload` | 建记录并上传原图 |

### 账号

| 能力 | 接口 | 客户端方法 | 关键规则 |
| --- | --- | --- | --- |
| 微信移动应用登录 | `POST /Client/User/setWechatAuthorizLogin` | `weChatMobileLogin` | 只提交 SDK 一次性 code；**关闭全部自动重试**（超时与连接中断都不重试），业务层还拒收已提交过的 code。小程序的 `setWechatAppLogin` 是另一条链路（授权手机号），App 不用 |
| 邮箱注册 | `POST /Client/User/userRegister` | `userRegister` | `userEmail/verifyCode/password/confirmPassword` |
| 邮箱登录 | `POST /Client/User/userLogin` | `userLogin` | 成功后写入 `ApiSession` |
| 用户资料 | `GET /Client/User/getUserInfo` | `getUserInfo` | 昵称、头像、邮箱、用户 ID |
| 修改昵称/头像 | `POST changeNickName/changeAvatar` | 同名方法 | 头像先走通用上传 |
| 绑定/修改邮箱 | `POST /Client/User/changeUserEmail` | `changeUserEmail` | sendType=3 |
| 忘记密码 | `POST /Client/User/resetPassword` | `resetPassword` | 未登录流程，sendType=2 |
| 已登录改密 | `POST /Client/User/changePassword` | `changePassword` | userToken 定位账号，无邮箱字段 |
| 邮箱存在校验 | `POST /Client/User/chkUserEmailNotExist` | `chkUserEmailNotExist` | 注册前置 |
| 退出登录 | `POST /Client/User/loginOut` | `loginOut` | 随后清会话与图片缓存 |
| 用户注销 | `POST /Client/User/userOff` | `userOff` | 随后清会话与图片缓存 |

`userOffPC` 不属于 App。

### 产品、设备与图库

| 能力 | 接口 | 客户端方法/落点 |
| --- | --- | --- |
| 产品列表/广播白名单 | `GET /Client/Product/getProductList` | `getProductList` / `getProductBroadcastIds` |
| FAQ | `GET /Client/Product/getProductFaqList` | `getProductFaqList` |
| 绑定设备 | `POST /Client/UserProduct/addUserProduct` | `addUserProduct` |
| 设备列表/详情 | `GET getUserProductList/getUserProductDetail` | 同名方法 |
| 修改/删除设备 | `POST editUserProduct/delUserProduct` | 同名方法 |
| 清空设备记录 | `POST clearUserProductImg` | `clearUserProductImg` |
| ~~图库列表/删除~~ | ~~`GET getUserProductImgList` / `POST delUserProductImg`~~ | **2026-08-17 端上删除**（后端接口仍在）。「我的相册」铺的是投屏成功记录，删除只认记录自己的 `imgIndex`、再次投屏直接用记录自己的 `img`；端上删除 = 设备槽位 `0x12` + `delUserProductImgRecord`，图库照片的清理归后端。勿再接回 |
| 投屏记录列表/删除 | `GET getUserProductImgRecordList` / `POST delUserProductImgRecord` | 同名方法 |
| 投屏记录新增/更新 | UserProduct 图片记录接口 | `ProjectionService` 成功/失败回写 |
| 星币余额 | `GET /Client/Order/getUserAccount` | `getUserAccount` → `AiToken.fetchBalance` / `StarCoinApi.fetchAccount` |
| 星币购买/消费记录 | `GET /Client/Order/getUserAccountTrade` | `getUserAccountTrade` → `StarCoinApi.fetchRecords` |
| 星币消耗规则 | `GET /Client/Order/getAiConfigList` | `getAiConfigList` → `StarCoinApi.fetchRules`（`retData` 是**裸数组**，顺序原样保留） |
| 星币套餐 | `GET /Client/Order/getGoodsList` | `getGoodsList` → `StarCoinApi.fetchPackages`（2026-08-27 新接） |
| 建单 | `POST /Client/Order/addOrder` | `addOrder` → `StarCoinApi.createOrder`。入参 `goodsId`+`payType`，**出参 `orderNo` 是后面两步的钥匙** |
| iOS 内购验收据 | `POST /Client/Pay/setApplePayVerifyReceipt` | `setApplePayVerifyReceipt` → `AppleIapController`。JSON `receiptData` 为传统 Base64，另传业务 `orderNo` 与苹果 `transactionId`；关闭所有自动 POST 重试。后端验成功负责发币；最新 Swagger 已有三个入参及验单输出 DTO，异步交付/查单语义待确认；当前保留匹配交易、查订单和到账确认；[完整契约](../integration/IOS_IN_APP_PURCHASE.md) |
| 创建支付 | `POST /Client/Pay/setCreatePay` | `setCreatePay` → `StarCoinApi.createPay`。安卓取 `payPalApproveUrl` 跳授权；出参是三渠道共用壳。⚠️ **2026-08-31 新增入参 `payPalCancelUrl`**（取消后浏览器跳的地址，端上传深链 `boltstar://pay/paypal/cancel`） |
| 查支付侧订单 | `GET /Client/Pay/getPayQuery` | `getPayQuery` → `StarCoinApi.queryPay`。⚠️ `payState` 枚举后端未给，端上只认 **1=已支付** |
| 官方图库分类/列表/详情 | `GET /Client/Product/{getImgCategory,getProductImgList,getProductImgDetail}` | 同名方法 → `OfficialGalleryApi` |
| 图片收藏/取消、收藏列表 | `POST /Client/Product/setImgCollected`、`GET /Client/Product/getProductImgCollectionList` | 同上。⚠️ 收藏切换返回的布尔语义未定，端上按**取反当前态**推新状态 |
| 能否发起 AI 对话 | `GET /Client/Order/chkAiDialogue` | `chkAiDialogue` → `AiToken.canDialogue` |

设备扫描、连接、电量、轮播、刷屏、清空物理存储和 OTA 的核心动作是 BLE 端能力，不应在接口
清单中伪装成后端接口。

iOS 的原生商品 ID 来自 `getGoodsList.appleProductId`，建单使用 `payType=2`，不调用 `setCreatePay`。
2026-10-12 最新 Swagger 已有订单号/苹果交易号及验单输出 DTO，成功码为 200；异步发币和幂等交付待确认，见
[iOS 内购](../integration/IOS_IN_APP_PURCHASE.md) 与 [后端文档对照](../integration/IOS_IAP_BACKEND_ALIGNMENT.md)。

## 4. FAQ 读取规则

- Client FAQ 接口不带 `productId`，因此按语言读取全局 FAQ，不做设备过滤。
- 必须依据 `recordCount`/`pageCount` 翻页读完，不能用“返回条数小于 pageSize”提前停止。
- `grade` 只存在于后台 DTO，客户端保持后端顺序，不自行重排。
- 切换语言后重新拉取；空结果同样覆盖旧列表，避免旧语种残留。
- FAQ HTML 子集由 `SimpleHtmlText` 渲染。

用户可见内容见 `../content/操作手册与常见问题-四语种.md`。

## 5. 图片槽位与抖动服务

- 投屏成功时把设备物理槽位 `imgIndex` 回写到后端记录。
- 删除与刷屏优先使用真实 `imgIndex`；无索引的旧记录才允许回退推算。
- `imgIndex=0` 是合法槽位，判空只能使用 `<0`/`>=0`。
- 抖动出帧用用户自己的登录态；401/406 按登录过期处理（清会话），网络失败退避重试共 3 次，业务报错不重试。
- 投屏记录上传与设备帧获取可以并行，但只有 BLE 成功后才能把记录标记为成功。

槽位长期规则见 `IMAGE_SLOT_INDEX.md`。

## 6. BoltStar AI

实现：`lib/src/network/boltstar_ai_api.dart`

- 非流式 Base URL：`https://boltstaat-agent-fwdomalzks.ap-southeast-1.fcapp.run`
- 普通请求超时 15 秒；对话/图片增强 120 秒。
- `user_id` 由 BoltFox 用户 ID 派生；未登录使用受控 demo ID。
- **2026-08-12 起 `/chat` 还带 `usertoken`**（全小写）：值是登录接口下发的 `userToken`
  （BoltFox 公共参数那一枚，**不是** `Authentication` 头里的 `jwtToken`），AI 网关拿它回
  BoltFox 侧核对用户与扣费。名字或取值错了不会报错，只会静默变成「服务端认不出这个用户」。
- 会话：新建、列表、删除。
- 历史：读取、逐条删除。
- 对话：`POST /chat`，支持最多 **5** 张公网图片 URL（2026-08-12 由 4 张放宽；
  ⚠️ BoltStar 文档 §二写的仍是 4 张，若服务端未同步放宽，第 5 张会被回 20012）。
- 图片增强：`POST /image/enhance`。
- 图片先压缩并通过 BoltFox `setFileUpload` 获得公网 URL，再提交 AI。
- 文本、生成提示词和用户图片提交给阿里云百炼前，客户端必须确认当前 BoltFox 用户已同意
  “BoltStar AI服务协议”；拒绝后允许继续输入/浏览，但所有发送入口持续拦截并再次引导。
- 同意状态由 `AiServiceConsent` 按“协议版本 + 用户 ID”写入 `SharedPreferences`，不允许跨账号复用；
  退出、注销成功或 401/406 登录态失效后清除。
- 完整四语种条款位于设置页 `AiServiceAgreementPage`；协议版本当前为 `2026-07-28-v2`。
- 阿里云网关返回固定大写字段错误 `Code=JWTTokenIsMissing`、
  `Message=the jwt token is missing` 时，AI 网络层生成受信用户文案，toast 展示错误码、
  Message 与动态 `RequestId`。其它 `detail` 仍只允许写日志，不得展示。
- 正式用户入口 2026-08-19 起开放（`kAiEntryEnabled=true`，与小程序 `aiEntryEnabled` 同口径）：
  首页/我的底部 tab 栏中间新增「AI助手」一格。开关仅留作灰度/应急下线；调试暗门保留，
  但调试台只在 debug 构建可达，关掉开关的正式包等于整块功能不可见。
- 语音输入仍是占位；下载只写应用缓存目录。

### 星币（Order / Pay）

星币管理套餐卡：原约单价文案改为带删除线的静态 `￥0.01`，仅为展示占位，后续按正式接口字段接入；实际购买金额继续使用套餐售价。卡片支持至少六位整数及两位小数，保留横滑和选中样式。确认购买页的已有单价计算不受本次调整影响。

⚠️ **支付渠道按端分工**（产品口径 2026-08-27，**不是三端同一套**）：

| 端 | 渠道 | `payType` | 状态 |
| --- | --- | --- | --- |
| 微信小程序 | 微信支付（虚拟支付） | 1 | 小程序端已上线 |
| **安卓 App** | **PayPal** | **3** | **2026-08-27 接入**（本仓） |
| iOS App | Apple 内购 | 2 | **前端已接入，待真机联调**；2026-10-12 按确认的三个参数提交传统 Base64 收据，交付契约见 [iOS 内购](../integration/IOS_IN_APP_PURCHASE.md) |

端上不要按平台现写 `if`，取 `StarPayType.forCurrentPlatform`；能不能买取
`StarPayType.supportedOnThisApp`，iOS 建单前还须通过 StoreKit 商品和支付权限预检。
入口显示由 `StarPayType.moduleHiddenOnThisApp` 单独控制，2026-10-10 起为 false，恢复 iOS 原有入口。

安卓 PayPal 的完整链路（编排在 `features/star/star_purchase.dart`）：

1. `GET /Client/Order/getGoodsList` 取套餐；
2. `POST /Client/Order/addOrder`（`goodsId` + `payType=3`）→ 拿 **`orderNo`**；
3. `POST /Client/Pay/setCreatePay`（`orderNo` + `payType=3` + `payPalCancelUrl`）→ 拿 `payPalApproveUrl`；
   入参里的 `device`/`language`/`terminal`/`userToken` 由 [ApiClient] 经 header + query 注入，
   业务层只传前两个；
4. `url_launcher` 以 `LaunchMode.externalApplication` 跳授权（**不用内嵌 WebView**：
   PayPal 风控会拒一部分内嵌 WebView 的登录，且装了 PayPal App 时外跳能直接唤起它）；
5. 用户切回 App（页面监听 `AppLifecycleState.resumed`，另有「我已完成支付」手动兜底）后
   **轮询 `getUserAccount` 直到余额变多**——退避 ~9.4s，与小程序 `CONFIRM_DELAYS` 同节奏；
   超时再查一次 `GET /Client/Pay/getPayQuery` 把措辞分成「已付款、稍后到账」与「结果确认中」。

⚠️ **铁律：不拿「用户跳回来了」当成功。** approve 只是授权，扣款/发货是渠道回调打到我们后端
之后的事；用户在 PayPal 点取消同样会跳回 App。端上唯一可信的判据是**服务端余额变多**
（与小程序「不拿支付 success 回调加余额」同一条规矩）。

✅ **capture 由后端在回调里做**（2026-08-27 确认）。PayPal Orders v2 的第三步 capture 是
**PayPal 的服务端 API**（要商户 secret 换的 OAuth2 token），端上做不了也不该做 ——
`setCreatePay` 若透传 PayPal 原始返回，`links` 里那条 `rel:"capture"` **端上一概不解析、不调用**。
⚠️ 代价是到账要走「PayPal 回调 → 后端 capture → 入账」**两跳**，比小程序的微信回调更长，
而 `StarPurchase.confirmDelays` 的 9.4s 是照搬小程序的，**联调必须实测**。

✅ **2026-08-31 直接核了线上 swagger（`https://api.boltfox.cn/v2/api-docs`），两条旧 TODO 有了答案**：
1. **`setCreatePay` 的出参形状**——swagger 的 `支付创建接口输出参数` 就是**映射过的那套**
   （`payPalApproveUrl` / `payPalOrderId` / `exceptionMsg` + 微信 8 个 + 支付宝 1 个），
   **没有** PayPal 原始的 `id` / `status` / `links[]`。端上仍保留「原始返回」那条兜底分支
   （后端曾给过那种样例，留着无害），但以映射字段优先。
2. **币种**——`ClientGoodsApiOut` 一直有 **`currencySymbol`**（描述「币种符号$,¥」），
   也就是**币种由后端按商品下发**。端上原来写死 `¥` 是错的，PayPal 侧若收美元，
   表现是最坏的那种：**页面写着 ¥、PayPal 扣的是 \$**。已改为取
   `StarPackage.currencySymbol`，后端没给才退回 `kStarCurrencySymbol`（`¥`）。

✅ **回跳口径已定稿（2026-08-31，成功与取消两条都有）**。

`setCreatePay` 的两个入参 **`payPalReturnUrl` / `payPalCancelUrl` 都由端上传**，传的是我们自己的
**https 中转页**，中转页再用 `boltstar://` 把 App 拉起来：

```
授权成功：PayPal --302--> https 中转页?token=..&PayerID=..
          --JS--> boltstar://pay/paypal/return?token=..&PayerID=..
          --> 安卓 PayPalRedirectActivity（记一次性标记 + 把 App 原任务提回前台）
          --> 确认购买页 resumed 时经 StarPurchase.consumeReturn() 读走
          --> GET /Client/Pay/getPayPalNotify?token=..&PayerID=..（**后端据此 capture 扣款、入账**）
          --> 照旧轮询余额确认到账

用户取消：PayPal --302--> https 中转页 --JS--> boltstar://pay/paypal/cancel
          --> StarPurchase.consumeCanceled() --> 当场提示「已取消支付」，不走轮询
```

⚠️ **中间那个 https 页不能省**（别改成让 PayPal 直接 302 到 `boltstar://`）：
① PayPal 对 `return_url` 按 URI 校验，非 http(s) 收不收没有保证，拒了的话 `setCreatePay`
当场就失败、连授权页都拿不到；② 更要命的是 **Chrome 会拦掉「服务端 302 直跳自定义 scheme」**
这种非用户手势的外跳 —— 表现是用户停在空白页、什么都不发生且**不报错**。
中转页里的跳转属于页面内导航，绕开了这条限制，安卓还能用 `intent://` 写法，
拉不起 App 时页面还能给一句「请返回 App 查看」的兜底。

⚠️ **两组地址职责不同，别混用**：`StarPurchase.returnUrl` / `cancelUrl` 是**交给 PayPal 的**
（https，✅ 2026-09-01 已部署在 **API 同域名**下：
`https://api.boltfox.cn/return.html` / `https://api.boltfox.cn/cancel.html`，页面源码在 `deploy/paypal/`。
⚠️ 同源是有意的：`return.html` 自己要调 `getPayPalNotify` 触发 capture，同域才免 CORS。
换域名用 `--dart-define=PAYPAL_RETURN_URL= / PAYPAL_CANCEL_URL=` 覆盖，但要同时安排 CORS）；`StarPurchase.appReturnLink` / `appCancelLink` 是**中转页拉起
App 用的**深链，PayPal 不认识它，且必须与 `AndroidManifest.xml` 里 `PayPalRedirectActivity`
的 intent-filter 逐字一致 —— `test/star_purchase_test.dart` 有一条测试拿清单来比对，防止只改一处。

⚠️ **`getPayPalNotify` 不是查询、是触发扣款**：底层两个重试开关都关掉了
（超时/连接中断重试都可能重复 capture 同一单，与微信登录那条同一套理由；
为此给 `ApiClient.getJson` 补了这两个参数 —— **「GET」不等于「幂等」**）。
它的出参后端只说了「和其它接口一样」（`retCode/retMsg/retData` 那层壳），
`retData` 具体结构没给，端上三种形状都认、认不出以「接口 200」为准（`StarPayNotify.fromRetData`）。

⚠️ **仍待后端确认的链路风险：capture 是被 App 调 `getPayPalNotify` 触发的**，
用户点了同意却**没跳回 App**（关掉浏览器 / 中转页没拉起 App / 进程被回收）时扣款不会发生，
表现是「用户以为付了、余额一直不变」。端上补不了这一段，需要后端加 **webhook 兜底**
（PayPal 推 `CHECKOUT.ORDER.APPROVED`，后端自己 capture，不依赖用户跳不跳回来）。

⚠️ 回跳只是把等待缩短，**永远不是付款成功的凭据**：到账判据始终是「服务端余额变多」，
`AppLifecycleState.resumed` + 「我已完成支付」+ 9.4s 退避轮询这套兜底一条都不能撤。

AI 模块用到的两个只读/校验接口：

- `GET /Client/Order/getUserAccount` —— 取 `availableToken`（**String**，端上转数字）作 AI 侧余额展示。
  取不到显示 `--`，**不用 0 兜底**；端上**不得**自减（没有「消费星币」的 Client 端点，扣费在服务端）。
- `GET /Client/Order/chkAiDialogue` —— 发送前的唯一闸。
  ⚠️ **两种答复不对称**：可以发＝`retCode 200` + `retData true`；
  **不能发＝`retCode 403`** + `retMsg"token余额不足，需要最低余额：30.0 token"` + `retData null`，
  也就是否定答复走的是 `ApiException` 那条**失败**路径 —— 只认 `retData==true` 会把它当成
  「接口挂了」而放行。判定与兜底收在 `AiToken.canDialogue`：除 403 外的失败一律**放行**
  （读不到判据就锁死 AI 是更糟的失败模式，`/chat` 侧服务端会再拒一次）。

## 7. 已知待确认

- 抖动接口 `type` 数值沿用原定义（0=5.8寸大设备、1=3.7寸小设备，出帧策略非旋转角）；Swagger 曾描述为屏幕旋转，2026-10-23 用户确认由后端对齐。后端切换后的真机出帧仍需验证。
- 后端需要保证同一设备同一 `imgIndex` 的记录唯一性，避免旧记录幽灵指向已复用槽位。
- AI 接口版本变化必须同时核对会话创建时机、错误码和图片消息结构。
- `setImgCollected`（图库收藏，小程序已接）与 `chkAiDialogue` 返回布尔的语义都要与后端确认；
  后者端上按「403 = 不允许」判定，改码就会失效。
- 发布前必须验证微信、版本检查、图片上传、抖动 token 刷新和注销清理。

## 8. 维护规则

- 当前契约只维护在本文；阶段性接入过程不再写回 Active 文档操作日志。
- 接口方法、DTO 或公共参数变化时更新对应章节，并用 CodeGraph 检查调用方。
- 历史接口表与接入过程位于 `../history/2026-07/`。
