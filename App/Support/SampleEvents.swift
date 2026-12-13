import Foundation
import CalendarCore

/// 主題頁、月曆樣式頁的預覽用的範例行程。只活在記憶體裡，不會寫進系統行事曆。
enum SampleEvents {
    /// 範例行程掛在這四本假的行事曆上
    static let calendarIDs = ["demo.work", "demo.life", "demo.fun", "demo.rest"]

    /// 四本假行事曆照順序對到使用者的第 1 到第 4 個類別（不到四個就從頭輪）。
    /// 照順序對，不照類別的識別碼對：使用者刪掉預設類別、自己新增的類別識別碼不一樣，照識別碼會全部找不到、通通變成第一個類別的顏色。
    static func calendarCategory(for categories: [EventCategory]) -> [String: String] {
        guard !categories.isEmpty else { return [:] }
        var map: [String: String] = [:]
        for (index, id) in calendarIDs.enumerated() {
            map[id] = categories[index % categories.count].id
        }
        return map
    }

    /// 從今天起五週內的範例行程。主題頁只用前七天，月曆樣式頁五週都用（一整個月的樣子）
    static func events(today: Date, calendar: Calendar) -> [CalEvent] {
        let start = calendar.startOfDay(for: today)

        func day(_ offset: Int) -> Date {
            calendar.date(byAdding: .day, value: offset, to: start) ?? start
        }
        func at(_ offset: Int, _ hour: Double) -> Date {
            day(offset).addingTimeInterval(hour * 3600)
        }
        func timed(_ id: String, _ title: String, _ cal: String, _ offset: Int,
                   _ from: Double, _ to: Double, location: String? = nil) -> CalEvent {
            CalEvent(id: "demo." + id, title: title, start: at(offset, from), end: at(offset, to),
                     calendarID: cal, location: location)
        }

        return [
            timed("record", "錄影", "demo.work", 0, 10, 12),
            timed("mail", "回覆合作信", "demo.work", 0, 14, 14.5),
            timed("dentist", "牙醫", "demo.life", 2, 15.5, 16.5, location: "安和牙醫"),
            timed("draft", "交稿", "demo.work", 4, 12, 13),
            timed("parcel", "領包裹", "demo.life", 4, 17, 17.5),
            timed("dinner", "聚餐", "demo.fun", 6, 18.5, 21, location: "永康街"),
            timed("spa", "按摩", "demo.rest", 8, 15, 16),
            timed("live", "直播", "demo.work", 9, 20, 21.5),
            CalEvent(id: "demo.tainan", title: "台南行", start: day(11),
                     end: day(14).addingTimeInterval(-1), isAllDay: true, calendarID: "demo.fun"),
            // 第三週以後：月曆樣式頁的整月預覽才排得到
            timed("edit", "剪片", "demo.work", 16, 13, 15),
            timed("expo", "看展", "demo.fun", 18, 14, 16),
            timed("yoga", "瑜伽", "demo.rest", 20, 19, 20),
            timed("bill", "繳費", "demo.life", 22, 10, 10.5),
            timed("meeting", "週會", "demo.work", 23, 10, 11),
            timed("birthday", "生日", "demo.fun", 25, 19, 21),
            timed("clinic", "回診", "demo.life", 27, 9, 10),
            timed("class", "上課", "demo.work", 29, 19, 21),
            CalEvent(id: "demo.camp", title: "露營", start: day(31),
                     end: day(33).addingTimeInterval(-1), isAllDay: true, calendarID: "demo.fun")
        ]
    }
}
