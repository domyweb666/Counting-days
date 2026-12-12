import XCTest
@testable import CalendarCore

final class AchievementsTests: XCTestCase {
    func taipei() -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Taipei")!
        return c
    }

    func testFreshSettingsEarnNothing() {
        XCTAssertEqual(SuanAchievements.earned(AppSettings()), [])
    }

    func testIDsAreUnique() {
        let ids = SuanAchievements.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
        // 規則裡用到的代號都要在清單裡
        let listed = Set(ids)
        for step in SuanAchievements.saveSteps + SuanAchievements.daySteps {
            XCTAssertTrue(listed.contains(step.id), step.id)
        }
    }

    func testSaveSteps() {
        var s = AppSettings()
        s.savedEventCount = 9
        XCTAssertEqual(SuanAchievements.earned(s), ["save1"])
        s.savedEventCount = 100
        XCTAssertEqual(SuanAchievements.earned(s), ["save1", "save10", "save50", "save100"])
    }

    func testTidyAndSettingsFlags() {
        var s = AppSettings()
        s.pinned = ["a"]
        s.shortNames = ["a": "牙醫"]
        s.countdowns = ["a", "b"]
        s.mode = .list
        s.weatherEnabled = true
        s.calendarOrder = ["x"]
        s.keywordRules = [KeywordRule(keyword: "會議", categoryID: "work")]
        let got = SuanAchievements.earned(s)
        XCTAssertEqual(got, ["pin", "shortName", "countdown1", "mode", "weather", "order", "keyword"])

        s.countdowns = ["a", "b", "c"]
        XCTAssertTrue(SuanAchievements.earned(s).contains("countdown3"))
    }

    func testCategoryChangeCountsNameOrColorNotOrder() {
        var s = AppSettings()
        s.categories = AppSettings.defaultCategories.reversed()
        XCTAssertFalse(SuanAchievements.earned(s).contains("category"))
        s.categories[0].name = "運動"
        XCTAssertTrue(SuanAchievements.earned(s).contains("category"))
    }

    func testOpenedDaysCountsOncePerDayNotStreak() {
        let cal = taipei()
        var s = AppSettings()
        let day1 = cal.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 8))!
        XCTAssertTrue(OpenedDays.record(&s, now: day1, calendar: cal))
        XCTAssertFalse(OpenedDays.record(&s, now: day1.addingTimeInterval(3600), calendar: cal))
        XCTAssertEqual(s.openedDayCount, 1)
        XCTAssertEqual(s.lastOpenedDay, "2026-12-01")
        // 中間斷了幾天照樣累積
        let later = cal.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 23))!
        XCTAssertTrue(OpenedDays.record(&s, now: later, calendar: cal))
        XCTAssertEqual(s.openedDayCount, 2)

        s.openedDayCount = 30
        XCTAssertEqual(SuanAchievements.earned(s), ["days7", "days30"])
    }

    func testProgressForStepsOnly() {
        var s = AppSettings()
        s.savedEventCount = 7
        s.openedDayCount = 40
        s.countdowns = ["a"]
        XCTAssertEqual(SuanAchievements.progress("save10", s)?.now, 7)
        XCTAssertEqual(SuanAchievements.progress("save10", s)?.need, 10)
        // 超過門檻的停在門檻，不會寫成 40 / 30
        XCTAssertEqual(SuanAchievements.progress("days30", s)?.now, 30)
        XCTAssertEqual(SuanAchievements.progress("days100", s)?.now, 40)
        XCTAssertEqual(SuanAchievements.progress("countdown3", s)?.now, 1)
        XCTAssertEqual(SuanAchievements.progress("countdown3", s)?.need, SuanAchievements.countdownMany)
        // 沒有門檻的、不存在的代號都沒有進度
        XCTAssertNil(SuanAchievements.progress("pin", s))
        XCTAssertNil(SuanAchievements.progress("nope", s))
    }

    func testOldSettingsWithoutNewFieldsStillDecode() throws {
        let data = Data(#"{"savedEventCount":12}"#.utf8)
        let s = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(s.openedDayCount, 0)
        XCTAssertNil(s.lastOpenedDay)
        XCTAssertEqual(SuanAchievements.earned(s), ["save1", "save10"])
    }
}
