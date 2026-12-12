import SwiftUI
import UIKit
import CalendarCore

// 成就頁與解鎖提示（改版清單第 9 項）。長相照蔬菜家族的成就頁（茄記 2.2）：
// 上面「已解鎖 N / M」和進度條，下面分組的徽章；拿到時從上面滑下來一條提示，三秒自己收，點一下也收。
// 資料在 App/Data/AchievementStore.swift，規則在 Core 的 Achievements.swift。

/// 成就頁與提示的尺寸
enum AchievementStyle {
    /// 成就頁一枚徽章
    static let badge: CGFloat = 56
    /// 提示左邊那枚
    static let bannerBadge: CGFloat = 36
    /// 一格最窄多寬，放不下就少一欄
    static let cellMin: CGFloat = 96
    /// 「已解鎖」下面的進度條
    static let bar: CGFloat = 8
    /// 拿到的徽章外圈
    static let ringOn: CGFloat = 2
    static let ringOff: CGFloat = 1
    /// 提示停多久自己收
    static let bannerStay: Double = 3
}

/// 一枚徽章：圓底＋圖示。還沒拿到是淡的，右下一把小鎖
struct AchievementBadge: View {
    let item: Achievement
    let on: Bool
    var size: CGFloat = AchievementStyle.badge

    var body: some View {
        ZStack {
            Circle().fill(on ? Theme.soft : Theme.muted)
            Circle().strokeBorder(
                on ? Theme.accent : Theme.separator,
                lineWidth: on ? AchievementStyle.ringOn : AchievementStyle.ringOff
            )
            Image(systemName: on || !item.hidden ? item.icon : "questionmark")
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(on ? Theme.accent : Theme.sub)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottomTrailing) {
            if !on {
                Image(systemName: "lock.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Theme.sub)
                    .padding(3)
                    .background(Circle().fill(Theme.card))
            }
        }
        .accessibilityHidden(true)
    }
}

/// 設定 › 一般 › 成就
struct AchievementsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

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
        return VStack(spacing: DT.Space.s2) {
            AchievementBadge(item: item, on: on)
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
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(secret ? "還沒解鎖的驚喜成就" : (on ? "已解鎖：\(item.title)，\(item.detail)" : "還沒解鎖：\(item.title)，\(item.detail)"))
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
                AchievementBadge(item: item, on: true, size: AchievementStyle.bannerBadge)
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
