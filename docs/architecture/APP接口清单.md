# APP 接口清单

> 状态：Active
> 核对日期：2026-12-24，依据 `main` 当前源码；字段参考线上 Swagger（2026-11-04 版本）
> 流程和判断规则见 [APP 全流程](APP全流程接口与业务逻辑.md)，支付与 AI 的历史细节见 [接口与服务集成](API_INTEGRATION.md)

「重试」列：**是** = 网络失败自动重试；**否** = 不自动重试；**仅断线** = 连接失败才重试，超时不重试。业务错误都不重试。

## 1. BoltFox 业务服务

地址 `https://api.boltfox.cn`，返回 `{ retCode, retMsg, retData }`，`200` 为成功。公共参数 `terminal`、`language`、`device`、`userToken` 由网络层统一加，表里不再写。

### 1.1 基础

| 接口 | 用途 | 主要入参 | 主要出参 | 重试 |
| --- | --- | --- | --- | --- |
| POST `/Client/Basic/sendEmail` | 发验证码（免登录） | `userEmail`、`sendType` | — | 仅断线 |
| GET `/Client/Basic/getLastVersion` | 检查 APP 版本 | `appVersionNo` | `isUpdate`、`compulsory`、`downloadPath`、`upgradeTips` | 是 |
| GET `/Client/Basic/getAndroidDownload` | 下载地址兜底 | — | 地址 | 是 |
| POST `/Client/Basic/setFileUpload` | 通用上传：头像、AI 图片、WiFi 版相册原图 | 文件 `fileParam` | 文件地址 | 否 |
| POST `/Client/Basic/setUserProductUpload` | 蓝牙版投屏：上传原图并建记录 | 文件、`userProductId`、`deviceUploadState`、`targetWidth/Height`、`isCompress=1` | `taskId`、`url`、`urlThumb` | 否 |
| POST `/Client/Basic/imageDitheringBinDownload` | 图片转设备帧；域名动态下发 | 文件 `file`、`color=BWRYGB`、`imageDitheringModes=2`、`type` | 二进制 `.bin` | 是（共 3 次） |

### 1.2 账号

| 接口 | 用途 | 主要入参 | 主要出参 | 重试 |
| --- | --- | --- | --- | --- |
| POST `/Client/User/userRegister` | 邮箱注册（免登录） | `userEmail`、`verifyCode`、`password`、`confirmPassword` | — | 是 |
| POST `/Client/User/userLogin` | 邮箱登录（免登录） | `userEmail`、`password`（MD5） | `userToken`、`jwtToken`、用户资料 | 是 |
| POST `/Client/User/setWechatAuthorizLogin` | 微信登录（免登录） | `code`、`terminal`、`language`、`device`（放 body） | 同上 | 否 |
| POST `/Client/User/resetPassword` | 忘记密码（免登录） | 同注册 | — | 是 |
| POST `/Client/User/changePassword` | 修改密码 | `verifyCode`、`password`、`confirmPassword` | — | 是 |
| POST `/Client/User/changeUserEmail` | 绑定 / 改邮箱 | `userEmail`、`verifyCode`、两个密码（可空） | — | 是 |
| GET `/Client/User/getUserInfo` | 用户资料 | — | `userId`、`userNo`、`nickName`、`avatar`、`userEmail`、`productCount`、`imgCount`、`availableToken` | 是 |
| POST `/Client/User/changeNickName` | 改昵称 | `nickName` | — | 是 |
| POST `/Client/User/changeAvatar` | 改头像 | `avatar` | — | 是 |
| POST `/Client/User/loginOut` | 退出 | — | — | 是 |
| POST `/Client/User/userOff` | 注销账号 | — | — | 是 |

### 1.3 产品、帮助与官方图库

| 接口 | 用途 | 主要入参 | 主要出参 | 重试 |
| --- | --- | --- | --- | --- |
| GET `/Client/Product/getProductList` | 产品列表，识别机型 | 分页 | `productId`、`broadcastId`、`sizeModel`、`screenType`、`renderMode` | 是 |
| GET `/Client/Product/getProductByDevice` | 按设备号查产品（WiFi 版） | `deviceNo`（12 位，不带冒号） | 同上 | 否 |
| GET `/Client/Product/getProductFaqList` | 操作指南列表 | 分页 | 问题列表 | 是 |
| GET `/Client/Product/getProductFaqDetail` | 操作指南详情 | `faqId` | 正文 | 是 |
| GET `/Client/Product/getImgCategory` | 图库分类 | — | `categoryId`、`categoryName` | 是 |
| GET `/Client/Product/getProductImgList` | 图库列表 | `categoryId`、分页 | `productImgId`、`title`、`img`、`imgThumb` | 是 |
| GET `/Client/Product/getProductImgDetail` | 图片详情 | `id` | `content`、`isAlreadyCollected`、`productSizeList` | 是 |
| POST `/Client/Product/setImgCollected` | 收藏 / 取消收藏 | `productImgId` | 含义未定 | 是 |
| GET `/Client/Product/getProductImgCollectionList` | 我的收藏 | 分页 | 同图库列表 | 是 |

`setImgCollected` 每调一次就切换一次状态，而它目前会在网络失败后自动重试。如果第一次其实已经成功，重试会把状态切回去，建议服务端增加明确的目标状态参数。

### 1.4 用户设备与投屏记录

| 接口 | 用途 | 主要入参 | 主要出参 | 重试 |
| --- | --- | --- | --- | --- |
| GET `/Client/UserProduct/getUserProductList` | 设备列表 | 分页 | `userProductId`、`deviceId`、`versionType`、`sizeModel`、宽高、旋转角 | 是 |
| GET `/Client/UserProduct/getUserProductDetail` | 设备详情 | `userProductId`、`productVersionNo` | 固件信息、`carouselInterval`、`isToHave`、`shareUserId` | 是 |
| POST `/Client/UserProduct/addUserProduct` | 绑定 / 接受共享 | `productId`、`productName`、`deviceId`、`isToHave`、`shareUserId` | 设备详情 | 仅断线 |
| POST `/Client/UserProduct/editUserProduct` | 改名、复位清空标记 | `userProductId`、`productName`、`isClearImg` | — | 是 |
| POST `/Client/UserProduct/delUserProduct` | 解绑、移除共享成员 | `id` | — | 是 |
| POST `/Client/UserProduct/clearUserProductImg` | 清空照片记录 | `id` | — | 是 |
| GET `/Client/UserProduct/getUserProductClearImg` | 是否被清空过 | `id` | 0 / 1 | 是 |
| GET `/Client/UserProduct/getUserProductImgRecordList` | 投屏记录、我的上传 | 分页、`userProductId`、`deviceUploadState`、`deviceId` | `upirId`、`img`、`imgThumb`、`imgBle`、`imgIndex` | 是 |
| POST `/Client/UserProduct/editUserProductImgRecord` | 蓝牙版：标记成功、写槽位 | `taskId`、`deviceUploadState`、`imgIndex` | — | 是 |
| POST `/Client/UserProduct/addUserProductImgRecord` | WiFi 版：新增记录 | `userProductId`、`img`、`imgBle`、`deviceUploadState` | — | 仅断线 |
| POST `/Client/UserProduct/delUserProductImgRecord` | 删除记录 | `id`（即 `upirId`） | — | 是 |
| GET `/Client/UserProduct/getCurrentTime` | 分享时取服务器时间 | — | 时间戳 | 是 |
| GET `/Client/UserProduct/chkTimeValid` | 分享链接是否有效 | `currentTime` | true / false | 是 |
| GET `/Client/UserProduct/getShareUserProductList` | 共享成员列表 | `deviceId` | `userName`、`isToHave`、`joinTime`、`isCanDel` | 是 |

### 1.5 星币与支付

| 接口 | 用途 | 主要入参 | 主要出参 | 重试 |
| --- | --- | --- | --- | --- |
| GET `/Client/Order/getUserAccount` | 星币余额 | — | `availableToken`、`totalToken`、`consumeToken` | 是 |
| GET `/Client/Order/getUserAccountTrade` | 购买 / 消费记录 | `inOutType`（1 购买 2 消费）、分页 | 记录 | 是 |
| GET `/Client/Order/getAiConfigList` | 消耗规则 | — | 数组 | 是 |
| GET `/Client/Order/chkAiDialogue` | 能否发起 AI 对话 | — | 200 可以；403 余额不足 | 是 |
| GET `/Client/Order/getGoodsList` | 套餐 | — | `goodsId`、`num`、`giveNum`、`amount`、`currencySymbol`、`appleProductId` | 是 |
| POST `/Client/Order/addOrder` | 建单 | `goodsId`、`payType` | `orderNo` | 是 |
| POST `/Client/Pay/setCreatePay` | 创建 PayPal 支付 | `orderNo`、`payType`、回跳地址 | `payPalApproveUrl`、`payPalOrderId` | 仅断线 |
| GET `/Client/Pay/getPayPalNotify` | **触发扣款**，不是查询 | `token`、`PayerID` | — | 否 |
| GET `/Client/Pay/getPayQuery` | 查订单 | `orderNo`、`payType` | `payState`（1 = 已支付，其余未定义） | 是 |
| POST `/Client/Pay/setApplePayVerifyReceipt` | 苹果验单 | `receiptData`、`orderNo`、`transactionId` | `status`、`environment`、`responseData` | 否 |

`addOrder` 目前超时会自动重试，弱网下可能留下多张未支付订单。不会多扣钱，但会产生无效订单，建议改为不重试。

## 2. IoT 服务（WiFi 版）

地址 `https://iot.boltfox.cn`，Header 带 `userToken`，返回 `{ code, msg, data }`，`0` 为成功。设备号统一传 12 位、不带冒号。每个设备接口都会实时向 BoltFox 校验绑定关系。查询类网络失败重试 2 次，操作类不重试。

| 接口 | 用途 | 主要入参 | 主要出参 |
| --- | --- | --- | --- |
| GET `/api/device/download-endpoint` | 出帧服务地址（APP 缓存 10 分钟） | — | `region`、`endpoint` |
| GET `/api/device/provisioning/mqtt` | 配网用的 MQTT 参数 | — | `host`、`port`、`usr`、`pwd` |
| GET `/api/device/online` | 在线状态 | `deviceNo`、`since` | `online`、`status`、`lastOnlineAt` |
| GET `/api/device/info` | 状态与设备信息 | `deviceNo` | `status`、`firmwareVersion`、`shadow`（电量、信号、TF 卡） |
| POST `/api/device/play` | 投屏（表单上传） | `deviceNo`、`type`、`file`、`refresh`、`addToCarousel`、`renderMode`；Header `Idempotency-Key` | `msgid`、`binUrl`、`status`、`carouselUpdated` |
| GET `/api/device/strategy` | 查轮播 | `deviceNo` | `configured`、`running`、`imgUrls`、时间设置 |
| POST `/api/device/strategy` | 设置轮播，需在线 | `updateType`、时间、`mode`、`idle`、`imgUrls`（≤100） | `msgid` |
| POST `/api/device/strategy/stop` | 停止轮播 | `deviceNo` | `msgid` |
| POST `/api/device/ota` | 下发升级 | `deviceNo`、`url`、`type`（main / fpga）、`version` | `msgid` |
| GET `/api/device/ota/status` | 升级状态，保留 2 小时 | `msgid` | `status`、`progress`、`version` |
| POST `/api/device/photo/delete` | 删云端照片 | `deviceNo`、`imgUrls`（≤200）或 `all`、`nextImageUrl` | `deleted`、`failed`、`deviceAction`、`deviceNotified` |
| POST `/api/device/restore-builtin` | 恢复内置图 | `deviceNo`、`renderMode`、`scene` | `status`（SENT / SKIPPED） |
| POST `/api/device/play-tf` | 切到 TF 卡播放 | `deviceNo` | `msgid`，结果看推送 |
| GET `/api/device/sleep` | 查休眠计划（入口已隐藏） | `deviceNo` | `mode`、时间 |
| POST `/api/device/sleep` | 设置休眠（入口已隐藏） | `mode`、时间 | — |
| GET `/api/notification/list` | 消息列表 | `deviceNo`、`page`、`size`、`unreadOnly`、`lang` | `total`、`unreadCount`、`list` |
| GET `/api/notification/unread-count` | 未读数 | `deviceNo` | `unreadCount` |
| POST `/api/notification/read` | 标记已读 | `deviceNo`、`ids`（空 = 全部，≤500） | — |

### 2.1 错误码

| 码 | 含义 | APP 处理 |
| --- | --- | --- |
| 401 | 登录失效 | 回登录页 |
| 403 | 没有这台设备的权限 | 提示 |
| 4000 | 参数错误 | 提示 |
| 4040 / 4044 | 设备不存在 / 任务过期 | 提示；升级任务过期时清本地记录 |
| 4041 | 设备不在线 | 再查一次，区分离线、休眠、关机 |
| 4045 | 升级中 | 稍后重试 |
| 4047 | 当日升级次数已满 | 提示 |
| 4090 | 同一请求处理中 | 稍后用原键重试 |
| 4130 | 图片过大 | 提示压缩 |
| 429 | 太频繁，附 `retryAfter` | 稍后重试 |
| 503 | 依赖的服务不可用 | 稍后重试 |
| 5000–5003 | 服务、图片处理、上传异常 | 提示 |

### 2.2 WebSocket

地址 `wss://iot.boltfox.cn/ws/push`，握手 Header 带 `userToken`。

- APP 发送：`{type:"subscribe", deviceNo}`、`{type:"unsubscribe", deviceNo}`、`{type:"ping"}`（30 秒一次，服务端 90 秒没收到就断开）。
- APP 使用的推送：

| 类型 | 触发 | APP 处理 |
| --- | --- | --- |
| `device.status` | 上下线、关机、休眠、本地模式变化 | 重查这台设备（推送里没有电量） |
| `notification.new` | 有新消息 | 重查未读数和列表 |
| `ota.result` | 升级进度与结果 | 更新升级页 |
| `command.result` | 指令执行结果 | 目前只用于切 TF 卡，按 `msgid` 匹配 |

## 3. AI 服务

返回 `{ success, code, data, params, detail }`，Header 带 `Authentication: Bearer <jwtToken>`。`user_id` 为 `boltfox_` 加用户编号。`detail` 只进日志，不给用户看。

| 接口 | 用途 | 主要入参 |
| --- | --- | --- |
| POST `/session/new` | 新建会话 | `user_id` |
| GET `/session/list` | 会话列表 | `user_id` |
| DELETE `/session` | 删除会话 | `user_id`、`session_id` |
| GET `/chat/history` | 历史消息 | `user_id`、`session_id`、`page`、`page_size` |
| DELETE `/chat/history` | 删除消息 | 加 `message_id` |
| POST `/chat` | 对话和生图，SSE 流式返回 | `usertoken`、`session_id`、`message`、`img_orientation`、`img_style`、`image_urls`（≤5） |
| POST `/speech/recognize` | 语音转文字（仅安卓） | `audio`（Base64）、`format=wav` |

常见错误码：20012 图片超过 5 张、20013 会话超过 20 个、22001 内容违规、22002 / 22003 账号临时 / 永久限制、22005 太频繁、30001–30004 服务或上传失败、31001 系统异常。

## 4. 已封装但没有页面调用

| 接口 | 说明 |
| --- | --- |
| `/Client/Basic/getBasicData`、`/Client/User/chkUserEmailNotExist` | 有方法，无调用 |
| `/api/device/play/status` | 投屏不等设备回执，暂不查 |
| AI `/image/enhance`、非流式 `/chat` | 保留作回退 |

## 5. 蓝牙指令（不经过服务端）

设备主服务 `FF00`，写 `FF01`，通知 `FF02`。

| 指令 | 用途 | 指令 | 用途 |
| --- | --- | --- | --- |
| `0x01` | 读设备信息、已用槽位 | `0x13` | 设置连接间隔 |
| `0x02` | 读播放设置 | `0x20` / `0x21` / `0x22` | 图片传输：开始 / 数据 / 结束 |
| `0x03` | 读固件版本 | `0x23` | 传输确认 |
| `0x04` | 读电量 | `0x24` | 显示指定槽位 |
| `0x10` | 设置轮播 | `FF10` 服务 | 固件升级，独立通道 |
| `0x12` | 删除照片 | `FFFF` 服务 | WiFi 版配网（BluFi） |

图片容量：3.7 寸 95 张，5.89 寸 51 张，其余机型以设备和产品配置为准。
