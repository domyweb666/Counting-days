import SwiftUI
import UIKit
import CalendarCore

// 成就頁與解鎖提示（改版清單第 9 項）。長相照蔬菜家族的成就頁（茄記 2.2）：
// 上面「已解鎖 N / M」和進度條，下面分組的成就；拿到時從上面滑下來一條提示，三秒自己收，點一下也收。
// 2026-12-13 多米：成就要有豆鍵那種貼紙質感。徽章改成貼紙：蒜頭形、白色裁切邊、落在紙上的影子、每張微微歪著貼；
// 沒拿到的是淡淡的剪影（有門檻的中間一圈進度、驚喜型一個問號）；點開是大貼紙，可以拖著轉、反光只落在貼紙上，
// 新拿到的第一次點開會「啪」一下貼上來。豆鍵的貼紙是畫好的圖，這裡先用程式畫蒜頭加圖示，圖之後再換。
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
    /// 「已解鎖」下面的進度條
    static let bar: CGFloat = 8
    /// 外框細線
    static let ringOff: CGFloat = 1
    /// 提示停多久自己收
    static let bannerStay: Double = 3
    /// 白色裁切邊佔貼紙寬的比例
    static let edge: CGFloat = 0.07
    /// 成就頁上每張貼紙歪的角度，照清單順序輪著用，看起來像一張張手貼的
    static let tilts: [Double] = [-5, 3, -2, 4, -4, 2, -3, 5]
    /// 大貼紙拖著轉最多轉幾度、沒人碰時斜著放的角度
    static let tiltLimit: Double = 34
    static let restTilt = (x: 6.0, y: -12.0)
    /// 大貼紙放開手彈回去、新拿到的貼上來（等詳情頁蓋上來再開始）
    static let settle = Animation.spring(duration: 0.5, bounce: 0.3)
    static let stick = Animation.spring(duration: 0.62, bounce: 0.35).delay(0.2)
}

/// 蒜頭的輪廓（照 design/app-icon.svg 那顆蒜頭描的，含上面的蒜梗）。
/// 蒜頭和蒜梗兩段都順時針畫，填色時疊在一起的地方不會變成洞
struct GarlicShape: Shape {
    func path(in rect: CGRect) -> Path {
        // svg 裡蒜頭佔的範圍：x 200～824、y 96～905
        let box = CGRect(x: 200, y: 96, width: 624, height: 809)
        let scale = min(rect.width / box.width, rect.height / box.height)
        let dx = rect.midX - box.midX * scale
        let dy = rect.midY - box.midY * scale
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * scale + dx, y: y * scale + dy) }

        var path = Path()
        path.move(to: p(512, 190))
        path.addCurve(to: p(650, 360), control1: p(530, 250), control2: p(570, 310))
        path.addCurve(to: p(808, 700), control1: p(790, 440), control2: p(840, 570))
        path.addCurve(to: p(512, 905), control1: p(776, 835), control2: p(655, 905))
        path.addCurve(to: p(216, 700), control1: p(369, 905), control2: p(248, 835))
        path.addCurve(to: p(374, 360), control1: p(184, 570), control2: p(234, 440))
        path.addCurve(to: p(512, 190), control1: p(454, 310), control2: p(494, 250))
        path.closeSubpath()

        path.move(to: p(478, 246))
        path.addLine(to: p(478, 126))
        path.addQuadCurve(to: p(508, 96), control: p(478, 96))
        path.addLine(to: p(516, 96))
        path.addQuadCurve(to: p(546, 126), control: p(546, 96))
        path.addLine(to: p(546, 246))
        path.closeSubpath()
        return path
    }
}

/// 一張成就貼紙。拿到的：白色裁切邊、類別色的蒜頭、中間圖示、底下一層影子。
/// 沒拿到的：同一個形狀的淡剪影，有門檻的中間一圈進度，驚喜型一個問號，其他一把小鎖。
/// 圖不給語音朗讀，名稱和狀態由外面那一層唸
struct AchievementSticker: View {
    let item: Achievement
    let on: Bool
    var size: CGFloat = AchievementStyle.sticker
    /// 有門檻的才有：(現在, 要幾)
    var progress: (now: Int, need: Int)?

    var body: some View {
        ZStack {
            if on {
                earned
            } else {
                GarlicShape().fill(Theme.muted)
                mark
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// 四組成就各用一個預設類別的顏色（工作、生活、娛樂、休息），跟著主題換
    private var colors: (fill: Color, on: Color) {
        let groups = SuanAchievements.all.reduce(into: [String]()) { if !$0.contains($1.group) { $0.append($1.group) } }
        let index = groups.firstIndex(of: item.group) ?? 0
        let key = Theme.defaultCategoryKeys[index % Theme.defaultCategoryKeys.count]
        return Theme.category(hex: String(format: "%06X", key))
    }

    private var earned: some View {
        let edge = size * AchievementStyle.edge
        return ZStack {
            GarlicShape()
                .fill(Color.white)
                .overlay(GarlicShape().stroke(Color.white, style: StrokeStyle(lineWidth: edge * 2, lineJoin: .round)))
                .shadow(color: Color.black.opacity(0.28), radius: size * 0.035, y: size * 0.04)
            GarlicShape()
                .fill(colors.fill)
            Image(systemName: item.icon)
                .font(.system(size: size * 0.3, weight: .bold))
                .foregroundStyle(colors.on)
                .offset(y: size * 0.12)
        }
    }

    @ViewBuilder
    private var mark: some View {
        if item.hidden {
            Text(verbatim: "?")
                .font(.system(size: size * 0.36, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.sub)
                .offset(y: size * 0.1)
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
            .offset(y: size * 0.12)
        } else {
            Image(systemName: "lock.fill")
                .font(.system(size: size * 0.2, weight: .bold))
                .foregroundStyle(Theme.sub)
                .offset(y: size * 0.12)
        }
    }
}

/// 設定 › 一般 › 成就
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

    /// 反光：一條斜的亮帶，左右轉時從一邊掃到另一邊；用蒜頭的形狀當遮罩，只亮在貼紙上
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
        .mask { GarlicShape() }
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
