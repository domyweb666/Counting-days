import SwiftUI
import CalendarCore

/// 點一天展開的時間表。四種呈現方式共用這一個。
struct DayPanel: View {
    @Environment(AppModel.self) private var app
    let vm: CalendarViewModel
    let day: DayModel
    let actions: CalendarActions

    /// 長按選單用過一次，或提示被關掉之後，就不再出現
    @AppStorage("coachHint.longPress.v1.done") private var longPressHintDone = false

    var body: some View {
        let rows = vm.builder.detailRows(for: day)
        VStack(alignment: .leading, spacing: DT.Space.s1) {
            header(count: rows.count)
            if rows.isEmpty {
                Text("這天沒有行程")
                    .dFont(DT.TypeScale.subheadline)
                    .foregroundStyle(Theme.sub)
                    .padding(.vertical, DT.Space.s2)
            }
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0, !row.isSolid, !rows[index - 1].isSolid {
                    Hairline()
                }
                Button {
                    actions.open(row.event)
                } label: {
                    DetailRowView(vm: vm, row: row, isPast: day.isPast)
                }
                .buttonStyle(PressStyle())
                // 圓圈疊在列的右邊、不放進列的按鈕裡，點圓圈才不會同時打開編輯
                .overlay(alignment: .trailing) { doneButton(for: row) }
                .contextMenu { menu(for: row) }
                .padding(.bottom, row.isSolid ? DT.Space.s1 : 0)
            }
            if !rows.isEmpty, !longPressHintDone {
                longPressHint
            }
            WideButton(title: "新增行程", kind: .secondary, systemImage: "plus") {
                actions.add(day.date)
            }
            .padding(.top, DT.Space.s2)
        }
        .padding(.top, DT.Space.s3)
        .padding(.horizontal, DT.Space.s4)
        .padding(.bottom, DT.Space.s4)
        .background(RoundedRectangle(cornerRadius: DT.Radius.xl).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: DT.Radius.xl).strokeBorder(Theme.accent, lineWidth: 2))
        .padding(.horizontal, DT.Space.s1)
        .sensoryFeedback(.selection, trigger: vm.settings.value.doneEvents)
    }

    /// 每列右邊的圓圈：點了打勾，再點取消
    private func doneButton(for row: DetailRow) -> some View {
        let onSolid = row.isSolid && !row.isDone
        let ring: Color = onSolid ? (day.isPast ? Theme.sub : vm.onColor(row.categoryID)) : Theme.sub
        let fill: Color = row.isSolid ? vm.color(row.categoryID) : Theme.accent
        let check: Color = row.isSolid ? vm.onColor(row.categoryID) : Theme.onAccent
        return Button {
            vm.settings.toggleDone(row.event.id)
        } label: {
            Group {
                if row.isDone {
                    Image(systemName: "checkmark.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(check, fill)
                } else {
                    Image(systemName: "circle")
                        .foregroundStyle(ring)
                }
            }
            .font(.system(size: 22, weight: .regular))
            .frame(width: DT.Size.touch, height: DT.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .padding(.trailing, row.isSolid ? -DT.Space.s2 : 0)
        .accessibilityLabel((row.isDone ? "取消做完了：" : "標成做完了：") + row.title)
    }

    private func header(count: Int) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: DT.Space.s2) {
                    Text("\(vm.md(day.date)) 週\(vm.dow(day.date))")
                        .dFont(DT.TypeScale.title3)
                        .foregroundStyle(Theme.ink)
                    if count > 0 {
                        Text("\(count) 件").dFont(DT.TypeScale.footnote).foregroundStyle(Theme.sub)
                    }
                }
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .dFont(DT.TypeScale.caption)
                        .foregroundStyle(day.holidays.isEmpty ? Theme.sub : Theme.destructive)
                }
                // 天氣另起一行。沒有預報的日子（過去、十天以後）這一行不出現
                if let forecast = app.forecast(for: day.date) {
                    WeatherLine(forecast: forecast)
                    if let credit = app.weather.cache?.credit {
                        WeatherCreditLink(credit: credit)
                    }
                }
            }
            Spacer()
            Button {
                vm.toggle(day.date)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: DT.Size.iconButton, height: DT.Size.iconButton)
                    .background(Circle().fill(Theme.muted))
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("收合")
        }
        .padding(.bottom, DT.Space.s1)
    }

    /// 長按選單在畫面上看不出來，第一次展開有行程的那天時提醒一次
    private var longPressHint: some View {
        HStack(spacing: DT.Space.s2) {
            Text("長按行程可以置頂、取短名、加入倒數日")
                .dFont(DT.TypeScale.footnote)
                .foregroundStyle(Theme.sub)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                longPressHintDone = true
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.sub)
                    .frame(width: DT.Size.touch, height: DT.Size.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("關閉提示")
        }
        .padding(.top, DT.Space.s1)
    }

    private var subtitle: String {
        var parts = day.holidays
        if vm.settings.value.showLunar { parts.append(vm.lunarFullText(day.date)) }
        return parts.joined(separator: " · ")
    }

    private func menu(for row: DetailRow) -> some View {
        EventMenu(vm: vm, event: row.event, canPin: row.canPin, actions: actions) {
            longPressHintDone = true
        }
    }
}

/// 行程的長按選單。當天面板、時間表、時間軸共用，字只寫在這裡。
struct EventMenu: View {
    let vm: CalendarViewModel
    let event: CalEvent
    /// 要不要列「置頂」「設定短名」
    let canPin: Bool
    let actions: CalendarActions
    /// 選了任何一項之後多做的事（當天面板用它收掉長按提示）
    var used: () -> Void = {}

    var body: some View {
        let id = event.seriesID
        let s = vm.settings.value
        let isDone = s.doneEvents.contains(event.id)
        Button(isDone ? "取消做完了" : "標成做完了", systemImage: isDone ? "arrow.uturn.backward.circle" : "checkmark.circle") {
            used()
            vm.settings.toggleDone(event.id)
        }
        if canPin {
            Button(s.pinned.contains(id) ? "取消置頂" : "置頂為當天主事件", systemImage: "pin") {
                used()
                vm.settings.togglePin(id)
            }
            Button("設定短名", systemImage: "textformat.size.smaller") {
                used()
                actions.shortName(event)
            }
        }
        let isCountdown = s.countdowns.contains(id)
        // 沒買的人放滿三個之後，這一項換成鎖頭，點了去「完整版」頁
        let isLocked = !isCountdown && !vm.settings.canAddCountdown
        Button(isCountdown ? "移出倒數日" : "加入倒數日", systemImage: isLocked ? "lock.fill" : "hourglass") {
            used()
            if !vm.settings.toggleCountdown(id) {
                actions.needFullVersion(.countdown)
            }
        }
        Button("分享", systemImage: "square.and.arrow.up") {
            used()
            actions.share(event)
        }
        Button("編輯", systemImage: "pencil") {
            used()
            actions.open(event)
        }
    }
}

extension DetailRow {
    /// 能不能置頂、取短名：跨日的那一條和每日例行的不行
    var canPin: Bool {
        switch kind {
        case .band, .routine: return false
        case .head, .normal: return true
        }
    }

    /// 跨日事件與主事件畫成整條實色
    var isSolid: Bool {
        switch kind {
        case .band, .head: return true
        case .normal, .routine: return false
        }
    }
}

struct DetailRowView: View {
    let vm: CalendarViewModel
    let row: DetailRow
    let isPast: Bool

    private var title: String {
        if case .band(let n, _) = row.kind { return "\(row.title) · 第 \(n) 天" }
        return row.title
    }

    var body: some View {
        if row.isSolid { solid } else { plain }
    }

    private var solid: some View {
        let category = vm.color(row.categoryID)
        let fg: Color = row.isDone ? category : (isPast ? Theme.sub : vm.onColor(row.categoryID))
        let bg: Color = row.isDone ? category.opacity(Theme.doneTint) : (isPast ? Theme.muted : category)
        return HStack(spacing: DT.Space.s3) {
            Text(row.timeText)
                .dFont(DT.TypeScale.footnote)
                .foregroundStyle(row.isDone ? Theme.sub : fg)
                .opacity(row.isDone ? 1 : 0.85)
                .frame(minWidth: DT.Size.touch, alignment: .leading)
            Text(title)
                .strikethrough(row.isDone)
                .dFont(DT.TypeScale.title3)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if row.isPinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 12, weight: .bold))
                    .accessibilityLabel("已置頂")
            }
        }
        .foregroundStyle(fg)
        .padding(.leading, DT.Space.s3)
        // 右邊留給疊上去的圓圈
        .padding(.trailing, DT.Size.touch)
        .padding(.vertical, DT.Space.s2)
        .frame(maxWidth: .infinity, minHeight: DT.Size.row, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: DT.Radius.md).fill(bg))
        .padding(.horizontal, -DT.Space.s2)
        .contentShape(Rectangle())
    }

    private var plain: some View {
        let dim = isPast || row.kind == .routine || row.isDone
        return HStack(spacing: DT.Space.s3) {
            Text(row.timeText)
                .dFont(DT.TypeScale.footnote)
                .foregroundStyle(Theme.sub)
                .frame(minWidth: DT.Size.touch, alignment: .leading)
            RoundedRectangle(cornerRadius: 3)
                .fill(isPast ? Theme.tertiary : vm.color(row.categoryID))
                .opacity(row.isDone ? 0.4 : 1)
                .frame(width: Theme.Grid.square, height: Theme.Grid.square)
            Text(title)
                .strikethrough(row.isDone)
                .dFont(DT.TypeScale.body)
                .foregroundStyle(dim ? Theme.sub : Theme.ink)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if row.isPinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.sub)
                    .accessibilityLabel("已置頂")
            }
        }
        // 右邊留給疊上去的圓圈
        .padding(.trailing, DT.Size.touch)
        .padding(.vertical, DT.Space.s1)
        .frame(maxWidth: .infinity, minHeight: DT.Size.touch, alignment: .leading)
        .contentShape(Rectangle())
    }
}
