# Changelog

All notable changes to the Livebuy Flutter SDK (distributed via this mirror repository) will be
documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

> **Distribution.** The SDK ships as three source packages (`livebuy_flutter` /
> `livebuy_flutter_ui` / `livebuy_flutter_reference_ui`) as three subdirectories of this single git
> repository (`https://github.com/ariesweng/livebuy-flutter-sdk.git`), consumed via pub's `git`
> dependency `path:` mechanism. The published tag's version is read from each package's
> `pubspec.yaml` `version:` field at release time; the channel itself is version-agnostic.

## [Unreleased]

（目前無待發項目——`2.25.0` 已於下方發布，三套件共用版號 lockstep。）

## 2.25.0 - 2026-12-21

> **三套件版號 lockstep minor，無型別 BREAKING，有 ⚠️ 升級後行為差異。** 只動 `livebuy_flutter_reference_ui`（Dart 層）；原生依賴不變（Android `tv.livebuy:livebuy` 維持 `4.40.1`、`Package.swift` 維持 `from: "4.40.1"`，core 本輪沒有變更）。**host 須三套件一起升到 `2.25.0`。**
> **驗證範圍**：來源 change 經獨立驗收（`flutter test`）；**Flutter 沒有模擬器或真機的橋接整合驗證**，真機 e2e 尚未執行。

### Added

- `LivebuyWidgetConfig` 新增選填 `widgetTextColor`／`widgetBackgroundColor`：host 可覆寫輪播與影音商城的文字色與背景色（host > 後台 `widget_color`／`widget_bgcolor` > 內建預設；不影響懸浮窗、縮小窗與播放器；不檢查對比度、不支援透明）。

### Changed

- ⚠️ 主色與字級合併順序改為 host > 後台 `sdkConfig.theme` > 內建預設（原為後台優先）。目前正式機沒有商家設定 `sdkConfig.theme`，實際不受影響。
- ⚠️ 色碼解析統一為整串 ASCII 十六進位（3 碼縮寫或 6 碼，可有 `#`、去頭尾空白）；帶正負號等怪字串視為沒給，與 iOS／Android／RN 一致。

## 2.24.1 - 2026-12-19

> **三套件版號 lockstep patch，無 BREAKING。** 原生依賴升級：Android `tv.livebuy:livebuy` `4.40.0` → **`4.40.1`**、`Package.swift` `from: "4.40.0"` → **`from: "4.40.1"`**（iOS podspec 維持 `~> 4.40`，host 的 Podfile 若用 `:podspec` URL 請指到 `v4.40.1`）。
> `4.40.1` 只修 core 的 `show_stock` 缺值預設，無符號缺口。**host 須三套件一起升到 `2.24.1`。**
> **驗證範圍**：發版準備，`flutter test`／`flutter analyze`；**Flutter 沒有模擬器或真機的橋接整合驗證**，真機 e2e 尚未執行。

### Fixed

- `LBVideoItem.fromMap`：原生 map 缺 `showStock` 鍵（或為 null／非布林）時，預設由 `false`（隱藏庫存）改為 `true`（顯示庫存）；明確 `false` 仍為 `false`（`show-stock-missing-default-visible-rn-flutter-core`）。

### Changed

- 原生 pin 升到 `4.40.1`：host 在原生端取得 core 的 `show_stock` 缺值預設顯示的修正。

### ⚠️ 升級後行為差異

- ⚠️ **後端回應缺 `show_stock` 欄位（例如舊後端）時，庫存數字由隱藏變為顯示。** 正常後端恆送該欄位，行為不變；後端明確送 `0` 仍隱藏。要隱藏請在後台關閉「顯示庫存」。

## 2.24.0 - 2026-12-19

> **三套件版號 lockstep minor，無 BREAKING。** 新增第六語系泰文 `th-TH`；原生依賴升級：Android `tv.livebuy:livebuy` `4.39.0` → **`4.40.0`**、iOS podspec `~> 4.39` → **`~> 4.40`**、`Package.swift` `from: "4.39.0"` → **`from: "4.40.0"`**
> （`4.40.0` 只新增泰文，皆為新增、無符號缺口）。**host 須三套件一起升到 `2.24.0`。**
> **驗證範圍**：發版準備，`flutter test`／`flutter analyze`；**Flutter 沒有模擬器或真機的橋接整合驗證**，真機 e2e 尚未執行。

### Added

- `LBLocaleCode` 新增 `thTH`（`th-TH`，第六語系；`thai-language-flutter-core`）；`livebuy_flutter_reference_ui` 新增泰文字串表（166 個 key）與泰文 monthDay（`11 มิ.ย.`，公曆）。

### Changed

- 原生 pin 升到 `4.40.0`：host 在原生端取得泰文（裝置語言 `th` → `th-TH`、聊天室泰文句型、請求 `lang=th-TH`）。

### ⚠️ 升級後行為差異

- ⚠️ **泰文裝置、host 未指定語言時，介面語言由英文變泰文**：原生 `4.40.0` 起，裝置語言為泰文（`th`／`th-TH`／`th_TH`）且 host 沒有 `configure(lang:)`／`setLanguage` 時改用 `th-TH`（以前落到 `en`）。請求 `lang` 的送出規則不變（來自裝置語言對應或 host 指定時才送）。要維持英文請明確指定語言；裸碼 `th` 傳給 `configure(lang:)` 不被接受，請用 `th-TH`。
- ⚠️ **泰文字串表有 75 個 key 為自行翻譯、未經母語者審**（待審清單見 parity-debt-ledger #69）；上線前建議請泰文母語者確認。

## 2.23.0 - 2026-12-19

> **三套件版號 lockstep minor，含 ⚠️ BREAKING（Dart 源碼層，只影響讀取 `LivebuyLiveEntryConfig.delaySeconds` 的 host，見下）。** 直播懸浮入口自動套用後台設定、沒有直播時可顯示影片；
> 原生依賴升級：Android `tv.livebuy:livebuy` `4.36.0` → **`4.39.0`**、iOS podspec `~> 4.36` → **`~> 4.39`**、`Package.swift` `from: "4.36.0"` → **`from: "4.39.0"`**
> （取得原生 core 的回前景設定刷新與 null 網址容忍；`v4.36.0..v4.39.0` 公開 API 皆為新增，橋接未見需改動，`moderationTermsMode` 仍只在 Dart 層）。**host 須三套件一起升到 `2.23.0`。**
> 只改一個欄位的型別（設定該欄位的寫法不受影響）、不移除 API，所以判定 minor（比照 `2.22.0` 的 `hasChatProvider`、`2.10.0`、`2.11.0`、`2.20.0`、`2.21.0`）。
> **驗證範圍**：來源 change 經獨立驗收（`flutter test`／`flutter analyze`）。**Flutter 沒有模擬器或真機的橋接整合驗證**；已對原生 `4.39.0` 做 plugin 編譯驗證（Android／iOS 皆 0 error，僅編譯層）；真機 e2e 尚未執行。

### ⚠️ BREAKING

- **`LivebuyLiveEntryConfig.delaySeconds` 由 `int`（預設 `3`）改為 `int?`（預設 `null`）**（`rb-flutter-live-entry-auto-apply-floating-setting`，Dart 源碼層）：
  才分得出「host 沒填」與「host 明確填 3」。**設定該欄位的寫法不受影響**；**讀取該欄位並當 `int` 使用的程式會編譯失敗**，需處理 `null`。
  `null` 時延遲跟後台設定走，再沒有則用內建 3 秒；明確寫入的值（含 `3`）優先於後台。只用 drop-in `LivebuyLiveEntry` 而不讀該欄位的 host 不受影響。

### ⚠️ 升級後行為差異

- **直播懸浮入口自動套用後台 `floating_setting`**（`livebuy_flutter_reference_ui`）：`enable`／`position`／`timing`／`delay` 由容器自己讀，host 不必再自己讀出來注入。
  優先序：**host 明確填的值 > 後台設定 > 內建預設**。**預設落點可能改變：後端在商家沒設定時補入 `left_bottom`，沒有明確填 `position` 的既有 host 升級後入口可能由右下變左下；要維持右下請明確填 `position`。**
  `enable` 只有明確為 `0`／`'0'`／`false` 才算關閉，關閉時不輪詢、不渲染；冷啟動第一輪若設定尚未就緒會先等（上限約 5 秒量級）；後台小數秒延遲保留小數；
  設定換新後浮窗最多再等一輪（約 30 秒）才套用；縮小浮動預覽的 `position` 仍由 host 注入。
- **沒有直播時浮窗可顯示影片**（`rb-flutter-live-entry-show-non-live-video`）：後端選出的最新／指定影片（回放、預告、已結束的直播），**有可播放網址就顯示**；
  **LIVE 標籤只給 `type == 2` 且 `liveStatus == 1`**（顯示用副本逐欄複製並有欄位漂移保護）；外部平台直播（`liveStatus == 3`）以無 LIVE 標籤出現；
  直播結束訊號只收直播浮窗、不收回放；後台 `live` 與 `video` 皆關閉時不發請求；點擊帶原物件。不想出現回放，請商家在後台關 `video`。
- **回前景自動重抓 `/sdk/config`**（原生 core `4.39.0`）：限流 10 秒、失敗保留原值；事件 `source` 為 `"foreground"`；只帶 `shop_id`，不帶歸因欄位或 `lang`。
  ⚠️ 會多一次請求，目前沒有 opt-out。同批容忍 `/sdk/widget/live` 的 `liveurl`／`playbackurl`／`cover` 為 `null`。

## 2.22.0 - 2026-12-17

> **三套件版號 lockstep minor，含 ⚠️ BREAKING（Dart 源碼層，只影響自行建構 `DefaultModeration` 的 host，見下）。** 條款同意改為「進入主播放時」跳出。
> 原生依賴不變（Android `tv.livebuy:livebuy:4.36.0`、iOS podspec `~> 4.36`、`Package.swift` `from: "4.36.0"`）；`livebuy_flutter` core 與 `livebuy_flutter_reference_ui` 的 lib 本輪無變動
> （reference-ui 只有測試變更），仍依慣例三套件同版。**host 須三套件一起升到 `2.22.0`。**
> 只移除一個建構參數、不改其他簽章，所以判定 minor（比照 `2.10.0`、`2.11.0`、`2.20.0`、`2.21.0`）。
> **驗證範圍**：來源 change 經獨立驗收（`flutter test`／`flutter analyze`）。**未經模擬器或真機實測**；未驗證 template 掛載時序與 `playing` 通知的實際順序，以及就地換片後原生是否一定再送 `playing`。

### ⚠️ BREAKING

- **`livebuy_flutter_ui` 的 `DefaultModeration` 移除公開建構參數 `hasChatProvider`**（`comment-moderation-entry-trigger-flutter-template`，Dart 源碼層）：
  host 若自行建構 `DefaultModeration` 並傳 `hasChatProvider:`，需移除該參數。repo 內只有 `default_template.dart` 傳過它；只用 `LivebuyPlayer`／`LivebuyWidget` drop-in 容器的 host 不受影響。
  另 `shouldPromptTerms`（`@visibleForTesting`）的 `hasChat` 參數改名 `enteredMainPlayback`。

### ⚠️ 升級後行為差異

- **條款同意改為「進入主播放時」跳出**（`livebuy_flutter_ui`／`livebuy_flutter_reference_ui`）：商家啟用留言檢舉與封鎖、使用者尚未同意、`moderationTermsMode` 為 `sdkManaged`、
  且本次播放 session 未明確拒絕時，**播放狀態第一次進入 `playing`（每一次 `playing` 通知都判定）就會彈出條款同意**，取代 2.21.0 的「第一次看到聊天室留言」；不再依賴聊天列。
  片頭（`startScreenPlaying`）與直播預告倒數（`awaitingLive`）不跳。同意／拒絕語意不變：**拒絕後每次開新播放器會再問**，同一播放器內換片不重問；已同意不再問；
  保險攔截與 `hostManaged` 行為不變；與非同步同意紀錄載入並存（載入期間不提前提示，載入完成後補判定）。
  host 若已取得使用者同意、不想被問，仍需每次 `configure` 帶 `moderationTermsMode: LBModerationTermsMode.hostManaged` 並自負合規責任。
- **限制**：沒傳 `controller` 的 headless `LivebuyPlayerCore` 不會觸發 `beginPlayerSession`，拒絕旗標不會重置（drop-in 容器總是傳 controller，不受影響）。

### Added（`livebuy_flutter_ui`）

- `DefaultModeration.beginPlayerSession()`、`DefaultPlayerTemplate.beginPlayerSession()`：由 `LivebuyPlayerController.onInstantiate` 在每個新原生播放器開啟時呼叫，
  使 process 生命週期單例 template 的拒絕旗標以「一次播放器開啟」為界。

### Changed（`livebuy_flutter_reference_ui`）

- 只有測試變更（`rb-flutter-moderation-entry-trigger-tests`：提前條款測試改為真正鎖住「進入 playing 才彈」），lib 與 golden 無變動。

## 2.21.0 - 2026-12-17

> **三套件版號 lockstep minor，含 ⚠️ BREAKING（Dart 源碼層型別，只影響對特定型別做窮舉或直接讀取的 host，見下）。** 新增 host 可自行處理條款同意的設定 `moderationTermsMode`、
> 條款同意提前、檢舉成功後立刻隱藏該則留言、長按留言選單入口文字改為「封鎖名單」。原生依賴不變（Android `tv.livebuy:livebuy:4.36.0`、iOS podspec `~> 4.36`、`Package.swift` `from: "4.36.0"`）：
> 新設定只存在 Dart 層、不轉送原生，原生 `4.36.0` 已足夠。**host 須三套件一起升到 `2.21.0`。**
> 公開 API 只新增、不移除、不改簽章，BREAKING 只涉型別形狀，所以判定 minor（比照 `2.10.0`、`2.11.0`、`2.20.0`）。
> **驗證範圍**：來源 change 經獨立驗收（`flutter test`／`flutter analyze`、golden；只重錄 `moderation-chat-action` 一張 golden，經使用者同意）。**未經模擬器或真機實測。**

### ⚠️ BREAKING

- **`LBModerationPendingAction` 新增 `enterChat`，`LBModerationStateTermsConsent.target` 改為 `LBModerationTarget?`**（`livebuy_flutter_ui`，`comment-moderation-adjustments-flutter-template`，Dart 源碼層）：
  `target` 只有 `enterChat`（提前條款）時為 `null`。host 若自行對這兩個型別做窮舉 `switch`，或直接讀取 `target` 當作非空，需要補 `enterChat` 分支並處理 `null`。
  只經 `DefaultModeration` 動作方法、或只用 `LivebuyPlayer`／`LivebuyWidget` drop-in 容器的 host 不受影響（`livebuy_flutter_reference_ui` 只用 `LBModerationStateTermsConsent()` 型別比對）。

### ⚠️ 升級後行為差異

- **條款同意提前**（`livebuy_flutter_ui`／`livebuy_flutter_reference_ui`）：商家啟用留言檢舉與封鎖、使用者尚未同意、且 `moderationTermsMode` 為 `sdkManaged` 時，
  **第一次看到聊天室留言就會彈出條款同意**（之前是第一次按檢舉／封鎖才彈）。只有使用者明確按「暫不同意」才算本 session 拒絕、不再彈；沒有聊天留言時不彈；裝置同意紀錄（非同步）尚未讀完前不提前提示。
  **host 若已在註冊時取得使用者同意、不想再被 SDK 問一次，需在每次 `configure` 帶 `moderationTermsMode: LBModerationTermsMode.hostManaged`，並自負合規責任**；`hostManaged` 時完全不進條款流程、視為已同意。
- 長按留言選單最末入口文字由「封鎖名單與聯絡我們」改為「**封鎖名單**」（五語系，與「更多」選單同值；聯絡信箱提示仍在封鎖名單畫面內）。檢舉成功後該則留言會立刻從畫面消失。

### Added（`livebuy_flutter`）

- **條款同意模式 `moderationTermsMode`**（`comment-moderation-terms-mode-flutter-core`）：新公開 enum `LBModerationTermsMode { sdkManaged, hostManaged }`、`LBConfigOptions.moderationTermsMode`
  （預設 `sdkManaged`）、同步讀取 `LivebuySDK.moderationTermsMode`。只有恰為 `hostManaged` 才生效，其他值一律視為 `sdkManaged`。**每次 `configure` 都要帶**：重呼叫 `configure` 沒帶時會回到 `sdkManaged`。
  值只存在 Dart 層、不轉送原生、不持久化（條款畫面由 Dart 層 view-model 與 reference-ui 顯示）。

### Changed（`livebuy_flutter_ui`）

- **檢舉成功後立刻從檢舉者畫面隱藏該則留言**：記錄已檢舉的留言 id，直播 push、回放重建、還原快照三處都過濾；只影響被檢舉的那一則（封鎖仍是清掉該作者全部留言）。
- `DefaultPlayerTemplate` 新增選用建構參數 `moderationTermsModeProvider`；新增純函式 `shouldPromptTerms`、`effectiveTermsAccepted`、`isTermsRefusal`。

### Changed（`livebuy_flutter_reference_ui`）

- 長按留言選單最末入口文字改為「封鎖名單」（`rb-flutter-moderation-blocklist-label`，`moderation_action_blocklist` 五語系）。

## 2.20.0 - 2026-12-16

> **三套件版號 lockstep minor。** 新增留言檢舉與封鎖（core／view-model／畫面）、條款同意裝置層級保留、回放留言補 `id`／`author`／`ai_name`、
> 自己的留言不可長按、歡迎訊息與 AI 回覆版型，並把原生依賴升到 `4.36.0`：Android `tv.livebuy:livebuy:4.35.0` → `4.36.0`，iOS 下限 podspec `~> 4.35` → `~> 4.36`、
> `Package.swift` `from: "4.35.0"` → `"4.36.0"`（plugin 呼叫 `4.36.0` 才有的檢舉／封鎖、`LBComment.id`／`author`／`aiName`、`LBMessageKind.greeting`、`isOwnAuthorKey`，屬必要升級）。
> **前提：需原生 iOS／Android `4.36.0`**（已發佈）。**host 須三套件一起升到 `2.20.0`；iOS host 需能解析到 `LivebuySDK` 4.36.0 以上。**
> 只有一處 Dart 源碼層 BREAKING（見下方 ⚠️ BREAKING，影響直接呼叫 `DefaultPlayerTemplate.replayChatRow` 的程式）；其餘公開 API 只新增、不移除、不改簽章，所以判定 minor
> （比照 `2.10.0`、`2.11.0` 的 ⚠️ BREAKING 小項仍發 minor）。
> **驗證範圍**：來源 change 經獨立驗收（`flutter test`／`flutter analyze`、golden）；plugin 對已發佈原生 `4.36.0` 編譯通過（Android `compileDebugKotlin`＋101 個單元測試、
> iOS `swiftc -typecheck`；對 `4.35.0` 編譯會失敗於 `reportComment` 等符號）。**未經模擬器或真機實測；檢舉成功路徑（後端會寄信給商家）未對真實後端打過。**

### ⚠️ BREAKING

- **`DefaultPlayerTemplate.replayChatRow` 回傳多一欄**（`livebuy_flutter_ui`，`chat-greeting-ai-reply-flutter-template`，Dart 源碼層）：回傳 record 由
  `(bool isHost, String? replyText)` 改為 `(bool isHost, String? replyText, bool isAI)`，以位置解構兩欄的外部呼叫端需改成三欄；另外回放 `host_reply` 空引用的 `replyText`
  由 `''` 改為 `null`（與 iOS 一致）。此函式是 view-model 內部用的角色映射純函式（套件入口整檔匯出，repo 內只有測試與 `DefaultPlayerTemplate` 自己呼叫），
  只用 `LivebuyPlayer`／`LivebuyWidget` drop-in 容器、或沒直接呼叫它的 host 不受影響。

### ⚠️ 升級後行為差異

- **留言檢舉與封鎖啟用時，直播底部列的分享鈕位置改放「⋯」**（`livebuy_flutter_reference_ui`，`rb-flutter-comment-moderation`）：分享收進「更多」選單。啟用條件為
  `sdkConfig.moderation.enabled` 且原生為 `4.36.0` 以上；未啟用時底部列、更多選單、聊天 feed 與既有畫面與改動前逐像素相同。
- 聊天室「AI」標改為實心灰底白字，主播回覆的引用改成名稱上方一行灰色引用列（含回覆圖示）；歡迎訊息 `greeting` 版型同主播回覆（`rb-flutter-chat-ai-tag-reply-line`）。

### Added（`livebuy_flutter`）

- **留言檢舉與封鎖**（`sdk-comment-moderation-flutter-core`）：`LivebuySDK.reportComment({videoId, commentId, reason, note})`、`blockUser({videoId, commentId})` → `LBBlockResult{blockId, authors}`、
  `unblockUser(blockId)`、`fetchBlockedUsers(shopId)` → `List<LBBlockedUser>{blockId, name, time}`。`commentId`／`blockId` 一律是 `String`；`reason` 範圍（1..5）與 `note` 截斷由原生 core 負責，
  Dart 只轉送。錯誤不新增型別：數字 code → `LBErrorServer`（`backendErrorCode` 為 `comment_not_found`／`report_not_allowed`／`block_not_allowed`／`block_not_found`）；
  被限流（`rate_limited`）與未 configure 維持原樣的 `PlatformException`（`details['backend_error_code']`）。
- `SDKConfig.moderation`（`LBModerationConfig{enabled, contactEmail, termsUrl, reportReasons}`）：自 `extensions['moderation']` 衍生，缺鍵為 `null`；`extensions` 原樣保留。
- `LBComment.id`／`LBComment.author`／`LBComment.aiName`（皆 `String?`，缺值 `null`；`aiName` 來自 `chat-greeting-ai-name-flutter-core`）、`kind` 說明補 `greeting`、`LBRoute` 新增四個檢舉／封鎖路徑常數。
- **條款同意裝置層級讀寫**（`moderation-terms-persistence-flutter-core`）：`LivebuySDK.getModerationTermsAccepted(): Future<bool>`、`setModerationTermsAccepted(bool accepted): Future<void>`。
  與原生 view-model 讀寫同一份（iOS `UserDefaults.standard`、Android `SharedPreferences` 檔 `lb_sdk_prefs`，key 皆為 `lb_moderation_terms_accepted`）；不需要 `configure`，`clearUser()` 不清除；
  `get` 只有原生回 `true` 才是 `true`。
- **自己的留言查詢**（`comment-own-author-key-flutter-core`）：`LivebuySDK.isOwnAuthorKey(author): Future<bool>`，轉送原生查詢，供 view-model 排除自己的留言。空值不進 channel；
  缺方法或失敗降級為 `false`。作者鍵只存記憶體：app 冷啟動後、送出任何留言之前，自己的舊留言比對不到。

### Changed（`livebuy_flutter`）

- 原生依賴升到 `4.36.0`（`flutter-native-pin-4-36-0-core`）：Android `tv.livebuy:livebuy:4.35.0` → `4.36.0`；iOS podspec `LivebuySDK ~> 4.35` → `~> 4.36`、`Package.swift` `from: "4.35.0"` → `"4.36.0"`。
  CocoaPods host 把 Podfile 中 `LivebuySDK` 的 podspec URL 改指 `v4.36.0` 並 `pod update LivebuySDK`；SwiftPM host 重新解析即可。
- **回放留言可檢舉／封鎖**（`replay-chat-id-author-flutter-core`）：`replayChatRevealed` 通道每筆 comment 在原生 `LBComment.aiName`／`id`／`author` 非 nil 時另帶 `ai_name`／`id`／`author`
  （字串，空字串照帶，缺值整個鍵省略）：iOS `flutterReplayCommentBody`、Android `BackendErrorCodeBridge.replayCommentToMap`。Dart 解碼早已支援，搭配舊 plugin 時三者為 `null`，行為不變。

### Fixed（`livebuy_flutter`）

- 通行證模式的 Open API 換發路徑註解更正為 `/v1/open/sdk/token`（`models.dart`）。只改註解，行為不變。

### Added（`livebuy_flutter_ui`）

- **留言檢舉與封鎖 view-model**（`sdk-comment-moderation-flutter-template`）：`DefaultPlayerTemplate.moderation`（`DefaultModeration`）提供入口旗標、長按選單 → 檢舉／封鎖流程狀態機、
  條款同意攔截、封鎖名單與操作結果（`LBModerationOutcome*`，只回型別、不含文案）；`removed` 與本 session 已封鎖的作者會從 feed 濾掉。新增選用注入點 `moderationService`／`moderationTermsStore`。
- **條款同意預設改為裝置層級保留**（`moderation-terms-persistence-flutter-template`）：預設 store 由記憶體改為 `NativeModerationTermsStore`（讀寫 core 的 `getModerationTermsAccepted`／
  `setModerationTermsAccepted`）；舊 plugin 缺方法（`MissingPluginException`）或失敗時降級為記憶體。host 注入的 store 一律優先，`InMemoryModerationTermsStore` 保留。
- **自己的留言不可長按**（`comment-moderation-own-comment-flutter-template`）：`canOpenActions` 疊加非同步探測結果快取（`OwnAuthorCache`，經 core `isOwnAuthorKey`），未命中或失敗保守視為非自己；
  `VIDEO_COMMENT` 後重查、`logged_out` 清空。新增公開 `OwnAuthorProbe`、`OwnAuthorCache`、`canOpen`；`DefaultModeration`／`DefaultPlayerTemplate` 建構子多選用參數 `isOwnAuthor`、`ownAuthorProbe`。
  已知限制：首次長按可能早於探測完成、app 冷啟動前送出的舊留言比對不到、快取有上限。

### Changed（`livebuy_flutter_ui`）

- **歡迎訊息 `greeting` 改用主播回覆版型**（`chat-greeting-ai-reply-flutter-template`）：直播與回放的 `greeting` 顯示直播主名＋引用、不加 AI 標；回放的 `ai_reply` 帶 AI 標與引用；
  `isAI` 帶進 `LBFeedItem.chat`（`LBFeedItem` 公開形狀不變）。`replayChatRow` 回傳加欄位見上方 ⚠️ BREAKING。

### Added（`livebuy_flutter_reference_ui`）

- **留言檢舉與封鎖畫面**（`rb-flutter-comment-moderation`，照設計稿 D12）：長按選單、檢舉理由（補充說明 200 字上限）、條款同意、封鎖名單四個畫面與 outcome toast；入口為聊天室觀眾留言長按
  （450ms，附自訂語意動作）與直播底部列「⋯」，「更多」選單新增「封鎖名單」格。送出檢舉中 sheet 不可被關閉。被封鎖者本人看不到任何被封鎖提示。新增 12 張 golden，既有 golden 零變動。
- 25 個 `moderation_*` 字串（zh-TW／zh-CN／en／ms-MY／id-ID，`rb-comment-moderation-i18n`）。

### Changed（`livebuy_flutter_reference_ui`）

- 聊天 AI 標與引用列改版（`rb-flutter-chat-ai-tag-reply-line`，照設計 D11）：新增 `ReplyGlyph`；`chat-feed-chat-roles` golden 經使用者同意重錄、新增 `chat-feed-ai-tag-reply-line` golden。

## 2.19.0 - 2026-12-02

> **三套件版號 lockstep minor，無 BREAKING、既有公開 API 不變（無移除、無改簽章）。** 本版新增通行證模式（`livebuy_flutter`，additive），
> 並把原生依賴升到 `4.35.0`：Android `tv.livebuy:livebuy:4.34.0` → `4.35.0`，iOS 下限 podspec `~> 4.33` → `~> 4.35`、`Package.swift`
> `from: "4.33.0"` → `"4.35.0"`（plugin 呼叫 4.35.0 才有的通行證 API，屬必要升級）。新增公開 API，所以判定 minor。
> **host 須三套件一起升到 `2.19.0`；iOS host 需能解析到 `LivebuySDK` 4.35.0 以上。**
> **驗證範圍**：來源 change 經獨立驗收（`flutter test`／`flutter analyze`、Android plugin 單元測試）；Android pin 以 example 跑 plugin 測試並確認解析
> `4.35.0`；iOS 以已發佈 `v4.35.0` xcframework 對 plugin 做 Swift typecheck。通行證模式的 wire 層已在後端 develop 實打（換發、Bearer、店家不符、撤銷、
> 登入綁會員），**Flutter 端未經模擬器或真機實測**。

### Added（`livebuy_flutter`）

- `LBConfigOptions.accessToken(accessTokenProvider:, shopId:, memberId:, memberName:, …)`：App 內不放 apiKey／secret。原生 SDK 需要通行證時
  經 `tv.livebuy/sdk` 呼叫 Dart 的 provider（host 在裡面打自家伺服器，伺服器再呼叫 Livebuy Open API 換發），請求改送
  `Authorization: Bearer <token>`。新增 `LBAccessTokenProvider`、`LBAccessToken`、`LBAccessTokenRequest`、`LBAccessTokenReason`。
- 快取、到期前續期、被拒重取、`login` 先換綁會員通行證、`clearUser()` 改訪客，都由原生 core 處理；`memberId` 讓開 App 已登入時第一張就綁會員。
- provider 失敗或 15 秒內沒回應，該次請求失敗，不會改送 HMAC。
- 既有 `LBConfigOptions(apiKey:, secret:, …)` 行為不變。
- **前提**：需後端 `sdk-short-lived-token` 在正式機上線才可用（develop 已上線）；未改用通行證模式的 host 不受影響。
  遷移說明 `sdk-access-token`（host 伺服器換發流程、provider 寫法、錯誤碼）可向 Livebuy 對接窗口索取。

### Changed（`livebuy_flutter`）

- 原生依賴升到 `4.35.0`（`flutter-native-pin-4-35-0-core`）：Android `tv.livebuy:livebuy:4.34.0` → `4.35.0`；iOS podspec `LivebuySDK ~> 4.33` → `~> 4.35`、
  `Package.swift` `from: "4.33.0"` → `"4.35.0"`。CocoaPods host 把 Podfile 中 `LivebuySDK` 的 podspec URL 改指 `v4.35.0` 並 `pod update LivebuySDK`；
  SwiftPM host 重新解析即可。

## 2.18.0 - 2026-11-27

> **三套件版號 lockstep minor，無 BREAKING、既有公開 API 不變（無移除、無改簽章）。** 本版收錄資安稽核 run-1 的 Flutter 端修正，並把
> Android 原生依賴 `4.33.1` → `4.34.0`（iOS 維持 podspec `~> 4.33`／`Package.swift` `from: "4.33.0"`，宿主重新解析即拿到 `4.34.0`）。
> 新增 additive 公開函式 `externalLiveDecision`（`livebuy_flutter_reference_ui`）。有升級後看得到的行為變化（見 ⚠️），所以判定 minor。
> **host 須三套件一起升到 `2.18.0`。**
> **驗證範圍**：各來源 change 經獨立驗收（`flutter test`／`flutter analyze`）；Android pin 以 example `flutter build apk --debug` 確認解析
> `4.34.0`。**未經模擬器或真機實測**（搶購自動確認、換會員需要真實後端）。

### ⚠️ 升級後行為差異

- **原生 core `4.34.0` 的行為變化一併帶入**（見 iOS／Android SDK CHANGELOG `[4.34.0]`）：`clearUser()` 會換一組新的
  訪客 id 並清除訪客暱稱；`shop_cart_synced = true`（168money／直播管家）的得標由原生 core 自動確認，host 再呼叫 `confirmBidWin` 也無妨，
  `false`（168+EC）仍由 host 呼叫；`setFbclid`／`captureAdClick` 只接受 1–500 個 `A-Z a-z 0-9 _ -` 字元的 `fbclid`。
- **登出或換會員後，drop-in 清掉上一位觀眾的中獎、領獎結果與得標狀態**（`livebuy_flutter_ui`，`template-clear-viewer-state-on-identity-change`）。
  訪客登入、同一位會員重複登入、設定暱稱都不清。
- **外部平台直播只認 `http`／`https`**（`livebuy_flutter_reference_ui`，`rb-url-exit-policy-gate`）：直播卡 `liveurl` 先經 `LBURLOpenPolicy.decide`，
  自訂 App scheme、`intent:`、`javascript:` 等即使網域在外部平台清單裡也不算外部直播，改走一般點影片流程。新增 `externalLiveDecision(urlString)`
  （回傳判定結果或 `null`；`isExternalLiveUrl` 行為等同 `externalLiveDecision(...) != null`）。

### Fixed（`livebuy_flutter_reference_ui`）

- **商品價格與折扣遇到異常值不再畫出錯誤區塊或錯誤數字**（`rb-flutter-price-int-conversion-guard`）：價格為 NaN、無限大或超出 int64 時顯示空白、不畫折扣徽章，
  與 iOS 相同。正常價格顯示不變。
- **遠端圖片解碼有像素上限**（`rb-image-decode-pixel-cap`）：每張圖最多 4096×4096 像素，超過才依比例縮小。正常商品圖不變。

### Changed（`livebuy_flutter`）

- Android 原生依賴 `tv.livebuy:livebuy:4.33.1` → `4.34.0`（`flutter-android-pin-4-34-0-core`）。
- 文件：`confirmBidWin` 與 `BID_WON` 說明補上自動確認（`confirm-bid-win-doc-auto-call-core`）；README／podspec 註解改為 git 依賴寫法並說明
  registry 回退風險（`registry-name-dependency-guidance-core`）；`LBURLOpenPolicy` 檔頭註解訂正（`url-open-policy-stale-bypass-notes-core`）。
- 範例 App 移除寫死的憑證，改由 `--dart-define` 或 `.env.local` 注入（`flutter-example-credentials-dart-define`）。

### iOS 原生依賴

- Flutter iOS 依賴為寬鬆約束（podspec `~> 4.33`／`Package.swift` `from: "4.33.0"`），不必改套件即可拿到 iOS `4.34.0`：CocoaPods host 把 Podfile
  中 `LivebuySDK` 的 podspec URL 改指 `v4.34.0` 並 `pod update LivebuySDK`、SwiftPM host 重新解析即可。

## 2.17.2 - 2026-11-24

> **三套件版號 lockstep patch，無 BREAKING、既有公開 API 不變（無移除、無改簽章）。** `livebuy_flutter_reference_ui`：drop-in 直播置頂卡改跟
> `onProductTap`；新增 additive 頂層函式 `resolvePinnedProductTapHandler`。`livebuy_flutter`、`livebuy_flutter_ui`：無內容變更、僅隨版號
> （原生依賴維持 iOS `~> 4.33`／`Package.swift` `from: "4.33.0"`、Android `4.33.1`）。**host 須三套件一起升到 `2.17.2`。**
> **驗證範圍**：`flutter-reference-ui` 新增單元／widget 測試、`flutter test` 通過（來源 change 經獨立驗收）；模擬器上 drop-in 點商品列表
> `PRODUCT_CLICK` 只送一次、明細只開一次。**置頂卡未經模擬器或真機實測**（需直播中且有置頂商品的頻道）。

### ⚠️ 升級後行為差異：只設 `onProductTap` 的 host，直播置頂卡也交給它

- **設了 `LivebuyPlayerConfig.onProductTap`、沒設 `onTapPinnedProduct` 的 host**：點直播置頂商品卡改呼叫 `onProductTap`（帶該商品），**不再開
  SDK 明細、也不送點擊統計**——與商品列表、回放「介紹中」卡相同，也與 iOS／Android／RN 相同。若你的 `onProductTap` 只為商品列表設計，請確認它也能
  處理置頂卡傳來的商品。
- 設了 `onTapPinnedProduct` 的 host：不變（它優先）。兩個都沒設：不變（預設送統計並開明細）。

### Fixed（`livebuy_flutter_reference_ui`）

- **只設 `onProductTap` 時直播置頂卡仍開 SDK 明細**（`rb-flutter-pinned-card-follows-on-product-tap`；ledger #62）：解析順序改為
  `onTapPinnedProduct ?? onProductTap ?? 預設`。新增頂層函式 `resolvePinnedProductTapHandler`（容器用，可供 host 測試；additive）。

### iOS core 修正（不需升 Flutter 套件）

- iOS `4.33.2` 修直播子母畫面系統播放／暫停鈕操作後，回到 App 第一次按播放鈕沒反應。Flutter iOS 依賴為寬鬆約束；CocoaPods host 把
  Podfile 中 `LivebuySDK` 的 podspec URL 改指 `v4.33.2` 並 `pod update LivebuySDK`、SwiftPM host 重新解析即可。

### 更正 `2.17.1` 說明

- `2.17.1` 的「有設 `onProductTap`／`onTapPinnedProduct` 的 host：行為不變（容器不送統計、也不開明細，完全由 host 接手）」不準確：在 `2.17.1`，
  **只設 `onProductTap`** 的 host 點直播置頂卡仍走預設（送統計並開 SDK 明細）。`2.17.2` 起改為交給 `onProductTap`（見上）。

## 2.17.1 - 2026-11-24

> **三套件版號 lockstep patch，無 BREAKING、既有公開 API 不變（無移除、無改簽章）。** `livebuy_flutter`：Android 原生依賴
> `4.33.0` → `4.33.1`；iOS 維持 podspec `~> 4.33`／`Package.swift` `from: "4.33.0"`。`livebuy_flutter_reference_ui`：drop-in 點商品
> 補送原生點擊統計。`livebuy_flutter_ui`：無內容變更、僅隨版號。**host 須三套件一起升到 `2.17.1`。**
> **驗證範圍**：商品點擊統計（來源 change 驗收時）`flutter-reference-ui` 新增單元測試、`flutter test`、`flutter analyze` 通過，經獨立驗收；
> Android pin 由實作者以 example `flutter build apk --debug` ＋ `dependencyInsight` 確認解析 `4.33.1`（未派獨立驗收）。
> **未經模擬器或真機實測。**

### ⚠️ 升級後行為差異：drop-in 點商品預設會送 `PRODUCT_CLICK`

- **沒有設 `LivebuyPlayerConfig.onProductTap`／`onTapPinnedProduct` 的 host**：升級後點商品（商品列表、加購鈕、補貨鈴鐺、回放
  「介紹中」卡、明細內推薦商品、直播釘選卡），host 的 listener 會收到 `PRODUCT_CLICK` 與 `INFO_PRODUCT_VIEW`，並送出 `goods_pv`
  統計（`enableStatReporting: false` 時不送）。明細照舊打開，不會重複開。
- 若同時在 `configure` 傳了 `autoPipOnIntercept: true`：點商品時播放器會進子母畫面，進不了時會暫停（Flutter plugin 只要有 Dart
  listener 就把 `PRODUCT_CLICK` 回報為「已攔截」，與 RN 相同）。**預設 `false`，不受影響。**想避免可改回 `false`，或在回到播放器時呼叫
  `LivebuySDK.resumeAfterIntercept()`。
- 有設 `onProductTap`／`onTapPinnedProduct` 的 host：商品列表等入口由 host 接手（容器不送統計、也不開明細）。**更正（2026-11-24）**：只設 `onProductTap`、沒設 `onTapPinnedProduct` 時，直播置頂卡在本版仍走預設（送統計並開 SDK 明細）；`2.17.2` 起改交給 `onProductTap`。

### Fixed（`livebuy_flutter_reference_ui`）

- **drop-in 點商品不送原生點擊統計**（`flutter-dropin-product-tap-telemetry`）：以前 Flutter drop-in 點商品只在 Dart 端開明細、完全
  不經原生，所以 `INFO_PRODUCT_VIEW`、`goods_pv`、`PRODUCT_CLICK` 從來沒送過，是四端唯一的缺口。現在預設先經 core
  `productOverlay.simulateProductTap` 送出這三件，再開明細，與 iOS／Android／RN 相同；釘選卡走同一個預設。統計送不出去時不影響開明細。
  新增頂層函式 `defaultProductTap`、`resolveProductTapHandler`（容器預設用，可供 host 測試；additive）。

### Fixed（`livebuy_flutter`）

- 原生依賴：Android `tv.livebuy:livebuy:4.33.0` → `4.33.1`（`flutter-android-pin-4-33-1-core`）。Android `4.33.1` 修正 `togglePlayPause`：
  改依播放意圖決定方向，暫停後（宿主 `pause()`、自動子母畫面 fallback 暫停、App 進背景、片頭期間）第一次按播放鈕就會播放，
  不再要按兩下。零 public 符號變動；iOS podspec `~> 4.33`／
  `Package.swift` `from: "4.33.0"` 維持不變（已涵蓋）。
- iOS 的同類修正（直播暫停後按播放無效）在 iOS `4.33.1`（已於 2026-11-24 發佈）。CocoaPods host 把 Podfile 中
  `LivebuySDK` 的 podspec URL 改指 `v4.33.1`、SwiftPM host 重新解析套件即可取得，Flutter 端不需改版。

## 2.17.0 - 2026-11-23

> **三套件版號 lockstep minor，源碼面無 BREAKING（只加不減）。** `livebuy_flutter`：新增 `resumeAfterIntercept()`、
> `autoPipOnIntercept` 預設改為 `false`、原生依賴升到 iOS `~> 4.33`／`Package.swift` `from: "4.33.0"`／Android `4.33.0`；
> `livebuy_flutter_ui`、`livebuy_flutter_reference_ui`：無內容變更、僅隨版號。**host 須三套件一起升到 `2.17.0`。**
> **驗證範圍**（來源 change 驗收時）：`flutter/` `flutter test`、`flutter analyze` 通過；Android `flutter build apk --debug` 解析 `4.33.0`、iOS example
> 對 `v4.33.0` podspec `pod install` 與模擬器建置通過，經獨立驗收。**未經真機實測。**

### ⚠️ 升級後行為差異：`autoPipOnIntercept` 預設改為 `false`

- **原本沒有傳 `autoPipOnIntercept` 的 host**：升級後宿主攔截商品點擊（`PRODUCT_CLICK`）、登入（`AUTH_REQUIRED`）、客服
  （`INFO_CUSTOMER_SERVICE`）時，播放器**不再自動進子母畫面，也不再因無法進子母畫面而被暫停**，維持原樣。
- 明確傳 `autoPipOnIntercept: true` 或 `false` 的 host：行為不變。
- 原因：Flutter plugin 只要註冊了 Dart listener，就會把上述同步攔截事件一律回報為「已攔截」，舊預設 `true` 會讓每次點商品都
  進子母畫面或暫停播放器、回來後也不會恢復。原生 iOS／Android 自身預設不變（仍為 `true`）。
- **想保留舊行為（攔截時自動進子母畫面）的遷移方式**：
  1. `LivebuySDK.configure(LBConfigOptions(..., autoPipOnIntercept: true))` 明確傳 `true`；
  2. 宿主處理完攔截、回到播放器時呼叫 `await LivebuySDK.resumeAfterIntercept();`，讓播放器退出子母畫面或恢復被暫停的播放。

### Added

- `LivebuySDK.resumeAfterIntercept()`：宿主處理完被攔截的 `PRODUCT_CLICK`／`AUTH_REQUIRED`／`INFO_CUSTOMER_SERVICE`、回到播放器時呼叫，
  讓播放器退出子母畫面，或恢復被自動子母畫面 fallback 暫停的播放；觀眾自己按的暫停不會被恢復。轉呼叫原生 iOS `Livebuy.resumeAfterIntercept()`／
  Android `LivebuySDK.resumeAfterIntercept()`（`resume-after-intercept-flutter-core`）。

### Changed

- **行為改變：`LBConfigOptions.autoPipOnIntercept` 預設由 `true` 改為 `false`**（見上方專節；iOS／Android plugin 收到缺值時也改當成 `false`）。
- 原生依賴升到 `4.33.0`：iOS podspec `~> 4.33`、`Package.swift` `from: "4.33.0"`、Android `tv.livebuy:livebuy:4.33.0`（新入口只存在於 4.33.0）。
- ⚠️ **以 CocoaPods 消費的 host**，Podfile 中 `LivebuySDK` 的 podspec URL **必須**改指 `v4.33.0`（或更新）的 release——
  仍指向舊 release 的 podspec 時，`pod install` 會因不滿足 `~> 4.33` 而失敗。
- 範例 App 改用新預設（不再顯式傳 `false`），自訂商品頁返回時呼叫 `resumeAfterIntercept()`。

## 2.16.0 - 2026-11-23

> **三套件版號 lockstep minor，無 BREAKING（`livebuy_flutter_ui` 只新增公開 API）。** 原生依賴維持 iOS `~> 4.32`／
> `Package.swift` `from: "4.32.0"`／Android `4.32.0`（只改 Dart view-model 與 reference-ui）。
> **驗證範圍**：`flutter test`（`flutter-ui` 705、`flutter-reference-ui` 2908）、`flutter analyze` 通過，經獨立驗收。
> **未經模擬器或真機實測。**

### Added（`livebuy_flutter_ui`）

- `DefaultKeywordBidResult`（`template.keywordBidResult`，ChangeNotifier）與 `DefaultPlayerTemplate.handleBidPlaceResult`：
  聊天室「關鍵字+數量」下標結果的通知（`keyword-bid-result-toast-flutter-template`）。

### Fixed

- **聊天室「關鍵字+數量」下標沒有「已加入搶購」提示**（`livebuy_flutter_ui` ＋ `livebuy_flutter_reference_ui`，
  `rb-flutter-keyword-bid-toast`）：關鍵字下標由原生 core 在背景送出，以前畫面拿不到結果、沒有任何提示（網頁會顯示「已加入搶購」）。
  現在 view-model 接收 `BID_PLACE_RESULT`（`is_keyword` 為真）並經 `keywordBidResult` 通知，drop-in 顯示與按鈕下標相同的提示；
  按鈕下標事件與換片後才到的舊結果忽略。與 iOS／Android／RN 同批。
- **直播中商品資料刷新沒有通知畫面重畫**（`livebuy_flutter_ui`，`product-overlay-content-diff-flutter-template`）：`DefaultProductOverlayState`
  原本只在商品 id 清單或介紹中商品改變時才通知，core 每 5 秒帶回的下標數、庫存、售完等欄位變動雖進了資料，已顯示的商品卡（「已售完」
  標籤、庫存）卻不會重畫。現改為依商品完整內容判斷變更並通知；內容相同不通知、開場影片期間規則不變。與 iOS／Android／RN 同批。

## 2.15.1 - 2026-11-23

> **三套件版號 lockstep patch，無 BREAKING、公開 API 不變。** 原生依賴維持 iOS `~> 4.32`／`Package.swift` `from: "4.32.0"`／
> Android `4.32.0`（只改 Dart view-model）。
> **驗證範圍**：`flutter test`（`flutter-ui` 690、`flutter-reference-ui` 2902）、`flutter analyze` 通過，經獨立驗收。
> **未經模擬器或真機實測。**

### Fixed（`livebuy_flutter_ui`）

- **drop-in 一般加購成功後商品明細不會自動收起、要手動按 ✕**（`cart-add-success-close-detail-flutter-template`）：成功時
  `DefaultPlayerTemplate` 一併收起商品明細（從商品清單進入的回到清單），對齊設計稿與網頁前台、與 iOS／Android／RN 相同。
  加購失敗、需登入、30 秒內重複加購保持開啟；不自動開購物車、不派 `VIEW_CART`。自繪畫面、假設成功後 `productSheet.detail`
  仍在的 host 需調整。

## 2.15.0 - 2026-11-22

> **三套件版號 lockstep minor，源碼面無 BREAKING（只加不減）。** 原生依賴維持 iOS `~> 4.32`／`Package.swift` `from: "4.32.0"`／
> Android `4.32.0`（只改 plugin bridge 原生碼）。
> **驗證範圍**：`flutter test`、`flutter analyze` 通過（三套件）；plugin Android 單元測試通過、iOS plugin target 對已發佈 `4.32.0` 編譯通過。
> **未經模擬器或真機實測。**

### Added（`livebuy_flutter`）

- `LBPlayerChannelInfo.shopId`：當前頻道的商家 id（`channel-shop-id-bridge-core-flutter`；iOS／Android bridge 的 `channelChange` 帶出
  `shopId`，字串或數字皆可，缺值為空字串）。供 drop-in 加入購物車使用播放中影片的商家。

### Added（`livebuy_flutter_ui`）

- `DefaultPlayerTemplate.handleChannelShopId(String? shopId)` 與 getter `channelShopId`：餵入當前頻道商家 id
  （`flutter-add-to-cart-channel-shop-id-template`）。與 host 用的 `setShopId` 分開存，頻道資料不會蓋掉 host 設的值。
- 頂層純函式 `resolveAddToCartShopId`、`makeDefaultAddToCartRequester`。

### Changed（`livebuy_flutter_ui`）

- ⚠️ **預設加購的商家 id 依序取**：當前頻道商家 id（非空）→ `setShopId` → `configure()` 的 `shopId`，與 iOS／Android 改用播放中影片的商家
  一致。三者都沒有時，預設 requester 不呼叫 core、直接失敗（同 Android／RN；之前以空 `shopId` 呼叫 core）。host 自己注入的 requester
  照舊被呼叫（空 `shopId` 也一樣），`hostOwnsCart` 不變。`setShopId('   ')` 這種純空白值現在視為未設定。

### Fixed（`livebuy_flutter_reference_ui`）

- **drop-in 播放器加入購物車改用播放中影片的商家 id**（`rb-flutter-add-to-cart-channel-shop-id-wiring`）：之前一律用 `configure()` 的商家 id，
  platform key 播別家商店影片時會送錯商店。現在每次收到頻道資料時把商家 id 交給 view-model；開新的播放器時先清掉上一次的值，避免關掉 A 店
  影片再開 B 店時、B 的頻道資料到之前加購送到 A 店。
- **商品清單搜尋時鍵盤蓋住清單**（`rb-flutter-product-list-keyboard-avoid`，iOS 與 Android 皆有）：鍵盤升起時清單往上移，購物車按鈕停在鍵盤
  上緣；拖高過的清單頂端不會跑出螢幕；鍵盤升起時搜尋框不失焦。host 已用 `Scaffold(resizeToAvoidBottomInset: true)` 避開時不會重複上移。

## 2.14.0 - 2026-11-21

> **三套件版號 lockstep minor，源碼面無 BREAKING（只加不減）。** 原生依賴升至 iOS `~> 4.32`／`Package.swift` `from: "4.32.0"`／
> Android `4.32.0`（`bridge-native-pin-4-32-0-core`；plugin 呼叫的新原生 API 只存在於 `4.32.0`）。
> 🔴 下標需要後端 `sdk-live-bid`；發版當下（2026-11-21）正式機尚未部署，部署前搶購場直播中下標會失敗（drop-in 顯示「搶購失敗，請稍後再試」）。
> **驗證範圍**：`flutter test`、`flutter analyze`、新增 golden 通過；plugin 原生碼已對已發佈 `4.32.0` 編譯（Android apk、iOS plugin target）。
> **未經真機實測。**

### Added（`livebuy_flutter`）

- **搶購下標模式**（`live-bid-flutter-core`，對齊 iOS／Android core 的 `live-bid`）：
  - `LivebuySDK.placeBid(videoId:, goodsId:, specificationId:, num:)` → `LBBidResult`；`LivebuySDK.confirmBidWin(videoId, buyingIds)`
    → `List<LBBidConfirmItem>`。錯誤轉換同 `addToCart`（防重複 → `LBErrorCartAddDeduplicated`、未登入 → `LBErrorServer` 401、
    後端失敗帶 `backendErrorCode`）。
  - `LBProduct.saleKeyword`、`LBSpec.saleKeyword`（缺值為 `''`）。
  - `LBCartAddRequest.cartOrigin`／`buyingId`／`shopCartSynced`（缺 key 為 `null`）。
  - 通知型事件 `BID_PLACE_RESULT`、`BID_WON` 由原生 core 派發、整包透傳（無 typed model，欄位見 `placeBid`／`confirmBidWin` 的說明）。
  - 聊天室「關鍵字＋數量」自動下標、得標自動取單都在原生 core 內，Dart 端不需處理。
  - 需要 `4.32.0` 原生 core（原生依賴已升，見上方說明）。
- **搶購場商品欄位**（`flash-sale-goods-fields-flutter-core`，對齊 iOS／Android core）：
  - `LBProduct`、`LBSpec` 新增 `buyingNum`（本人已搶購數，`> 0` 時可顯示「正在等待結果...」）、`totalBuyingNum`（全場合計）、
    `limitNum`（每人限購，`0` 為不限）；缺值或非數字為 `0`。
  - `LBPlayerChannelInfo.saleKeywordRequired`（`/sdk/video` 的 `sale_keyword_required`，缺值為 `false`）：為 `true` 時，
    `saleKeyword` 為空的商品應隱藏加購鈕（同網頁）。
  - 這些欄位在直播中改變時會重新送出 `channelChange`／`momentStateChange`。
  - 同樣需要 `4.32.0` 原生 core。

### Added（`livebuy_flutter_ui`）

- **搶購下標**（`live-bid-flutter-template`，對齊 iOS／Android view-model）：搶購場直播中 `addToCart()` 改呼叫下標（預設接
  `LivebuySDK.placeBid`），結果寫入 `bidOutcome`；商品明細新增 `bidWaiting`、`limitNum`、`buyButtonHidden`，有限購時數量上限為
  `min(庫存, limitNum)`（無群組單一規格時用該規格的限購）；直播管家搶購場沒有搶購關鍵字的商品隱藏購買鈕；得標視窗狀態 `bidWon`，
  `confirmBidWin()` 確認全部後關閉、`dismissBidWon()` 只關閉。非搶購場、非直播中行為不變。

### Added（`livebuy_flutter_reference_ui`）

- **搶購下標畫面**（`rb-flutter-flash-sale-bid`，同 iOS／Android `4.32.0`）：商品明細與加購面板「正在等待結果...」紅色橫幅、
  「每人限購 N 組」且「＋」到上限不可按、隱藏購買鈕（底部列全空時不畫、只剩分享時靠左）；下標結果 toast（成功「已加入搶購」、
  失敗依錯誤代碼）；得標視窗「恭喜搶購成功」（商家 logo 或商店圖示、多筆左右滑＋分頁圓點、「確定」確認全部、「取消」只關閉、
  點背景不關閉）；8 個新字串 key（五語系）。drop-in 把 `saleKeywordRequired` 帶給 view-model。

### Changed（`livebuy_flutter_reference_ui`）

- 領獎確認視窗商品提醒句 `win_submit_note_product` 的 en、id-ID 改用網頁版原句
  `*The prize will be automatically added as pending checkout items.`（`rb-i18n-win-note-product-follow-frontend`）。

### Fixed（`livebuy_flutter_reference_ui`）

- 商品明細大圖所在白卡的上內距 0 → 6，與 iOS／Android／RN 一致（`rb-flutter-detail-card-top-padding`）。

## 2.13.0 - 2026-11-18

> **三套件版號 lockstep minor**（只改 `livebuy_flutter_reference_ui`；`livebuy_flutter`／`livebuy_flutter_ui` 無內容變更、僅隨版號）。
> 公開 API 不變（移除的 `ActivitySheetCtaKind`／`activitySheetCtaKind` 未自套件匯出），原生依賴維持 iOS `~> 4.30`／Android `4.30.0`
> （原生 core 自 `4.30.0` 起無變更）。host 的 UI 測試若寫死 drop-in 顯示文字需更新。
> **驗證範圍**：`flutter-reference-ui` 字串表與 parity 測試、受影響的 golden、`flutter analyze` 通過。**未經真機驗證。**

### Changed

- **drop-in 文案對齊網頁版用字**（五語系字串表，只改值；key 與佔位符不變）：網頁前端在同一畫面已有譯文時改用網頁版用字，並套用
  翻譯組回覆，與 iOS／Android `4.31.0` 相同。
  - 繁中／簡中 11 個 key，例如結束畫面「下一部影片將在 {seconds} 秒後播放」「立即播放」、聊天室「最新留言」、暱稱撞名「暱稱已存在」、
    規格提示「請選擇規格」、商品搜尋「搜尋商品」。
  - 英文／馬來文／印尼文／簡中 94 個值：「直播」馬來／印尼文改 `Langsung`、簡中「留言」改「评论」、暱稱馬來文改 `nama samaran`、
    有網頁對應的文字大小寫跟網頁版。
  - 翻譯組回覆後 44 個值：主播標籤「主持人」→「直播主」（en `Streamer`、ms-MY `Penstrim`、id-ID `Streamer`）、加入購物車提示
    「加入成功」、中獎／活動入口朗讀文字「領獎」「活動」、領獎確認提醒句、商品列表標題 en `Sales Products`、補貨按鈕 en
    `Restock Update`／`Update Activated`、使用條款 ms-MY `Syarat Penggunaan` 等。
- SDK 自身譯文 4 條：聯繫商家確認句、加入購物車失敗提示改用全形標點；庫存剩餘、已加入聊天室的馬來文改為較自然的說法。
- **抽獎活動彈窗在活動沒有留言關鍵字時對齊 iOS／Android／RN**（`rb-flutter-activity-sheet-no-keyword-parity`）：照樣顯示
  「留言關鍵字【】即可參加抽獎！」，主按鈕一律「立即參加」，按下後照常走登入／暱稱檢查並參加活動。原本只關閉彈窗的「知道了」按鈕
  與字串 key `activity_acknowledge` 已移除。

## 2.12.2 - 2026-10-22

> **三套件版號 lockstep patch**（只改 `livebuy_flutter_reference_ui`；`livebuy_flutter`／`livebuy_flutter_ui` 無內容變更、僅隨版號）。
> 公開 API 不變，原生依賴維持 iOS `~> 4.30`／Android `4.30.0`（原生 core 自 `4.30.0` 起無變更）。
> **驗證範圍**：`flutter-reference-ui` 的新增 resolver 與容器 widget 測試、`flutter analyze` 通過。**未經真機 release build 驗證。**

### Fixed

- **drop-in 容器在 `configure()` 完成前掛載不再空白到 30 秒刷新**（`rb-flutter-container-sdk-config-retry`，修
  livebuy-flutter-sdk issue #3）：host 不 await `LivebuySDK.configure(...)` 就 `runApp`、首頁掛 `LivebuyWidget` 時，之前只查一次
  SDKConfig、失敗就退回預設設定且首載錯誤被吞掉，整區空白要等第一次週期刷新（預設 30 秒），刷新間隔為 0 時永久空白。現在
  `LivebuyWidget`／`LivebuyLiveEntry`／`LivebuyPlayer`／`CollapsibleLivebuyPlayer` 共用同一套重試（100／200／400／800 ms 後每秒一次、
  最多 34 次，約 31.5 秒，與 RN 相同）：`LivebuyWidget` 取得設定後才建立並首載、啟動週期刷新，configure 完成後通常 1 秒內出現；
  主題色在取得設定後套用商家設定。host 從未 configure 時，重試用完後退回預設設定、照原本的首載＋週期刷新路徑走（與改前的最終狀態
  相同）。首載與刷新失敗只在 debug build 輸出 log，release 不輸出。

## 2.12.1 - 2026-10-16

> **三套件版號 lockstep patch**（只改 `livebuy_flutter` 的 plugin 原生碼；`livebuy_flutter_ui`／`livebuy_flutter_reference_ui` 無內容變更、僅隨版號）。
> 公開 API 不變，原生依賴維持 iOS `~> 4.30`／Android `4.30.0`。後端（`error_code`／`sdk-i18n-raw-data`）已於 2026-10-16 上線。
> **驗證範圍**：`flutter test`、`flutter analyze`、Android plugin 單元測試通過；plugin 原生碼已對已發佈 `4.30.0` 編譯（iOS／Android）。
> iOS 原生端無單元測試、未經真機。

### Fixed

- 錯誤物件帶出後端錯誤代碼（`flutter-bridge-forward-backend-error-code-and-replay-raw-core`）：plugin 原生碼（iOS／Android）
  現在會把原生 core 的 `LBError.backendErrorCode` 轉送給 Dart——播放器錯誤事件帶 `backend_error_code`，`addToCart` 等方法失敗時的
  `PlatformException.details` 帶 `{'backend_error_code': ...}`，所以 `LBError.backendErrorCode`（例如加購的 `out_of_stock`）不再
  一律是 `null`。沒有代碼時（舊後端、本地錯誤）照舊不帶，錯誤的 `code` / `message` 不變。
- 回放聊天帶原始欄位與組好的句子（同一 change）：`replayChatRevealed` 每筆留言加帶 `is_anonymous` / `host_name` /
  `reply_template`（有值才帶）與 `composed_text` / `composed_name` / `composed_reply`，鍵名與 `CHAT_HISTORY_LOADED` 相同；回放時
  `LBComment.composedName` / `composedReply` 會顯示匿名名稱與替換好的直播主名，不再退回後端原文。Dart 程式碼不需修改。

## 2.12.0 - 2026-10-16

> **三套件版號 lockstep bump**（`livebuy_flutter` / `livebuy_flutter_ui` / `livebuy_flutter_reference_ui`）。原生依賴升到
> **iOS `LivebuySDK` `4.30.0`（`~> 4.30`）／Android `tv.livebuy:livebuy` `4.30.0`**，帶入 `4.30.0` core 行為（請求 `lang` 新規則、
> 後端 `error_code` 優先判定、advance 跳過播不了的影片，見 iOS／Android `v4.30.0` release notes）。
> `livebuy_flutter`：後端錯誤代碼與聊天室原始欄位的 Dart 型別（加法）；`livebuy_flutter_ui`：聊天改用原生組好的句子、中獎 toast
> 文字對齊其他平台；`livebuy_flutter_reference_ui`：修正 livebuy-flutter-sdk issue #1／#2（推薦卡真實商品、加購失敗 toast、錯誤畫面
> 關閉、advance 全部播不了自動關閉）。公開 API 只有加法，故為 minor。**host 須三套件一起升到 `2.12.0`。**

### Added

- 後端錯誤代碼（`backend-error-code-flutter-core`）：`LBError` 新增 nullable `backendErrorCode`（`LBErrorServer` /
  `LBErrorChatRateLimited` / `LBErrorSdkVersionUnsupported` / `LBErrorGuestNameTaken` / `LBErrorChatRequiresLogin` /
  `LBErrorNotLive` 可帶值，建構子新增 named optional 參數）、`LBSdkConfigLoadFailedParams.backendErrorCode`；`AWARD_CLAIM_RESULT`
  失敗時可帶選填 `backend_error_code`。事件鍵在後端新版上線後才會有值；`LBError` 錯誤物件上的代碼另需 plugin 原生轉送（尚未做），
  目前一律為 `null`。
- 聊天室原始欄位與組好的句子（`chat-raw-compose-flutter-core`）：`LBComment` 新增 nullable `isAnonymous` / `hostName` /
  `replyTemplate`，以及 `composedText` / `composedName` / `composedReply`（讀原生 core 送的 `composed_*`，缺時退回
  `text` / `name` / `reply`）。Flutter 不另做組字，句型表只在原生 core。新鍵在後端 `sdk-i18n-raw-data`
  上線後才會出現；`POLL_RECEIVED` 的新鍵經統一事件以 raw map 到達。

### Changed

- ⚠️ **後端 `error_code` 優先判定（經原生 core `4.30.0` 繼承；只在後端新版
  回應帶 `error_code` 時生效，後端尚未部署）**：錯誤種類不增加，但少數情況的錯誤種類會改變（例如聊天以外的請求遇到 `video_not_found` 一律為
  `LBErrorVideoNotFound`、簽章錯誤不再被當成需要登入）。Dart 程式碼無變更。見
  `docs/migration/backend-error-code.md` 第 5 節。
- ⚠️ **請求 `lang` 與商家語言（經原生 core `4.30.0` 繼承）**：SDK 請求只在
  host 指定語言或手機語言對應成功時帶 `lang`，加入購物車／加購追蹤回報不再一律帶（其餘情況由後端用商城站點語系）；商家語言另從
  `/sdk/config` 回應的 `extensions.lang` 取得（後端 `sdk-i18n-raw-data` 尚未上線），只開播放器的 host 也可能在 `configure` 後收到
  `LANGUAGE_CHANGED`。Dart 程式碼無變更。見 `docs/migration/sdk-i18n-raw-data.md`。

- **聊天改用原生組好的句子**（`chat-composed-text-flutter-template`，`livebuy_flutter_ui`）：聊天 feed、活動 toast、回放留言的文字改讀
  `composed_text` / `composed_name` / `composed_reply`，缺時退回原本的 `text` / `name` / `reply`（後端未上線前畫面不變）。
- ⚠️ **中獎 toast 文字改為 `"{title} - {award.name}"`**（`livebuy_flutter_ui`）：去掉寫死的「中獎了!」，與 Android／RN 逐字相同。

### Fixed（`livebuy_flutter_reference_ui`，livebuy-flutter-sdk issue #1／#2）

- **商品明細「更多商品」推薦卡改用真實商品**（`rb-flutter-recommendation-resolve-real-product`，issue #1）：點推薦卡本體或加購鈕時，
  容器從目前影片的 `goods`／`otherGoods` 依商品 id 找真實商品（找不到才用推薦卡資料），明細有規格與真實庫存，加入購物車會送出
  `CART_ADD_REQUEST`。修正前明細沒有規格、顯示「只剩庫存 1 組」，加購被後端拒絕且失敗提示藏在明細最底部。
- **加購失敗改顯示失敗 toast**（`rb-flutter-cart-add-failure-toast`）：紅色圓底 ✕「加入購物車失敗，請稍後再試」，明細保持開啟、再按即重試；
  移除明細底部看不到的失敗橫幅與重試鈕（`ProductDetailSheet` 非公開元件，`addToCartFailed` 參數一併移除）。
- **錯誤畫面右上角關閉鈕按不到**（`fix-flutter-error-screen-close-button-blocked`，issue #2）：錯誤期間右上角一律「直接關閉」且可點。
- **advance 下全部下一支都播不了時自動關閉播放器**（`rb-flutter-vod-advance-exhausted-close`，issue #2）：讀 `VIDEO_STATE_CHANGE` 的
  `advance_exhausted: true`（原生 core `4.30.0` 起才送出）。

### Notes

- 聊天室新鍵在後端 `sdk-i18n-raw-data` 上線前不會出現（`composedText` 等退回既有值）；後端上線後舊版 SDK 的聊天室 `text` 會在
  `X-API-Sunset` 期滿後移除，自繪聊天 UI 請改讀 `composedText` / `composedName` / `composedReply`。`replayChatRevealed` 通道的原生序列化
  尚未補新鍵（另案）。

## 2.11.0 - 2026-10-15

> **三套件版號 lockstep bump**（`livebuy_flutter` / `livebuy_flutter_ui` / `livebuy_flutter_reference_ui`）。
> `livebuy_flutter`：新增讀取／訂閱目前語言的 API、語言 fallback 改為 `en`，原生依賴升到 `4.29.0`；
> `livebuy_flutter_ui`：無內容變更、僅隨版號；`livebuy_flutter_reference_ui`：文案改走自帶五語系字串表並可執行中切換語言。
> **host 須三套件一起升到 `2.11.0`，原生依賴為 iOS `LivebuySDK` `4.29.0`（`~> 4.29`）／Android `tv.livebuy:livebuy` `4.29.0`。**
> 語言優先序改變見 iOS／Android `v4.29.0` release notes（[livebuy-ios-sdk](https://github.com/ariesweng/livebuy-ios-sdk/releases/tag/v4.29.0)）。新增公開 API 為主，故為 minor；
> 含 reference-ui 3 個公開常數由 `const` 改 getter 的 ⚠️ 源碼相容性破壞（見下方專節）。

### Added

- 讀取目前語言（`i18n-language-source-flutter-core`）：`LivebuySDK.getLanguage()`（`Future<LBLocaleCode>`，經
  method channel `getLanguage` 讀 iOS `Livebuy.currentLanguage`／Android `LivebuySDK.currentLanguage`）、同步快取
  `LivebuySDK.currentLanguage`（初始 `en`；首次存取、`configure` 結束後、`setLanguage` 結束後回填，並以
  `LANGUAGE_CHANGED` 的 `params.to` 更新）與變更串流 `LivebuySDK.languageChanges`（broadcast，值實際改變才 emit、
  不重播目前值）。語言優先序（host > 手機系統語言 > API `lang` > `en`）由原生 core 決定。
- reference-ui 文案改走自帶五語系字串表（`rb-flutter-i18n-string-table`，`livebuy_flutter_reference_ui`；134 key＝iOS 133＋
  Flutter 獨有 1 `activity_acknowledge`，譯文與 iOS 逐字一致），單一訂閱 core `languageChanges`，執行中切換語言即時重繪；
  直播預告月日依語言格式化。
- 中獎／活動入口補無障礙標示（`rb-flutter-parity-debt-closure`）：`Semantics` label＋button，`excludeSemantics` 讓朗讀只念
  label（對齊 iOS）。

### Changed

- ⚠️ **行為變更：語言 fallback 由 `zh-TW` 改為 `en`**（`i18n-fallback-en-flutter-core`，隨原生 core `4.29.0`）：host 未指定
  語言、手機系統語言不在 5 語系內、且後端沒回 `lang` 時，SDK 改用 `en`（之前是 `zh-TW`）。`LivebuySDK.currentLanguage` 在
  第一次原生讀取完成前的初始值也改為 `LBLocaleCode.en`。要固定語言請在 `configure(lang: …)` 明確指定。API 無變動。
- reference-ui 缺 key fallback 改「目前語言 → `en` → key」，未知語言碼與讀不到 core 時一律視為 `en`
  （`rb-flutter-i18n-fallback-en`）。五張表 key 集合由測試把關為完全相同，正式畫面不受影響。
- zh-TW 文案統一為 iOS 寫法（`rb-flutter-i18n-string-table`／`rb-flutter-parity-debt-closure`）：展開輸入框提示「留言…」→
  「留言...」；`nickname_taken_error`「此暱稱已被使用，請換一個」、`nickname_retryable_error`「暱稱設定失敗，請稍後再試」、
  `variant_prompt_body` 逗號改全形、`widget_demo_data_caption`「（示範資料 — 未取得直播列表）」。其餘 zh-TW 畫面逐字不變。
- `CarouselView.title`、`CcUnavailableTooltip.text`、`CartToastView.label` 建構子參數由「帶 zh-TW 預設值的 `String`」改為
  `String?`（`rb-flutter-i18n-string-table`）：省略或傳 `null` 時用目前語言的預設值；欄位讀取端仍是 `String`。參數型別放寬，
  既有呼叫照常編譯（源碼相容）。
- `scheduledDate`（直播預告與預告卡共用）遇不合法月日（如 13 月、2/30）改回傳空字串（之前會照字面拼出）。
- 原生依賴下限升到 `4.29.0`（bridge 的 `getLanguage` 用到 `4.29.0` 才有的 `currentLanguage`，`bridge-native-pin-4-29-0-core`）：
  Android `tv.livebuy:livebuy` `4.28.0` → `4.29.0`；iOS `livebuy_flutter.podspec` `LivebuySDK ~> 4.28` → `~> 4.29`、
  `Package.swift` `from: "4.28.0"` → `from: "4.29.0"`。先前 iOS（範圍約束、可解析到 `4.29.0`）與 Android（精確 pin `4.28.0`）
  語言行為暫時不一致的情形隨之消除。
- ⚠️ **以 CocoaPods 消費的 host**，Podfile 中 `LivebuySDK` 的 podspec URL **必須**改指 `v4.29.0`（或更新）的 release——
  仍指向舊 release 的 podspec 時，`pod install` 會因不滿足 `~> 4.29` 而失敗。

### ⚠️ BREAKING

- **`CarouselView.defaultTitle`／`CarouselView.seeMoreLabel`／頂層 `miniCartSoldOutLabel` 由 `const` 改為 getter**
  （`livebuy_flutter_reference_ui`，`rb-flutter-i18n-string-table`）：值改依目前語言（zh-TW 值不變）。在 `const` 情境
  （如 `const Text(CarouselView.defaultTitle)`）使用它們的 host 升級後會編譯失敗，拿掉 `const` 即可。
- 只使用 `LivebuyPlayer`／`LivebuyWidget` drop-in 容器、未直接引用上述符號的 host 不受影響。

### 已知限制

- 原生端發起的語言變更（API `lang` 到達、Android 執行中系統語言變更）只有在原生 listener 已安裝時（host
  `LivebuySDK.setListener(...)` 或 drop-in 容器）才會即時進入 `currentLanguage`／`languageChanges`。純 Tier A 單獨使用且
  host 未安裝 listener 時，可呼叫 `LivebuySDK.getLanguage()` 強制重讀。Dart 發起的變更（`configure`／`setLanguage`）不受影響。

> **驗證範圍**：`flutter test`／`flutter analyze` 三套件（見發版準備 change）；Flutter Android bridge 與 iOS plugin 已對已發佈
> `4.29.0` 實際編譯通過。**未經模擬器或真機實測語言切換**。

## 2.10.0 - 2026-10-14

> **三套件版號 lockstep bump**（`livebuy_flutter` / `livebuy_flutter_ui` / `livebuy_flutter_reference_ui`）。
> `livebuy_flutter`：新增 `vodEndBehavior` 並把原生依賴升到 `4.28.0`；`livebuy_flutter_ui`：無內容變更、僅隨版號；
> `livebuy_flutter_reference_ui`：drop-in 播完自動關閉條件改依 `vodEndBehavior`。**host 須三套件一起升到 `2.10.0`，
> 原生依賴為 iOS `LivebuySDK` `4.28.0`（`~> 4.28`）／Android `tv.livebuy:livebuy` `4.28.0`。** VOD／回放播完預設改為
> 重播，見 iOS／Android `v4.28.0` release notes（[livebuy-ios-sdk](https://github.com/ariesweng/livebuy-ios-sdk/releases/tag/v4.28.0)）。新增公開 API 為主，故為 minor；
> 含 1 項僅影響直接使用 `VodEndedCloseGate` 的 ⚠️ 源碼相容性破壞（見下方專節）。

### Added

- `LBVodEndBehavior { loop, advance }` 與 `LBConfigOptions.vodEndBehavior`（預設 `loop`，`vod-end-loop-flutter-core`）：
  決定 VOD／回放（非直播中）影片自然播完時的行為。`loop`＝重播當前影片（有無下一支皆然）；`advance`＝舊行為
  （有下一支接續、無下一支停在 ended）。直播結束不受影響。值經 bridge 轉發到原生 `configure(vodEndBehavior:)`，
  播完分流由原生 core 執行。
- `LivebuySDK.vodEndBehavior`：同步讀回最近一次 `configure` 傳入的值（configure 前為 `loop`）。
- `livebuy_flutter_reference_ui`：新增對外可見的 `VodEndedCloseFeed`／`VodEndBehaviorProvider`（容器內部用，經套件
  入口整檔匯出 `live_buy_player.dart` 而可見；一般 host 不需使用）。

### Changed

- ⚠️ **預設行為改變**：VOD／回放播完，有下一支時由「接下一支」改為「重播當前影片」。要維持舊行為請傳
  `LBConfigOptions(..., vodEndBehavior: LBVodEndBehavior.advance)`。API 為新增（既有呼叫照常編譯）。
- 原生依賴下限升到 `4.28.0`（bridge 用到 `4.28.0` 才有的符號）：Android `tv.livebuy:livebuy` `4.26.1` → `4.28.0`；
  iOS `livebuy_flutter.podspec` `LivebuySDK ~> 4.23` → `~> 4.28`、`Package.swift` `from: "4.23.0"` → `from: "4.28.0"`。
  先前 iOS（範圍約束、可解析到 `4.28.0`）與 Android（精確 pin `4.26.1`）播完行為不一致的情形隨之消除。
- ⚠️ **以 CocoaPods 消費的 host**，Podfile 中 `LivebuySDK` 的 podspec URL **必須**改指 `v4.28.0`（或更新）的 release——
  仍指向舊 release 的 podspec 時，`pod install` 會因不滿足 `~> 4.28` 而失敗。
- **drop-in 播完自動關閉條件**（`rb-flutter-vod-ended-no-next-close`，`livebuy_flutter_reference_ui`）：
  `LivebuyPlayer` 只在 host 選 `advance`、影片非 LIVE、且沒有下一支時，於進入 `ended` 約 400ms 後關閉播放器
  （含已結束直播的回放）；`loop`、LIVE、有下一支都不關。parity iOS／Android reference-ui。

### Fixed

- **drop-in 在 `loop` 重播時可能被誤關**（`rb-flutter-vod-ended-no-next-close`）：原本只要 `ended` 持續 400ms 且非
  LIVE 就關閉，`loop` 重播時若 seek 卡住超過 400ms 會把正在重播的播放器關掉。現改為進入 `ended` 時一次判定並鎖存，
  任何非 `ended` 狀態即作廢；容器 dispose 時一併取消待關閉。

### ⚠️ BREAKING

- **`VodEndedCloseGate.handleStateChange` 簽章變更**（`livebuy_flutter_reference_ui`，`rb-flutter-vod-ended-no-next-close`，
  **僅影響直接使用此類別的 host**）——由 `handleStateChange(state, {required bool isLive})` 改為另需必填具名參數
  `hasChannel`／`hasNext`／`behavior`。此類別是 drop-in 容器內部用的延遲關閉物件，因套件入口整檔匯出
  `live_buy_player.dart` 而對外可見；直接呼叫它的 host 升級後會編譯失敗，需補上這三個參數（`behavior` 可取
  `LivebuySDK.vodEndBehavior`）。只使用 `LivebuyPlayer` 的 host 不受影響。

> **驗證範圍**：`flutter test`／`flutter analyze` 三套件（見發版準備 change）；Flutter Android bridge 單元測試、iOS plugin
> 以 `xcodebuild` 對 `4.28.0` 編譯。**未經模擬器或真機實測播完行為**。

## 2.9.0 - 2026-10-03

> **三套件版號 lockstep bump**（`livebuy_flutter` / `livebuy_flutter_ui` / `livebuy_flutter_reference_ui`）。
> `livebuy_flutter`、`livebuy_flutter_ui`：無內容變更、僅隨版號；`livebuy_flutter_reference_ui`：兩個修正。
> `StartScreenView`／`MomentsOverlayView` 新增帶預設值的 `sheetsPresented` 參數（向後相容的公開 API 新增），故為
> minor、無 BREAKING。原生 pin 不變（Android `4.26.1`、iOS `~> 4.23`）。

### Added

- `StartScreenView`／`MomentsOverlayView` 新增 `sheetsPresented`（預設 `false`，`livebuy_flutter_reference_ui`）：為
  `true` 時不畫「略過介紹」鈕。

### Fixed

- **開場影片播放中打開商品面板，「略過介紹」鈕仍顯示在面板上方**（`rb-flutter-skip-intro-under-product-sheets`）：
  依設計稿層級（商品面板高於略過鈕），任一商品面板開著時隱藏略過鈕，關閉後恢復。
- **Android 上進度條壓到系統手勢列**（`rb-flutter-progress-bar-full-bottom-inset`）：播放器進度條與開場影片乾淨
  模式的進度條原本只抬「系統底部邊距 − 8」，改為抬整段系統底部邊距，與 iOS／Android 原生／RN 一致。iOS 不受影響。

> **驗證範圍**：`flutter test` 三套件全過；Android API 35 模擬器前後截圖確認進度條上移、離開手勢列。**略過鈕未用
> 有開場影片的頻道實測**；未經真機驗證、未跑 iOS。

## 2.8.1 - 2026-10-03

> **三套件版號 lockstep bump**（`livebuy_flutter` / `livebuy_flutter_ui` / `livebuy_flutter_reference_ui`）。
> `livebuy_flutter`：無內容變更、僅隨版號；`livebuy_flutter_ui`：靜態分析清理（零行為變更）；
> `livebuy_flutter_reference_ui`：兩個缺陷修正。無公開符號新增／移除／改簽章，故為 patch。原生 pin 不變
> （Android `4.26.1`、iOS `~> 4.23`）。

### Fixed

- **drop-in 播放器載入失敗時顯示錯誤畫面**（`rb-flutter-dropin-player-error-wiring`，`livebuy_flutter_reference_ui`）：
  `LivebuyPlayer` 原本沒有把播放錯誤交給 template，影片不存在或播放失敗時只剩黑畫面。**`2.8.0` 及更早版本都有此
  問題。** 載入階段的終局錯誤（影片不存在、SDK 版本不支援、受限、簽章無效）立即顯示；其餘錯誤在播放器進入 `error`
  狀態時顯示。聊天限流、暱稱重複、需登入才能留言、尚未開播、重複加購這類非播放錯誤**不會**觸發錯誤畫面。
  ⚠️ 先前自行在播放器上方疊錯誤 UI 的 host，升級後會同時看到 SDK 的錯誤畫面。
- **錯誤畫面「找不到這部影片」的圖示改為設計稿的放大鏡加驚嘆號**（`rb-flutter-error-notfound-glyph-parity`，
  `livebuy_flutter_reference_ui`）：原為 Material `search_off`。

### Changed

- **分享改用 `SharePlus.instance.share(ShareParams(...))`**（`rb-flutter-reference-ui-analyze-clean`，
  `livebuy_flutter_reference_ui`）：即已棄用的 `Share.share` 內部轉呼叫的形式，行為不變；`share_plus` 約束
  （`^12.0.2`）不變。若 host 以 `dependency_overrides` 把 `share_plus` 壓到 12 以下，會編譯失敗——請移除該覆寫。
- `livebuy_flutter_ui`：`flutter analyze` 歸零（`flutter-ui-analyze-clean`；pubspec 加 `publish_to: none`）。

> **驗證範圍**：Android API 35 模擬器以 example debug build 對真實後端實跑——不存在的影片 ID 顯示「找不到這部影片」，
> 正常影片照常播放；`flutter test` 三套件全過、`flutter analyze` 三套件零問題。**未經真機驗證**、未跑 iOS；
> 直播路徑與播放中途斷線的錯誤畫面未驗。

## 2.8.0 - 2026-10-02

> **三套件版號 lockstep bump**（`livebuy_flutter` / `livebuy_flutter_ui` / `livebuy_flutter_reference_ui`）。
> `livebuy_flutter`：只有 Android 原生 pin 變更（Dart 與 bridge 原始碼零變更）；`livebuy_flutter_ui`：無內容
> 變更、僅隨版號；`livebuy_flutter_reference_ui`：safe-area 與遠端圖片（含行為變更）。無符號移除、無簽章破壞，
> 新增皆為選用參數，故為 minor。原生 pin：Android `4.24.0` → `4.26.1`；iOS `~> 4.23` 不變。

### Fixed

- **Android release build（預設開縮碼）不必再自行補 keep 規則**（`flutter-android-bridge-core-pin-4-26-1`，
  `livebuy_flutter`）：Android bridge 的 core pin `tv.livebuy:livebuy` 升到 `4.26.1`，其 AAR 自帶 Gson 反射
  目標、`-dontwarn okhttp3.** / okio.**` 與 WorkManager／Room 建構子的 consumer 規則。以本套件 example
  （host 沒有 `proguard-rules.pro`）對已發佈的遠端 AAR 實測：pin `4.24.0` 時 R8 以 `Missing class okhttp3.*`
  建置失敗；`4.26.0` 時啟動即崩潰 `NoSuchMethodException: androidx.work.impl.WorkDatabase_Impl.<init>`；
  `4.26.1` 時建置、啟動、事件上傳與播放皆正常。已自行補規則的 host 不受影響，規則可在以 release build 實機
  確認後移除。

### Changed

- **drop-in 容器自行處理系統邊距**（`rb-flutter-edge-to-edge-safe-area-audit`，`livebuy_flutter_reference_ui`）：
  `LivebuyPlayer` / `CollapsibleLivebuyPlayer` / `LivebuyLiveEntry` 的 chrome 避開狀態列／導覽或手勢列／
  cutout／鍵盤，影片與背景維持滿版；host 已把容器推離螢幕邊緣的距離會從邊距扣掉，不重複套用。浮窗卡片與
  浮動入口的靜止位置、拖曳邊界改以安全區為準。sheet 面板延伸到底緣、內容避開；留言輸入列與設定暱稱 modal
  待在鍵盤上方。不改 host 的系統列外觀。
- **遠端靜態圖分兩層降採樣解碼**（`rb-flutter-remote-image-downsampling`，`livebuy_flutter_reference_ui`）：
  縮圖層（兩邊皆不超過 128 邏輯像素的框與背景預取）與大圖層（其餘；上限 4096 px），同層共用同一筆快取、
  不放大來源；商品詳情主圖與放大燈箱共用同一筆解碼。`liveProductImage` 新增選用參數 `tier`。
  ⚠️ **行為變更**：背景預取改為縮圖層，大圖層表面首次顯示會看到一次淡入；同一 URL 至多下載兩次（縮圖層、
  大圖層各一次，先前一次）——本套件沒有圖片磁碟快取。
- **僅供測試的時間來源注入點**（`rb-flutter-load-sensitive-tests-fix`，`livebuy_flutter_reference_ui`）：
  `PlaybackProgressBarView.nowProviderForTesting`、`PlayerShellView.nowProviderForTesting`、
  `LiveEntryCloseGate.nowProviderForTesting`（皆 `@visibleForTesting`、選用，未注入時為真實時鐘，門檻與判定
  不變）。

> 驗證範圍：Android API 35 模擬器以 release APK 對真實後端實跑（列表、圖片、播放器、商品列表 sheet）。
> **未經真機驗證**；iOS 側本輪未在裝置或模擬器上跑過 Flutter 版面（iOS 原生 `4.26.0` 已另行在模擬器驗過）。

## 2.7.1 - 2026-09-30

> **三套件版號 lockstep bump**（`livebuy_flutter` / `livebuy_flutter_ui` / `livebuy_flutter_reference_ui`）。
> 內容變動只在 `livebuy_flutter_reference_ui`；`livebuy_flutter` 與 `livebuy_flutter_ui` 本輪無內容變更、
> 僅隨版號。純 bug fix、無符號移除、無簽章破壞，故為 patch。原生 pin 不動（Android `4.24.0`、iOS `~> 4.23`；
> 本修復不涉 core）。

### Fixed

- **drop-in 主動加購閘觸發時不再疊出兩個「請先登入」**（`rb-flutter-cart-login-gate-gap-authgate-mutual-
  exclusion`，`livebuy_flutter_reference_ui`）：開了 `requireLoginForAddToCart`、訪客點加購時，商品面板 cart
  登入閘與 gap-surface `AuthGateModalView`（經 `AUTH_REQUIRED(cart_add)` 回流的 template `authGate`）原本會同時
  顯示。現在 gap 層在「商品面板 cart 閘目前正在呈現」時讓位，並以既有 `template.clearAuthGate()` 消耗殘留
  cartAdd authGate。cart 閘不在畫面上（按「稍後再說」後、外部 widget／headless 訪客）時 gap modal 仍顯示，其他
  trigger 不受影響。新增皆為**可選**（additive，既有呼叫端不受影響）：`ProductSheetsOverlayView.cartLoginGatePresentedNotifier`、
  `PlayerOverlayContext.cartLoginGatePresented`、`GapSurfacesOverlayView.cartLoginGatePresented`（預設 `null`＝不讓位），
  以及純函式 `cartLoginGateOwnsAuthGate` / `shouldClearCartAddAuthGateAfterAdd`。已知取捨：被動 401 時序 gap modal
  可能閃現約一幀才讓位；未經真機驗證，僅單元／widget 測試與讀碼推演。

## 2.7.0 - 2026-09-29

> **三套件版號 lockstep bump**（`livebuy_flutter` / `livebuy_flutter_ui` / `livebuy_flutter_reference_ui`）。
> 內容變動在 `livebuy_flutter` 與 `livebuy_flutter_ui`；`livebuy_flutter_reference_ui` 本輪無內容
> 變更、僅隨版號。新增 public API、無符號移除、無簽章破壞，故為 minor。

### Added

- **`LivebuySDK.dispatchAuthRequired(...)` 與 Dart 端 pending-retry 註冊表**
  （`flutter-dispatch-auth-required-dart-pending-retry-core`）：`dispatchAuthRequired(triggerAction,
  {videoId, productId, retryToken, position}): Future<bool>` 經原生事件管線派發 `AUTH_REQUIRED`；
  `registerPendingRetry(void Function())` 回傳 `dart-` 前綴 token，`retryPendingAction` /
  `discardPendingAction` 命中時由 Dart 一次性處理（不呼叫原生），未命中落回原生；`clearUser()`
  同時清空註冊表。原生 token 仍不可由 Dart 註冊。

### Changed

- **drop-in 主動加購登入閘改為派發 `AUTH_REQUIRED(cart_add)`**
  （`flutter-cart-add-proactive-gate-retry-token-template`，`livebuy_flutter_ui`）：`requireLoginForAddToCart`
  啟用且訪客點加購時，drop-in 原本只設本地旗標、不派發事件（host listener 收不到）；現在會註冊 retry 並經
  `dispatchAuthRequired` 派發 `AUTH_REQUIRED`（`trigger_action = cart_add`），`params['retry_token']` 可交給
  `retryPendingAction` / `discardPendingAction`。**行為變更**：既有 host listener 此後會收到這次攔截事件。
  相依本版 `livebuy_flutter` 新增的 `dispatchAuthRequired` / `registerPendingRetry`（三套件 lockstep 同版即可）。

## 2.6.0 - 2026-09-29

> **三套件版號 lockstep bump**（`livebuy_flutter` / `livebuy_flutter_ui` / `livebuy_flutter_reference_ui`）。
> 內容變動只在 `livebuy_flutter`；`livebuy_flutter_ui` 與 `livebuy_flutter_reference_ui` 本輪無內容
> 變更、僅隨版號。新增 public API、無符號移除、無簽章破壞，故為 minor。

### Added

- **登入後明確重試（對齊 iOS / Android）**（`flutter-auth-required-pending-action-retry-core`）：
  `LivebuySDK.retryPendingAction(String token): Future<bool>` 與
  `LivebuySDK.discardPendingAction(String token): Future<void>`。`token` 取自 `AUTH_REQUIRED`
  事件 `params['retry_token']`（由 SDK 內部產生並隨事件 params 透傳）；不橋接
  `registerPendingRetry`（吃 closure）。

> ⚠️ **相容性說明**：
> - **Android**：橋接相依 pin 由 `tv.livebuy:livebuy:4.23.0` 升為 `4.24.0`（新 API 僅存在於 4.24.0
>   之後）。
> - **iOS**：相依下限由 `~> 4.0`（podspec）/ `from: "4.0.0"`（Package.swift）升為 `~> 4.23` /
>   `from: "4.23.0"`（`Livebuy.retryPendingAction(token:)` 僅存在於 iOS SDK 4.23.0 之後）。已解析到
>   `LivebuySDK` < 4.23 的 host 升級本版時，需一併升到 4.23 以上（`pod update LivebuySDK` /
>   SwiftPM 更新），否則版本解析會失敗。

## 2.5.4 - 2026-09-25

> **三套件版號 lockstep bump。** 自 `2.5.3` 以來累積 4 個內容項目（1 個新增能力橫跨 core +
> reference-ui 兩層 + 1 個純文件 parity 查證 + 1 個 reference-ui 技術債清理），**零 BREAKING**。

### Added

- **播放器初始 seek（四端最後一塊 parity 缺口補齊）**
  （`flutter-player-load-initial-seek-core` + `rb-flutter-player-initial-seek`）：`load()` /
  `LivebuyPlayerController.load()` 新增可選 `startAt: double?`、`LivebuyPlayerCore` widget 新增
  `startAt` 欄位，讓 host 從商品頁直接打開指定影片並跳到指定時間點；drop-in 容器 `LivebuyPlayer`
  的 `LivebuyPlayerConfig` 同步新增對應欄位 `initialSeekSeconds`，只在容器首次建立套用，換片路徑
  （`_switchVideo` / `_onSwipeVideoLoad` / `onRetry`）不套用，不外洩到之後任何使用者手勢換片。業務
  語意（intro-aware、直播靜默丟棄、一次性套用、換片覆蓋殘留值）全部由既有原生 iOS/Android core 端
  消化，本輪只是把參數沿橋接一路送達。

### Fixed

- **`flutter-reference-ui` 清理既有 `flutter analyze` 死碼技術債**
  （`flutter-reference-ui-analyze-debt-cleanup`）：刪除未被引用的 `_StatusPill` class、兩個測試檔
  的未用 show-import 符號與一條未用 import，`flutter analyze` 從 9 issue 降到 4。**尚未清零**——
  剩餘 3 條 `Share`/`SharePlus` deprecation info（需要實機驗證分享功能，另案處理）+ 1 條刻意保留的
  `_RowOutlineIcon.glyph` 具名參數（既有設計決策，不貿然砍簽章），見
  `docs/reference-ui/parity-debt-ledger.md` #45。

### Parity Notes

- `event-progress-timestamp`（帶 `video_id`-shaped key 的通知事件 additive 附上播放進度
  `position`）在 Flutter 端查證為 **no-op**——`LBSdkEvent.params` 全程整包泛型透傳、無 per-event
  typed params class 需要補欄位，`position` 已自動可用，無任何 `.dart` / bridge 程式碼需要改動。
  詳見 `docs/parity/event-progress-timestamp-flutter-noop.md`（`flutter-event-progress-timestamp-
  noop-parity-doc`）。

> ⚠️ **已知殘留風險，本輪未修**：`flutter/android/build.gradle` 目前 pin 的 Android core
> `4.22.0`（tag `android-v4.22.0`，2026-09-23 cut）早於新增 `load(videoId, startAt)` 的 Android
> commit（`63ecf6fbf`，屬於尚未 tag-publish 的 Android `4.23.0`）。在這個 pin 追新之前，真正拉取
> 已發布 remote Maven（而非本機 `mavenLocal`）的 Android host 對上面的初始 seek 能力有編譯期落差
> 風險——與 `v2.5.0 → v2.5.1`、`2.5.1 → 2.5.2`、`2.5.2 → 2.5.3` 三次先例同一種失效模式。這次
> **尚未能修**（Android `4.23.0` 還沒有真正 tag-publish，沒有目標版本號可以追新），留給下一輪
> Flutter release-prep（Android `4.23.0` 正式發布後）處理；在那之前不建議對這個 `2.5.4` 執行真正
> 對外發版。

## 2.5.3 - 2026-09-23

> **三套件版號 lockstep bump。** 存底自 iOS/Android `v4.22.0`（2026-09-23）相關批次，自 `2.5.2`
> 以來累積 7 個內容項目（2 個新增能力 + 5 個修復，含本次追新的 Android bridge core pin），
> **零 BREAKING**。

### Added

- 開場影片乾淨模式展開進度條改為完全可互動（可暫停/播放/拖曳 seek）並隱藏略過鈕
  （`rb-flutter-clean-mode-upcoming-intro-coverage`、`rb-flutter-intro-progress-bar-
  interactive`）。
- 直播結束畫面顯示真實直播時長（`rb-flutter-endscreen-live-duration`，含原生 bridge 三處
  補傳 `liveDurationSeconds`；`flutter-ui` template 層仍未透傳，見
  `docs/reference-ui/parity-debt-ledger.md` #44，reference-ui 改用容器直通繞過）。

### Fixed

- 直播預告單擊訂正為完全不觸發乾淨模式（`rb-flutter-clean-mode-upcoming-not-triggered`）。
- 直播結束時 `VodEndedCloseGate` 誤判為「VOD 播完無 next」而自動關閉整個播放器，補上 `isLive`
  判斷（`fix-flutter-vod-ended-gate-live-endscreen`）。
- 開場影片乾淨模式展開進度條播放/暫停按鈕熱區加大（`rb-flutter-intro-progress-bar-touch-
  target`；拖動失去同步問題在 Flutter 原生實作不存在，未修）。
- Android bridge：背景化 / PiP 關閉（X）補轉發暫停（`flutter-android-pause-on-background-
  core`）。
- **`flutter/android/build.gradle` core dependency pin 追新 `4.21.2` → `4.22.0`**
  （`flutter-android-bridge-core-pin-4-22-0`）：現行 pin `4.21.2` 對本檔上面已記錄的
  `直播結束畫面顯示真實直播時長`（`rb-flutter-endscreen-live-duration`）其實已經編譯不過——該
  change 的 bridge Kotlin 原始碼已直接讀取 `LBPlayerMomentState.liveDurationSeconds`，這個
  欄位只存在於 Android core `4.22.0`（`endscreen-live-duration-android-core`），`4.21.2`
  不含，對真實已發布 remote artifact 編譯會失敗（monorepo CI 因 mavenLocal 一律從 HEAD 源碼
  建置而測不出）。同批 `4.22.0` 也修好了本檔上面
  `開場影片乾淨模式展開進度條改為完全可互動` 的原生行為缺口
  （`togglePlayPause()`/`seek()`/`seekBy()` intro 播放期路由，`android-intro-player-seek-
  progress-core`）——若不追新這個 pin，這兩個已經 apply 完成的 Flutter 側能力對真實已發布 core
  artifact 會是死碼 / 編譯失敗風險。無 Dart 或 bridge Kotlin 行為改動，純 pin coordinate 提升。

## 2.5.2 - 2026-09-21

> **三套件版號 lockstep bump。** 自 `2.5.1` 以來累積 3 個內容項目（1 個 Android bridge core pin
> 追新 + 1 個既有 auto-enter PiP 修復 + 1 個新增 reference-ui 行為），**零 BREAKING**。

### Fixed

- **Android bridge：播放器 dispose 時解除 API 31+ 系統 auto-enter PiP**
  （`android-bridge-auto-pip-disarm-on-dispose-core`）：`installAutoPip` 掛載時對 host Activity
  寫的 `setAutoEnterEnabled(true)` 此前從未在 `dispose()` 撤回，auto-enter 是 Activity 的屬性、
  比 view 長壽，關閉播放器後按 Home 會把 app 當下畫面（例如商店首頁）塞進 PiP 小窗（下游 Flutter
  host + Pixel 7 API 34 實測）。現在只撤回 bridge 自己成功 arm 過的（arm 寫入改包 `runCatching`，
  失敗不 crash、不偽報成功），host 自設的 PiP params 不受影響；決策抽成純函式
  `AutoPipPolicy.shouldDisarmOnDispose` 並補 JVM 測試。host 零改動。
- **`flutter/android/build.gradle` core dependency pin 追新 `4.21.0` → `4.21.2`**
  （`fix-android-view-mode-pip-state-change-core` 的 consumer 端追新）：Android core `4.21.2`
  補齊了 `LivebuyPlayerView.notifyPictureInPictureModeChanged`（View-mode，本 bridge 走的正是
  這條路徑）原本完全不 emit 統一事件 `PIP_STATE_CHANGE` 的既有缺口——這個 pin 若不追新，下面
  新增的 `flutter-android-pip-hide-chrome-reference-ui` 訂閱的事件實際上永遠不會抵達，是一段
  看似正確、實際死碼的功能（同一種 regression 模式見 `2.5.1` 那筆——core symbol 已被 bridge/
  reference-ui 引用但 pin 沒追新）。無 Dart 或 bridge Kotlin 行為改動，純 pin coordinate 提升。

### Added

- **Android PiP 進行中隱藏 overlay chrome**（`flutter-android-pip-hide-chrome-reference-ui`，
  reference-ui 層，僅 Android）：`livebuy_flutter_reference_ui` 的 drop-in 容器 `LivebuyPlayer`
  在 Android OS Picture-in-Picture 進行中只保留底層影片，隱藏整層 overlay chrome（header /
  操作列 / 商品卡 / 字幕 / 合流聊天 / composer / 活動通知），退出 PiP 立即復原，對齊 Android 原生
  `:livebuy-reference-ui` 既有行為。iOS 完全不受影響（`AVPictureInPictureController` 天生
  video-layer-based，chrome 本來就進不去 PiP 視窗）。

## 2.5.1 - 2026-09-20

> **Patch — regression fix for a broken v2.5.0 release.** `v2.5.0` shipped with
> `flutter/android/build.gradle`'s core dependency pin (`tv.livebuy:livebuy`) still at
> `4.19.0`, two versions behind the core symbols the Android bridge
> (`LivebuyPlayerViewFactory.kt`) already referenced (`LBLiveVideoSurfaceMode`, introduced in
> `android-v4.21.0`; `beginScrub()`/`endScrub()`, introduced in `android-v4.20.0`) — the
> published `v2.5.0` tag itself fails to compile for any consumer resolving the real remote
> Maven artifact. Discovered when a downstream host app upgrading to `v2.5.0` hit a build
> failure. This release only bumps the pin to `4.21.0` (`flutter-android-bridge-core-pin-4-21-0`);
> `v2.5.0` cannot be overwritten, so this patch supersedes it. **Android-only fix** — pure
> Dart consumers and the iOS build are unaffected (`livebuy_flutter.podspec` / `Package.swift`
> already float on `~> 4.0` / `from: "4.0.0"`, which already covered `4.21.0`). **Zero
> BREAKING.**

### Fixed

- **`flutter/android/build.gradle` core dependency pin bumped `4.19.0` → `4.21.0`**
  (`flutter-android-bridge-core-pin-4-21-0`): closes the real compile-time symbol gap that made
  the published `v2.5.0` Android build fail (`LBLiveVideoSurfaceMode` + `beginScrub()`/
  `endScrub()`). No Dart or bridge Kotlin source changed — pin coordinate + explanatory comment
  only.

## 2.5.0 - 2026-09-20

> **三套件版號 lockstep bump（`livebuy_flutter` core / `livebuy_flutter_ui` / 
> `livebuy_flutter_reference_ui` 皆有實際內容變動）。** 自 `2.4.0` 以來累積 23 個內容
> commit，主軸是 VOD/回放拖曳進度條 scrub-tolerance 全鏈路（seek 合併、Android
> CLOSEST_SYNC/EXACT 動態切換、結算順序修復、Android 專屬視覺節流）、design R39/R45/D8/R46/R47
> 五輪視覺批次、MiniCartPeek 原價劃線 parity 收尾（四端完成）、widget 卡片預覽 Android 解碼器
> 資源管理批次、Android 平台視圖重複 `load()` 修復、PiP 凍結緩解、`togglePlayPause` bridge
> 死接線修復，以及 pubspec SDK 下限修正與測試維護。**零 BREAKING。**

### Added

- **MiniCartPeek 原價劃線渲染**（reference-ui，`originalPriceShow`）：`LBMiniCartPeek`
  template 型別新增 additive 欄位，`MiniCartPeek` 補上原價劃線渲染，parity iOS/Android/RN
  已完成，四端全數完成。
- **`seek()` 合併連續 absolute seek 呼叫至最新目標**（core，`flutter-vod-seek-request-
  coalescing-core`）：避免快速/長距離拖曳時一連串 seek 呼叫在 Android UI thread 上堆積成
  MethodChannel 佇列；`seekBy()`（相對位移）刻意不合併，避免破壞累加偏移量。
- **`PlaybackEngine` 新增 `beginScrub()`/`endScrub()`**（core + reference-ui，Android-only，
  透過 `defaultTargetPlatform` guard、零 iOS 檔案異動，`flutter-vod-scrub-seek-tolerance-core`
  /`-reference-ui`）：拖曳中切換 `CLOSEST_SYNC`、結算前還原 `EXACT`，修正拖曳後 2–3 秒追趕
  延遲，同時避免全域套用 `CLOSEST_SYNC` 導致的音畫不同步；`LivebuyPlayer` 既有
  `onScrubbingChange` callback 接上這組開關。

### Fixed

- **Design R39/R45/D8/R46/R47 五輪視覺批次**（reference-ui）：商品列名稱前標籤改用
  `Text.rich`/`WidgetSpan` 修正換行擠壓（R39 parity）、商品列表 row 排版重分組 + 新增折扣
  百分比（R45）、商品明細「更多商品」grid 原價改用 `Wrap` 換行、雙擊快進/快退提示改半螢幕
  漸層、`AddToCartSheet` 主圖旁價格區改垂直堆疊（原價移到現價上方）；商品明細 sheet 原價
  劃線色票統一 `#A0A0A0`。皆為純視覺/排版修正，parity iOS/Android/RN。
- **`VideoInfoPanel` 三態文案改版**（reference-ui，`rb-flutter-video-info-panel-replay-copy`，
  R44 parity，四端完成）。
- **修正 Android 平台視圖建立時重複發送 `load()`**：避免造成雙重 `POST /sdk/video`。
- **修復 scrub 結算 seek 順序 bug**（reference-ui，`fix-flutter-scrub-end-before-final-seek-
  reference-ui`）：`PlaybackProgressBarView._handleUp()` 的 release/cancel 路徑此前最終強制
  `onSeek` 早於 `onScrubEnd` 送出，使結算畫面仍套用 `beginScrub()` 的 `CLOSEST_SYNC`，造成
  真機實測拖曳後畫面持續落後音訊 2–3 秒；改為 `onScrubEnd` 先送，讓 `endScrub()` 在最終 seek
  前生效。
- **Android 拖曳進度條視覺更新加 33ms 節流**（reference-ui，僅 Android，
  `flutter-android-scrub-drag-visual-throttle-reference-ui`）：Flutter Android 用 Hybrid
  Composition 內嵌播放器，逐幀合成成本高於原生 TLHC，拖曳把手先前每次觸控移動都無節流觸發
  `setState` 造成卡頓；新增獨立 33ms 節流（與既有 120ms `onSeek` 節流分開），最終
  release/cancel seek 仍讀取未節流的精確值，不受影響。
- **widget 卡片預覽 Android 解碼器資源管理補強**（reference-ui）：離屏 1 秒後釋放解碼器、
  滾入重建；偵測 opaque route 覆蓋時同步釋放/重建、初始化失敗有上限重試；捲動停止即整新
  可見性回報（免等 500ms 節流）；不再參與 audio focus 仲裁（parity 原生 ExoPlayer 預設）。
- **緩解 Android/Flutter PiP 凍結**、修正 `togglePlayPause` bridge 未轉發到真實原生方法。
- **`flutter-reference-ui` pubspec `flutter` SDK 下限修正**：`>=3.10.0` → 對齊實際使用的
  `Color.withValues` API 所需版本，純 metadata 修正，不影響渲染行為。
- **測試維護**：修正 `uninstall()` method-channel fire-and-forget 造成的偶發測試失敗；
  重生 EndScreen 倒數變體 golden 追上 R41 遮罩改色。皆無行為變化。

## 2.4.0 - 2026-09-13

> **三套件版號 lockstep bump（`livebuy_flutter` core 有實際內容變動，`livebuy_flutter_ui` 有
> 實際內容變動，`livebuy_flutter_reference_ui` 本輪零程式碼變動、隨 lockstep 慣例一併對齊）。**
> 自 `2.3.1` 以來累積 3 個 core 內容 commit + 1 個 template 內容 commit + 1 輪 Android bridge
> core pin 追新，主軸是加購前登入攔截、`CART_ADD_REQUEST` 補回傳加購數量，以及一輪例行 pin
> bump（`4.18.0`→`4.19.0`）。**零 BREAKING。**

### Added

- **加購前本地攔截未登入使用者**（`flutter-add-to-cart-login-gate-core` / `-template`）：新增
  全域設定 `requireLoginForAddToCart`（default `false`，additive），`DefaultTemplate.addToCart()`
  新增本地檢查，重用既有登入閘呈現路徑，parity 四端。
- **`CART_ADD_REQUEST` 事件補回傳加購數量**（`cart-add-request-num-flutter-core`，`num`），
  additive 欄位，parity iOS/Android/RN。

### Fixed

- **Android bridge core pin 例行追新 `4.18.0` → `4.19.0`**（`flutter/android/build.gradle`，
  `flutter-android-bridge-core-pin-4-19-0`，已核對 `livebuy-android-sdk/CHANGELOG.md` 的
  `[4.19.0]` 條目確認本輪 `:livebuy` core 模組零 BREAKING、且新增的兩項
  （`requireLoginForAddToCart` 純 Dart 側實作不經過 native bridge、`CART_ADD_REQUEST.num` 走
  整包泛型透傳不需 bridge Kotlin 跟著改）皆與本 bridge 原始碼無關，回到例行維護，不需符號級
  驗證）。

### Deprecated

- **`addToCart` 的 `ids`（批次結帳模式）標記淘汰**（`deprecate-cart-purchase-ids-mode`）：查證
  零呼叫端使用，加 doc comment 說明，預告下一個四端同步的 major 版本移除。零執行期行為改變，
  parity 四端。

## 2.3.1 - 2026-09-11

> `livebuy_flutter_reference_ui` 專屬的兩個小型 bug fix（`livebuy_flutter` /
> `livebuy_flutter_ui` 兩套件本身無程式碼變動，版號隨 lockstep 慣例一併對齊）。皆為使用者
> 真機回報後查證修復，無 BREAKING。

### Fixed

- **直播間觀看人數恆為初始值**（`fix-flutter-viewer-count-unwired`）：`onMomentStateChange`
  的容器轉發函式只轉發 `products`/`narratingProduct`，`viewerCount` 雖然 native 橋接（Android
  `MomentFieldsBridge` / iOS `LivebuyPlugin`）早已送達，卻從未轉發給
  `DefaultPlayerTemplate.handleViewerCount()`（該方法本身早就寫好且有單元測試，是條死接線）。
  補上這一行轉發，其餘 5 個仍刻意未接線的欄位（`isSubscribed`/`autoNextCountdownActive`/
  `autoNextRemainingSeconds`/`nextItem`/`hotItems`）不變。
- **直播結束畫面右上角關閉/縮小鈕點不到**（`fix-flutter-endscreen-close-button-blocked`）：
  `EndScreenView` 的滿版半透明背景（`Container(color: _scrim)`，本質 `ColoredBox`）的
  `hitTestSelf` 恆為 `true`，攔截了整個螢幕範圍的觸控，擋住底下 `PlayerShellView` header
  的縮小/關閉鈕，即使該背景本身沒有掛任何手勢。改為只把這個背景節點包進
  `IgnorePointer`，倒數/空狀態變體既有的取消/立即觀看/查看購物車按鈕不受影響。**另外**，
  結束畫面顯示期間，header 右上角鈕的行為固定改為「直接關閉整個 player」（複用既有
  `onCloseRequest`／swipe-nav-close-on-empty 出口），**不論全域 `enableDirectCloseButton`
  設定為何**——這是使用者明確決策；此前這顆鈕在結束畫面顯示期間因上述觸控攔截問題完全點不到
  （等同死按鈕），故此行為調整對既有 host 無實際行為倒退。

## 2.3.0 - 2026-09-11

> **三套件皆有實際內容變動**（lockstep）。自 `2.2.0` 以來累積 90 個內容 commit，主軸是
> Android 真機測試回報的三個播放器崩潰/黑畫面修復、`mute-preference-persist-across-session`
> parity 收尾、iOS 自動 PiP、介紹中商品卡在 iOS/Android 兩端的資料缺口，以及一個延續多輪的
> reference-ui 視覺打磨批次（CC 字幕/tooltip、底部安全區、公告橫幅、聊天室配色、等化器動畫、
> 商品名稱標籤系統）。**含 2 項 ⚠️ BREAKING**（詳見下方專節）。四支 Android bridge core pin
> 追新記錄（`4.13.1`→`4.16.0`→`4.17.0`→`4.18.0`）已在 `[Unreleased]` 段落逐輪記錄過，本輪一併
> 折入正式版號，不重複列出細節。

### Added

- **Mute 偏好跨 App session 持久化，Flutter 收尾**（`flutter-player-instantiation-hook-core`、
  `mute-preference-persist-across-session-flutter-core`、`-template`）：新增
  `LivebuyPlayerController.onInstantiate` per-instance hook（parity iOS/Android）與
  `isMuted(): Future<bool>` 查詢出口；已確認 Flutter native 音訊層對 iOS/Android 這輪新增的
  app-session 持久化行為是 no-op（純轉發、無獨立引擎狀態），template 層改用 hook 對齊
  mute 圖示 attach 種子的 per-instance parity。
- **iOS 自動 PiP entry**（`flutter-ios-auto-pip-entry`）：Flutter iOS bridge 補上 app
  切背景時自動觸發 PiP 的生命週期監聽，parity Android sibling，並訂正該 sibling change
  當初「iOS 天然覆蓋、無此缺口」的錯誤假設。
- **介紹中商品卡 / 商品袋資料缺口補齊（iOS + Android）**（`flutter-ios-moment-products-bridge-core`、
  `flutter-android-moment-products-bridge-core`、`flutter-moment-products-wiring-reference-ui`）：
  `momentStateChange` 擴充 `products`/`narratingProduct` 欄位並接線容器，修復商品袋在 iOS/Android
  真機顯示空清單、介紹中商品卡不即時更新的問題。
- **頻道公告文字提早送達**（`channel-notice-bridge-core-flutter`、
  `live-announce-immediate-display-reference-ui-flutter`）：`channelChange` 新增
  `notice`/`sysNotice` 欄位並轉發進 template，公告橫幅不必等首輪 poll 即可顯示。
- **`currentShopId` 讀回介面 + 現正直播 pill 自動 shopId turnkey**
  （`flutter-live-now-pill-auto-shopid-turnkey-core`、`-reference-ui`、
  `flutter-example-wire-live-now-pill-shopid`）：`LivebuySDK.currentShopId` 讀回
  `configure()` 最後一次傳入的 shopId，`LivebuyPlayerConfig` 新增
  `showsLiveNowPill`/自動 shopId fallback，parity iOS。**含 1 項 BREAKING，見下方專節**。
- **`isFlashSale` 頻道旗標**（`channel-flash-sale-flag-core-flutter`、`-template-flutter`、
  `rb-flutter-flash-sale-live-signal-wiring`）：`LBPlayerChannelInfo` 新增
  `isFlashSale`，商品名稱標籤系統新增搶購中分支、narrating 文案二選一，parity iOS/Android/RN。
- **回放聊天室依時間顯示完整鏈路**（`flutter-replay-chat-history-reveal-template` 及其修正、
  `fix-flutter-replay-chat-progressive-reveal-template`/`-reference-ui`）：補接
  `CHAT_HISTORY_LOADED` 事件顯示歷史留言，移除誤接的一次性全灌驅動改為漸進式，reference-ui
  容器接上正確資料來源，parity iOS/Android。
- **加入活動列自帶主播名**（`event-join-streamer-name-template-flutter`、
  `rb-flutter-event-join-streamer-name`），parity Sibling iOS/Android/RN。
- **商品名稱標籤系統 / 等化器動畫（design R39/R40）落地**：`rb-flutter-product-row-name-tag-system`
  （直播價/熱賣中/即將售完）、`rb-flutter-live-equalizer-motion`（呼吸動畫能力）、
  `rb-flutter-product-row-live-equalizer-wiring`、`rb-flutter-vod-and-pinned-equalizer-wiring`
  （VOD遮罩/直播釘選卡接上動畫，`parity-debt-ledger#4` 全數清除）、
  `rb-flutter-collapsible-player-floating-position-inset`（host 覆寫 position/inset）、
  `rb-flutter-collapsible-player-theme-default`（`theme` 改選填自解析）。
- **CC 字幕鈕圖示重新設計**（`rb-flutter-cc-icon-availability-redesign`、
  `rb-flutter-cc-icon-active-fill-state` ×2）：不可用時恆渲染＋提示泡泡，啟用時改 active 填色態。
- **直播公告橫幅圖示改自訂向量**（`rb-flutter-live-announce-bullhorn-icon`），parity Sibling
  iOS/Android/RN。
- **商品照片載入體驗優化**（`rb-flutter-product-image-loading-polish`）：提早 prefetch、
  淡入轉場、佔位色改中性灰，parity iOS/Android/RN。
- **觀眾留言暱稱改粉色 + 訊息不限行數**（`rb-flutter-chat-audience-bubble-pink-nickname-full-lines`）。
- **聊天室最新訊息 pill 改白底 accent 字並水平置中**（`rb-flutter-chat-pill-color-align`）。
- **分享失敗新增 `onShareFailed` host callback**（`flutter-share-failure-onshare-failed-callback-reference-ui`）：
  正式推翻 2026-09-07 崩潰防護規則的錯誤回報限制（使用者授權），`onServiceLink` 不受影響。
- **loading 底改用封面圖 + 深色遮罩**（`player-loading-cover-background-reference-ui-flutter`），
  parity iOS/Android/RN。
- **VOD 介紹中商品卡顯示時機比照側欄/浮動商品袋**（`rb-flutter-now-introducing-carousel-buffering-gate`），
  parity Flutter/iOS。
- **直播模式點商品縮圖跳過關閉商品列表抽屜**（`rb-flutter-product-sheet-keep-open-on-live-seek`）。
- **底部安全區系統性修正**（`fix-flutter-player-shell-bottom-safearea-gaps`、
  `rb-flutter-player-shell-bottom-chrome-safearea`）：進度條/聊天室/開場略過鈕/VOD字幕疊層/
  VOD商品卡等五個表面補齊 `MediaQuery.padding.bottom` 疊加，clean-mode 退出鈕/浮動購物袋/
  VOD側欄/LIVE底部bar 對齊 iOS 原生避開 home indicator。**含 1 項 BREAKING，見下方專節**。
- **進度條拖曳節流**（`rb-flutter-progress-bar-drag-seek-throttle`）：`onSeek` 加節流，避免每個
  拖曳 pixel 都觸發跨 process native seek IPC 往返造成卡頓。

### Fixed

- **真機測試發現的三個 Android 播放器崩潰/顯示缺陷**：聊天室完全收不到訊息（EventChannel 跨
  執行緒呼叫崩潰，`flutter-android-poll-received-main-thread-fix`）、直播 SurfaceView 蓋過
  Flutter 疊層（改走 Hybrid Composition，`flutter-android-player-hybrid-composition`）、換片
  時原生 view 重建繞過 `VIDEO_SWITCH`／公告橫幅死碼未接線／rail 可用性讀舊值三部曲
  （`flutter-video-open-reset-backstop-template` 等三個 change 合併修復）。
- **Android bridge core pin 例行追新**：`4.13.1`→`4.16.0`（補記治理缺口）→`4.17.0`→`4.18.0`
  （四個獨立 commit，逐輪已核對 `livebuy-android-sdk/CHANGELOG.md` 對應版本條目；`4.18.0`
  那輪確認新增 `isMuted` getter 並以 `javap` 反組譯驗證）。
- **widget 卡片封面圖永久空白**（`flutter-refui-widget-uncovered-navigation-blank-cover`）：
  preview/cover/placeholder 原本三選一改為 Stack 疊層。
- **`share_plus` iOS 26 crash**（`fix-flutter-share-plus-ios26-crash-upgrade`）：升級至
  12.0.2 修復無 `sharePositionOrigin` 時 crash；example app 另以 `dependency_overrides`
  釘住相容版本解 compileSdk 34 衝突。
- **換片重置補齊**：`loadingCover`（`flutter-loadingcover-reset-on-new-session-template`）、
  `startScreen`（`flutter-startscreen-reset-on-new-session-template`）、聊天室/活動 feed
  快取還原（`chat-history-video-switch-cache-flutter`）、商品明細 sheet-stack 五個
  view-model 重置（`flutter-product-sheet-stack-video-switch-reset-template`，parity RN）、
  聊天訊息相鄰輪 poll resend 重複顯示（`flutter-chat-push-id-dedupe-template`，Deferred RN）。
- **拖曳播放進度條期間隱藏公告橫幅/聊天室/pin商品卡**（`fix-flutter-scrub-hide-announce-chat-pinned`，
  parity iOS/Android）；**進度條展開暫留期間**同三元件改往上推避讓 transport bar
  （`rb-flutter-scrub-expanded-chrome-lift`）。
- **CC tooltip 系列修復**：LIVE 底部列泡泡文字被寬度鎖死裁切（`rb-flutter-cc-tooltip-bubble-width-clip-fix`）、
  VOD 側欄箭頭三角形頂點座標寫反（`rb-flutter-cc-tooltip-left-arrow-direction-fix`）、
  邊界夾制後箭頭改反向補償維持指向按鈕（`rb-flutter-cc-tooltip-arrow-anchor-fix`）。
- **字幕疊層 / 回放隱藏公式系列**：VOD 字幕疊層底部固定預留商品卡空間
  （`rb-flutter-vod-caption-reserve-card-space`）、窄框內水平置中並在回放開字幕時隱藏聊天室
  （`rb-flutter-caption-overlay-align-hide-chat`）、垂直定位改單一事實來源避免與底部列重疊
  （`rb-flutter-caption-overlay-bottom-bar-clearance-fix`，Android/RN 記入 ledger #23）、回放
  聊天室隱藏公式補 `subtitleAvailable` 判斷（`rb-flutter-caption-chat-hide-availability-gate`）、
  已結束直播回放改嚴格 `isLive` 排除讓真正 VTT/CC 字幕可顯示（`rb-flutter-replay-caption-overlay-fix`）。
- **聊天室底部間距對齊**（`flutter-live-chat-clearance-realign`）：無公告時對齊置頂商品卡，有
  公告時緩衝加倍。
- **觀眾留言暱稱冒號改回白色**（`rb-flutter-chat-audience-nickname-colon-color-fix`，重生 3 張
  golden baseline）。
- **商品明細「更多商品」推薦區塊捲動位置重置**（`rb-flutter-recommendation-switch-scroll-reset`）。
- **`LivebuyLiveEntry` 補 Material 祖先**（`rb-flutter-live-entry-material-ancestor-fix`）：修復
  LIVE 標籤黃底線。
- **「介紹中」equalizer 特效改回恆動畫**（`rb-flutter-equalizer-live-gate-removal`），不再受
  isLive/live 凍結，parity Already-parity iOS/Android/RN。
- **narrating 橫幅撤回搶購場二選一**（`rb-flutter-narrating-banner-revert-flash-sale-text`），
  恆顯示介紹中。
- **容器 loading/開場收斂修復**：loading 階段隱藏 chrome 避免先閃現才被覆蓋
  （`rb-flutter-player-hide-chrome-until-loaded`）、開場容器補不透明兜底背景避免透出底下舊路由
  （`rb-flutter-player-open-opaque-backdrop`）、換片時同步清空 `loadingCover`
  （`rb-flutter-player-reset-loadingcover-on-new-session`）。
- **GuestNameEditModalView 徽章圖示尺寸對齊 iOS/Android/RN**（`rb-flutter-icon-parity-guestname-badge-icon-size`，
  重生對應 golden）。
- **LIVE 公告橫幅改雙行顯示**（`flutter-live-announce-two-line-clearance-fix`），聊天室避讓距離
  校正，重生受影響 golden baseline。
- **Example app 修復**：`LivebuySDK` pod 釘版每次重跑改為比對後才刷新（`flutter-example-bootstrap`）、
  暫時停用手勢引導提示展示（`flutter-example-suppress-gesture-hint-demo`）。

### ⚠️ BREAKING

- **`LivebuyPlayerConfig` 現正直播 pill 預設行為「關」→「開」**（reference-ui，
  `flutter-live-now-pill-auto-shopid-turnkey-reference-ui`）——修復回放/VOD 缺少「前往直播」
  pill 的根因後，預設值連帶翻轉為顯示；不想要的 host 需明確傳 `showsLiveNowPill: false`
  關閉。Android/RN 對等 turnkey 尚未跟進，記錄於 `parity-debt-ledger` #16（Deferred，待使用者
  確認後再排入）。
- **細線進度條 idle 態底部定位公式變更**（reference-ui，
  `fix-flutter-player-shell-bottom-safearea-gaps`）——移除「恆為 `bottom: 0`」的短路，改與展開
  態套用同一套系統底部安全區公式；沒有安全區的裝置（無 home indicator / 無手勢列）視覺不變，
  有安全區的裝置進度條會往上抬升安全區高度，非公開 API 簽章變更，純既有像素表面行為調整。

## 2.2.0 - 2026-09-08

> **三套件皆有實際內容變動**（lockstep）。自 `2.1.0` 以來累積 26 個內容 commit
> （另 2 個純測試補強不列入），主軸是使用者實機測試（Samsung SM-G887F）回報的一系列
> Android/Flutter 播放器互動問題修復，加上讚特效素材落地收尾與商品列表狀態旗標訂正批次。
> **含 3 項 ⚠️ BREAKING**（詳見下方專節）。

### Added

- **讚特效重寫收尾（design R37）**：讚按鈕點擊觸發的飄心特效改為 4 種隨機圖案（愛心/星星/
  箭頭/十字）× 3 種上升軌跡 × 3 種擺動路徑，並新增讚鈕亮色態（`rb-flutter-live-like-burst-
  restyle`）；素材落地問題解除後，4 種圖案全數改用設計稿提供的真實 PNG 素材繪製，取代前一輪
  的 Material icon / 自繪徽章近似畫法（`rb-flutter-live-like-burst-png-glyphs`，含 BREAKING，
  見下方專節）。
- **售完 / 介紹中 / 回放狀態訂正批次**：LIVE 直播疊層置頂商品卡現在會正確顯示「已售完」標籤
  （`rb-flutter-live-pinned-card-soldout-label`）；直播回放中從未被主播介紹過的商品縮圖不再
  顯示看講解／介紹中效果，點擊完全 no-op（`rb-flutter-replay-never-introduced-no-ui` /
  `-tap-noop`）；商品列表縮圖的覆蓋層模式改讀正確的 `isFinishedLiveReplay` 旗標
  （`rb-flutter-product-row-replay-flag-fix`）；VOD 商品列表縮圖撤回先前誤加的「done」狀態
  （`rb-flutter-product-row-vod-done-state-removed`）。
- **商品明細「更多商品」推薦區塊補齊**：`channel.other_goods` 首次真正接上明細 sheet 的推薦格
  （`rb-flutter-other-goods-channel-bridge-core` + `-recommendations-wiring`）。
- **釘選商品卡點擊行為變更**：點擊直播疊層的釘選商品卡改為開啟商品明細 sheet 並攜帶被點擊的
  商品，取代先前固定開啟第一個商品的行為（`rb-flutter-pinned-card-tap-opens-detail`，含
  BREAKING，見下方專節）。

### Fixed

- **播放器手勢與導流修復（使用者實機測試批次）**：修復點擊商品卡完全崩潰跳出 app 的問題
  （`flutter-url-open-crash-guard-template`，導流連結開啟）、分享／聯絡商家按鈕崩潰
  （`flutter-share-crash-guard-reference-ui`）、商品明細／加購／補貨 sheet 完全點不開
  （`flutter-product-tap-diversion-wiring-reference-ui`，補齊 `channel.diversion` 橋接
  `channel-diversion-bridge-core-flutter`）、上下滑手勢切換相鄰影片失效
  （`flutter-swipe-nav-wiring-template`）、開場影片播放時「略過介紹」skip 鈕不出現
  （`flutter-intro-overlay-wiring-reference-ui`）。
- **進度條顯示修復**：修正細線／展開進度條在特定情境下從中間往兩邊跑出、填色錯位的問題
  （`flutter-progress-bar-track-fill-width-guard-reference-ui`）。
- **商品列表縮圖點擊修復**：點擊縮圖前往介紹片段（seek）時同步關閉抽屜，補齊四端唯一缺此行為
  的 Flutter（`rb-flutter-product-bag-seek-dismiss`）；分享鈕改接上真實系統分享，不再只送無人
  接收的頻道事件（`rb-flutter-product-list-share-tap-noop`）。
- **「更多」選單 sheet 對齊修復**：動作列補上遺漏的頂部間距（`rb-flutter-live-more-sheet-
  vertical-padding`，`top` 值原寫成 0）；改用共用 `LBSheetScaffold`，補齊把手與拖曳收合行為
  （`rb-flutter-live-more-sheet-drag-resize-parity`）。
- **Sheet 拖曳 resize 修復**：resize 下限改為恆定的結構性下限，dismiss 下限則獨立每次手勢
  重新錨定，修正先往上拉再往下拖時出現的異常留白（`rb-flutter-sheetkit-resize-floor-not-
  reanchored`）。
- **Icon 對齊修復**：修正商品明細放大鏡圖示的握把方向與圓周錨定問題
  （`rb-flutter-product-detail-zoom-badge-glyph-alignment`）；飄動愛心改用向量 `Icons.favorite`，
  取代字面 Unicode `♥` 字元（`rb-flutter-heart-burst-icon-parity`）；明細鈕改用向量
  `DetailGlyph`、搜尋欄改用向量 `SearchGlyph`（皆取代字面/emoji 字元，2026-09-06 落地，
  本輪重生對應 golden baseline 收尾）。
- **商品清單置頂排除純 VOD**（`flutter-vod-product-list-introducing-order-exclude-vod-template`）。

### ⚠️ BREAKING

- **`LivebuyPlayerConfig.onTapPinnedProduct` 型別變更**（reference-ui，
  `rb-flutter-pinned-card-tap-opens-detail`，**唯一一項源碼相容性破壞**）—— `VoidCallback?` →
  `ValueChanged<LBProduct>?`。既有覆寫此參數的 host（`onTapPinnedProduct: () { ... }`）升級後將
  編譯失敗，修法是把簽章改為 `(product) { ... }`（一行改動）。iOS/Android/RN 套件不受影響。
- **售完商品縮圖覆蓋層行為變更**（reference-ui，非 API 簽章變更，
  `rb-flutter-product-row-soldout-introducing-visible`）—— 售完商品若同時處於介紹中狀態，縮圖
  現在會顯示介紹中效果（VOD 遮罩／LIVE-REPLAY 橫幅），先前這種組合下縮圖只顯示乾淨的售完態。
- **讚特效飄心不再吃 `theme.accent` 染色**（reference-ui，僅本套件內部實作細節，非公開 API，
  `rb-flutter-live-like-burst-png-glyphs`）—— 4 種圖案（含先前吃 accent 染色的 heart）統一改為
  顯示各自 PNG 素材本身烘焙好的固定色，parity RN 同批決策。

## 2.1.0 - 2026-09-07

> **三套件皆有實際內容變動**（lockstep）。自 `2.0.2` 以來累積 47 個 commit，主軸是「四端
> 100% 像素 parity」補課政策的 Flutter 端批次，與 v4.14.0 iOS/Android 同源但版號軌獨立，
> 存底稍晚才折版。**含 3 項本端自身 ⚠️ BREAKING**（詳見下方專節）。

### Added

- **core bridge 補齊欄位**（皆 additive、既有呼叫端不受影響）：`LBVideoItem.goods:
  LBFeaturedGood?`（影片連結精選商品預覽，補齊與 iOS/Android core 的 parity，
  video-linked-goods-core-flutter）、`onMomentStateChange` moment state 6 個欄位、
  `channelChange` 的 `guestComment` / `channel.type` / `channel.goods` / `shop.intro` /
  header chrome 4 個欄位（並復活先前被移除的原生 `channelChange` 發送）、
  `performShare`/`performServiceLink` 攔截 Bool 透傳、`onReplayChatRevealed` 回放聊天揭露
  seam。
- **template 層**：規格連動可購性計算 `optionAvailability`、`loadingCover` 欄位暴露、用既有
  `POLL_RECEIVED` `guest_comment` 推導 `guestEditAvailable`、VOD/回放時介紹中商品置頂到最前。
- **reference-ui 首次接上真實資料**：點播間介紹面板 `handleInfo`（文字內容不再恆空）、商品
  清單 `handleProducts`（商品袋不再顯示空清單）、直播回放版型統一判斷
  `isFinishedLiveReplay`、播放器 header chrome + 側欄「聯繫商家」icon 隨頻道自動衍生。
- **design R30/R32/R33/R34/R35/R36 四輪改版落地**：直播入口卡 2 秒緩衝、VOD 側欄購物袋 icon
  比例校正、collapsible 縮小懸浮播放器修復、大批 icon 改自繪向量（bag/cart、登入鎖頭/中獎
  禮物、送出/略過介紹/縮小 PiP、重試/換一批/斷網/版本過舊、側欄/聊天室、聊天回到最新箭頭、
  商品明細按鈕）、開場影片播放期間抑制商品卡顯示、抽獎活動彈窗 CTA 移除已參加鎖定改可重複
  點擊、商品列縮圖左上角編號徽章、VOD 商品列縮圖三態覆蓋層、商品明細主圖改絕不放大/不裁切、
  widget 輪播卡片封面改 cover、聯絡商家「確定」未攔截時預設開瀏覽器。

### Fixed

- Android bridge 仍引用已改名 `LivebuyWidget` 符號修正；iOS plugin 透過 CocoaPods host 時的
  SPM identity 衝突修復 + 補 iOS podspec；商品規格比對修正子字串誤配對 bug；carousel 卡片
  標題行高改逐卡片實測，修正真實資料下的 1px overflow；`LivebuyPlayer`/縮小浮動預覽補
  Material 祖先修復文字黃底線；播放器頂欄/底部安全區、開場片頭底部購物袋列被乾淨模式擋住等
  多處版位修正。

### ⚠️ BREAKING

- **`enableDirectCloseButton` 全域預設值 `false → true`**（core，
  `flutter-player-direct-close-button-default-true`）——與 iOS/Android/RN 同批對等變更，行為
  面 BREAKING、非源碼相容面：既有呼叫端不帶此參數仍可編譯，但未指定時的有效值改變（右上角
  關閉鈕從「收合」變成「直接關閉」）。
- **`LiveBottomBarView` 組裝條件新增 `&& !_isScrubbing` 閘門**（reference-ui，
  `rb-flutter-replay-live-chrome-parity`）——直播回放版型統一後才會出現的新情境（已結束直播
  回放同時具備 VOD 式進度條與 LIVE 底部 bar），對齊 iOS 既有 `!isScrubbing` 閘門避免拖曳進度
  條時兩者重疊；原提案標注「行為新增，非既有行為破壞」。
- **商品明細相簿 `onZoomImage` callback 簽章變動**（reference-ui，
  `rb-flutter-product-detail-image-gallery`）——現有生產呼叫端僅 `product_sheets_view.dart`
  兩處，爆炸半徑限定在本 change 自己會動的檔案內。

> ⚠️ **事後補記（2.0.2 CHANGELOG 遺漏）**：`2.0.2` 實際上也包含
> `rb-flutter-carousel-card-pin-viewers-duration-removal`（VOD/回放輪播卡時長徽章移除，
> commit `8fcf6c3b`，2026-09-04 14:41，早於 `2.0.2` 版號 bump commit `92d40ee7`）與
> `rb-flutter-activity-sheet-cta-repeatable`（抽獎活動彈窗 `ActivitySheetView` 內部 API 變動，
> commit `0fd582ec`，2026-09-03 13:49）兩項 reference-ui-internal ⚠️ BREAKING——這兩項當時已
> 隨 `2.0.2` 真實發布，但 `2.0.2` 的 CHANGELOG 段落聚焦在 xsmartlive 回報的 3 個 bug 修復，
> 未一併記載。本補記不改變 `2.0.2` 版號、不重新發版。

## 2.0.2 - 2026-09-04

> **三套件皆有實際內容變動**（與 `2.0.1` 只有 reference-ui 動不同）。源自外部 Flutter host
> （xsmartlive）對 mirror repo `v2.0.1` 的整合缺陷回報，逐項查證後修復。
>
> ⚠️ 事後補記（見上方 `2.1.0` 段首）：本版實際上也包含 2 項 reference-ui-internal BREAKING
> （VOD/回放輪播卡時長徽章移除、`ActivitySheetView` 內部 API 變動），當時未記載。

### Fixed

- **`livebuy_flutter`（Android bridge）** — Android 原生端於 2026-06-11 把 `LivebuyWidget` 改名
  `LivebuyWidgetCore`，Flutter 這支 Kotlin bridge 檔（`LivebuyWidgetViewFactory.kt`）三個月來
  沒跟上、仍依賴已 deprecated 的相容 typealias；native SDK pin 同時落後兩版（`4.11.0` →
  `4.13.1`）。已改回正式符號並升版。
- **`livebuy_flutter_reference_ui`** — `CarouselView` 卡片標題行高改用 `TextPainter` 對實際套用
  的 `TextStyle` 做單行量測，取代先前手調的 `12 * fontScale * 1.34` 係數估算；該係數只針對
  Latin/Roboto 字型調校，CJK（中文/日文/韓文）locale 下系統選用的 CJK fallback 字型行高較高，
  會觸發 debug `RenderFlex` overflow。
- **`livebuy_flutter_reference_ui`** — drop-in 容器 `LivebuyPlayer` 掛載時呼叫 `setListener`
  會取代 `LivebuyUI.install()` 註冊的 template 事件訂閱（`setListener` 為單一全域槽），導致
  template 收不到事件、開場動畫 `startScreen.phase` 卡在 `loading` 不退場。容器 wrapper listener
  現在會同時轉發事件給 template（host 回覆優先，template 回覆 fallback）。`LivebuyWidget` 不受
  影響（從未呼叫 `setListener`）。

### Added

- **`livebuy_flutter`（iOS）** — 新增 `ios/livebuy_flutter.podspec`，讓 CocoaPods host（非僅
  Swift Package Manager）也能正常安裝；先前只有 `Package.swift`，CocoaPods-only host 會在
  `flutter pub get` 階段直接被 Flutter tooling 中止。與既有 SwiftPM 共用同一份原始碼樹，零分岔。
- **`livebuy_flutter_ui`** — 新增 `LivebuyUI.forwardToTemplate(LBSdkEvent) → Future<LBEventReply>`
  與 `TemplateAttachment.handleEvent(LBSdkEvent) → Future<LBEventReply>` 公開轉發介面，供
  drop-in 容器在自己的事件監聽器取代 template 訂閱後，仍能把事件轉發進 template（上述
  `livebuy_flutter_reference_ui` 修復即基於此介面）。未安裝 template 時安全 no-op（回傳
  `LBEventReply.passthrough`）。

## 2.0.1 - 2026-09-03

> **Patch，僅 `livebuy_flutter_reference_ui` 有實際內容變動；其餘兩套件（`livebuy_flutter` /
> `livebuy_flutter_ui`）純版號 lockstep bump，本輪零改動。** 含 1 項新增 optional 建構參數
> （additive、非 BREAKING）。兩項獨立修正：① 補齊 `2.0.0`（R29 播放器手勢三度改版）當時刻意
> 記錄的 Non-Goals 延後項——乾淨模式退出鈕像素對齊設計稿；② `CollapsibleLivebuyPlayer`
> in-place 換片同步必填 `onVideoChanged` 回呼＋新增 `openSignal` 機制，parity Android/iOS/RN。
>
> ⚠️ **既有紀錄補正**（本次發版盤點時發現，非本輪造成）：`2.0.0` 對外發布時，這份
> `CHANGELOG.md` 因故仍停留在「Initial mirror repository structure」的佔位內容，未跟著同步
> 更新——下方 `## 2.0.0` 段落是事後補記的正確說明，於 `2.0.1` 發版時一併校正到位（完整對照見
> monorepo 內 [`flutter/CHANGELOG.md`](https://github.com/ariesweng/livebuy-sdk)）。

### Added

- **`CollapsibleLivebuyPlayer` 新增選填 `openSignal` 建構參數**（`int`，additive，預設 `0`）——
  縮小播放器後，在浮動小卡狀態下換片再點回同一支影片時，可遞增此值觸發正確重新展開，對齊
  Android/iOS 既有機制。

### Fixed

- **`livebuy_flutter_reference_ui`** — 乾淨模式退出鈕 icon 改為自繪 `DetailGlyph`（`CustomPainter`
  手繪，對齊設計稿 `Icons.detail`：帶邊框圓角矩形＋3 排 dot+line 清單造型），取代先前的 Material
  `Icons.fullscreen_exit`。VOD/已結束直播回放 `bottom` 由 `44` 修正為 `52`，對齊設計稿座標；LIVE
  `bottom: 16` 不變。
- **`CollapsibleLivebuyPlayer` in-place 換片原本只更新內部 `shownVideo`，不會通知必填的
  `onVideoChanged`**，host 若沒接選填的 `config.onVideoSwitchedItem` 會導致 session 狀態卡住
  （真實案例：WooCommerce Android app 輪播點回換片前影片沒反應）——換片時額外呼叫
  `onVideoChanged`（same-id guard 防重複），並新增 `isVideoChangeSwitchEcho` 純函式防止這個
  轉發誤觸浮動小卡狀態下的自動還原。

## 2.0.0 - 2026-09-03

> **首次真實對外發版**（`livebuy-flutter-sdk` mirror repo，git dependency 消費）。自上一個從未
> 真正 tag 對外發布的 `1.3.0`（api-version，2026-05-26 準備但未執行 `pub publish`）以來累積的
> 所有 breaking 與散佈姿態改變一次發。完整對外說明見 [release notes](../docs/release-notes/v2.0.0.md)，
> 升級照 [migration 總入口](../docs/migration/v2.0.0.md)。
>
> ⚠️ **既有紀錄補正**：本 mirror repo 曾於 2026-09-01 以驗證發版管線為目的真實發布過一次
> `v1.3.0` tag（`ariesweng/livebuy-flutter-sdk`）——該次發布**內容上已經是本輪 v2.0.0 等級**
> （brand-casing、headless 化等皆已完成），只是 `pubspec.yaml` 版號欄位當時尚未 bump，故被
> 誤標成 `1.3.0`。**該 tag 應視為管線驗證產物、非正式對外版本，consumer 不應鎖定它**——`v2.0.0`
> 是這個 mirror repo 第一個版號正確反映內容的真實發版。

### v2.0.0 — major / breaking（總覽）

**⚠ BREAKING**
- **品牌大小寫識別字全改（`brand-casing`）** — 所有公開 Dart class 由 `LiveBuy*` → `Livebuy*`（`LivebuySDK` / `LivebuyPlayerCore` / `LivebuyWidgetCore` / `LivebuyFloatingWidget` / plugin class `LivebuyPlugin` 等），與品牌顯示形一致。**無別名（乾淨改名）**——自最後發布 `1.3.0`（當時為 `LiveBuy*`）升級者須一律改匯入的 class 名。**不變**：pub 套件名 `livebuy_flutter`、`tv.livebuy/*` method/event channel、viewType wire 註冊字串（host 不直接引用、Dart+原生兩端一致改）→ host 的 `pubspec.yaml` 依賴行不受影響。
- **Headless 化（`decouple-ui-from-logic`）** — 原生 Player / Widget 與 9 sub-component 移除所有像素渲染；widget 簽章保留故 host 能編譯但 platform view 空，UI callback 不攔為 no-op。改用 `livebuy_flutter_reference_ui` drop-in 或自組 UI（**必聽 `dismissRequest`**）。
- **Token 模型（`session-token-migration`）** — per-video token 移除；`POST /sdk/video` 不回 token；改用 login session token（native 端處理）。
- **裸 widget / player 改名 → `…Core`** — 黃金名 `LivebuyPlayer` / `LivebuyWidget` 讓給 reference-ui drop-in 容器，裸 headless 版改名 `LivebuyPlayerCore` / `LivebuyWidgetCore`；**Flutter 留 `@Deprecated` alias**（既有 host code 可編譯運行、發 deprecation 通知，v2.x 移除）。詳見下方兩個 `rename-bare-*` 區；method / event channel wire 不變。
- **音訊預設有聲** — 主播放 + 開場 intro 預設不靜音（native 行為；`setMuted` 經 method channel 切換、靜音偏好換片沿用）。
- （下方 `subscribe-like-wire-fix-core` 與兩個 `rename-bare-*` 區的 BREAKING 一併入 v2.0.0。）

**Added**
- **AWS IVS Player 直播低延遲引擎** — 底層原生引擎（iOS / Android）改用 AWS IVS Player，Flutter 原生橋接 view **自動繼承**（無 Dart 端改動）：live `.m3u8` glass-to-glass ~15s（iOS）/ ~9.6s（Android）→ ~2–5s。**散佈改變：iOS 多一個 IVS XCFramework、Android APK 多 IVS native libs（`libplayercore.so` → 體積變大），請 pin v1.52.0。**
- **reference-ui（新 `livebuy_flutter_reference_ui` 套件）** — drop-in 容器 `LivebuyPlayer` / `LivebuyWidget`（Flutter widgets）+ 可客製像素層（對齊 `design/templates/minimal/*`）。
- **api-version-resilience**（原 `1.3.0`，100% 向後相容）、**sdk-widget API 串接**、widget / channel / video 解碼韌性硬化（native 端）。
- **`environment` 選擇器（`LBConfigOptions(environment: …)`，`LBEnvironment.production` / `.develop`）** — SDK 全域環境選擇器，wire string 轉發原生；`develop` 同時切換**資料 API base URL**（→ `https://develop-admin.livebuy.tv/v1`）與 `/stat` 端點，`production`（預設）維持正式站。**只換 URL、不換憑證**（Dart 層不自行解析任何 URL，全由原生 SDK 決定）。對齊 iOS / Android v4.1.0 的 `sdk-data-api-environment-selection`。
- **`ACTIVE_EVENT_STARTED` 通知事件（進行中直播活動 / 直播抽獎）＋ `LBActiveEvent` + `fromMap`** — 原生端從 `POST /sdk/video/goods` 回應 `event[]` 取得尚未通知過的進行中活動時派發（**fire-once per event id**，換片清空），經 event channel 轉發。params（扁平）`{ id, title, keyword?, duration, surplus, award }`——`keyword` 空則省略、`surplus` 為派發當下秒數快照（host 本地倒數）、`award` 複用 winner `[{type, name, code}]` 結構；**不含 `stayTime`**。新增 `LBActiveEvent`（`{ id, title, keyword, award, duration, surplus, stayTime }`）＋ `LBActiveEvent.fromMap` 解析。供 host 自繪活動倒數 / 獎品預告 / 加入活動入口。
- **`activeEvents(): Future<List<LBActiveEvent>>` accessor** — 回傳當前 goods 緩存的進行中活動快照，補「中途進場 host miss 掉 fire-once `ACTIVE_EVENT_STARTED` 事件」的 late-subscriber 盲點。
- **`LivebuySDK.fetchWidget()` 的 map 多帶 `product_card`（`widget-product-card-bridge-flutter`，純加法）** — `POST /sdk/widget` 回應 root 層的「輪播卡商品卡顯示模式」（`below` / `inside` / `hidden`）現在會過橋到 Dart，鍵名為 snake_case 的 `product_card`（同 `widget_color` / `widget_bgcolor` 的既有姿態，**不新增任何 Dart 型別**）。**後端未送此欄時（linetv 分支）該鍵整個缺席、`map['product_card']` 為 `null`——SDK 刻意不補後端預設 `"inside"`**，因為「後端沒送」與「後端明確送 `inside`」是兩件不同的事實；套用預設值屬 UI 層責任。raw passthrough：SDK 不解讀這三個值的語意、不做排版決策，非白名單值原樣傳遞。既有 `LBWidgetColors` 與 `LivebuyWidgetController.onWidgetResponse` **完全未變**。
- **`LBProduct` 新增 `videoId` 欄位（`String?`）** — 承載 `otherGoods[]` 每筆商品所屬的影片 id（`goods[]` 內項目為 `null`），原生序列化處新增 `video_id` key 透傳、`fromMap` tolerant 解析（缺鍵/null → `null`）。補齊 `component-contracts` 規格先前已要求、四端從未實作的缺口。
- **`LBProduct` 新增 `description` 欄位（`String?`）** — 承載商品真實介紹文字，原生序列化處新增 `description` key 透傳、`fromMap` tolerant 解析（缺鍵/null → `null`）。
- **商品明細/加購 sheet Sale 促銷徽章（`livebuy_flutter_reference_ui`）** — 商品有原價且未售完時，`ProductDetailSheet` widget 顯示一個「Sale」徽章 chip；純視覺渲染，不涉及本套件任何型別改動。
- **商品明細「商品介紹」文字區 ＋「更多商品」推薦格（`livebuy_flutter_reference_ui`）** — `ProductDetailSheet` 底部新增商品介紹文字區（改讀真實 `description`，空字串時整塊含標題都不顯示，不使用佔位文案）與最多 **12 筆**（自 4 筆提高）更多商品推薦卡（2×2 grid，新增原價劃線顯示，卡片移除邊框），資料源 `LBChannel.otherGoods`。點播放圖示換片（沿用既有容器層機制，換片後**一併關閉**整個商品 sheet stack 與外層商品袋/清單抽屜）；點卡片本體 / 加購鈕切換到該商品自己的明細/加購（同一個 sheet 換內容，**不再** push breadcrumb——header 關閉鈕永遠是「✕ 全部關閉」，不再有「返回上一層」狀態），加購帶該商品自己的 `videoId`。
- **商品袋 row 播放提示改為「看講解」白底膠囊（`livebuy_flutter_reference_ui`）** — 對齊設計稿 R21，tap handler 邏輯不變，純視覺重繪。
- **商品明細數量列與收藏鈕間補分隔線（`livebuy_flutter_reference_ui`）** — 純視覺排版補強。
- **商品明細 sheet 底部灰色間隔修正（`livebuy_flutter_reference_ui`）** — 捲到底時原本會露出外層灰色背景的間隔，改移入白卡內側，捲到底不再露灰。
- **底部 sheet 拖曳調高與拖曳收合整併為單一連續手勢（`livebuy_flutter_reference_ui`）** — 擴大到全部 5 個 bottom sheet（新增 `ProductListSheet` / `VideoInfoPanelView` 的拖曳調高，且是這兩者首次擁有拖曳收合能力）；`.detail` 的靜態高度上限由固定 90% 回退為內容自適應 50%（90% 改為僅拖曳上限）。
- **⚠️ 訂閱/收藏顯示開關 `showSubscribe` / `showFavorite`（`livebuy_flutter_reference_ui`，BREAKING）** — 新增兩個 optional 參數，控制訂閱徽章/pill（同一旗標）與收藏鈕是否顯示，**預設 `false`（隱藏）**——既有 host 若未設定，升級後這些元素會從顯示變為隱藏；不影響任何 Dart 型別簽章，既有呼叫碼零改動即可編譯運行。
- **商品袋 icon 放大對齊 70% 比例（`livebuy_flutter_reference_ui`）** — 主要商品袋按鈕與直播/回放底部 bar 商品袋 icon，兩個獨立渲染點皆已放大。純視覺，不影響互動行為。
- **一般觀眾留言加全形冒號分隔（`livebuy_flutter_reference_ui`）** — 暱稱與訊息內容間新增冒號，對齊設計稿更新。
- **底部 sheet 拖曳調高上限收斂 90% → 80%（`livebuy_flutter_reference_ui`）** — 全部 5 個 sheet 共用同一個值，計算架構不變。
- **底部 sheet 調高後關不掉修復（`livebuy_flutter_reference_ui`）** — 手勢下限改為每次新手勢重新錨定目前渲染高度，不跨手勢凍結。
- **懸浮 widget 移除影片標題（`livebuy_flutter_reference_ui`）** — 對齊設計稿無標題元素的版面。
- **播放器頂欄標題跑馬燈捲動 ＋ `titleScroll` 能力閘（`livebuy_flutter_reference_ui`，新能力）** — 頂欄標題（`PlayerHeaderBarView`）先前恆為 `maxLines: 1` + `TextOverflow.ellipsis` 的靜態單行截斷，從未實作跑馬燈；改用 `LayoutBuilder` + `Stack` 量測，覆蓋判定 100% 由量測決定（`textWidth > containerWidth`，無任何呼叫端偏好旗標），覆蓋時疊加複製文字兩份 + 固定間距的無縫水平捲動（`AnimationController`，時長 `max(8, textWidth / 32)` 秒）。新增 **public** 欄位 `LivebuyPlayerConfig.titleScroll`（`Object?`，raw 值，預設 `null`，比照既有 `showStock` 的姿態），省略/畸形值一律正規化為 `true`（照常捲動，對齊後端 `extensions.video_title_scroll` 未設定時為 `1`），既有呼叫碼零改動即可編譯運行；`titleScroll` 為假時標題**不隱藏**，只是不捲動。轉發路徑涵蓋 LIVE/VOD 主分支與 upcoming 直播預告分支。Flutter 先前這條能力完全缺席（不同於 iOS/Android，那兩端已在 2026-08-06 落地），本項同時補齊渲染與能力閘，不分兩波上線。
- **字幕 CC 開箱即顯示 VTT 內容（`livebuy_flutter_reference_ui`，新能力）** — CC 開關先前存在但看不到實際字幕文字，本輪補上真正渲染顯示。同一批次補上字幕靜態欄位橋接（`rb-flutter-subtitle-channel-bridge-core`）與 template 層接線（`rb-flutter-subtitle-template-wiring`）。
- **LIVE 進行中雙擊送愛心，擴大到已結束直播回放（`livebuy_flutter_reference_ui`，新能力）** — LIVE 進行中首次落地，同批次擴大到回放（parity 既有 LIVE 行為）。
- **播放器手勢重寫：乾淨模式（`livebuy_flutter_reference_ui`）** — 單擊行為依直播/VOD 分流；長按改為切換「乾淨模式」（隱藏頂欄/底部 bar/聊天等疊層），取代舊版「按住暫停」手勢。
- **直播抽獎活動入口按鈕與彈窗（`livebuy_flutter_reference_ui`，新能力）** — 綁定新增的 `DefaultActiveEvent` template 層 view-model，首次補上 UI 呈現。
- **中獎領獎 modal 新增分頁 ＋ 活動/中獎入口堆疊順序反轉（`livebuy_flutter_reference_ui`）** — 多筆中獎紀錄可翻頁瀏覽；活動入口改佔主槽，中獎入口讓位。**⚠ BREAKING**：`WinClaimPhase.CONFIRM_CLOSE` 移除，連同 ✕ 關閉鈕與「關閉視窗」文字鈕，modal 現在只能透過 scrim 關閉——只有直接窮舉 `WinClaimPhase` 的 host 受影響。
- **VOD / 直播回放播放進度條（`livebuy_flutter_reference_ui`）** — core 補齊控制轉發 API，reference-ui 綁上播放進度條。
- **LIVE 底部 bar 貼底、拿掉裝飾性漸層、播放進度條細線真正貼齊底部（`livebuy_flutter_reference_ui`）** — 純視覺修復，對齊 iOS/Android 同輪修正。
- **現正直播「前往直播」提示鈕（`livebuy_flutter_reference_ui`，新能力）** — 觀看 VOD / 已結束直播回放時，若偵測到同一頻道現正直播中，顯示提示鈕引導前往直播。對齊 iOS/Android/RN 同輪落地。
- **VOD 正在介紹中商品訊號（core，parity iOS/Android/RN）** — 原生端新增 VOD 播放進度對應的「正在介紹中商品」訊號，四端收工。
- **`ActivitySheet` 多活動分頁點＋滑動切換（`livebuy_flutter_reference_ui`）** — `DefaultActiveEvent` template 層反轉舊版「只取第一筆活動」決策，曝露完整清單與分頁索引；`FeedWinModel`/`FeedWinView` 相應調整。
- **活動入口切換影片立即隱藏＋換片還原快取（`livebuy_flutter_reference_ui`）** — 換片時活動入口立即隱藏，換回原片時從快取還原顯示狀態。
- **暫停覆蓋層 ＋ 靜音 toast ＋ 雙擊送愛心延遲取消（`livebuy_flutter_reference_ui`，補建追平 iOS/Android 既有能力）** — `PausedOverlayView` / `GestureMuteToastView` 新增，v4.13.0 批次同輪一併退役（見下方 R29 BREAKING）。
- **播放器手勢三度改版 R29（`livebuy_flutter_reference_ui`，對齊 iOS/Android/RN v4.13.0 批次）新增**：`_cleanMode` 期間 `PlayerHeaderBarView` 新增靜音切換鈕；新增「退出乾淨模式」小圓鈕。
- **縮小按鈕 icon 放大 18 → 20px（`livebuy_flutter_reference_ui`）**，對齊設計稿。

**Changed**
- **⚠️ BREAKING（reference-ui 內部行為契約，R29，`livebuy_flutter_reference_ui`）— 播放器手勢觸發語意整個對調**：取代 R23 舊模型（長按=乾淨模式、單擊=靜音/播放暫停）：短擊切換 `_cleanMode`；雙擊（僅 VOD/回放）依左右半螢幕 seek ±10 秒，雙擊送愛心整段退役；長按（僅 VOD/回放）近似 2 倍速快轉。中央暫停覆蓋層移除，播放/暫停改由播放進度條展開態上的小按鈕操作；商品袋按鈕縮小。

**Fixed**
- **暫停覆蓋層擴大觸控命中框修現正直播提示鈕點擊無反應（`livebuy_flutter_reference_ui`）**＋對齊設計稿縮小尺寸。
- **iOS bridge `handle(_:result:)` 補 `@escaping` 修復編譯錯誤**——今天稍早已真實發版的 Flutter mirror repo（`livebuy-flutter-sdk` v1.3.0）需要在本輪落地後另行用修正後的來源重新發版覆蓋（真實對外發版動作，待另行確認執行）。
- **卡片標題文字縮放隔離，避免 host 端文字放大時觸發 debug overflow**。
- **loading 過場動畫資產補 `package:` scope**，修正被安裝進別的 app 時資產解析失敗。
- **`WinClaimSheet` 領獎 modal 頂部禮物徽章換成白底圓＋trophy glyph 對齊設計稿**。
- **活動入口 modal CTA 接上既有三層閘**，加入成功後自動關閉，被閘攔截時維持開啟。
- **`release-flutter.sh` mirror 內部 sibling 依賴修正為完整 git 依賴**，修復 consumer `pub get` 直接失敗（純 release 腳本修復，不影響已發佈套件行為）。
- **Android bridge core pin 例行追新 `4.10.0` → `4.11.0`**（`flutter/android/build.gradle`，已確認 v4.11.0 唯一 BREAKING 項不影響 bridge 原始碼，純例行維護）。

**Removed**
- SDK 內建 UI fallback / 預設 sheet（headless 後移除）；舊 UI snapshot 測試移至 reference-ui 套件的 golden 體系。

**Fixed**
- **`LBWinner.fromMap` 容忍扁平 `WIN_RECEIVED` params** — 原本 `fromMap` 只吃巢狀結構，餵扁平 `WIN_RECEIVED` params 會 crash 的 footgun 已消除（現同時容忍扁平 / 巢狀）。
- **不顯示庫存設定失效（`flutter/example` demo app only）** — `RootShell` 唯一的 `LivebuyPlayerConfig(...)` 建構點先前完全沒有傳 `showStock:` 參數、也未呼叫 `LivebuySDK.getSdkConfig()`，導致後台「不顯示庫存」設定在 example app 上被無視；已補上讀取 `getSdkConfig().extensions['show_stock']` 並轉送的接線。⚠️ 這不是套件本身的行為改變——`LivebuyPlayerConfig.showStock` / `normalizeShowStock()` 契約一直是對的；如果你自己的 host app 有同樣的接線缺口，會踩到一模一樣的靜默失效。
- **乾淨模式漏隱藏聊天 feed 修復、直播多商品同時介紹漏標 badge 修復（`livebuy_flutter_reference_ui`）**。
- **Flutter Android/iOS bridge core pin 過期版補到現行修復（`flutter-distribution-core-pin-refresh`）** — 修復 Flutter 自身 bridge 對 core 版號的過期 pin，與 iOS/Android 本輪發版內容無關，是 Flutter 自身散佈缺陷的獨立修復。partner 安裝文件同輪已改記自建 mirror 消費倉方案（`flutter-remote-distribution-mirror`，取代裝不到的 pub.dev 措辭；純文件，實際建倉留待後續）。

---

### Changed — BREAKING (`subscribe-like-wire-fix-core`, SemVer **major**)

- **`VIDEO_LIKE` event params:** `current_likes` removed; the event carries `{ video_id }` only.
- subscribe/like wire fixes ride the native commands: subscribe sends `shop_id` + reversed `type` (`isSubscribe ? 1 : 0`) + login session token, `401 → AUTH_REQUIRED`; like sends `video_id`, guest-allowed (token optional).

### Changed — BREAKING (`rename-bare-player-livebuyplayercore-flutter`, SemVer **major**)

- **Bare player widget renamed `LivebuyPlayer` → `LivebuyPlayerCore`.** The
  headless bridge widget (`UiKitView` / `AndroidView`, zero overlay pixels) is
  now `LivebuyPlayerCore`.
- **`LivebuyPlayer` is now a `@Deprecated` thin alias** (subclass of
  `LivebuyPlayerCore`, behavior byte-equivalent) — existing
  `LivebuyPlayer(videoId: …)` host code keeps compiling + running, emitting a
  deprecation notice. The alias is **removed at v2.0**.
- The `LivebuyPlayer` name is being **repurposed** for an upcoming turnkey
  drop-in container (philosophy B; the most intuitive name goes to the
  pre-assembled product, the bare bridge takes `…Core`). Migrate bare-player
  usage to `LivebuyPlayerCore`.
- **No bridge-wire / native change:** viewType `LivebuyPlayerView`, method
  channel `tv.livebuy/player_$id`, event channel `tv.livebuy/player_events`,
  `load` / `release` methods, and creationParams are all unchanged — the rename
  is Dart-surface only. `LivebuyPlayerController` is **not** renamed.

### Changed — BREAKING (`rename-bare-widget-to-core-flutter`, SemVer **major**)

- **Bare widget renamed `LivebuyWidget` → `LivebuyWidgetCore`.** The headless
  bridge widget (`UiKitView` / `AndroidView` over `LivebuyWidgetView`, zero
  container assembly) is now `LivebuyWidgetCore`.
- **`LivebuyWidget` is now a `@Deprecated` thin alias** (subclass of
  `LivebuyWidgetCore`, behavior byte-equivalent) — existing
  `LivebuyWidget(shopId: …)` host code keeps compiling + running, emitting a
  deprecation notice. The alias is **removed at v2.0**.
- The `LivebuyWidget` name is being **repurposed** for the upcoming turnkey
  drop-in widget container in `livebuy_flutter_reference_ui` (philosophy B,
  parallel to the player container). Migrate bare-widget usage to
  `LivebuyWidgetCore`.
- **No bridge-wire / native change:** viewType `LivebuyWidgetView`, method
  channel `tv.livebuy/widget_$id`, and creationParams are unchanged — the rename
  is Dart-surface only. `LivebuyWidgetController` and `LivebuyFloatingWidget` are
  **not** renamed.

## 1.3.0 - 2026-05-26

> **發版前剩餘步驟:** `flutter pub publish`(需 pub.dev 帳號)。本機已完成:`pubspec.yaml` `version` 已升至 `1.3.0`、`flutter analyze` 0 issues、`flutter test` 23/23 綠(Mac mini Apple Silicon, Flutter 3.44.0)。example app build 撞 Flutter 3.44 預設 toolchain(Gradle 9.1 / SPM-by-default)獨立議題,不影響 plugin source 發版。

### Added — API version resilience (`api-version-resilience`)

- `LBConfigOptions.apiVersion` — `int`, default `1`. Method-channel `configure`
  call now carries `apiVersion` to native;native SDK (iOS / Android)
  drives the `X-API-Version` request header. Invalid (0 / negative) values
  fall back to `1` natively with a debug log.
- `LBEvent.sdkDeprecationNotice` — new event name dispatched via the
  `tv.livebuy/sdk` method channel reverse path (`onSdkEvent`). Fires once per
  process when backend response header `X-API-Deprecation: true`. Payload:
  `{ sunset_date: String?, sdk_version: String, recommended_action: 'upgrade-sdk' }`.
- `LBErrorSdkVersionUnsupported` — new sealed-class subclass under `LBError`.
  Raised on every API response with inner `code: 426` (no dedup).
- `LBRoute` enum — Dart-only mirror of the native endpoint registry for
  type-check / logging parity. Exported from `package:livebuy_flutter/livebuy_flutter.dart`.

### Changed

- iOS Flutter handler (`LivebuyPlugin.swift`) + Android Flutter handler
  (`LivebuyPlugin.kt`) accept `apiVersion` argument on `configure`.
- Player error path on both native handlers (`LivebuyPlugin.swift` /
  `LivebuyPlayerViewFactory.kt`) maps `LBError.SdkVersionUnsupported` /
  `.sdkVersionUnsupported` to `{ type: 'sdk_version_unsupported' }` on the
  event channel.
- `lbErrorFromMap` 對應加 `'sdk_version_unsupported'` case。

### Migration

See [Migration Guide — API Version Resilience](../docs/migration/api-version-resilience.md).
TL;DR — existing Flutter integration code 不用改;建議:
- listener 依 `event.eventName == LBEvent.sdkDeprecationNotice` 加 case → 軟性提示。
- error path `if (err is LBErrorSdkVersionUnsupported)` → 強制升級提示。
- 未來 backend 推 v2 時,在 `LBConfigOptions(apiVersion: 2)` 切版。
