import Foundation

/// 事件歸哪個類別：使用者替這一筆自己選的最優先，其次是關鍵字規則，再來看行事曆的預設類別，都沒有就歸「行程」。
/// 一本行事曆裡會有很多種行程，所以行事曆的類別只是沒選過時的預設。
public enum Classifier {
    public static func categoryID(for event: CalEvent, settings: AppSettings) -> String {
        let known = Set(settings.categories.map(\.id))
        if let own = settings.eventCategory[event.seriesID], known.contains(own) {
            return own
        }
        for rule in settings.keywordRules {
            let key = rule.keyword.trimmingCharacters(in: .whitespaces)
            guard !key.isEmpty, known.contains(rule.categoryID) else { continue }
            if event.title.localizedCaseInsensitiveContains(key) { return rule.categoryID }
        }
        if let id = settings.calendarCategory[event.calendarID], known.contains(id) {
            return id
        }
        if known.contains(AppSettings.fallbackCategoryID) { return AppSettings.fallbackCategoryID }
        return settings.categories[0].id
    }
}

/// 全天行程沒有時區：6 月 1 日全天，在哪個時區看都是 6 月 1 日。
/// 系統給的起訖是手機時區的午夜，換一個時區排月曆時，要把鐘面上的時間原封不動搬過去，
/// 不然在東京看台北的全天行程，會從前一天晚上 11 點開始、跨到兩天。
public enum FloatingTime {
    public static func moved(_ date: Date, from: TimeZone, to: TimeZone) -> Date {
        let shift = from.secondsFromGMT(for: date) - to.secondsFromGMT(for: date)
        return date.addingTimeInterval(TimeInterval(shift))
    }
}

/// 行事曆的顯示順序：使用者排過的照他排的；沒排過的（例如剛加進手機的）接在後面，彼此維持原本的先後。
public enum CalendarOrder {
    /// 排第幾。不在使用者排的清單裡的，一律排最後。
    public static func rank(of calendarID: String, in order: [String]) -> Int {
        order.firstIndex(of: calendarID) ?? Int.max
    }

    public static func sorted(_ calendarIDs: [String], by order: [String]) -> [String] {
        calendarIDs.enumerated().sorted { a, b in
            let ra = rank(of: a.element, in: order)
            let rb = rank(of: b.element, in: order)
            if ra != rb { return ra < rb }
            return a.offset < b.offset
        }
        .map(\.element)
    }
}

/// 格子裡的字：6 個全形字以內完整顯示；超過就用短名，沒有短名取前 6 個字。
public enum CellText {
    /// 全形字算 2、半形字算 1，一格兩行共 12。
    public static let maxUnits = 12
    /// 只放一行的方塊（補到色帶那一列的）放得下多少：一行 6，字縮到 0.75 倍時放得下 8。
    public static let oneLineUnits = 8

    public static func units(_ text: String) -> Int {
        text.reduce(0) { $0 + ($1.isASCII ? 1 : 2) }
    }

    public static func label(title: String, shortName: String?) -> String {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if units(clean) <= maxUnits { return clean }
        if let s = shortName?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty {
            return truncate(s)
        }
        return truncate(clean)
    }

    static func truncate(_ text: String) -> String {
        var used = 0
        var out = ""
        for ch in text {
            let u = ch.isASCII ? 1 : 2
            if used + u > maxUnits { break }
            used += u
            out.append(ch)
        }
        return out.trimmingCharacters(in: .whitespaces)
    }
}

/// 重疊的跨日事件，哪幾條寫字、哪幾條縮成細線。
/// 彈性週每條都寫字；主事件樣式只有第一條寫字，不然同一天還是會寫出好幾件。
public enum BandStyle {
    public static func isThin(lane: Int, mode: DisplayMode) -> Bool {
        mode == .head && lane >= 1
    }
}

/// 每天只有一件主事件。依序比較，分出高下就停：
/// 1. 使用者置頂的
/// 2. 有地點、有受邀者，或屬於優先類別（預設是生活）的
/// 3. 一次性事件優先於重複事件
/// 4. 當天開始時間最早的
/// 5. 開始時間也一樣，照使用者排的行事曆順序
public enum HeadPicker {
    public static func pick(_ events: [ClassifiedEvent], settings: AppSettings) -> ClassifiedEvent? {
        guard !events.isEmpty else { return nil }
        let priority = Set(settings.categories.filter(\.isPriority).map(\.id))

        func rank(_ e: ClassifiedEvent) -> [Int] {
            let weighty = e.event.hasLocation || e.event.hasAttendees || priority.contains(e.categoryID)
            return [
                e.isPinned ? 0 : 1,
                weighty ? 0 : 1,
                e.event.isRecurring ? 1 : 0
            ]
        }

        return events.min { a, b in
            let ra = rank(a), rb = rank(b)
            if ra != rb { return ra.lexicographicallyPrecedes(rb) }
            if a.event.start != b.event.start { return a.event.start < b.event.start }
            let ca = CalendarOrder.rank(of: a.event.calendarID, in: settings.calendarOrder)
            let cb = CalendarOrder.rank(of: b.event.calendarID, in: settings.calendarOrder)
            if ca != cb { return ca < cb }
            return a.event.id < b.event.id
        }
    }
}

/// 左右滑放手的那一刻，算不算數（時間軸換頁、側邊欄收起共用）。
/// 距離與速度都以「要去的那個方向」為正。
public enum SwipeRules {
    /// 慢慢拉的話，拉過多遠算數（點）
    public static let commitDistance = 40.0
    /// 甩多快算數（點／秒）
    public static let flickVelocity = 300.0
    /// 放手後多久以內的點擊算是同一次滑動帶出來的，不算點（秒）
    public static let tapGap = 0.1
    /// 往不能去的方向拉，最多只讓它動這麼遠（點）
    public static let resistLimit = 24.0
    /// 往不能去的方向拉，一開始跟手的比例
    private static let resistRatio = 0.5

    /// 甩得夠快就照甩的方向：往前甩一律算數，往回甩是反悔、一律不算。沒有甩才看拉了多遠。
    public static func commits(distance: Double, velocity: Double) -> Bool {
        guard distance > 0 else { return false }
        if velocity >= flickVelocity { return true }
        if velocity <= -flickVelocity { return false }
        return distance >= commitDistance
    }

    /// 往不能去的方向拉：越拉越動不了，永遠不會超過 `resistLimit`
    public static func resisted(_ distance: Double) -> Double {
        guard distance > 0 else { return 0 }
        return resistLimit * (1 - 1 / (distance * resistRatio / resistLimit + 1))
    }
}

/// 什麼時候請 iOS 跳評分視窗，照《蔬菜家族 App 共用基本元素規格》的預設：
/// 裝滿 3 天、存好行程至少 5 次、這個版本還沒請過。「剛存好一筆行程」由呼叫的地方保證。
/// iOS 一年最多讓同一個 app 跳三次，請了也可能不跳，所以同一版只請一次，不浪費額度。
public enum ReviewTiming {
    public static let minDays = 3
    public static let minSaves = 5
    private static let secondsPerDay: TimeInterval = 86_400

    public static func shouldAsk(_ settings: AppSettings, version: String, now: Date) -> Bool {
        guard !version.isEmpty, settings.reviewAskedVersion != version else { return false }
        guard settings.savedEventCount >= minSaves else { return false }
        guard let first = settings.firstOpenedAt else { return false }
        return now.timeIntervalSince(first) >= Double(minDays) * secondsPerDay
    }
}

/// 月曆空狀態什麼時候出現：載入的範圍裡一筆行程都沒有才出現（2026-12-09 使用者定）。
/// 只要有一筆，就算在好幾個月後也不出現：條件鬆了，會在有事的人面前跳出來。
/// 節日不算行程，每日例行算；從蒜日子移除的行事曆排週的時候就不在裡面了。
/// 一週都還沒排（沒有權限、還沒讀到）不算空，那是另一種畫面。
public enum EmptyCalendar {
    public static func shows(in weeks: [WeekModel]) -> Bool {
        guard !weeks.isEmpty else { return false }
        return weeks.allSatisfy { week in
            week.segments.isEmpty && week.days.allSatisfy { $0.events.isEmpty && $0.routines.isEmpty }
        }
    }
}

/// 點行程先升起的詳情卡（第 77 片，2026-12-09 使用者定）：卡上哪幾列要出現、寫什麼。
public enum EventDetail {
    /// 能不能置頂、取短名：跨日的和每日例行的不行，跟當天面板長按選單同一條線（`DetailRow.canPin`）。
    /// 卡從哪裡點開都一樣，時間軸點開的也列；置頂、短名改的是月曆格子。
    public static func canPin(_ event: CalEvent, builder: LayoutBuilder) -> Bool {
        !builder.isMultiDay(event) && !event.isDailyRoutine
    }

    /// 標題旁的「N 天後／明天／今天」，開始了還沒結束的寫「進行中」。整筆都過去了不寫（nil）。
    public static func awayText(_ event: CalEvent, builder: LayoutBuilder) -> String? {
        guard builder.lastDay(of: event) >= builder.today else { return nil }
        return EventText.daysAway(builder.dayDistance(from: builder.today, to: event.start))
    }

    /// 倒數日那一列的樣子
    public enum CountdownRow: Equatable, Sendable {
        /// 已經在倒數日裡，開關打開
        case on
        /// 還沒加，開關關著
        case off
        /// 還沒加而且加不進去（沒買、放滿了），換成鎖頭，點了開完整版頁
        case locked
    }

    /// `canAdd` 由 `FullVersionAccess.canAddCountdown` 算好帶進來，這裡不自己判斷能不能用。
    public static func countdownRow(isCountdown: Bool, canAdd: Bool) -> CountdownRow {
        if isCountdown { return .on }
        return canAdd ? .off : .locked
    }

    /// 有填才出現的四列：地點、提醒、備註、網址。沒填或只有空白的是 nil，那一列不出現。
    public struct Info: Equatable, Sendable {
        public var location: String?
        public var reminder: String?
        public var notes: String?
        public var link: URL?

        /// 四樣都沒填，卡上那一塊整個不放
        public var isEmpty: Bool { location == nil && reminder == nil && notes == nil && link == nil }
    }

    /// `alarmOffsets`：每個提醒相對於開始的秒數，指定某個時刻的提醒是 nil。
    /// 網址是行事曆裡別人寫的，只認 http、https，其他的不給點。
    public static func info(location: String?, alarmOffsets: [Int?], isAllDay: Bool, notes: String?, url: URL?) -> Info {
        Info(
            location: filled(location),
            reminder: reminderText(alarmOffsets, isAllDay: isAllDay),
            notes: filled(notes),
            link: url.flatMap { ["http", "https"].contains($0.scheme?.lowercased() ?? "") ? $0 : nil }
        )
    }

    /// 對得上表單選項的照表單寫法（「10 分鐘前提醒」），對不上的只寫幾個
    static func reminderText(_ offsets: [Int?], isAllDay: Bool) -> String? {
        var parts: [String] = []
        var others = 0
        for offset in offsets {
            if let offset, let known = EventReminder.matching(offsetSeconds: offset, isAllDay: isAllDay) {
                parts.append(known.summary)
            } else {
                others += 1
            }
        }
        if others > 0 { parts.append(parts.isEmpty ? "\(others) 個提醒" : "另有 \(others) 個提醒") }
        return parts.isEmpty ? nil : parts.joined(separator: "、")
    }

    private static func filled(_ text: String?) -> String? {
        guard let clean = text?.trimmingCharacters(in: .whitespacesAndNewlines), !clean.isEmpty else { return nil }
        return clean
    }
}

/// 今天在不在畫面上、標題寫哪個月、「今天」鈕寫什麼（第 81、82 片，2026-12-10 使用者決定）。
/// 「畫面上看得到的日子」由畫面量好帶進來，這裡只做判斷：
/// 月曆是看得到的第一週開頭到最後一週結尾（露一點點的週也算），時間軸是排的那幾天。
public enum TodayOnScreen {
    /// 今天在畫面上的哪裡
    public enum Place: Equatable, Sendable {
        /// 今天在畫面上
        case shown
        /// 今天在看得到的第一天之前：月曆是上面，時間軸是前面
        case earlier
        /// 今天在看得到的最後一天之後：月曆是下面，時間軸是後面
        case later
    }

    /// 「今天」鈕的箭頭方向：月曆上下捲，時間軸左右翻
    public enum Axis: Equatable, Sendable {
        case vertical
        case horizontal
    }

    public static func place(today: Date, firstShown: Date, lastShown: Date, calendar: Calendar) -> Place {
        let day = calendar.startOfDay(for: today)
        if day < calendar.startOfDay(for: firstShown) { return .earlier }
        if day > calendar.startOfDay(for: lastShown) { return .later }
        return .shown
    }

    /// 月檢視標題要寫的那個月裡的一天：今天在畫面上就是今天；
    /// 不在時寫畫面上佔最多天數的那個月，回傳那個月在畫面上的第一天。
    /// 兩個月天數一樣時取較早的月（2026-12-10 代決定，待使用者確認）。
    public static func titleDate(today: Date, firstShown: Date, lastShown: Date, calendar: Calendar) -> Date {
        if place(today: today, firstShown: firstShown, lastShown: lastShown, calendar: calendar) == .shown {
            return calendar.startOfDay(for: today)
        }
        let first = calendar.startOfDay(for: firstShown)
        let last = calendar.startOfDay(for: lastShown)
        guard first < last else { return first }
        // 照畫面上的順序數，每個月記第一次出現的那天；天數一樣時先出現的贏
        var winner = first
        var winnerDays = 0
        var current = first
        var currentDays = 0
        var day = first
        while day <= last {
            if calendar.isDate(day, equalTo: current, toGranularity: .month) {
                currentDays += 1
            } else {
                current = day
                currentDays = 1
            }
            if currentDays > winnerDays {
                winner = current
                winnerDays = currentDays
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else {
                preconditionFailure("日期加減失敗：\(day) + 1 天")
            }
            day = next
        }
        return winner
    }

    /// 「今天」鈕上的字。今天在畫面上時鈕藏起來，但字照舊佔位置，標題列才不會跳。
    /// `place` 是 nil：這個檢視判斷不了今天在哪（時間表），一直寫「今天」。
    public static func buttonTitle(_ place: Place?, axis: Axis) -> String {
        switch (place, axis) {
        case (.earlier, .vertical): return "今天 ↑"
        case (.later, .vertical): return "今天 ↓"
        case (.earlier, .horizontal): return "← 今天"
        case (.later, .horizontal): return "今天 →"
        case (.shown, _), (nil, _): return "今天"
        }
    }

    /// 給 VoiceOver 唸的：箭頭唸出來聽不懂，改講今天在哪
    public static func accessibilityLabel(_ place: Place?, axis: Axis) -> String {
        switch (place, axis) {
        case (.earlier, .vertical): return "回到今天，今天在上面"
        case (.later, .vertical): return "回到今天，今天在下面"
        case (.earlier, .horizontal): return "回到今天，今天在前面"
        case (.later, .horizontal): return "回到今天，今天在後面"
        case (.shown, _), (nil, _): return "回到今天"
        }
    }
}
