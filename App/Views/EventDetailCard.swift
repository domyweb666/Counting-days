import SwiftUI
import EventKit
import CalendarCore

/// 點行程先升起的詳情卡（第 77 片，2026-12-09 使用者定；設計見畫布 P2-甲）。
/// 看和改分開：這張只看，右上「編輯」才換成編輯行程的表單。唯讀行事曆的行程也開這張，「編輯」換成一行灰字。
/// 置頂、短名、倒數日跟長按選單（`EventMenu`）做同一件事，呼叫同一套 `SettingsStore`。
struct EventDetailCard: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let vm: CalendarViewModel
    let event: CalEvent
    /// 打開的那一刻從系統行事曆找回來的那一筆，備註、提醒、網址從這裡讀。找不到是 nil。
    let found: EKEvent?
    let edit: () -> Void

    /// 內容量出來的高度。卡的第一段停在這個高度，把所有按鈕整顆包進去，往上拉可以到全高。
    @State private var contentHeight: CGFloat = 0
    /// 卡現在停在哪一段。量到高度之前先停半高。
    @State private var detent: PresentationDetent = .medium
    /// 倒數日的鎖頭：完整版頁疊在這張卡上開，按「完成」回到同一張卡（閘門 4 第 77-A 題）
    @State private var showFullVersion = false
    @State private var showShortName = false
    @State private var shortNameText = ""

    private var settings: SettingsStore { app.settings }
    private var id: String { event.seriesID }

    /// 系統行事曆說這一本不能改。找不到那一筆時不知道，照舊給「編輯」，點了會寫找不到。
    private var isReadOnly: Bool {
        guard let calendar = found?.calendar else { return false }
        return !calendar.allowsContentModifications
    }

    private var detents: Set<PresentationDetent> {
        contentHeight > 0 ? [.height(contentHeight), .large] : [.medium, .large]
    }

    private var info: EventDetail.Info {
        EventDetail.info(
            location: found?.location ?? event.location,
            alarmOffsets: (found?.alarms ?? []).map { alarm -> Int? in
                alarm.absoluteDate == nil ? Int(alarm.relativeOffset.rounded()) : nil
            },
            isAllDay: event.isAllDay,
            notes: found?.notes,
            url: found?.url
        )
    }

    var body: some View {
        ScrollView {
            content
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                    // 使用者自己拉到全高的話，內容變高（例如字放大）也不把卡拉回來
                    let fitsContent = detent != .large
                    contentHeight = height
                    if fitsContent { detent = .height(height) }
                }
        }
        .background(Theme.bg.ignoresSafeArea())
        .tint(Theme.accent)
        .presentationDetents(detents, selection: $detent)
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $showFullVersion, onDismiss: { settings.countdownAfterPurchase = nil }) {
            FullVersionSheet(reason: .countdown)
        }
        // 月曆上那個短名視窗蓋不到這張卡上面，卡自己掛一個，字跟月曆那個一樣
        .alert("格子裡顯示的短名", isPresented: $showShortName) {
            TextField("最多 6 個字", text: $shortNameText)
            Button("儲存") { settings.setShortName(shortNameText, for: id) }
            Button("清除短名", role: .destructive) { settings.setShortName("", for: id) }
            Button("取消", role: .cancel) {}
        } message: {
            Text(event.title)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: DT.Space.s4) {
            topBar
            heading
            if !info.isEmpty {
                SectionCard { infoRows }
            }
            SectionCard { settingRows }
        }
        .padding(.horizontal, DT.Size.screenMargin)
        .padding(.top, DT.Space.s6)
        .padding(.bottom, DT.Space.s6)
    }

    private var topBar: some View {
        HStack(spacing: DT.Space.s3) {
            // 「關掉這一頁」全 app 統一白膠囊「完成」（2026-12-09 使用者決定），位置留在原本叉叉那邊
            PillTextButton(title: "完成") { dismiss() }
            Spacer(minLength: 0)
            if isReadOnly {
                Text("這本行事曆不能在蒜日子裡改")
                    .dFont(DT.TypeScale.footnote)
                    .foregroundStyle(Theme.sub)
                    .multilineTextAlignment(.trailing)
            } else {
                PillTextButton(title: "編輯", action: edit)
            }
        }
    }

    private var heading: some View {
        let categoryID = Classifier.categoryID(for: event, settings: settings.value)
        return VStack(alignment: .leading, spacing: DT.Space.s2) {
            HStack(alignment: .firstTextBaseline, spacing: DT.Space.s3) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(vm.color(categoryID))
                    .frame(width: Theme.Grid.square, height: Theme.Grid.square)
                    .accessibilityHidden(true)
                Text(event.title)
                    .dFont(DT.TypeScale.title2)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
            }
            HStack(alignment: .firstTextBaseline, spacing: DT.Space.s3) {
                Text(EventText.when(NewEventRules.draft(editing: event, calendar: vm.calendar), calendar: vm.calendar))
                    .dFont(DT.TypeScale.body)
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let away = EventDetail.awayText(event, builder: vm.builder) {
                    Text(away)
                        .dFont(DT.TypeScale.callout)
                        .foregroundStyle(Theme.strong)
                        .fixedSize()
                }
            }
            .padding(.leading, Theme.Grid.square + DT.Space.s3)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: 有填才出現的列

    private struct InfoLine {
        let icon: String
        let label: String
        let text: String
    }

    @ViewBuilder
    private var infoRows: some View {
        let detail = info
        let rows = [
            detail.location.map { InfoLine(icon: "mappin.and.ellipse", label: "地點", text: $0) },
            detail.reminder.map { InfoLine(icon: "bell", label: "提醒", text: $0) },
            detail.notes.map { InfoLine(icon: "note.text", label: "備註", text: $0) }
        ].compactMap { $0 }
        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
            if index > 0 { Hairline() }
            infoRow(icon: row.icon, text: row.text)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(row.label)：\(row.text)")
        }
        if let link = detail.link {
            if !rows.isEmpty { Hairline() }
            Link(destination: link) {
                infoRow(icon: "link", text: link.absoluteString, color: Theme.strong)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("網址：\(link.absoluteString)")
        }
    }

    private func infoRow(icon: String, text: String, color: Color = Theme.ink) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DT.Space.s3) {
            VeggieRowIcon(systemName: icon)
            Text(text)
                .dFont(DT.TypeScale.body)
                .foregroundStyle(color)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, DT.Space.s3)
        .frame(minHeight: DT.Size.row)
    }

    // MARK: 置頂、短名、倒數日

    @ViewBuilder
    private var settingRows: some View {
        if EventDetail.canPin(event, builder: vm.builder) {
            SettingsRow(label: "置頂為當天主事件", icon: "pin") {
                Toggle("置頂為當天主事件", isOn: Binding(
                    get: { settings.value.pinned.contains(id) },
                    set: { on in if on != settings.value.pinned.contains(id) { settings.togglePin(id) } }
                ))
                .labelsHidden()
                .tint(Theme.accent)
            }
            Hairline()
            Button {
                shortNameText = settings.value.shortNames[id] ?? ""
                showShortName = true
            } label: {
                SettingsRow(label: "短名", icon: "textformat.size.smaller") {
                    Text(settings.value.shortNames[id] ?? "未設")
                        .dFont(DT.TypeScale.body)
                        .foregroundStyle(Theme.sub)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("短名，\(settings.value.shortNames[id] ?? "未設")")
            Hairline()
        }
        countdownRow
    }

    @ViewBuilder
    private var countdownRow: some View {
        let isCountdown = settings.value.countdowns.contains(id)
        switch EventDetail.countdownRow(isCountdown: isCountdown, canAdd: settings.canAddCountdown) {
        case .on, .off:
            SettingsRow(label: "加入倒數日", icon: "hourglass") {
                Toggle("加入倒數日", isOn: Binding(
                    get: { isCountdown },
                    set: { on in if on != isCountdown { addOrRemoveCountdown() } }
                ))
                .labelsHidden()
                .tint(Theme.accent)
            }
        case .locked:
            Button(action: addOrRemoveCountdown) {
                SettingsRow(label: "加入倒數日", icon: "hourglass") {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.sub)
                        .frame(minWidth: DT.Size.touch, minHeight: DT.Size.touch)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("加入倒數日，要完整版")
        }
    }

    /// 跟長按選單的「加入倒數日」同一套：加不進去就開完整版頁，買成功回來自動加進去
    private func addOrRemoveCountdown() {
        guard !settings.toggleCountdown(id) else { return }
        settings.countdownAfterPurchase = id
        showFullVersion = true
    }
}
