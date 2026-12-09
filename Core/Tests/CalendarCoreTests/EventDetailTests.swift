import XCTest
@testable import CalendarCore

/// 點行程先升起的詳情卡（第 77 片）
final class EventDetailTests: XCTestCase {
    var cal: Calendar!

    override func setUp() {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Taipei")!
        c.firstWeekday = 1
        cal = c
    }

    func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    func builder(today: Date) -> LayoutBuilder {
        LayoutBuilder(calendar: cal, today: today, settings: AppSettings())
    }

    func timed(_ start: Date, hours: Double = 1, daily: Bool = false) -> CalEvent {
        CalEvent(id: "t", title: "交稿", start: start, end: start.addingTimeInterval(hours * 3600), isDailyRoutine: daily)
    }

    func allDay(_ start: Date, days: Int) -> CalEvent {
        // EventKit 的全天事件結束在最後一天的 23:59:59
        CalEvent(id: "a", title: "台南行", start: start, end: start.addingTimeInterval(Double(days) * 86400 - 1), isAllDay: true)
    }

    // MARK: 置頂、短名那兩列

    func testCanPinOnlySingleDayNonRoutine() {
        let b = builder(today: date(2026, 12, 1))
        XCTAssertTrue(EventDetail.canPin(timed(date(2026, 12, 1, 12)), builder: b))
        XCTAssertTrue(EventDetail.canPin(allDay(date(2026, 12, 1), days: 1), builder: b))
        // 晚上 11 點到凌晨 1 點不算跨日，可以置頂
        XCTAssertTrue(EventDetail.canPin(timed(date(2026, 12, 1, 23), hours: 2), builder: b))
        XCTAssertFalse(EventDetail.canPin(allDay(date(2026, 12, 8), days: 3), builder: b))
        XCTAssertFalse(EventDetail.canPin(timed(date(2026, 12, 1, 9), hours: 30), builder: b))
        XCTAssertFalse(EventDetail.canPin(timed(date(2026, 12, 1, 7), daily: true), builder: b))
    }

    // MARK: N 天後

    func testAwayText() {
        let b = builder(today: date(2026, 12, 1, 15))
        XCTAssertEqual(EventDetail.awayText(timed(date(2026, 12, 1, 9)), builder: b), "今天")
        XCTAssertEqual(EventDetail.awayText(timed(date(2026, 12, 2, 9)), builder: b), "明天")
        XCTAssertEqual(EventDetail.awayText(timed(date(2026, 12, 4, 12)), builder: b), "3 天後")
        XCTAssertEqual(EventDetail.awayText(allDay(date(2026, 12, 11), days: 3), builder: b), "10 天後")
    }

    func testAwayTextOngoingAndPast() {
        let b = builder(today: date(2026, 12, 9))
        // 12/8 到 12/10 的旅行，今天在中間
        XCTAssertEqual(EventDetail.awayText(allDay(date(2026, 12, 8), days: 3), builder: b), "進行中")
        // 昨晚 11 點到今天凌晨 1 點，還碰到今天
        XCTAssertEqual(EventDetail.awayText(timed(date(2026, 12, 8, 23), hours: 2), builder: b), "進行中")
        // 整筆都過去了不寫
        XCTAssertNil(EventDetail.awayText(timed(date(2026, 12, 8, 12)), builder: b))
        XCTAssertNil(EventDetail.awayText(allDay(date(2026, 12, 6), days: 3), builder: b))
    }

    // MARK: 倒數日那一列

    func testCountdownRow() {
        XCTAssertEqual(EventDetail.countdownRow(isCountdown: true, canAdd: false), .on)
        XCTAssertEqual(EventDetail.countdownRow(isCountdown: true, canAdd: true), .on)
        XCTAssertEqual(EventDetail.countdownRow(isCountdown: false, canAdd: true), .off)
        XCTAssertEqual(EventDetail.countdownRow(isCountdown: false, canAdd: false), .locked)
    }

    func testCountdownRowFollowsFullVersionAccess() {
        let full = FullVersionAccess.freeCountdownLimit
        let locked = EventDetail.countdownRow(
            isCountdown: false,
            canAdd: FullVersionAccess.canAddCountdown(currentCount: full, isUnlocked: false)
        )
        XCTAssertEqual(locked, .locked)
        let bought = EventDetail.countdownRow(
            isCountdown: false,
            canAdd: FullVersionAccess.canAddCountdown(currentCount: full, isUnlocked: true)
        )
        XCTAssertEqual(bought, .off)
    }

    // MARK: 有填才出現的列

    func testInfoEmptyWhenNothingFilled() {
        let info = EventDetail.info(location: "  ", alarmOffsets: [], isAllDay: false, notes: "\n", url: nil)
        XCTAssertEqual(info, EventDetail.Info(location: nil, reminder: nil, notes: nil, link: nil))
        XCTAssertTrue(info.isEmpty)
    }

    func testInfoTrimsAndKeepsFilled() {
        let url = URL(string: "https://example.com/a")!
        let info = EventDetail.info(location: " 台南車站 ", alarmOffsets: [-600], isAllDay: false, notes: " 帶稿子 ", url: url)
        XCTAssertEqual(info.location, "台南車站")
        XCTAssertEqual(info.reminder, "10 分鐘前提醒")
        XCTAssertEqual(info.notes, "帶稿子")
        XCTAssertEqual(info.link, url)
        XCTAssertFalse(info.isEmpty)
        XCTAssertFalse(EventDetail.info(location: nil, alarmOffsets: [nil], isAllDay: false, notes: nil, url: nil).isEmpty)
    }

    func testInfoLinkOnlyWebAddresses() {
        let web = EventDetail.info(location: nil, alarmOffsets: [], isAllDay: false, notes: nil, url: URL(string: "HTTP://example.com")!)
        XCTAssertNotNil(web.link)
        let tel = EventDetail.info(location: nil, alarmOffsets: [], isAllDay: false, notes: nil, url: URL(string: "tel:0912345678")!)
        XCTAssertNil(tel.link)
        let script = EventDetail.info(location: nil, alarmOffsets: [], isAllDay: false, notes: nil, url: URL(string: "javascript:alert(1)")!)
        XCTAssertNil(script.link)
    }

    func testReminderText() {
        XCTAssertNil(EventDetail.reminderText([], isAllDay: false))
        XCTAssertEqual(EventDetail.reminderText([0], isAllDay: false), "準時提醒")
        XCTAssertEqual(EventDetail.reminderText([-600, -3600], isAllDay: false), "10 分鐘前提醒、1 小時前提醒")
        // 全天行程：當天早上 9 點
        XCTAssertEqual(EventDetail.reminderText([9 * 3600], isAllDay: true), "當天早上 9 點提醒")
        // 指定時刻的、開始之後才提醒的，表單寫不出來，只寫幾個
        XCTAssertEqual(EventDetail.reminderText([nil, 600], isAllDay: false), "2 個提醒")
        XCTAssertEqual(EventDetail.reminderText([-600, nil], isAllDay: false), "10 分鐘前提醒、另有 1 個提醒")
    }
}
