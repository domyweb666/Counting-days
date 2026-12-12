import Foundation

// 成就（多米 2026-12-10 改版清單第 9 項「添加成就」）。
// 照蔬菜家族的成就做法（茄記 2.2 的 Core/Achievements.swift）：
// - 只數做了的，不數連續。打開的天數也是累積，不是連續 N 天
// - 拿到就不會被拿走：刪掉倒數日、取消置頂，成就還在（記在 App 那邊的成就本）
// - 全部是免費版就拿得到的：付費主題、付費月曆樣式不算
// 這個檔只放資料與規則：從設定算出「現在達成了哪些」，不碰畫面，也不記解鎖時間。

/// 一個成就
public struct Achievement: Identifiable, Hashable, Sendable {
    /// 存檔用的代號，定了就不要改
    public let id: String
    /// 解鎖後顯示的名字
    public let title: String
    /// 怎麼拿到（沒解鎖也看得到，除非 hidden）
    public let detail: String
    /// SF Symbol
    public let icon: String
    /// 成就頁分組的標題
    public let group: String
    /// 驚喜型：解鎖前只顯示「？」
    public let hidden: Bool

    public init(id: String, title: String, detail: String, icon: String, group: String, hidden: Bool = false) {
        self.id = id
        self.title = title
        self.detail = detail
        self.icon = icon
        self.group = group
        self.hidden = hidden
    }
}

/// 蒜日子的 16 個成就
public enum SuanAchievements {
    public static let all: [Achievement] = [
        // 存行程：在蒜日子裡存好的次數，新增和編輯都算
        .init(id: "save1", title: "第一筆", detail: "在蒜日子存好一筆行程", icon: "plus.circle", group: "存行程"),
        .init(id: "save10", title: "十筆", detail: "累積存好 10 筆行程", icon: "calendar.badge.plus", group: "存行程"),
        .init(id: "save50", title: "五十筆", detail: "累積存好 50 筆行程", icon: "calendar", group: "存行程"),
        .init(id: "save100", title: "一百筆", detail: "累積存好 100 筆行程", icon: "sparkles", group: "存行程"),
        // 整理：長按行程做的事
        .init(id: "pin", title: "今天就是它", detail: "把一筆行程置頂成主事件", icon: "pin", group: "整理"),
        .init(id: "shortName", title: "取個短名", detail: "替一筆行程取短名", icon: "textformat.size.smaller", group: "整理"),
        .init(id: "countdown1", title: "開始倒數", detail: "加入第一個倒數日", icon: "hourglass", group: "整理"),
        .init(id: "countdown3", title: "三個倒數", detail: "同時有 3 個倒數日", icon: "hourglass.badge.plus", group: "整理"),
        // 調整：設定裡改過的
        .init(id: "mode", title: "換個看法", detail: "把月曆樣式換成清單", icon: "list.bullet.rectangle", group: "調整"),
        .init(id: "weather", title: "看天氣", detail: "打開天氣", icon: "cloud.sun", group: "調整"),
        .init(id: "order", title: "排好順序", detail: "排過行事曆顯示順序", icon: "arrow.up.arrow.down", group: "調整"),
        .init(id: "category", title: "自己的類別", detail: "改過類別的名稱或顏色", icon: "paintpalette", group: "調整"),
        .init(id: "keyword", title: "自動分類", detail: "設一條關鍵字規則", icon: "wand.and.stars", group: "調整", hidden: true),
        // 打開：累積打開過幾天，不用連續
        .init(id: "days7", title: "一週", detail: "累積打開 7 天", icon: "sun.min", group: "打開"),
        .init(id: "days30", title: "一個月", detail: "累積打開 30 天", icon: "sun.max", group: "打開"),
        .init(id: "days100", title: "一百天", detail: "累積打開 100 天", icon: "star", group: "打開"),
    ]

    public static let saveSteps: [(id: String, need: Int)] = [("save1", 1), ("save10", 10), ("save50", 50), ("save100", 100)]
    public static let daySteps: [(id: String, need: Int)] = [("days7", 7), ("days30", 30), ("days100", 100)]
    /// 「三個倒數」要幾個：剛好是免費版的上限
    public static let countdownMany = FullVersionAccess.freeCountdownLimit

    /// 現在設定裡已經達成的成就
    public static func earned(_ s: AppSettings) -> Set<String> {
        var made = Set<String>()
        for step in saveSteps where s.savedEventCount >= step.need {
            made.insert(step.id)
        }
        for step in daySteps where s.openedDayCount >= step.need {
            made.insert(step.id)
        }
        let flags: [(String, Bool)] = [
            ("pin", !s.pinned.isEmpty),
            ("shortName", !s.shortNames.isEmpty),
            ("countdown1", !s.countdowns.isEmpty),
            ("countdown3", s.countdowns.count >= countdownMany),
            ("mode", s.mode != AppSettings().mode),
            ("weather", s.weatherEnabled),
            ("order", !s.calendarOrder.isEmpty),
            ("category", categoriesChanged(s.categories)),
            ("keyword", !s.keywordRules.isEmpty),
        ]
        for (id, on) in flags where on {
            made.insert(id)
        }
        return made
    }

    /// 有門檻的那幾個（存行程幾筆、打開幾天、同時幾個倒數日）現在數到哪：(現在, 要幾)。
    /// 成就頁沒拿到的貼紙中間畫一圈進度用。現在的數字不會超過門檻；沒有門檻的成就是 nil
    public static func progress(_ id: String, _ s: AppSettings) -> (now: Int, need: Int)? {
        if let step = saveSteps.first(where: { $0.id == id }) {
            return (min(s.savedEventCount, step.need), step.need)
        }
        if let step = daySteps.first(where: { $0.id == id }) {
            return (min(s.openedDayCount, step.need), step.need)
        }
        if id == "countdown3" {
            return (min(s.countdowns.count, countdownMany), countdownMany)
        }
        return nil
    }

    /// 類別的名稱或顏色跟預設的不一樣、或多了少了。只比名稱和顏色，順序不算
    static func categoriesChanged(_ categories: [EventCategory]) -> Bool {
        let now = Set(categories.map { "\($0.id)|\($0.name)|\($0.colorHex.uppercased())" })
        let start = Set(AppSettings.defaultCategories.map { "\($0.id)|\($0.name)|\($0.colorHex.uppercased())" })
        return now != start
    }
}

/// 累積打開的天數
public enum OpenedDays {
    /// 照月曆用的曆法算出今天是哪一天（"2026-12-12"）
    public static func dayKey(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        guard let y = c.year, let m = c.month, let d = c.day else { return "" }
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    /// 今天第一次打開：天數加一、記下今天。同一天再打開不動。回傳有沒有加
    @discardableResult
    public static func record(_ s: inout AppSettings, now: Date, calendar: Calendar) -> Bool {
        let today = dayKey(now, calendar: calendar)
        guard !today.isEmpty, s.lastOpenedDay != today else { return false }
        s.lastOpenedDay = today
        s.openedDayCount += 1
        return true
    }
}
