import SwiftUI
import CalendarCore

/// 用標題或地點找行程，點一筆就跳到那一天
struct SearchScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var results: [CalEvent] = []
    /// `results` 是用哪個字查的。還沒查完時不顯示「找不到」，免得一打字就先閃一下。
    @State private var searchedText = ""
    /// 停手多久才查：每打一個字都查三年的行程，打字會頓
    private let typingPause: Duration = .milliseconds(300)

    private var vm: CalendarViewModel { app.vm }

    private var hasQuery: Bool {
        !text.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        // 「關掉這一頁」跟其他彈出頁一樣用右上白膠囊「完成」（2026-12-09 使用者決定）。
        // 不用系統導覽列和 .searchable：導覽列的按鈕在 iOS 26 外面會再包一層玻璃，白膠囊變兩層；搜尋欄照地點頁的寫法自己畫。
        VStack(alignment: .leading, spacing: DT.Space.s3) {
            ZStack {
                Text("搜尋")
                    .dFont(DT.TypeScale.headline)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                HStack {
                    Spacer()
                    PillTextButton(title: "完成") { dismiss() }
                }
            }
            .padding(.horizontal, DT.Size.screenMargin)
            searchField
                .padding(.horizontal, DT.Size.screenMargin)
            ScrollView {
                VStack(spacing: DT.Space.s4) {
                    if !hasQuery {
                        EmptyStateView(
                            systemImage: "magnifyingglass",
                            title: "找行程",
                            message: "輸入標題或地點，會從前一年找到後兩年。點一筆就跳到那一天。"
                        )
                    } else if results.isEmpty {
                        if searchedText == text {
                            EmptyStateView(
                                systemImage: "calendar.badge.exclamationmark",
                                title: "找不到符合的行程",
                                message: "換個關鍵字試試。搜尋範圍是前一年到後兩年。"
                            )
                        }
                    } else {
                        SectionCard {
                            ForEach(Array(results.enumerated()), id: \.element.id) { index, event in
                                if index > 0 { Hairline() }
                                Button {
                                    vm.show(event.start)
                                    dismiss()
                                } label: {
                                    row(event)
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                    }
                }
                .padding(.horizontal, DT.Size.screenMargin)
                .padding(.top, DT.Space.s2)
                .padding(.bottom, DT.Space.s8)
            }
        }
        .padding(.top, DT.Space.s4)
        .background(Theme.bg.ignoresSafeArea())
        // 字一改，上一次還沒查完的就被取消
        .task(id: text) {
            let query = text
            if hasQuery {
                try? await Task.sleep(for: typingPause)
                guard !Task.isCancelled else { return }
            }
            let found = await app.store.search(query, today: vm.today, calendar: vm.calendar, hidden: app.settings.value.hiddenCalendarIDs)
            guard !Task.isCancelled else { return }
            results = found
            searchedText = query
        }
        .tint(Theme.accent)
    }

    private var searchField: some View {
        HStack(spacing: DT.Space.s2) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Theme.sub)
                .accessibilityHidden(true)
            TextField("標題或地點", text: $text)
                .dFont(DT.TypeScale.body)
                .foregroundStyle(Theme.ink)
                .submitLabel(.search)
                .accessibilityLabel("搜尋行程")
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.tertiary)
                        .frame(width: DT.Size.touch, height: DT.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清除")
            }
        }
        .padding(.horizontal, DT.Space.s3)
        .frame(minHeight: DT.Size.touch)
        .background(RoundedRectangle(cornerRadius: DT.Radius.md).fill(Theme.card))
    }

    private func row(_ event: CalEvent) -> some View {
        let year = vm.calendar.component(.year, from: event.start)
        let isPast = event.end < vm.today
        let categoryID = Classifier.categoryID(for: event, settings: app.settings.value)
        return HStack(spacing: DT.Space.s3) {
            RoundedRectangle(cornerRadius: 3)
                .fill(isPast ? Theme.tertiary : vm.color(categoryID))
                .frame(width: Theme.Grid.square, height: Theme.Grid.square)
            VStack(alignment: .leading, spacing: DT.Space.s1) {
                Text(subtitle(event, year: year))
                    .dFont(DT.TypeScale.footnote)
                    .foregroundStyle(Theme.sub)
                Text(event.title)
                    .dFont(DT.TypeScale.body)
                    .foregroundStyle(isPast ? Theme.sub : Theme.ink)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, DT.Space.s3)
        .frame(minHeight: DT.Size.row)
        .contentShape(Rectangle())
    }

    private func subtitle(_ event: CalEvent, year: Int) -> String {
        var parts = ["\(year)/\(vm.md(event.start)) 週\(vm.dow(event.start))", vm.builder.timeText(event)]
        if event.hasLocation, let loc = event.location { parts.append(loc) }
        return parts.joined(separator: " · ")
    }
}
