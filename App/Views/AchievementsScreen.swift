import SwiftUI
import UIKit
import CalendarCore

// 成就頁與解鎖提示（改版清單第 9 項）。長相照蔬菜家族的成就頁（茄記 2.2）：
// 上面「已解鎖 N / M」和進度條，下面分組的成就；拿到時從上面滑下來一條提示，三秒自己收，點一下也收。
// 2026-12-13 多米：成就要有豆鍵那種貼紙質感。徽章改成貼紙：蒜頭形、白色裁切邊、落在紙上的影子、每張微微歪著貼；
// 沒拿到的是淡淡的剪影（有門檻的中間一圈進度、驚喜型一個問號）；點開是大貼紙，可以拖著轉、反光只落在貼紙上，
// 新拿到的第一次點開會「啪」一下貼上來。貼紙圖是 Higgsfield 生的 16 張蒜頭（.uiux/成就貼紙/生圖紀錄.md），
// 白邊已經在圖裡，App 只加影子。
// 資料在 App/Data/AchievementStore.swift，規則在 Core 的 Achievements.swift。

/// 成就頁、貼紙、提示的尺寸與動畫
enum AchievementStyle {
    /// 成就頁一張貼紙
    static let sticker: CGFloat = 64
    /// 提示左邊那張
    static let bannerSticker: CGFloat = 36
    /// 詳情頁的大貼紙最大多大
    static let bigSticker: CGFloat = 260
    /// 一格最窄多寬，放不下就少一欄
    static let cellMin: CGFloat = 96
    /// 設定頁最上面那張成就卡：一張小卡多寬、裡面的貼紙多大、最多排幾張（照豆鍵、茄記的成就卡）
    static let entryCard: CGFloat = 128
    static let entrySticker: CGFloat = 88
    static let entryLimit = 6
    /// 成就卡在主色上面：小卡的底、分隔線、次要的字各用幾成的字色
    static let entryTile: Double = 0.12
    static let entryLine: Double = 0.18
    static let entrySecondary: Double = 0.72
    /// 成就卡下半部壓暗一點，看起來有厚度
    static let entryShade: Double = 0.16
    /// 「已解鎖」下面的進度條
    static let bar: CGFloat = 8
    /// 外框細線
    static let ringOff: CGFloat = 1
    /// 提示停多久自己收
    static let bannerStay: Double = 3
    /// 成就頁上每張貼紙歪的角度，照清單順序輪著用，看起來像一張張手貼的
    static let tilts: [Double] = [-5, 3, -2, 4, -4, 2, -3, 5]
    /// 大貼紙拖著轉最多轉幾度、沒人碰時斜著放的角度
    static let tiltLimit: Double = 34
    static let restTilt = (x: 6.0, y: -12.0)
    /// 大貼紙放開手彈回去、新拿到的貼上來（等詳情頁蓋上來再開始）
    static let settle = Animation.spring(duration: 0.5, bounce: 0.3)
    static let stick = Animation.spring(duration: 0.62, bounce: 0.35).delay(0.2)
}

/// 一張成就貼紙。拿到的：貼紙圖（白邊在圖裡）加一層落在紙上的影子。
/// 沒拿到的：同一張圖壓成淡淡的剪影（白邊的輪廓還在），有門檻的中間一圈進度，驚喜型一個問號，其他一把小鎖。
/// 圖不給語音朗讀，名稱和狀態由外面那一層唸
struct AchievementSticker: View {
    let item: Achievement
    let on: Bool
    var size: CGFloat = AchievementStyle.sticker
    /// 有門檻的才有：(現在, 要幾)
    var progress: (now: Int, need: Int)?

    /// Assets 的 Stickers 資料夾，圖名是成就的代號
    static func imageName(_ item: Achievement) -> String { "Stickers/\(item.id)" }

    var body: some View {
        ZStack {
            if on {
                Image(Self.imageName(item))
                    .resizable()
                    .scaledToFit()
                    .shadow(color: Color.black.opacity(0.28), radius: size * 0.035, y: size * 0.04)
            } else {
                Image(Self.imageName(item))
                    .resizable()
                    .renderingMode(.template)
                    .scaledToFit()
                    .foregroundStyle(Theme.muted)
                mark
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var mark: some View {
        if item.hidden {
            Text(verbatim: "?")
                .font(.system(size: size * 0.36, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.sub)
                .offset(y: size * 0.06)
        } else if let progress, progress.need > 0 {
            let line = max(2, size * 0.06)
            ZStack {
                Circle().stroke(Theme.separator, lineWidth: line)
                Circle()
                    .trim(from: 0, to: CGFloat(progress.now) / CGFloat(progress.need))
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if size >= AchievementStyle.sticker {
                    Text(verbatim: "\(progress.now)/\(progress.need)")
                        .font(.system(size: size * 0.11, weight: .bold).monospacedDigit())
                        .foregroundStyle(Theme.sub)
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .padding(line)
                }
            }
            .frame(width: size * 0.46, height: size * 0.46)
            .offset(y: size * 0.06)
        } else {
            Image(systemName: "lock.fill")
                .font(.system(size: size * 0.2, weight: .bold))
                .foregroundStyle(Theme.sub)
                .offset(y: size * 0.06)
        }
    }
}

/// 設定最上面成就卡的「所有成就 ›」
struct AchievementsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    /// 點開的那一張；打開那一刻是不是新拿到的（要不要「啪」貼上來）在打開前就記下來，打開後就不是新的了
    @State private var opened: OpenedSticker?

    private var book: AchievementStore { app.achievements }
    private let columns = [GridItem(.adaptive(minimum: AchievementStyle.cellMin), spacing: DT.Space.s3, alignment: .top)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DT.Space.s4) {
                HStack {
                    Spacer()
                    PillTextButton(title: "完成") { dismiss() }
                }
                Text("成就")
                    .dFont(DT.TypeScale.largeTitle)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                header
                ForEach(book.groups, id: \.title) { group in
                    SectionCard(title: group.title) {
                        LazyVGrid(columns: columns, alignment: .leading, spacing: DT.Space.s4) {
                            ForEach(group.items) { cell($0) }
                        }
                        .padding(.vertical, DT.Space.s4)
                    }
                }
                Text("只數做了的，不數連續。拿到了就不會收回去。")
                    .dFont(DT.TypeScale.footnote)
                    .foregroundStyle(Theme.sub)
                    .padding(.horizontal, DT.Space.s1)
            }
            .padding(.horizontal, DT.Size.screenMargin)
            .padding(.top, DT.Space.s4)
            .padding(.bottom, DT.Space.s8)
        }
        .background(Theme.bg.ignoresSafeArea())
        .tint(Theme.accent)
        .overlay(alignment: .top) { AchievementBanner() }
        .sheet(item: $opened) { sticker in
            AchievementDetail(item: sticker.item, fresh: sticker.fresh)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DT.Space.s3) {
            HStack(alignment: .firstTextBaseline) {
                Text("已解鎖")
                    .dFont(DT.TypeScale.callout)
                    .foregroundStyle(Theme.sub)
                Spacer()
                Text(book.summary)
                    .dFont(DT.TypeScale.headline)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
            }
            GeometryReader { box in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.muted)
                    Capsule().fill(Theme.accent)
                        .frame(width: book.total == 0 ? 0 : box.size.width * CGFloat(book.count) / CGFloat(book.total))
                }
            }
            .frame(height: AchievementStyle.bar)
        }
        .padding(DT.Space.s4)
        .background(RoundedRectangle(cornerRadius: DT.Radius.xl).fill(Theme.card))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("已解鎖 \(book.count) 個，共 \(book.total) 個")
    }

    private func cell(_ item: Achievement) -> some View {
        let on = book.has(item.id)
        let secret = item.hidden && !on
        let index = book.all.firstIndex(of: item) ?? 0
        return Button {
            opened = OpenedSticker(item: item, fresh: book.isNew(item.id))
        } label: {
            VStack(spacing: DT.Space.s2) {
                AchievementSticker(item: item, on: on, progress: SuanAchievements.progress(item.id, app.settings.value))
                    .rotationEffect(.degrees(on ? AchievementStyle.tilts[index % AchievementStyle.tilts.count] : 0))
                    .overlay(alignment: .topTrailing) {
                        if book.isNew(item.id) { newTag }
                    }
                Text(secret ? "？？？" : item.title)
                    .dFont(DT.TypeScale.callout)
                    .foregroundStyle(on ? Theme.ink : Theme.sub)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(secret ? "用著用著就知道了" : item.detail)
                    .dFont(DT.TypeScale.footnote)
                    .foregroundStyle(Theme.sub)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let day = book.earnedAt[item.id] {
                    Text(day.formatted(.dateTime.year().month().day()))
                        .dFont(DT.TypeScale.caption)
                        .monospacedDigit()
                        .foregroundStyle(Theme.sub)
                }
            }
            .frame(maxWidth: .infinity, minHeight: DT.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(secret ? "還沒解鎖的驚喜成就" : (on ? "已解鎖：\(item.title)，\(item.detail)" : "還沒解鎖：\(item.title)，\(item.detail)"))
        .accessibilityHint("點兩下看大張的貼紙")
    }

    /// 拿到了還沒點開看過的貼紙右上角那個「新」
    private var newTag: some View {
        Text("新")
            .dFont(DT.TypeScale.caption)
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, DT.Space.s2)
            .padding(.vertical, 2)
            .background(Capsule().fill(Theme.accent))
            .offset(x: DT.Space.s2, y: -DT.Space.s1)
            .accessibilityHidden(true)
    }
}

/// 成就頁點開的那一張
/// 設定頁最上面的成就卡（2026-12-13 多米：「像豆鍵、茄記那樣直接顯示在最上方」）。
/// 主色的卡，標題和拿到幾張，一排橫滑的貼紙小卡（還沒點開看過的排前面，再來是最近拿到的），最下面「所有成就 ›」。
/// 豆鍵那張還會排「快拿到的」，這裡不排：沒拿到的剪影和進度圈是照白底配的色，放在主色上看不清楚。
/// 底色用主題的主色，不像豆鍵、茄記寫死一個深色：蒜日子的主題可以換，卡要跟著換
struct AchievementsEntry: View {
    @Environment(AppModel.self) private var app
    /// 打開「所有成就」
    let openAll: () -> Void

    @State private var opened: OpenedSticker?
    @ScaledMetric(relativeTo: .body) private var cardWidth = AchievementStyle.entryCard
    @ScaledMetric(relativeTo: .body) private var stickerSize = AchievementStyle.entrySticker

    private var book: AchievementStore { app.achievements }
    private var secondary: Color { Theme.onAccent.opacity(AchievementStyle.entrySecondary) }

    /// 要排出來的貼紙：沒點開看過的在前，其他照拿到的時間新的在前
    private var strip: [Achievement] {
        let earned = book.all.filter { book.has($0.id) }
        let sorted = earned.sorted { a, b in
            let newA = book.isNew(a.id), newB = book.isNew(b.id)
            if newA != newB { return newA }
            return (book.earnedAt[a.id] ?? .distantPast) > (book.earnedAt[b.id] ?? .distantPast)
        }
        return Array(sorted.prefix(AchievementStyle.entryLimit))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            let items = strip
            if items.isEmpty {
                Text("還沒拿到貼紙，用著用著就會有")
                    .dFont(DT.TypeScale.subheadline)
                    .foregroundStyle(secondary)
                    .padding(.horizontal, DT.Space.s4)
                    .padding(.top, DT.Space.s1)
                    .padding(.bottom, DT.Space.s4)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: DT.Space.s3) {
                        ForEach(items) { card($0) }
                    }
                    .padding(.horizontal, DT.Space.s4)
                    .padding(.vertical, DT.Space.s3)
                }
            }
            Rectangle()
                .fill(Theme.onAccent.opacity(AchievementStyle.entryLine))
                .frame(height: DT.Size.hairline)
            seeAllRow
        }
        .background(
            RoundedRectangle(cornerRadius: DT.Radius.xxl)
                .fill(Theme.accent)
                .overlay(
                    RoundedRectangle(cornerRadius: DT.Radius.xxl)
                        .fill(LinearGradient(colors: [.clear, Color.black.opacity(AchievementStyle.entryShade)], startPoint: .top, endPoint: .bottom))
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: DT.Radius.xxl))
        .sheet(item: $opened) { sticker in
            AchievementDetail(item: sticker.item, fresh: sticker.fresh)
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: DT.Space.s2) {
            Text("成就")
                .dFont(DT.TypeScale.title3)
                .foregroundStyle(Theme.onAccent)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: DT.Space.s2)
            Text("\(book.summary) 張")
                .dFont(DT.TypeScale.subheadline)
                .monospacedDigit()
                .foregroundStyle(secondary)
                .accessibilityLabel("拿到 \(book.count) 張，共 \(book.total) 張")
        }
        .padding(.horizontal, DT.Space.s4)
        .padding(.top, DT.Space.s4)
        .padding(.bottom, DT.Space.s1)
    }

    /// 一張小卡：貼紙、名稱、拿到那天
    private func card(_ item: Achievement) -> some View {
        let index = book.all.firstIndex(of: item) ?? 0
        let isNew = book.isNew(item.id)
        return Button {
            opened = OpenedSticker(item: item, fresh: isNew)
        } label: {
            VStack(spacing: DT.Space.s1) {
                AchievementSticker(item: item, on: true, size: stickerSize)
                    .rotationEffect(.degrees(AchievementStyle.tilts[index % AchievementStyle.tilts.count]))
                    .padding(.bottom, DT.Space.s1)
                Text(item.title)
                    .dFont(DT.TypeScale.headline)
                    .foregroundStyle(Theme.onAccent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if let day = book.earnedAt[item.id] {
                    Text("\(Self.shortDay(day)) 拿到")
                        .dFont(DT.TypeScale.footnote)
                        .monospacedDigit()
                        .foregroundStyle(secondary)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, DT.Space.s2)
            .padding(.top, DT.Space.s3)
            .padding(.bottom, DT.Space.s3)
            .frame(width: cardWidth)
            .background(RoundedRectangle(cornerRadius: DT.Radius.lg).fill(Theme.onAccent.opacity(AchievementStyle.entryTile)))
            .overlay(alignment: .topTrailing) {
                if isNew { newTag }
            }
            .contentShape(RoundedRectangle(cornerRadius: DT.Radius.lg))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(item.title)，\(item.detail)" + (isNew ? "，新拿到的" : ""))
        .accessibilityHint("點兩下看大張的貼紙")
    }

    /// 「12/10」：成就頁那邊寫完整日期，這裡卡片窄，只寫月和日
    private static func shortDay(_ day: Date) -> String {
        let parts = Calendar.current.dateComponents([.month, .day], from: day)
        guard let month = parts.month, let date = parts.day else { return "" }
        return "\(month)/\(date)"
    }

    /// 還沒點開看過的那個「新」。成就頁的「新」是主色底，放在主色的卡上會看不見，這裡反過來
    private var newTag: some View {
        Text("新")
            .dFont(DT.TypeScale.caption)
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, DT.Space.s2)
            .padding(.vertical, 2)
            .background(Capsule().fill(Theme.onAccent))
            .padding(DT.Space.s2)
            .accessibilityHidden(true)
    }

    private var seeAllRow: some View {
        Button(action: openAll) {
            HStack(spacing: DT.Space.s3) {
                Image(systemName: "rosette")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: DT.Space.s6)
                    .accessibilityHidden(true)
                Text("所有成就")
                    .dFont(DT.TypeScale.body)
                    .foregroundStyle(Theme.onAccent)
                Spacer(minLength: DT.Space.s2)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(secondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, DT.Space.s4)
            .frame(minHeight: DT.Size.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}

struct OpenedSticker: Identifiable {
    let item: Achievement
    /// 打開前是不是新拿到、還沒看過的
    let fresh: Bool
    var id: String { item.id }
}

/// 一張貼紙的詳情：拿到的日期（沒拿到寫進度或「還沒拿到」）、名稱、怎麼拿到、大貼紙。
/// 大貼紙可以用手指拖著轉（有上限角度，放開彈回），一條斜的反光跟著角度走、只落在貼紙上。
/// 新拿到的第一次打開，貼紙從上面「啪」貼下來。減少動態開著：不轉、不貼。
/// 做法照豆鍵的成就詳情頁（豆鍵 feat-20261209-achievements 的 AchievementDetailView）
struct AchievementDetail: View {
    let item: Achievement

    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 已經貼好了。新拿到的一開始是 false，打開時貼上來
    @State private var stuck: Bool
    /// 大貼紙現在的角度（度）
    @State private var tilt = (x: AchievementStyle.restTilt.x, y: AchievementStyle.restTilt.y)
    /// 這次拖動開始時的角度；沒在拖是 nil
    @State private var dragStart: (x: Double, y: Double)?

    init(item: Achievement, fresh: Bool) {
        self.item = item
        _stuck = State(initialValue: !fresh)
    }

    private var book: AchievementStore { app.achievements }
    private var on: Bool { book.has(item.id) }
    private var progress: (now: Int, need: Int)? { SuanAchievements.progress(item.id, app.settings.value) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                PillTextButton(title: "完成") { dismiss() }
            }
            Spacer(minLength: DT.Space.s4)
            dateCapsule
            Text(item.hidden && !on ? "？？？" : item.title)
                .dFont(DT.TypeScale.title1)
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, DT.Space.s4)
                .accessibilityAddTraits(.isHeader)
            Text(item.hidden && !on ? "用著用著就知道了" : item.detail)
                .dFont(DT.TypeScale.body)
                .foregroundStyle(Theme.sub)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, DT.Space.s2)
            stage
            if !reduceMotion {
                Text("用手指拖著轉轉看")
                    .dFont(DT.TypeScale.footnote)
                    .foregroundStyle(Theme.tertiary)
                    .accessibilityHidden(true)
            }
            Spacer(minLength: DT.Space.s4)
        }
        .padding(.horizontal, DT.Size.screenMargin)
        .padding(.top, DT.Space.s4)
        .padding(.bottom, DT.Space.s6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bg.ignoresSafeArea())
        .onAppear(perform: appear)
    }

    /// 「2026/12/13 拿到」「7 / 10」「還沒拿到」
    private var dateCapsule: some View {
        let text: String
        if let day = book.earnedAt[item.id] {
            text = day.formatted(.dateTime.year().month().day()) + " 拿到"
        } else if let progress, !item.hidden {
            text = "\(progress.now) / \(progress.need)"
        } else {
            text = "還沒拿到"
        }
        let color = on ? Theme.accent : Theme.sub
        return Text(text)
            .dFont(DT.TypeScale.caption)
            .monospacedDigit()
            .foregroundStyle(color)
            .padding(.horizontal, DT.Space.s3)
            .padding(.vertical, DT.Space.s1)
            .overlay(Capsule().strokeBorder(color, lineWidth: 1.5))
    }

    /// 放大貼紙的地方。整塊都能拖，手指不用剛好按在貼紙上
    private var stage: some View {
        GeometryReader { geo in
            let side = min(min(geo.size.width, geo.size.height) * 0.9, AchievementStyle.bigSticker)
            sticker(side)
                .frame(width: geo.size.width, height: geo.size.height)
        }
        .frame(minHeight: 180)
        .contentShape(Rectangle())
        .gesture(turn, including: reduceMotion ? .none : .all)
    }

    private func sticker(_ side: CGFloat) -> some View {
        AchievementSticker(item: item, on: on, size: side, progress: progress)
            .overlay { glare }
            .rotationEffect(.degrees(-4))
            .rotation3DEffect(.degrees(tilt.y), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
            .rotation3DEffect(.degrees(tilt.x), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
            .scaleEffect(stuck ? 1 : 1.4)
            .rotationEffect(.degrees(stuck ? 0 : -16))
            .offset(y: stuck ? 0 : -36)
            .opacity(stuck ? 1 : 0)
    }

    /// 反光：一條斜的亮帶，左右轉時從一邊掃到另一邊；用貼紙圖本身當遮罩，只亮在貼紙上
    private var glare: some View {
        let center = 1.4925 - 2 * (0.5 - tilt.y / AchievementStyle.tiltLimit * 0.45)
        return LinearGradient(
            stops: [
                .init(color: Color.white.opacity(0), location: 0.4),
                .init(color: Color.white.opacity(0.5), location: 0.485),
                .init(color: Color.white.opacity(0.12), location: 0.51),
                .init(color: Color.white.opacity(0), location: 0.58),
            ],
            startPoint: UnitPoint(x: center - 1.36, y: -0.13),
            endPoint: UnitPoint(x: center + 1.36, y: 1.13)
        )
        .mask {
            Image(AchievementSticker.imageName(item))
                .resizable()
                .scaledToFit()
        }
        .opacity(on ? 1 : 0.35)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 拖著轉：只有一個 DragGesture(minimumDistance: 0)，不疊點擊手勢（豆鍵試過，疊了拖要走約 45 點才成立）。
    /// 上下拖轉 X 軸、左右拖轉 Y 軸，各自有上限；放開彈回原本的角度
    private var turn: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let start = dragStart ?? tilt
                if dragStart == nil { dragStart = tilt }
                tilt = (x: clamp(start.x - value.translation.height * 0.3),
                        y: clamp(start.y + value.translation.width * 0.3))
            }
            .onEnded { _ in
                dragStart = nil
                withAnimation(AchievementStyle.settle) {
                    tilt = (x: AchievementStyle.restTilt.x, y: AchievementStyle.restTilt.y)
                }
            }
    }

    private func clamp(_ degrees: Double) -> Double {
        min(AchievementStyle.tiltLimit, max(-AchievementStyle.tiltLimit, degrees))
    }

    private func appear() {
        book.markSeen(item.id)
        guard !stuck else { return }
        if reduceMotion {
            stuck = true
        } else {
            withAnimation(AchievementStyle.stick) { stuck = true }
        }
    }
}

/// 解鎖提示：月曆、設定、成就頁最上面各掛一個，誰在最上層就看到誰的
struct AchievementBanner: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var book: AchievementStore { app.achievements }

    var body: some View {
        ZStack(alignment: .top) {
            if let item = book.banner {
                capsule(item)
                    .id(item.id)
                    .padding(.horizontal, DT.Size.screenMargin)
                    .padding(.top, DT.Space.s1)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    .onAppear {
                        UIAccessibility.post(notification: .announcement, argument: "解鎖成就：\(item.title)")
                    }
                    .task(id: item.id) {
                        do {
                            try await Task.sleep(for: .seconds(AchievementStyle.bannerStay))
                        } catch {
                            // 畫面離開、換成下一條時工作被取消，這一趟不收
                            return
                        }
                        close(item.id)
                    }
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .animation(reduceMotion ? Theme.Motion.change : Theme.Motion.transition, value: book.banner?.id)
        .sensoryFeedback(.success, trigger: book.banner?.id) { _, new in new != nil }
    }

    private func close(_ id: String) {
        book.dismissBanner(id)
    }

    private func capsule(_ item: Achievement) -> some View {
        Button { close(item.id) } label: {
            HStack(spacing: DT.Space.s3) {
                AchievementSticker(item: item, on: true, size: AchievementStyle.bannerSticker)
                VStack(alignment: .leading, spacing: 2) {
                    Text("解鎖成就")
                        .dFont(DT.TypeScale.footnote)
                        .foregroundStyle(Theme.sub)
                    Text(item.title)
                        .dFont(DT.TypeScale.headline)
                        .foregroundStyle(Theme.ink)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, DT.Space.s4)
            .padding(.vertical, DT.Space.s3)
            .background(Capsule().fill(Theme.card))
            .overlay(Capsule().strokeBorder(Theme.accent, lineWidth: AchievementStyle.ringOff))
            .domyShadow(DT.Elevation.level1)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("解鎖成就：\(item.title)")
        .accessibilityHint("點兩下收起來")
    }
}
