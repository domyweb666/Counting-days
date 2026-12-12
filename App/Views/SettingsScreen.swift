import SwiftUI
import EventKit
import CalendarCore

struct SettingsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage(Appearance.storageKey) private var appearance = Appearance.system
    @State private var showCategories = false
    @State private var showThemes = false
    @State private var showModes = false
    @State private var showManageCalendars = false
    @State private var showTimeZones = false
    @State private var showFullVersion = false
    @State private var showFamily = false
    @State private var showAchievements = false
    @State private var showMail = false
    /// 上方跳一下的提示（例：已複製版本資訊）
    @State private var toast: String?

    private var settings: SettingsStore { app.settings }
    private let config = VeggieConfig.current
    /// 提示停多久
    private let toastSeconds: Double = 2

    var body: some View {
        // 設定本身是一張彈出頁。裡面每個「›」往右推進，子頁左上是系統的返回「‹ 設定」、左緣往右滑也回得去，
        // 不再一層一層疊彈出頁（審查第 3 條，2026-12-09 使用者決定）
        NavigationStack {
            VStack(spacing: 0) {
                // 「完成」不跟著捲：捲到哪裡都在右上角。
                // 沒有放進系統導覽列：iOS 26 會在導覽列的按鈕外面再包一層玻璃，白膠囊就變成兩層
                HStack {
                    Spacer()
                    PillTextButton(title: "完成") { dismiss() }
                }
                .padding(.horizontal, DT.Size.screenMargin)
                .padding(.top, DT.Space.s4)
                ScrollView {
                    VStack(alignment: .leading, spacing: DT.Space.s6) {
                        Text("設定")
                            .dFont(DT.TypeScale.largeTitle)
                            .foregroundStyle(Theme.ink)
                            .accessibilityAddTraits(.isHeader)
                        if let message = settings.errorMessage {
                            Text(message).dFont(DT.TypeScale.footnote).foregroundStyle(Theme.destructive)
                        }
                        // 順序照《蔬菜家族 App 共用基本元素規格》：蒜日子自己的 → 一般 → 購買 → 支援 → 關於 → 頁尾
                        displaySection
                        weatherSection
                        calendarSection
                        countdownSection
                        generalSection
                        purchaseSection
                        supportSection
                        aboutSection
                        VeggieFooter(show: show)
                    }
                    .padding(.horizontal, DT.Size.screenMargin)
                    .padding(.top, DT.Space.s6)
                    .padding(.bottom, DT.Space.s8)
                }
            }
            .background(Theme.bg.ignoresSafeArea())
            // 這一頁的標題是上面那行大字，系統導覽列收起來；這個字給子頁的返回鈕用
            .navigationTitle("設定")
            .toolbar(.hidden, for: .navigationBar)
            // 往右推的頁都掛在這裡，不掛在捲動區裡的各列上
            .navigationDestination(isPresented: $showThemes) { ThemeSettingsScreen() }
            .navigationDestination(isPresented: $showModes) { DisplayModeSettingsScreen() }
            .navigationDestination(isPresented: $showManageCalendars) { ManageCalendarsScreen(showsDone: false) }
            .navigationDestination(isPresented: $showCategories) { CategorySettingsScreen() }
            .navigationDestination(isPresented: $showTimeZones) { TimeZoneSettingsScreen() }
            .navigationDestination(isPresented: $showFullVersion) { FullVersionSheet(reason: .settings, showsDone: false) }
            .navigationDestination(isPresented: $showFamily) { VeggieFamilyView() }
            .overlay(alignment: .top) {
                if let toast {
                    Text(toast)
                        .dFont(DT.TypeScale.callout)
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, DT.Space.s4)
                        .padding(.vertical, DT.Space.s2)
                        .background(Capsule().fill(Theme.card))
                        .domyShadow(DT.Elevation.level1)
                        .padding(.top, DT.Space.s2)
                        .transition(.opacity)
                }
            }
        }
        // 放在外面，子頁導覽列上的返回鈕也是主色
        .tint(Theme.accent)
        .overlay(alignment: .top) { AchievementBanner() }
    }

    /// 上方跳一下提示，過一會兒自己收起來
    private func show(_ text: String) {
        withAnimation(Theme.Motion.change) { toast = text }
        Task {
            do {
                try await Task.sleep(for: .seconds(toastSeconds))
            } catch {
                // 只有畫面離開、工作被取消才會到這裡，提示跟著畫面一起消失
                return
            }
            withAnimation(Theme.Motion.change) {
                if toast == text { toast = nil }
            }
        }
    }

    // MARK: 顯示

    private var displaySection: some View {
        SectionCard(title: "顯示") {
            Button {
                showThemes = true
            } label: {
                VeggieRow(icon: "paintpalette", title: "主題", value: Theme.current.name, accessory: .push)
            }
            .buttonStyle(PressStyle())
            Hairline()
            // 有兩種樣式要完整版，可以先試看，所以跟主題一樣收在第二頁
            Button {
                showModes = true
            } label: {
                VeggieRow(icon: "calendar", title: "月曆樣式", value: settings.effectiveMode.label, accessory: .push)
            }
            .buttonStyle(PressStyle())
            Hairline()
            SettingsRow(label: "一週從哪天開始", icon: "arrow.left.arrow.right") {
                Menu {
                    Picker("一週從哪天開始", selection: settings.binding(\.weekStartsOnMonday)) {
                        Text("週日").tag(false)
                        Text("週一").tag(true)
                    }
                } label: {
                    PickerCapsule(text: settings.value.weekStartsOnMonday ? "週一" : "週日")
                }
                .buttonStyle(.plain)
            }
            Hairline()
            SettingsRow(label: "顯示農曆與節氣", icon: "moon") {
                Toggle("顯示農曆與節氣", isOn: settings.binding(\.showLunar))
                    .labelsHidden()
                    .tint(Theme.accent)
            }
        }
    }

    // MARK: 一般

    private var generalSection: some View {
        let usesDevice = settings.value.usesDeviceTimeZone
        let zoneName = TimeZoneSettingsScreen.name(of: settings.value.effectiveTimeZone(device: .current))
        let usesDeviceBinding = Binding(
            get: { settings.value.usesDeviceTimeZone },
            set: { on in
                settings.update { s in
                    s.usesDeviceTimeZone = on
                    // 第一次關掉時先帶入手機現在的時區，下面那一列才有東西可以顯示
                    if !on, s.timeZoneID == nil { s.timeZoneID = TimeZone.current.identifier }
                }
            }
        )
        return SectionCard(title: "一般") {
            Button {
                showAchievements = true
            } label: {
                VeggieRow(icon: "rosette", title: "成就", value: app.achievements.summary, accessory: .push)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("成就：已解鎖 \(app.achievements.count) 個，共 \(app.achievements.total) 個")
            .sheet(isPresented: $showAchievements) {
                AchievementsScreen()
            }
            Hairline()
            Menu {
                Picker(VeggieText.appearance, selection: $appearance) {
                    ForEach(Appearance.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
            } label: {
                // 系統選單，就地打開，不是下一頁，所以不畫「›」
                VeggieRow(icon: "circle.lefthalf.filled", title: VeggieText.appearance, value: appearance.title)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(VeggieText.appearance)：\(appearance.title)")
            Hairline()
            SettingsRow(label: "使用裝置時區", icon: "clock") {
                Toggle("使用裝置時區", isOn: usesDeviceBinding)
                    .labelsHidden()
                    .tint(Theme.accent)
            }
            Hairline()
            Button {
                showTimeZones = true
            } label: {
                VeggieRow(icon: "globe", title: "時區", value: zoneName, accessory: .push)
            }
            .buttonStyle(PressStyle())
            .disabled(usesDevice)
            .opacity(usesDevice ? 0.5 : 1)
            .accessibilityLabel("時區：\(zoneName)")
        }
        .onChange(of: appearance) { _, chosen in
            chosen.apply()
        }
    }

    // MARK: 天氣

    private var weatherSection: some View {
        let enabled = settings.value.weatherEnabled
        let city = WeatherCity.find(settings.value.weatherCityID)
        let weather = app.weather
        let today = app.forecast(for: app.vm.today)
        return SectionCard(title: "天氣") {
            SettingsRow(label: "顯示天氣", icon: "cloud.sun") {
                Toggle("顯示天氣", isOn: settings.binding(\.weatherEnabled))
                    .labelsHidden()
                    .tint(Theme.accent)
            }
            if enabled {
                Hairline()
                SettingsRow(label: "縣市", icon: "mappin.and.ellipse") {
                    Menu {
                        ForEach(WeatherCity.all) { item in
                            Button {
                                settings.update { $0.weatherCityID = item.id }
                            } label: {
                                if item.id == city?.id {
                                    Label(item.name, systemImage: "checkmark")
                                } else {
                                    Text(item.name)
                                }
                            }
                        }
                    } label: {
                        PickerCapsule(text: city?.name ?? "選擇縣市")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("縣市：\(city?.name ?? "還沒選")")
                }
            }
            if enabled, let city {
                Hairline()
                weatherStatus(city: city, today: today, weather: weather)
            }
        }
    }

    /// 天氣區下半：今天的天氣、上次更新的時間、抓不到的原因與「再試一次」、來源標示
    private func weatherStatus(city: WeatherCity, today: DayForecast?, weather: WeatherStore) -> some View {
        VStack(alignment: .leading, spacing: DT.Space.s1) {
            if let today {
                HStack(spacing: DT.Space.s2) {
                    Text("今天")
                        .dFont(DT.TypeScale.body)
                        .foregroundStyle(Theme.ink)
                    WeatherLine(forecast: today)
                }
            } else if weather.isLoading {
                Text("正在抓天氣…")
                    .dFont(DT.TypeScale.subheadline)
                    .foregroundStyle(Theme.sub)
            } else if weather.problem == nil {
                Text("還沒有今天的天氣。")
                    .dFont(DT.TypeScale.subheadline)
                    .foregroundStyle(Theme.sub)
            }
            if let cache = weather.cache, cache.cityID == city.id {
                Text("上次更新：" + WeatherRules.updatedText(cache.fetchedAt, now: Date(), calendar: app.vm.calendar))
                    .dFont(DT.TypeScale.footnote)
                    .foregroundStyle(Theme.sub)
            }
            if let problem = weather.problem {
                Text(problem)
                    .dFont(DT.TypeScale.footnote)
                    .foregroundStyle(Theme.destructive)
                Button {
                    Task { await weather.refresh(city: city) }
                } label: {
                    Text(weather.isLoading ? "正在抓…" : "再試一次")
                        .dFont(DT.TypeScale.callout)
                        .foregroundStyle(Theme.strong)
                        .frame(minHeight: DT.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .disabled(weather.isLoading)
            }
            if let cache = weather.cache, cache.cityID == city.id {
                WeatherCreditLink(credit: cache.credit)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, DT.Space.s2)
    }

    // MARK: 行事曆

    /// 行事曆的事（加入、移除、節日與預設類別、建立新的）和類別都收在第二頁，這裡兩列入口放同一張卡
    private var calendarSection: some View {
        let count = app.vm.shownCalendars.count
        return SectionCard(title: "行事曆") {
            Button {
                showManageCalendars = true
            } label: {
                VeggieRow(icon: "list.bullet", title: "管理行事曆", value: count == 0 ? "還沒加入" : "\(count) 本", accessory: .push)
            }
            .buttonStyle(PressStyle())
            Hairline()
            Button {
                showCategories = true
            } label: {
                VeggieRow(icon: "tag", title: "類別與顏色", accessory: .push)
            }
            .buttonStyle(PressStyle())
        }
    }

    // MARK: 倒數日

    @ViewBuilder
    private var countdownSection: some View {
        let ids = settings.value.countdowns
        if !ids.isEmpty {
            SectionCard(title: "倒數日", footer: countdownFooter) {
                ForEach(Array(ids.enumerated()), id: \.element) { index, id in
                    if index > 0 { Hairline() }
                    SettingsRow(label: app.store.title(forSeries: id) ?? "（找不到這個行程）") {
                        Button {
                            withAnimation(Theme.Motion.change) { _ = settings.toggleCountdown(id) }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Theme.sub)
                                .frame(width: DT.Size.touch, height: DT.Size.touch)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel("移出倒數日")
                    }
                }
            }
        }
    }

    /// 平常不放說明。只有退款之後超過上限、月曆上少了幾個的時候，才講它們去哪了
    private var countdownFooter: String? {
        guard settings.visibleCountdowns.count < settings.value.countdowns.count else { return nil }
        return "免費版在月曆上只顯示最上面 \(FullVersionAccess.freeCountdownLimit) 個，其餘留在這裡，解鎖完整版後會回來。"
    }

    // MARK: 購買

    private var purchaseSection: some View {
        let purchase = app.purchase
        return VStack(alignment: .leading, spacing: DT.Space.s2) {
            SectionCard(title: "購買") {
                Button {
                    showFullVersion = true
                } label: {
                    VeggieRow(
                        icon: "sparkles",
                        title: "蒜日子完整版",
                        value: purchase.isUnlocked ? "已解鎖" : nil,
                        accessory: .push
                    )
                }
                .buttonStyle(PressStyle())
                Hairline()
                // 只是多一個入口，做的事跟完整版頁上的「恢復購買」一樣；「買了沒」還是 PurchaseStore 在算
                Button {
                    Task { await purchase.restore() }
                } label: {
                    VeggieRow(icon: "arrow.clockwise", title: VeggieText.restore, value: purchase.isBusy ? "恢復中…" : nil)
                }
                .buttonStyle(PressStyle())
                .disabled(purchase.isBusy)
            }
            if let message = purchase.message {
                Text(message)
                    .dFont(DT.TypeScale.footnote)
                    .foregroundStyle(purchase.messageIsProblem ? Theme.destructive : Theme.sub)
                    .padding(.horizontal, DT.Space.s4)
            }
        }
    }

    // MARK: 支援

    /// 意見回饋、評分、分享。設定檔沒填的那一列不出現；三列都沒有就整區不出現。
    @ViewBuilder
    private var supportSection: some View {
        if config.supportEmail != nil || config.appStoreURL != nil {
            SectionCard(title: "支援") {
                if let email = config.supportEmail {
                    Button {
                        if Feedback.canUseMailSheet {
                            showMail = true
                        } else if let url = Feedback.mailtoURL(to: email) {
                            openURL(url)
                        }
                    } label: {
                        VeggieRow(icon: "envelope", title: VeggieText.feedback, accessory: .push)
                    }
                    .buttonStyle(PressStyle())
                    .sheet(isPresented: $showMail) {
                        FeedbackMailView(recipient: email) { showMail = false }
                            .ignoresSafeArea()
                    }
                }
                if let reviewURL = config.writeReviewURL, let storeURL = config.appStoreURL {
                    if config.supportEmail != nil { Hairline() }
                    Link(destination: reviewURL) {
                        VeggieRow(icon: "star", title: VeggieText.rate, accessory: .external)
                    }
                    .buttonStyle(PressStyle())
                    Hairline()
                    // 指定面板頂端的圖和名字：不指定的話面板自己去抓 App Store 頁，抓不到只剩一串網址
                    ShareLink(
                        item: storeURL,
                        message: Text("我在用\(config.name)：\(config.tagline)"),
                        preview: SharePreview(config.name, image: Image("AppLogo"))
                    ) {
                        VeggieRow(icon: "square.and.arrow.up", title: VeggieText.share, accessory: .external)
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }

    // MARK: 關於

    private var aboutSection: some View {
        SectionCard(title: "關於") {
            if !VeggieApp.others.isEmpty {
                Button {
                    showFamily = true
                } label: {
                    VeggieRow(icon: "leaf", title: VeggieText.family, accessory: .push)
                }
                .buttonStyle(PressStyle())
            }
            if let url = config.privacyURL {
                if !VeggieApp.others.isEmpty { Hairline() }
                Link(destination: url) {
                    VeggieRow(icon: "hand.raised", title: VeggieText.privacy, accessory: .external)
                }
                .buttonStyle(PressStyle())
            }
        }
    }
}

/// 設定的第二頁：類別的名稱、顏色、優先
struct CategorySettingsScreen: View {
    @Environment(AppModel.self) private var app

    @State private var showFullVersion = false

    private var settings: SettingsStore { app.settings }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DT.Space.s6) {
                Text("類別與顏色")
                    .dFont(DT.TypeScale.largeTitle)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                if let message = settings.errorMessage {
                    Text(message).dFont(DT.TypeScale.footnote).foregroundStyle(Theme.destructive)
                }
                categorySection
            }
            .padding(.horizontal, DT.Size.screenMargin)
            .padding(.top, DT.Space.s4)
            .padding(.bottom, DT.Space.s8)
        }
        .background(Theme.bg.ignoresSafeArea())
        .tint(Theme.accent)
        // 碰到鎖頭也往右推，返回回到這一頁；不再疊一張彈出頁
        .navigationDestination(isPresented: $showFullVersion) {
            FullVersionSheet(reason: .categoryColor, showsDone: false)
        }
    }

    private var categorySection: some View {
        let categories = settings.value.categories
        return SectionCard(
            title: nil,
            footer: "點左邊的圓圈改顏色，點名稱可以改字。前四個顏色會跟著主題換。開啟「優先」的類別，在同一天有多件事時會優先當主事件。類別至少要留一個。"
        ) {
            ForEach(Array(categories.enumerated()), id: \.element.id) { index, cat in
                if index > 0 { Hairline() }
                CategoryRow(
                    settings: settings,
                    categoryID: cat.id,
                    canDelete: categories.count > 1,
                    // 驗到購買之後這一列要重畫，所以多讀一次畫面看得到變化的那個值
                    canUseCustomColor: app.purchase.isUnlocked && settings.canUseCustomCategoryColor,
                    needFullVersion: { showFullVersion = true }
                )
            }
            Hairline()
            Button {
                withAnimation(Theme.Motion.change) {
                    settings.update {
                        // 新類別先用第一個預設色，會跟著主題換
                        let hex = FullVersionAccess.presetCategoryHexes.first ?? AppSettings.defaultCategories[0].colorHex
                        $0.categories.append(EventCategory(id: UUID().uuidString, name: "新類別", colorHex: hex))
                    }
                }
            } label: {
                Text("新增類別")
                    .dFont(DT.TypeScale.body)
                    .foregroundStyle(Theme.strong)
                    .frame(maxWidth: .infinity, minHeight: DT.Size.row, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
        }
    }
}

/// 設定的第二頁：選主題。點一款就換，整個 app 立刻跟著變。
struct ThemeSettingsScreen: View {
    @Environment(AppModel.self) private var app

    private var settings: SettingsStore { app.settings }
    private var purchase: PurchaseStore { app.purchase }

    private var footer: String {
        let base = "深色、淺色跟著 iPhone 的外觀設定。你自己改過顏色的類別不會跟著主題換。"
        if purchase.isUnlocked { return base }
        return "上鎖的主題可以點一下試看，離開這一頁就會換回原本那款。" + base
    }

    /// 預覽用的那一週，進這一頁時算一次
    @State private var previewWeek: WeekModel?

    var body: some View {
        VStack(spacing: 0) {
            // 這一段不跟著捲：點列表最下面那幾款時，也要看得到預覽換色
            VStack(alignment: .leading, spacing: DT.Space.s4) {
                Text("主題")
                    .dFont(DT.TypeScale.largeTitle)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                if let previewWeek { preview(previewWeek) }
            }
            .padding(.horizontal, DT.Size.screenMargin)
            .padding(.top, DT.Space.s4)
            .padding(.bottom, DT.Space.s3)
            themeList
        }
        .background(Theme.bg.ignoresSafeArea())
        .tint(Theme.accent)
        .onAppear { previewWeek = app.vm.themePreviewWeek() }
        .task { await purchase.loadProduct() }
        // 試看只在這一頁有效，離開（按返回、左緣滑回、關掉整個設定）就換回去
        .onDisappear {
            endPreviewUnlessBuying(purchase) { settings.endThemePreview() }
        }
    }

    /// 一週的月曆，套著現在這款主題（試看中就是試看那款）。只是樣子，點不到。
    private func preview(_ week: WeekModel) -> some View {
        VStack(alignment: .trailing, spacing: DT.Space.s1) {
            HStack(spacing: Theme.Grid.gap) {
                ForEach(week.days) { day in
                    Text(app.vm.dow(day.date))
                        .dFont(DT.TypeScale.caption)
                        .foregroundStyle(Theme.sub)
                        .frame(maxWidth: .infinity)
                }
            }
            ExpandedWeek(
                vm: app.vm,
                week: week,
                showAll: true,
                actions: CalendarActions(open: { _ in }, add: { _ in }, shortName: { _ in }, needFullVersion: { _ in })
            )
            Text("範例行程")
                .dFont(DT.TypeScale.caption)
                .foregroundStyle(Theme.sub)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("主題預覽：用範例行程畫的一週月曆，會跟著你點的主題換色")
    }

    private var themeList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DT.Space.s6) {
                if let message = settings.errorMessage {
                    Text(message).dFont(DT.TypeScale.footnote).foregroundStyle(Theme.destructive)
                }
                SectionCard(footer: footer) {
                    ForEach(Array(ThemePalette.all.enumerated()), id: \.element.id) { index, palette in
                        if index > 0 { Hairline() }
                        ThemeRow(
                            palette: palette,
                            isSelected: palette.id == Theme.current.id,
                            isLocked: !ThemeAccess.canApply(palette.id, isUnlocked: purchase.isUnlocked)
                        ) {
                            pick(palette.id)
                        }
                    }
                }
                FullVersionOffer(buy: buy)
            }
            .padding(.horizontal, DT.Size.screenMargin)
            .padding(.top, DT.Space.s2)
            .padding(.bottom, DT.Space.s8)
        }
    }

    /// 買了或免費的直接套用；沒買的付費款只試看
    private func pick(_ id: String) {
        if !settings.selectTheme(id) {
            settings.previewTheme(id)
        }
    }

    private func buy() {
        // 付款視窗跳出來時這一頁可能先收到離開通知，所以先記下正在試看哪一款
        let wanted = settings.previewThemeID
        Task {
            guard await purchase.purchase() else { return }
            if let wanted { settings.selectTheme(wanted) }
        }
    }
}

/// 設定的第二頁：選月曆樣式。上面一塊範例月曆照選的樣式畫一整個月（五週）；下面四種樣式橫排成一列。
/// 付費的兩種可以先試看，離開這一頁就換回去。
struct DisplayModeSettingsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var typeSize

    /// 預覽用的五週，進這一頁時算一次
    @State private var previewWeeks: [WeekModel] = []
    /// 每種樣式的範例月曆照原尺寸排起來有多高，用來算要縮多少才整個月放得進預覽框
    @State private var naturalHeights: [DisplayMode: CGFloat] = [:]

    private var settings: SettingsStore { app.settings }
    private var purchase: PurchaseStore { app.purchase }
    private var current: DisplayMode { settings.effectiveMode }

    /// 預覽框佔這一頁看得到的高度的比例。2026-12-13 多米：選項改橫的，上面才放得下一整個月
    private let previewShare: CGFloat = 0.58

    var body: some View {
        // 買過的人這頁一屏放得下；沒買的下面多一塊購買說明，整頁一起捲
        ScrollView {
            VStack(alignment: .leading, spacing: DT.Space.s4) {
                Text("月曆樣式")
                    .dFont(DT.TypeScale.largeTitle)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                if !previewWeeks.isEmpty { preview(previewWeeks) }
                modePicker
                // 已經買了就不用再看購買說明
                if !purchase.isUnlocked {
                    FullVersionOffer {
                        // 付款視窗跳出來時這一頁可能先收到離開通知，所以先記下正在試看哪一種
                        let wanted = settings.previewingMode
                        Task {
                            guard await purchase.purchase() else { return }
                            if let wanted { settings.selectMode(wanted) }
                        }
                    }
                    .padding(.top, DT.Space.s2)
                }
            }
            .padding(.horizontal, DT.Size.screenMargin)
            .padding(.top, DT.Space.s4)
            .padding(.bottom, DT.Space.s8)
        }
        .background(Theme.bg.ignoresSafeArea())
        .tint(Theme.accent)
        .onAppear { previewWeeks = app.vm.modePreviewMonth() }
        .task { await purchase.loadProduct() }
        // 試看只在這一頁有效，離開（按返回、左緣滑回、關掉整個設定）就換回去
        .onDisappear {
            endPreviewUnlessBuying(purchase) { settings.endModePreview() }
        }
    }

    /// 每種樣式一句說明
    private func caption(for mode: DisplayMode) -> String {
        switch mode {
        case .flex: return "每件事都寫出來，那一週跟著長高。"
        case .list: return "小月曆用顏色標出哪天有事，下面列出接下來的行程。"
        case .strips: return "沒事的日子縮窄，有事的撐開。"
        case .head: return "每天只寫最重要的一件，其他用小色塊。"
        }
    }

    /// 買了或免費的直接套用；沒買的付費樣式只試看
    private func pick(_ mode: DisplayMode) {
        if !settings.selectMode(mode) {
            settings.previewMode(mode)
        }
    }

    /// 四種樣式橫排一列，下面一行寫選中那一種的說明。
    /// 字放到很大時一列只放兩格，其他的往左滑。
    private var modePicker: some View {
        VStack(alignment: .leading, spacing: DT.Space.s2) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DT.Space.s2) {
                    ForEach(DisplayMode.allCases, id: \.self) { mode in
                        tile(mode)
                            .containerRelativeFrame(
                                .horizontal,
                                count: typeSize.isAccessibilitySize ? 2 : DisplayMode.allCases.count,
                                spacing: DT.Space.s2
                            )
                    }
                }
            }
            .scrollClipDisabled()
            Text(caption(for: current))
                .dFont(DT.TypeScale.footnote)
                .foregroundStyle(Theme.sub)
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(nil, value: current)
                .accessibilityHidden(true)
        }
        .padding(.top, DT.Space.s1)
    }

    /// 一格樣式：名字，下面是狀態（選中打勾、沒買的鎖頭、試看中）。選中的那格描主色的邊。
    private func tile(_ mode: DisplayMode) -> some View {
        let isSelected = mode == current
        let isLocked = !FullVersionAccess.canApply(mode, isUnlocked: purchase.isUnlocked)
        let shape = RoundedRectangle(cornerRadius: DT.Radius.lg)
        return Button {
            pick(mode)
        } label: {
            VStack(spacing: DT.Space.s1) {
                Text(mode.label)
                    .dFont(DT.TypeScale.headline)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                tileStatus(isSelected: isSelected, isLocked: isLocked)
                    .frame(height: 18)
            }
            .padding(.horizontal, DT.Space.s1)
            .padding(.vertical, DT.Space.s3)
            .frame(maxWidth: .infinity, minHeight: DT.Size.row)
            .background(shape.fill(Theme.card))
            .overlay(shape.strokeBorder(isSelected ? Theme.accent : Theme.separator,
                                        lineWidth: isSelected ? 2 : DT.Size.hairline))
            .contentShape(shape)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(mode.label)，\(caption(for: mode))\(isLocked ? "，未解鎖" : "")\(isLocked && isSelected ? "，試看中" : "")")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func tileStatus(isSelected: Bool, isLocked: Bool) -> some View {
        if isLocked && isSelected {
            Text("試看中")
                .dFont(DT.TypeScale.caption)
                .foregroundStyle(Theme.strong)
        } else if isLocked {
            Image(systemName: "lock.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.sub)
        } else {
            Image(systemName: "checkmark")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.accent)
                .opacity(isSelected ? 1 : 0)
        }
    }

    /// 五週的範例月曆，照現在選的（或試看中的）樣式畫。只是樣子，點不到。
    /// 預覽框固定高度（這一頁看得到的高度的一部分），換樣式時下面那一列才不會跳。
    /// 每種樣式先照原尺寸排一次量高度，放不進框就整塊等比例縮小，一整個月都看得到。
    private func preview(_ weeks: [WeekModel]) -> some View {
        VStack(alignment: .trailing, spacing: DT.Space.s1) {
            GeometryReader { box in
                ZStack(alignment: .top) {
                    ForEach(DisplayMode.allCases, id: \.self) { mode in
                        fitted(mode, weeks: weeks, box: box.size)
                            .opacity(mode == current ? 1 : 0)
                    }
                }
                .frame(width: box.size.width, height: box.size.height, alignment: .top)
            }
            .containerRelativeFrame(.vertical) { length, _ in length * previewShare }
            .clipped()
            // 位置都不動，只有舊的淡出、新的淡入
            .animation(Theme.Motion.change, value: current)
            Text("範例行程")
                .dFont(DT.TypeScale.caption)
                .foregroundStyle(Theme.sub)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("月曆樣式預覽：用範例行程畫的五週月曆，會跟著你點的樣式換")
    }

    /// 一種樣式的整月範例縮到放得進預覽框。
    /// 縮小時先把寬度放大同樣的倍數再排，縮完剛好是框的寬，不會變成中間一條窄窄的。
    /// 量高度用另一份照框寬排的、看不到的，這樣量到的數字不會因為縮放又變，不會來回跳。
    private func fitted(_ mode: DisplayMode, weeks: [WeekModel], box: CGSize) -> some View {
        let natural = naturalHeights[mode] ?? 0
        let scale = natural > box.height && natural > 0 ? box.height / natural : 1
        return modeSample(mode, weeks: weeks)
            .frame(width: box.width / scale)
            .fixedSize(horizontal: false, vertical: true)
            .scaleEffect(scale, anchor: .top)
            .frame(width: box.width, height: box.height, alignment: .top)
            .background(alignment: .top) {
                modeSample(mode, weeks: weeks)
                    .frame(width: box.width)
                    .fixedSize(horizontal: false, vertical: true)
                    .hidden()
                    .background {
                        GeometryReader { measured in
                            Color.clear
                                .onAppear { naturalHeights[mode] = measured.size.height }
                                .onChange(of: measured.size.height) { _, height in naturalHeights[mode] = height }
                        }
                    }
            }
    }

    /// 某一種樣式的範例月曆：上面星期幾，下面五週
    @ViewBuilder
    private func modeSample(_ mode: DisplayMode, weeks: [WeekModel]) -> some View {
        let noActions = CalendarActions(open: { _ in }, add: { _ in }, shortName: { _ in }, needFullVersion: { _ in })
        switch mode {
        case .list:
            // 清單樣式是小月曆加下面的行程卡：畫五週的小月曆，再接三張「接下來」
            VStack(alignment: .leading, spacing: DT.Space.s2) {
                VStack(spacing: DT.Space.s1) {
                    weekdayHeader(spacing: 0)
                    ForEach(weeks) { week in
                        HStack(spacing: 0) {
                            ForEach(Array(week.days.enumerated()), id: \.element.id) { col, day in
                                MiniCell(vm: app.vm, week: week, col: col, day: day)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
                .padding(.vertical, DT.Space.s3)
                .background(RoundedRectangle(cornerRadius: DT.Radius.xl).fill(Theme.card))
                Text("接下來")
                    .dFont(DT.TypeScale.headline)
                    .foregroundStyle(Theme.ink)
                    .padding(.top, DT.Space.s1)
                    .padding(.horizontal, DT.Space.s1)
                ForEach(app.vm.themePreviewUpcoming(in: weeks)) { card in
                    UpcomingCardView(vm: app.vm, card: card)
                }
            }
        default:
            // 跟月曆一樣：週條每週都是條；另外兩種過去的或沒事的週收成一行
            VStack(spacing: DT.Space.s2) {
                weekdayHeader(spacing: Theme.Grid.gap)
                ForEach(weeks) { week in
                    if mode == .strips {
                        StripWeek(vm: app.vm, week: week, actions: noActions)
                    } else if week.isCollapsed {
                        CollapsedWeek(vm: app.vm, week: week, actions: noActions)
                    } else {
                        ExpandedWeek(vm: app.vm, week: week, showAll: mode == .flex, actions: noActions)
                    }
                }
            }
        }
    }

    private func weekdayHeader(spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            ForEach(app.vm.weekdaySymbols, id: \.self) { symbol in
                Text(symbol).dFont(DT.TypeScale.caption).foregroundStyle(Theme.sub).frame(maxWidth: .infinity)
            }
        }
    }
}

/// 主題頁、月曆樣式頁離開時，把試看換回原本那款。
/// 購買進行中先不換：付款視窗跳出來時頁面可能先收到離開通知，這時換回去，付錢的人會看到畫面閃回原本那款。
/// 等購買跑完才換：買成功時頁面上的購買鈕已經正式套用、試看也清掉了，這裡再換是空做；沒買成就照規則換回去。
@MainActor
private func endPreviewUnlessBuying(_ purchase: PurchaseStore, end: @escaping @MainActor () -> Void) {
    guard purchase.isBusy else {
        end()
        return
    }
    // 多久看一次購買跑完了沒；比人眼察覺得到的延遲短就好
    let checkEvery: Duration = .milliseconds(300)
    Task { @MainActor in
        while purchase.isBusy {
            do {
                try await Task.sleep(for: checkEvery)
            } catch {
                // 沒有人會取消這個工作；真的被取消就不等了，直接換回去，倒向「沒買」那一邊
                break
            }
        }
        end()
    }
}

/// 主題選擇頁的一列：那款主題的底色與主色、名稱、四個類別色。使用中的打勾，沒買的有鎖頭，試看中的寫「試看中」。
struct ThemeRow: View {
    let palette: ThemePalette
    let isSelected: Bool
    let isLocked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DT.Space.s3) {
                RoundedRectangle(cornerRadius: DT.Radius.md)
                    .fill(palette.bg)
                    .overlay(
                        RoundedRectangle(cornerRadius: DT.Radius.md)
                            .strokeBorder(palette.separator, lineWidth: DT.Size.hairline)
                    )
                    .overlay(Circle().fill(palette.accent).frame(width: 22, height: 22))
                    .frame(width: DT.Size.touch, height: DT.Size.touch)
                VStack(alignment: .leading, spacing: 2) {
                    Text(palette.name)
                        .dFont(DT.TypeScale.headline)
                        .foregroundStyle(Theme.ink)
                    Text(palette.note)
                        .dFont(DT.TypeScale.footnote)
                        .foregroundStyle(Theme.sub)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: Theme.Grid.gap) {
                    ForEach(Array(palette.categoryColors.enumerated()), id: \.offset) { _, color in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(color)
                            .frame(width: Theme.Grid.square, height: Theme.Grid.square)
                    }
                }
                status
            }
            .padding(.vertical, DT.Space.s2)
            .frame(minHeight: DT.Size.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(palette.name)，\(palette.note)\(isLocked ? "，未解鎖" : "")\(isLocked && isSelected ? "，試看中" : "")")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var status: some View {
        if isLocked && isSelected {
            Text("試看中")
                .dFont(DT.TypeScale.footnote)
                .foregroundStyle(Theme.strong)
        } else if isLocked {
            Image(systemName: "lock.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.sub)
                .frame(width: 20)
        } else {
            Image(systemName: "checkmark")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.accent)
                .frame(width: 20)
                .opacity(isSelected ? 1 : 0)
        }
    }
}

/// 設定列：左邊標題，右邊放開關、選單或文字。列本身保持中性。
struct SettingsRow<Trailing: View>: View {
    let label: String
    var icon: String?
    var dotColor: Color?
    let trailing: Trailing

    init(label: String, icon: String? = nil, dotColor: Color? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.label = label
        self.icon = icon
        self.dotColor = dotColor
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: DT.Space.s3) {
            if let icon {
                VeggieRowIcon(systemName: icon)
            }
            if let dotColor {
                Circle().fill(dotColor).frame(width: Theme.Grid.square, height: Theme.Grid.square)
            }
            Text(label)
                .dFont(DT.TypeScale.body)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(.vertical, DT.Space.s2)
        .frame(minHeight: DT.Size.row)
    }
}

/// 一本行事曆右邊的膠囊：寫它的預設類別，點了直接選；選「節日」就變成日期下的小字。
struct CalendarRoleMenu: View {
    let settings: SettingsStore
    let calendar: EKCalendar

    static let holidayTag = "__holiday__"

    /// 這本行事曆現在的角色：某個類別的識別碼，或是節日。
    /// 沒指定過的歸到預設那一類，跟 Classifier 的規則一致：有「行程」就是行程，否則第一個。
    static func tag(for calendarID: String, in s: AppSettings) -> String {
        if s.holidayCalendarIDs.contains(calendarID) { return holidayTag }
        if let cat = s.calendarCategory[calendarID], s.categories.contains(where: { $0.id == cat }) { return cat }
        return s.category(id: AppSettings.fallbackCategoryID).id
    }

    static func text(for tag: String, in s: AppSettings) -> String {
        tag == holidayTag ? "節日" : s.category(id: tag).name
    }

    private var role: Binding<String> {
        let id = calendar.calendarIdentifier
        return Binding(
            get: { Self.tag(for: id, in: settings.value) },
            set: { tag in
                settings.update { s in
                    s.holidayCalendarIDs.remove(id)
                    s.calendarCategory.removeValue(forKey: id)
                    if tag == Self.holidayTag {
                        s.holidayCalendarIDs.insert(id)
                    } else {
                        s.calendarCategory[id] = tag
                    }
                }
            }
        )
    }

    var body: some View {
        let s = settings.value
        let text = Self.text(for: Self.tag(for: calendar.calendarIdentifier, in: s), in: s)
        Menu {
            Picker(calendar.title, selection: role) {
                ForEach(s.categories) { cat in
                    Text(cat.name).tag(cat.id)
                }
                Text("節日（日期下的小字）").tag(Self.holidayTag)
            }
        } label: {
            PickerCapsule(text: text)
        }
        // 放在清單的一列裡：只有膠囊本身點得到，不會整列都變成按鈕
        .buttonStyle(.borderless)
        .accessibilityLabel("\(calendar.title)的預設類別：\(text)")
    }
}

/// 設定的第二頁：選時區。上面可以打字找（城市、時區名稱都找得到）。
struct TimeZoneSettingsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    /// 清單上的一列
    struct Item: Identifiable {
        let id: String
        let city: String
        let name: String
        let offset: String
        let seconds: Int
    }

    @State private var items: [Item] = []
    @State private var keyword = ""

    private static let locale = Locale(identifier: "zh_Hant_TW")

    /// 「台北標準時間」這種名稱；手機給不出來就用時區代號
    static func name(of zone: TimeZone) -> String {
        zone.localizedName(for: .standard, locale: locale) ?? zone.identifier
    }

    /// 「GMT+8」「GMT+5:30」
    static func offsetText(seconds: Int) -> String {
        let sign = seconds < 0 ? "-" : "+"
        let minutes = abs(seconds) / 60
        let rest = minutes % 60
        return "GMT\(sign)\(minutes / 60)" + (rest == 0 ? "" : String(format: ":%02d", rest))
    }

    private var shown: [Item] {
        let key = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return items }
        return items.filter {
            $0.city.localizedCaseInsensitiveContains(key)
                || $0.name.localizedCaseInsensitiveContains(key)
                || $0.id.localizedCaseInsensitiveContains(key)
        }
    }

    var body: some View {
        let currentID = app.settings.value.effectiveTimeZone(device: .current).identifier
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: DT.Space.s4) {
                Text("時區")
                    .dFont(DT.TypeScale.largeTitle)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                TextField("找城市或時區，例如：東京", text: $keyword)
                    .dFont(DT.TypeScale.body)
                    .foregroundStyle(Theme.ink)
                    .autocorrectionDisabled()
                    .padding(.horizontal, DT.Space.s4)
                    .frame(minHeight: DT.Size.field)
                    .background(RoundedRectangle(cornerRadius: DT.Radius.lg).fill(Theme.card))
            }
            .padding(.horizontal, DT.Size.screenMargin)
            .padding(.top, DT.Space.s4)
            .padding(.bottom, DT.Space.s3)
            ScrollView {
                LazyVStack(spacing: 0) {
                    if shown.isEmpty, !items.isEmpty {
                        Text("找不到「\(keyword)」。試試城市的名字。")
                            .dFont(DT.TypeScale.subheadline)
                            .foregroundStyle(Theme.sub)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, DT.Space.s4)
                    }
                    ForEach(shown) { item in
                        Button {
                            app.settings.update { $0.timeZoneID = item.id }
                            dismiss()
                        } label: {
                            HStack(spacing: DT.Space.s3) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.city)
                                        .dFont(DT.TypeScale.body)
                                        .foregroundStyle(Theme.ink)
                                    Text("\(item.name) · \(item.offset)")
                                        .dFont(DT.TypeScale.footnote)
                                        .foregroundStyle(Theme.sub)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Image(systemName: "checkmark")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(Theme.accent)
                                    .opacity(item.id == currentID ? 1 : 0)
                            }
                            .padding(.vertical, DT.Space.s2)
                            .frame(minHeight: DT.Size.row)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel("\(item.city)，\(item.name)，\(item.offset)")
                        .accessibilityAddTraits(item.id == currentID ? .isSelected : [])
                        Hairline()
                    }
                }
                .padding(.horizontal, DT.Size.screenMargin)
                .padding(.bottom, DT.Space.s8)
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .tint(Theme.accent)
        .onAppear { if items.isEmpty { items = Self.loadItems() } }
    }

    /// 手機認得的所有時區，照離 GMT 多遠排，同一個時差的照城市名排
    private static func loadItems() -> [Item] {
        // 城市的中文名要靠日期格式的「VVV」取，TimeZone 自己給不出來
        let cityFormatter = DateFormatter()
        cityFormatter.locale = locale
        cityFormatter.dateFormat = "VVV"
        let now = Date()
        return TimeZone.knownTimeZoneIdentifiers
            .compactMap { id -> Item? in
                guard let zone = TimeZone(identifier: id) else { return nil }
                cityFormatter.timeZone = zone
                let seconds = zone.secondsFromGMT(for: now)
                return Item(
                    id: id,
                    city: cityFormatter.string(from: now),
                    name: name(of: zone),
                    offset: offsetText(seconds: seconds),
                    seconds: seconds
                )
            }
            .sorted { a, b in
                if a.seconds != b.seconds { return a.seconds < b.seconds }
                return a.city.localizedStandardCompare(b.city) == .orderedAscending
            }
    }
}

/// 設定的第二頁：行事曆的事都在這一頁。
/// 已加入的可以拖著排順序、移除、指定節日或預設類別；下面把移除的加回來，或建立一本新的。
struct ManageCalendarsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    /// 從月曆單獨彈出來時右上放「完成」；從設定往右推進來時不放，離開用左上的返回
    var showsDone = true

    @State private var newName = ""
    @State private var newColor = Theme.accent
    /// 建立之後要給使用者看的那句話，以及它是不是壞消息
    @State private var createMessage: String?
    @State private var createFailed = false

    private var settings: SettingsStore { app.settings }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: DT.Space.s4) {
                if showsDone {
                    HStack {
                        Spacer()
                        PillTextButton(title: "完成") { dismiss() }
                    }
                }
                Text("管理行事曆")
                    .dFont(DT.TypeScale.largeTitle)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                if let message = settings.errorMessage {
                    Text(message).dFont(DT.TypeScale.footnote).foregroundStyle(Theme.destructive)
                }
            }
            .padding(.horizontal, DT.Size.screenMargin)
            .padding(.top, DT.Space.s4)
            .padding(.bottom, DT.Space.s2)
            List {
                shownSection
                removedSection
                createSection
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
        }
        .background(Theme.bg.ignoresSafeArea())
        .tint(Theme.accent)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .dFont(DT.TypeScale.title3)
            .foregroundStyle(Theme.ink)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }

    /// 色點、名稱、底下一行帳號
    private func nameBlock(_ cal: EKCalendar) -> some View {
        HStack(spacing: DT.Space.s3) {
            Circle()
                .fill(Color(cgColor: cal.cgColor))
                .frame(width: Theme.Grid.square, height: Theme.Grid.square)
            VStack(alignment: .leading, spacing: 2) {
                Text(cal.title)
                    .dFont(DT.TypeScale.body)
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.leading)
                if let account = cal.source?.title, !account.isEmpty {
                    Text(account)
                        .dFont(DT.TypeScale.footnote)
                        .foregroundStyle(Theme.sub)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: 已加入的：移除、節日與預設類別

    private var shownSection: some View {
        let shown = app.vm.shownCalendars
        return Section {
            if shown.isEmpty {
                Text(app.store.calendars.isEmpty ? "這支手機還沒有任何行事曆" : "還沒有加入任何行事曆")
                    .dFont(DT.TypeScale.body)
                    .foregroundStyle(Theme.sub)
                    .listRowBackground(Theme.card)
            }
            ForEach(shown, id: \.calendarIdentifier) { cal in
                HStack(spacing: DT.Space.s2) {
                    // 移除只是不在蒜日子顯示，下面那一區馬上加得回來，所以不另外問
                    Button {
                        withAnimation(Theme.Motion.change) {
                            settings.update { $0.hiddenCalendarIDs.insert(cal.calendarIdentifier) }
                        }
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .font(.system(size: 22, weight: .regular))
                            .foregroundStyle(Theme.destructive)
                            .frame(width: DT.Size.touch, height: DT.Size.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("從蒜日子移除 \(cal.title)")
                    nameBlock(cal)
                    CalendarRoleMenu(settings: settings, calendar: cal)
                }
                .listRowBackground(Theme.card)
            }
        } header: {
            sectionTitle("已加入的")
        }
    }

    // MARK: 還沒加入的：加回來

    private var removedSection: some View {
        let removed = app.vm.removedCalendars
        return Section {
            if removed.isEmpty {
                Text("手機上的行事曆都已經加入了")
                    .dFont(DT.TypeScale.body)
                    .foregroundStyle(Theme.sub)
                    .listRowBackground(Theme.card)
            }
            ForEach(removed, id: \.calendarIdentifier) { cal in
                Button {
                    withAnimation(Theme.Motion.change) {
                        settings.update { $0.hiddenCalendarIDs.remove(cal.calendarIdentifier) }
                    }
                } label: {
                    HStack(spacing: DT.Space.s3) {
                        nameBlock(cal)
                        Image(systemName: "plus.circle")
                            .font(.system(size: 20, weight: .regular))
                            .foregroundStyle(Theme.accent)
                    }
                    .frame(minHeight: DT.Size.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("加入 \(cal.title)")
                .listRowBackground(Theme.card)
            }
        } header: {
            sectionTitle("手機上還沒加入的")
        }
    }

    // MARK: 建立一本新的

    private var createSection: some View {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        return Section {
            TextField("名稱", text: $newName)
                .dFont(DT.TypeScale.body)
                .foregroundStyle(Theme.ink)
                .submitLabel(.done)
                .listRowBackground(Theme.card)
            HStack {
                Text("顏色")
                    .dFont(DT.TypeScale.body)
                    .foregroundStyle(Theme.ink)
                Spacer()
                ColorPicker("顏色", selection: $newColor, supportsOpacity: false)
                    .labelsHidden()
                    .frame(minWidth: DT.Size.touch, minHeight: DT.Size.touch)
            }
            .listRowBackground(Theme.card)
            Button {
                let problem = app.store.createCalendar(title: name, color: UIColor(newColor).cgColor)
                createFailed = problem != nil
                createMessage = problem ?? "已建立「\(name)」，上面的清單就看得到。"
                if problem == nil { newName = "" }
            } label: {
                Text("建立")
                    .dFont(DT.TypeScale.headline)
                    .foregroundStyle(Theme.strong)
                    .frame(maxWidth: .infinity, minHeight: DT.Size.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(name.isEmpty)
            .opacity(name.isEmpty ? 0.5 : 1)
            .listRowBackground(Theme.card)
        } header: {
            sectionTitle("建立新的行事曆")
        } footer: {
            // 只留建立之後的結果（成功或原因），沒有常駐的說明
            if let createMessage {
                Text(createMessage)
                    .dFont(DT.TypeScale.footnote)
                    .foregroundStyle(createFailed ? Theme.destructive : Theme.strong)
            }
        }
    }
}

struct CategoryRow: View {
    let settings: SettingsStore
    let categoryID: String
    let canDelete: Bool
    let canUseCustomColor: Bool
    let needFullVersion: () -> Void

    /// 選色的那一排有沒有打開
    @State private var showColors = false
    /// 選色那一排每個色點的大小
    private static let swatch: CGFloat = 28

    private var colorHex: String {
        index.map { settings.value.categories[$0].colorHex } ?? ""
    }

    private var index: Int? {
        settings.value.categories.firstIndex { $0.id == categoryID }
    }

    private func change(_ edit: @escaping (inout EventCategory) -> Void) {
        settings.update { s in
            if let i = s.categories.firstIndex(where: { $0.id == categoryID }) { edit(&s.categories[i]) }
        }
    }

    private var name: Binding<String> {
        Binding(
            get: { index.map { settings.value.categories[$0].name } ?? "" },
            set: { v in change { $0.name = v } }
        )
    }

    private var color: Binding<Color> {
        Binding(
            get: { index.map { Theme.category(hex: settings.value.categories[$0].colorHex).fill } ?? Theme.sub },
            set: { v in change { $0.colorHex = v.hexString } }
        )
    }

    private var priority: Binding<Bool> {
        Binding(
            get: { index.map { settings.value.categories[$0].isPriority } ?? false },
            set: { v in change { $0.isPriority = v } }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            mainRow
            if showColors { colorRow }
        }
        .padding(.vertical, DT.Space.s1)
    }

    /// 選色：先列預設的幾色（會跟著主題換），最後是自訂顏色。沒買的人自訂那一格是鎖頭。
    private var colorRow: some View {
        HStack(spacing: DT.Space.s1) {
            ForEach(FullVersionAccess.presetCategoryHexes, id: \.self) { hex in
                let isCurrent = hex.caseInsensitiveCompare(colorHex) == .orderedSame
                Button {
                    change { $0.colorHex = hex }
                } label: {
                    Circle()
                        .fill(Theme.category(hex: hex).fill)
                        .frame(width: Self.swatch, height: Self.swatch)
                        .overlay {
                            if isCurrent {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(Theme.category(hex: hex).on)
                            }
                        }
                        .frame(width: DT.Size.touch, height: DT.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("預設顏色")
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
            }
            Spacer(minLength: 0)
            if canUseCustomColor {
                ColorPicker("自訂顏色", selection: color, supportsOpacity: false)
                    .labelsHidden()
                    .frame(minWidth: DT.Size.touch, minHeight: DT.Size.touch)
            } else {
                Button(action: needFullVersion) {
                    HStack(spacing: DT.Space.s1) {
                        Image(systemName: "lock.fill").font(.system(size: 13, weight: .semibold))
                        Text("自訂顏色").dFont(DT.TypeScale.footnote)
                    }
                    .foregroundStyle(Theme.sub)
                    .frame(minHeight: DT.Size.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("自訂顏色，要完整版")
            }
        }
        .padding(.bottom, DT.Space.s1)
    }

    private var mainRow: some View {
        HStack(spacing: DT.Space.s3) {
            Button {
                withAnimation(Theme.Motion.change) { showColors.toggle() }
            } label: {
                Circle()
                    .fill(Theme.category(hex: colorHex).fill)
                    .frame(width: Self.swatch, height: Self.swatch)
                    .frame(width: DT.Size.touch, height: DT.Size.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("改顏色")
            TextField("類別名稱", text: name)
                .dFont(DT.TypeScale.body)
                .foregroundStyle(Theme.ink)
            Text("優先").dFont(DT.TypeScale.footnote).foregroundStyle(Theme.sub)
            Toggle("優先", isOn: priority)
                .labelsHidden()
                .tint(Theme.accent)
            if canDelete {
                Menu {
                    Button("刪除這個類別", systemImage: "trash", role: .destructive) {
                        withAnimation(Theme.Motion.change) { settings.removeCategory(categoryID) }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.sub)
                        .frame(width: DT.Space.s8, height: DT.Size.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("更多")
            }
        }
        .frame(minHeight: DT.Size.row)
    }
}
