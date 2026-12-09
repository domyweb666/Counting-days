# 方向 6 iOS 原生｜2026-11-28

這份找 iOS 原生做法，拿來對照蒜日子的審查假設：Liquid Glass 浮動按鈕、大標題、系統選單、標準關閉與返回、表單分組與圖示、設定子頁往右推進。Mobbin 上查不到 iPhone 內建行事曆，Apple 自家的樣本改用提醒事項（Reminders）和 Freeform。Mobbin 截圖沒有標 iOS 版本，文中說「玻璃」都是看長相判斷，推測是 iOS 26 起的 Liquid Glass。這裡只寫文字描述與 Mobbin 原始連結，沒有下載或嵌入任何截圖。

## 查詢紀錄

2026-11-28 查，平台都選 iOS。中途被 Mobbin 限流四次，重試或換查詢後都有結果。

- search_screens：Apple Calendar event detail screen
- search_screens：screen with Liquid Glass floating bottom toolbar and circular glass buttons
- search_screens：long press context menu on a calendar event
- search_screens：calendar app new event form with grouped rows and icons
- search_flows：changing app appearance theme in settings
- search_screens：calendar app month view with floating glass toolbar at the bottom
- search_screens：Apple Reminders list screen with large title
- search_screens：Reminders app reminder details form with date, time and location rows
- search_flows：Todoist long press task to open context menu
- search_screens：pull-down menu to switch calendar view between day, week and month（限流一次，重試成功）
- search_screens：Apple Calendar month view
- search_screens：toolbar button menu to change view as list or grid with checkmark on current option
- search_flows：Reminders adding details to a reminder（限流一次，重試成功）
- search_flows：Apple Calendar viewing event details then editing（限流兩次，第三次成功，結果裡沒有 Apple 行事曆）

## 案例 1：Craft，用系統下拉選單切換「顯示方式」

- App 名稱：Craft（第三方筆記 app）。對照：timespent（第三方時間紀錄 app）
- 參考畫面或流程：Craft 搜尋結果畫面叫出的下拉選單。第一層有「Sort By（Relevance）」和「Display Style（List）」兩項，「Display Style」展開成子選單，列出 Grid、List，List 前面打勾。叫出選單的那顆按鈕被選單蓋住，截圖上看不出是哪一顆。
- 值得借鑒的細節：
  - 子選單的標題列寫兩行：大字是設定名稱「Display Style」，小字是目前的值「List」。
  - 展開後每個選項左邊有對應的小圖示（格子、條列），目前那一項前面打勾。
  - 排序和顯示方式收在同一個選單的兩層，外觀是系統的半透明圓角選單（推測是 UIMenu 的子選單）。
  - 對照的 timespent 在畫面左上用同一種結構切換卡片疏密：第一層是排序「Newest First」，子選單標題「Expanded List」，展開是 Expanded（打勾）、Classic、Compact 三種。
- 為什麼適合蒜日子：
  - 適合：對到假設 1。蒜日子的時間表、天、3 天、週、月藏在三條線側邊選單，跟搜尋、設定排在一起。照這個結構，上方列可以放一顆寫著目前檢視的按鈕（例如「月」），按下去是系統選單，目前的檢視打勾；設定裡的「月曆樣式（彈性週）」可以當第二層，跟 timespent 的疏密切換同一類（推測）。簡報查過 iOS 18 起內建行事曆月檢視有精簡、堆疊、細節、列表四種疏密，也是同一份資料換排法。
  - 不適合：選單還是要先按一下才看得到全部選項，只是入口從抽屜換成看得到的按鈕；五種檢視加上樣式擺進同一個選單會變長；搜尋和設定要另外找位置。兩張畫面上都沒有月曆，搬到月曆主畫面後找不找得到，要閘門 2 實測。
- Mobbin 連結：
  - Craft：https://mobbin.com/screens/b13d8bff-6611-4012-bc4e-17fa24ac9a7b?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp
  - timespent（對照）：https://mobbin.com/screens/d63e7531-d495-4876-aea3-00dee9a89978?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp
- 驗證：✅ 連結與描述對得上（2026-11-28 重查，兩個連結都在搜尋結果裡；原文寫 timespent「首頁」左上，截圖看不出是首頁，改成「畫面左上」，並補上第一層的「Newest First」）

## 案例 2：Google Calendar，點行程先看詳情，按鉛筆才進編輯

- App 名稱：Google Calendar
- 參考畫面或流程：點行程後的詳情畫面（行程「Weekly Retro」）。對照：另一筆行程的詳情畫面，右上角展開的選單（推測是按「⋯」叫出來的）。
- 值得借鑒的細節：
  - 左上一顆圓形「✕」關閉。右上把鉛筆（編輯）和「⋯」（更多）併在同一個膠囊裡，看和改分開，要改才按鉛筆。
  - 標題左邊一個方形色塊標出行事曆顏色，下面依序是日期時間「Saturday, Aug 29 · 3–4 AM」、重複規則「Repeats every week」。
  - 再往下每一列左邊有圖示（視訊、鈴鐺提醒、人像賓客），右邊放這一列自己的動作（分享、寄信）。
  - 對照的選單裡依序是 Duplicate、Copy to…、Help、Send feedback to Google，最後一項 Delete 用紅字加垃圾桶圖示。
- 為什麼適合蒜日子：
  - 適合：對到假設 2，也碰到假設 3。蒜日子現在點行程直接開編輯表單（審查紀錄 2026-11-16 第 4 條，多米還沒決定）。照 Google 的結構，點行程先出詳情卡，鉛筆進現有的編輯表單，「⋯」放置頂為主事件、設定短名、加入倒數日、分享，長按選單的動作在畫面上就多一個看得到的入口（推測那行「長按行程可以…」說明文字可以拿掉，要閘門 2 驗）。簡報查過 iOS 27 內建行事曆點行程也改成帶圖示的詳情卡，方向一致。
  - 不適合：Google 的詳情是整頁，下半部有 Yes／No／Maybe 回覆、提議新時間、加註記，蒜日子沒有這些，內容少很多，整頁會空，半高的底部卡可能就夠（推測）。想改行程的人要多按一次鉛筆，這是第 4 條要多米選的取捨。
- Mobbin 連結：
  - 詳情：https://mobbin.com/screens/797da479-2a7b-48a6-acb1-9d5d45b1efab?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp
  - 右上選單（對照）：https://mobbin.com/screens/3a335ff3-df9d-4bd7-8e98-fac650fa8ef9?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp
- 驗證：✅ 連結與描述對得上（2026-11-28 重查「Google Calendar event detail screen」，兩個連結都在結果裡；對照那張的行程是「Design alignment」）

## 案例 3：Todoist，長按選單當捷徑，同樣的動作詳情卡上也有

- App 名稱：Todoist
- 參考畫面或流程：Duplicating a task 流程：在收件匣長按一個任務（推測是長按：流程名稱沒寫手勢，截圖看得到任務卡浮起、選單貼在下面），跳出選單，選 Duplicate Task，頂端出現「Duplicated 1 task.」，下一張提示已經不見。對照：Task detail 流程，點任務後出現的任務詳情卡（上緣有拖拉把手的彈出卡）。
- 值得借鑒的細節：
  - 長按後被按的任務變成一張浮起的白色卡片，其餘畫面變暗變模糊，選單貼在卡片下方，看得出選單是對哪一項。
  - 選單用分隔線分三組：Select Task；Schedule、Move to…、Deadline、Priority；Duplicate Task、Copy Link to Task、Delete Task（紅字，放最後）。每一項左邊有圖示。
  - 做完複製，頂端出現白色膠囊小提示「Duplicated 1 task.」，跟右上按鈕差不多高，沒有擋住清單。
  - 詳情卡上日期、優先順序、標籤、提醒、地點各是一列帶圖示的資料，還有一顆看得到的「Move to…」按鈕。選單裡的 Schedule、Priority、Move to… 在詳情卡上都有對應的一列或按鈕。詳情卡右上是「⋯」和「✕」兩顆灰色圓鈕。
  - 兩段流程的分頁列長相不同（一段是浮動玻璃分頁列，一段是貼底的舊式分頁列），推測是不同版本的截圖。
- 為什麼適合蒜日子：
  - 適合：對到假設 3。蒜日子的長按已經是系統選單，這部分不用動；差在置頂、短名、倒數日只有長按一個入口，再用一行說明文字補。Todoist 的長按是捷徑，同樣的動作在詳情卡上看得到。蒜日子如果採用案例 2 的詳情卡，這三個動作可以同時放在長按選單和詳情卡（推測）。做完置頂或加入倒數日，可以參考頂端小提示讓人知道做好了；蒜日子現在做完有沒有回饋，這份沒查，要看程式或真機。
  - 不適合：Todoist 的選單有八項，蒜日子只有五項（置頂為當天主事件、設定短名、加入倒數日、分享、編輯），不必分三組。小提示要跟手感盤點裡沒有震動那條（假設 9）一起看，不要各做各的（推測）。
- Mobbin 連結：
  - 長按選單與完成提示：https://mobbin.com/flows/20255d04-e1c3-4726-9ddd-352a868db36e?tab=screens&utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp
  - 任務詳情卡（對照）：https://mobbin.com/flows/650cdf9a-0fca-44ed-9cb3-7e772c46f86c?tab=screens&utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp
- 驗證：✅ 連結與描述對得上（2026-11-28 重查，「Duplicating a task」「Task detail」兩段流程都在結果裡；「長按」是從截圖推的，已補標推測）

## 案例 4：Freeform（Apple），浮動按鈕只有圓與膠囊兩種長相

- App 名稱：Freeform（Apple 內建白板 app）。對照：提醒事項（Apple 內建 Reminders）的 Today 清單
- 參考畫面或流程：Freeform 打開一張白板的編輯畫面。對照提醒事項的 Today 清單畫面。
- 值得借鑒的細節：
  - Freeform 畫面上的按鈕只有圓形和膠囊兩種，都是白色（推測是 Liquid Glass 玻璃材質）。
  - 左上單獨一顆返回圓鈕。右上把復原、分享、更多三個圖示收進同一個膠囊。
  - 下方把四個工具圖示（看起來是畫筆、文字框、形狀、附件）收在一個膠囊裡，最右邊單獨一顆圓鈕（方框加筆的圖示），跟工具膠囊在同一條水平線上。
  - 對照的提醒事項：左上返回、右上「⋯」都是沒有顏色的玻璃圓鈕，右下的「＋」是藍色實心圓，按鈕裡只有這一顆有底色。標題「Today」是藍色大標題，下面依 Morning、Afternoon、Tonight、You're Nearby 分段。
- 為什麼適合蒜日子：
  - 適合：對到假設 10（按鈕長相漂移），也碰到假設 4（「＋」蓋住內容）。蒜日子現在有白圓鈕、白膠囊、綠底圓鈕、米色膠囊、淡綠膠囊、米色圓形關閉鈕六種長相；這兩張 Apple 畫面的一般按鈕都用同一種中性材質，只分圓和膠囊，只有一個動作上色，跟簡報查過的 HIG（主要動作只放一個、放尾端、用醒目樣式）一致。如果「新增」是主畫面上要醒目的那個動作，深綠「＋」可以留著當那一顆，其他五種收成一種（推測；核心動作卡的動詞是「看」，哪個動作要上色由多米決定）。按鈕的顏色如果跟主題綁在一起，改長相時不能動主題的顏色來源（lessons.md 2026-11-15）。
  - 不適合：提醒事項的「＋」一樣浮在右下角，Apple 自己沒有拿掉浮動鈕。它的清單文字靠左，右下角大多是空白；蒜日子的月曆格子排滿整個寬度，週六那一欄正好在「＋」底下，同一個位置在蒜日子會蓋到日期和色塊。Freeform 是自由畫布，月曆是格子，就算把「＋」併進下方一排按鈕，最後一列一樣會被蓋，要留底部空間；簡報查過 iOS 27 浮動列下方會自動加漸層帶讓字讀得清，但格子還是在按鈕底下（推測，要真機看）。
- Mobbin 連結：
  - Freeform：https://mobbin.com/screens/ec846be8-e0e4-4fc0-bd0e-c2b23456f923?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp
  - 提醒事項 Today（對照）：https://mobbin.com/screens/0c4eacca-8ccc-4350-be95-3b758d61f977?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp
- 驗證：⚠️ 提醒事項 Today 的連結重查有找到，描述對得上；Freeform 那張（ec846be8…）換了四種查法都沒出現在結果裡（Deep 搜尋當天額度用完，只能用 standard 模式），Freeform 的三條細節（圓與膠囊兩種按鈕、右上三圖示併一個膠囊、下方四工具膠囊加一顆圓鈕）沒辦法對照，連結保留原文

## 案例 5：提醒事項（Apple），表單分組帶圖示，子頁在同一張表單裡推進

- App 名稱：提醒事項（Apple 內建 Reminders）。對照：Fixtured（第三方 app，這張是加入一場比賽的行程）
- 參考畫面或流程：Reminder details 流程：新增提醒的彈出表單，點最下面的「Details」，在同一張表單裡推進「Details」子頁，再打開 Location 和 When Messaging，多出對應選項。對照 Fixtured 叫出的 New Event 新增行程表單。
- 值得借鑒的細節：
  - 表單頂列：左上「✕」玻璃圓鈕，中間標題「New Reminder」，右上藍色實心圓打勾。推進「Details」後，左上換成「‹」返回圓鈕，右上的藍色打勾留著。
  - Details 子頁每一列左邊都有同一種灰色線條圖示（鬧鐘、鈴鐺、井字、旗子、驚嘆號、定位箭頭、對話框、照片），New Reminder 那張的時區、重複也有（地球、重複箭頭）；截圖上看 End Date 那列沒有圖示，它接在 End Repeat 下面。標籤黑字，目前的值灰字靠右；值後面接「⌃⌄」的是就地選單，接「›」的會推進下一頁，開關打開是綠色。
  - 子頁用灰色小標分組（Date & Time、Organization、Places & People），組下面有灰色小字說明開關的作用，例如專注模式開著或手機靜音時鬧鐘照樣會響。
  - 時間用滾輪，時、分旁邊有 AM／PM 一欄。「More Options」裡的 List 那列用橘色實心圓圖示，跟其他灰色圖示不同（推測是那個清單自己的顏色）。
  - 對照的 Fixtured 新增行程：左上「✕」、右上藍色打勾圓，整張沒有圖示；開始、結束各有一個日期膠囊（18 Mar 2026）和時間膠囊（3:05 AM）；Calendar 那列標籤黑字，右邊是紫色圓點加「Work」。欄位跟 iPhone 內建行事曆的新增行程一樣（有 Travel Time、Invitees），推測是系統的新增行程表單。
- 為什麼適合蒜日子：
  - 適合：對到假設 7，也碰到假設 8。蒜日子新增表單第一組沒圖示、第二組有圖示，「行事曆」標籤是灰字像停用，時間顯示「7:00」沒寫上午下午（簡報說要查程式確認）。這兩張畫面各自從頭到尾一致：提醒事項的 Details 每列都有圖示，系統新增行程每列都沒有；兩張的標籤都是黑字、值是灰字；時間都帶 AM／PM（中文介面怎麼顯示要真機看）。簡報查過 iOS 27 內建行事曆的新增與編輯表單改成分組加圖示，提醒事項這組是 Mobbin 上找得到最接近的 Apple 樣本。「Details」在彈出表單裡推進、左上換返回鈕，可以拿來對照假設 8 的設定子頁。
  - 不適合：提醒事項的欄位跟行程不同，沒有開始結束、沒有行事曆。蒜日子有類別色膠囊（工作、生活、娛樂、休息）、加入倒數日、存好後分享，這些系統表單沒有，圖示要另外配，類別色的來源不能動。Mobbin 上沒有 iOS 27 內建行事曆的新表單，實際長相要真機查。
- Mobbin 連結：
  - 提醒事項 Reminder details：https://mobbin.com/flows/b0411a07-899e-4de6-bf56-36ed3730be6c?tab=screens&utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp
  - Fixtured New Event（對照）：https://mobbin.com/screens/70b23371-d26d-4891-b5e3-3d5a87f69616?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp
- 驗證：⚠️ 提醒事項 Reminder details 流程重查有找到，四張畫面跟描述對得上（圖示、⌃⌄ 與 › 的分別、Focus 與靜音的說明小字、AM／PM 滾輪、橘色 List 圖示都看得到）。Fixtured 那張（70b23371…）重查兩次沒出現；結果裡有另一張 Fixtured New Event（https://mobbin.com/screens/9b261bca-05f4-4af6-a268-0893ad7f35e2?utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp），是同一張表單往下捲的部分，看得到左上「✕」、右上藍色打勾、Calendar 那列紫點加「Work」、Invitees，但看不到日期膠囊「18 Mar 2026」和時間膠囊「3:05 AM」，這兩項沒辦法確認。原連結保留

## 案例 6：Crouton，設定子頁往右推進，選了就套用

- App 名稱：Crouton（第三方食譜 app）
- 參考畫面或流程：Changing app color 流程：設定頁點「App Color」，進到顏色子頁，點另一個顏色，勾勾移過去。
- 值得借鑒的細節：
  - 設定頁頂端是大標題「Settings」，下面是白色圓角分組，每列左邊一個彩色圓角方形圖示、右邊「›」。
  - 進到子頁後，左上一顆「‹」返回圓鈕，下面是大標題「App Color」，頂端沒有其他按鈕（從返回鈕判斷是往右推進的子頁）。
  - 子頁只有一張清單，每列左邊一個顏色圓點、右邊是名稱，目前的那一列右邊打勾；點了別的顏色，勾勾移過去，頁面上沒有「儲存」或「完成」。截圖看起來勾勾和分頁列的選取色也換成新顏色（推測，截圖太小）。
  - 下方浮動分頁列在子頁一直都在，「Settings」那格亮著。
- 為什麼適合蒜日子：
  - 適合：對到假設 8。蒜日子的設定是一張彈出卡（右上「完成」），點主題、月曆樣式、類別與顏色、管理行事曆會再疊一張彈出卡，關掉會回到哪要用猜的（審查紀錄 2026-11-16 第 5 條、第三次第 2 條）。Crouton 的子頁用推進的，左上返回鈕寫明回上一層。蒜日子的設定頁已經有大標題、分組白卡、圖示、「›」和右邊的目前值（主題：鼠尾草、月曆樣式：彈性週），跟 Crouton 的設定頁很像，要改的主要是子頁怎麼進出（推測）。主題子頁可以參考「點了就套用、目前的打勾」。
  - 不適合：Crouton 的設定是分頁列的一格，蒜日子的設定是從側邊選單打開的彈出卡，要在彈出卡裡推進，案例 5 提醒事項的「Details」就是這種做法。七款主題每款是一整組配色，只放一個色點可能分不出差別，要不要放小預覽要另外試。六款付費主題的鎖定和購買入口一動就要再過閘門 4，這裡只參考導覽方式。
- Mobbin 連結：https://mobbin.com/flows/83fef503-7c1f-4879-b886-80c4c6ca45ab?tab=screens&utm_source=claude&utm_medium=ai-assistant&utm_source_platform=mcp
- 驗證：✅ 連結與描述對得上（2026-11-28 重查「changing app appearance theme in settings」，Crouton「Changing app color」三張畫面都在結果裡）

## 這個方向找不到的東西

- iPhone 內建「行事曆」：三種查法（Apple Calendar event detail screen、Apple Calendar month view、Apple Calendar viewing event details then editing）的結果都沒有這個 app。簡報提到的 iOS 27 內建行事曆帶圖示的詳情卡、分組加圖示的新增表單、iOS 18 起月檢視的四種疏密和捏合切換，這個方向都沒有 Mobbin 樣本，要在真機上看。
- Apple 自家 app 的設定子頁：主題設定的流程查到的都是第三方（Glow、PlayStation App、Crouton、Luma、Cosmos）。這次沒有另外查 iPhone 內建「設定」app。
- iOS 27 新增的 Liquid Glass 強度滑桿、浮動列下方的漸層帶：Mobbin 截圖不標系統版本，沒辦法從截圖確認哪些畫面已經是 iOS 27。
- 手感（假設 9）：Mobbin 是靜態截圖，看不到震動、轉場、手勢跟不跟手，這個方向沒有案例。
- 假設 5（兩個「還有」撞詞）、假設 6（跨日長條佔車道）是文字和月曆排版的問題，不屬於 iOS 原生元件，這個方向沒挑案例。
- 選單裡放「設定短名」「加入倒數日」這類月曆專屬動作的別家例子：查到的長按與「⋯」選單沒有對應的項目。
- search_sections：工具說明寫的是網站區塊（website sections），對 iOS app 畫面沒幫助，這次沒用。
