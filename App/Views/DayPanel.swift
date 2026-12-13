import SwiftUI
import CalendarCore

/// 點一天展開的時間表。四種呈現方式共用這一個。
struct DayPanel: View {
    @Environment(AppModel.self) private var app
    let vm: CalendarViewModel
    let day: DayModel
    let actions: CalendarActions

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
        // 實色列和一般列的圓圈要在同一條直線上，所以不跟著色塊往外推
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
            // 按鈕收成四種的第 1 種「圓形中性鈕」：白底、主色圖示（第 80 片，原本是米色底黑叉）
            CircleIconButton(systemName: "xmark", label: "收合") { vm.toggle(day.date) }
        }
        .padding(.bottom, DT.Space.s1)
    }

    private var subtitle: String {
        var parts = day.holidays
        if vm.settings.value.showLunar { parts.append(vm.lunarFullText(day.date)) }
        return parts.joined(separator: " · ")
    }

    private func menu(for row: DetailRow) -> some View {
        EventMenu(vm: vm, event: row.event, canPin: row.canPin, actions: actions)
    }
}

/// 行程的長按選單。當天面板、時間表、時間軸共用，字只寫在這裡。
/// 點行程升起的詳情卡（`EventDetailCard`）上有同樣的置頂、短名、倒數日，兩邊呼叫同一套 `SettingsStore`。
struct EventMenu: View {
    let vm: CalendarViewModel
    let event: CalEvent
    /// 要不要列「置頂」「設定短名」
    let canPin: Bool
    let actions: CalendarActions

    var body: some View {
        let id = event.seriesID
        let s = vm.settings.value
        let isDone = s.doneEvents.contains(event.id)
        Button(isDone ? "取消做完了" : "標成做完了", systemImage: isDone ? "arrow.uturn.backward.circle" : "checkmark.circle") {
            vm.settings.toggleDone(event.id)
        }
        if canPin {
            Button(s.pinned.contains(id) ? "取消置頂" : "置頂為當天主事件", systemImage: "pin") {
                vm.settings.togglePin(id)
            }
            Button("設定短名", systemImage: "textformat.size.smaller") {
                actions.shortName(event)
            }
        }
        let isCountdown = s.countdowns.contains(id)
        // 沒買的人放滿三個之後，這一項換成鎖頭，點了去「完整版」頁
        let isLocked = !isCountdown && !vm.settings.canAddCountdown
        Button(isCountdown ? "移出倒數日" : "加入倒數日", systemImage: isLocked ? "lock.fill" : "hourglass") {
            if !vm.settings.toggleCountdown(id) {
                // 買成功回來自動加進去；沒買就關掉完整版頁時由月曆清掉
                vm.settings.countdownAfterPurchase = id
                actions.needFullVersion(.countdown)
            }
        }
        Button("分享", systemImage: "square.and.arrow.up") {
            actions.share(event)
        }
        Button("編輯", systemImage: "pencil") {
            actions.edit(event)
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
        // 右邊留給疊上去的圓圈。色塊往外多伸了 s2，圓圈沒跟著伸，留白要多算這一段
        .padding(.trailing, DT.Size.touch + DT.Space.s2)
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
