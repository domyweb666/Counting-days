import Foundation
import Observation
import CalendarCore

/// 成就本：記哪些拿到了、什麼時候拿到，負責排隊跳提示。
/// 「達成了哪些」由 Core 的 `SuanAchievements.earned` 從設定算，這裡只把結果記下來。
/// 拿到就不會被收回：之後倒數日刪掉、置頂取消，這裡還是記著。
/// 存在這支手機的 UserDefaults：veggie.achievements.suanrizi（代號 → 拿到的時間）、….synced（對過第一次沒）、
/// ….seen（拿到以後點開看過的貼紙，沒看過的掛「新」、打開時貼紙貼上來）。
@MainActor
@Observable
final class AchievementStore {
    let all = SuanAchievements.all
    /// 拿到的代號 → 拿到的時間
    private(set) var earnedAt: [String: Date] = [:]
    /// 拿到以後點開看過的代號
    private(set) var seen: Set<String>
    /// 現在要跳的那個提示
    private(set) var banner: Achievement?

    @ObservationIgnored private var queue: [Achievement] = []
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var synced: Bool
    private static let key = "veggie.achievements.suanrizi"
    private static let syncedKey = "veggie.achievements.suanrizi.synced"
    private static let seenKey = "veggie.achievements.suanrizi.seen"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        synced = defaults.bool(forKey: Self.syncedKey)
        // 外面進來的一律先驗：不是字串陣列的就當都沒看過
        seen = Set(defaults.array(forKey: Self.seenKey)?.compactMap { $0 as? String } ?? [])
        // 外面進來的一律先驗：不是「代號 → 秒數」的就當沒有
        let raw = defaults.dictionary(forKey: Self.key) ?? [:]
        var loaded: [String: Date] = [:]
        for (id, value) in raw {
            if let seconds = value as? Double {
                loaded[id] = Date(timeIntervalSince1970: seconds)
            }
        }
        earnedAt = loaded
    }

    var count: Int { all.filter { earnedAt[$0.id] != nil }.count }
    var total: Int { all.count }
    /// 「3 / 16」
    var summary: String { "\(count) / \(total)" }

    func has(_ id: String) -> Bool { earnedAt[id] != nil }

    /// 拿到了、還沒點開看過：成就頁那張貼紙掛「新」
    func isNew(_ id: String) -> Bool { has(id) && !seen.contains(id) }

    /// 點開看過了，「新」拿掉
    func markSeen(_ id: String) {
        guard isNew(id) else { return }
        seen.insert(id)
        defaults.set(Array(seen), forKey: Self.seenKey)
    }

    /// 分組，照 `all` 的順序
    var groups: [(title: String, items: [Achievement])] {
        var order: [String] = []
        var map: [String: [Achievement]] = [:]
        for item in all {
            if map[item.group] == nil { order.append(item.group) }
            map[item.group, default: []].append(item)
        }
        return order.map { ($0, map[$0] ?? []) }
    }

    /// 把現在達成的丟進來：新拿到的記下時間、排隊跳提示。
    /// 第一次對（剛更新到有成就的版本）只記不跳，免得用了一陣子的人一打開跳一整排。
    func sync(_ settings: AppSettings, now: Date = Date()) {
        let earned = SuanAchievements.earned(settings)
        let fresh = all.filter { earned.contains($0.id) && earnedAt[$0.id] == nil }
        defer { markSynced() }
        guard !fresh.isEmpty else { return }
        for item in fresh {
            earnedAt[item.id] = now
        }
        if synced {
            queue.append(contentsOf: fresh)
            showNext()
        } else {
            // 第一次對只記不跳，這些也不掛「新」，免得一打開成就頁整排都是新的
            seen.formUnion(fresh.map(\.id))
            defaults.set(Array(seen), forKey: Self.seenKey)
        }
        defaults.set(earnedAt.mapValues { $0.timeIntervalSince1970 }, forKey: Self.key)
    }

    /// 那一條提示收掉，換下一個。兩個畫面都掛著提示、同時到時間時，只收一次
    func dismissBanner(_ id: String) {
        guard banner?.id == id else { return }
        banner = nil
        showNext()
    }

    private func showNext() {
        guard banner == nil, !queue.isEmpty else { return }
        banner = queue.removeFirst()
    }

    private func markSynced() {
        guard !synced else { return }
        synced = true
        defaults.set(true, forKey: Self.syncedKey)
    }
}
