import SwiftUI
import Combine
import UIKit

struct ContentView: View {
    @EnvironmentObject var store: AppStore
    @State private var selectedTab: Int = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeTabView()
                .tabItem { Label("Ana Sayfa", systemImage: "house.fill") }
                .tag(0)

            ExcelTabView()
                .tabItem { Label("Excel", systemImage: "tablecells.fill") }
                .tag(1)

            CalendarAlarmTabView()
                .tabItem { Label("Geniş Takvim", systemImage: "calendar") }
                .tag(2)

            SettingsTabView()
                .tabItem { Label("Profil / Ayarlar", systemImage: "person.crop.circle.fill") }
                .tag(3)
        }
        .tint(store.theme.accent)
        .preferredColorScheme(store.theme.isDark ? .dark : .light)
        .overlay(alignment: .bottom) {
            if store.pixelPetsEnabled {
                PixelPetsOverlayView()
                    .padding(.bottom, 50)
            }
        }
    }
}

// MARK: - Ortak Başlık ve Gelişmiş Ay Seçici (Madde 3, 7, 8, 9)
struct SectionHeadingRow: View {
    let title: String
    let icon: String
    let headingColor: Color

    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 3)
                .fill(headingColor)
                .frame(width: 4, height: 20)
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(headingColor)
            Text(title)
                .font(.system(size: 15.5, weight: .heavy))
                .foregroundColor(headingColor)
                .lineLimit(1)
        }
    }
}

struct MonthNavigatorBar: View {
    @EnvironmentObject var store: AppStore
    var showMonthTabs: Bool = true

    private var activeMonthColor: TraditionalMonthColor {
        TraditionalMonthColor.forIsoDate(store.activeSheet?.dates.first?.date ?? "")
    }

    var body: some View {
        let activeMc = activeMonthColor
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Button {
                    store.stepMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .bold))
                        .padding(8)
                        .background(store.theme.soft)
                        .foregroundColor(store.canStepMonth(by: -1) ? store.theme.heading : store.theme.muted.opacity(0.35))
                        .cornerRadius(9)
                }
                .disabled(!store.canStepMonth(by: -1))

                Menu {
                    ForEach(store.chronologicalSheets, id: \.self) { key in
                        Button {
                            store.selectSheet(key)
                        } label: {
                            if key == store.activeSheetKey {
                                Label(key, systemImage: "checkmark")
                            } else {
                                Text(key)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(activeMc.primary)
                            .frame(width: 8, height: 8)
                        Text(store.activeSheetKey)
                            .font(.system(size: 13, weight: .heavy))
                            .foregroundColor(activeMc.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Image(systemName: "chevron.down")
                            .font(.caption2.bold())
                            .foregroundColor(activeMc.primary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 6)
                    .background(store.theme.isDark ? activeMc.darkTint : activeMc.soft.opacity(0.65))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(activeMc.primary.opacity(0.45), lineWidth: 1))
                    .cornerRadius(9)
                }

                Button {
                    store.stepMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 15, weight: .bold))
                        .padding(8)
                        .background(store.theme.soft)
                        .foregroundColor(store.canStepMonth(by: 1) ? store.theme.heading : store.theme.muted.opacity(0.35))
                        .cornerRadius(9)
                }
                .disabled(!store.canStepMonth(by: 1))

                Button {
                    store.jumpToToday()
                } label: {
                    Label("Güncel Ay", systemImage: "calendar.badge.clock")
                        .font(.caption2.bold())
                        .padding(.horizontal, 9)
                        .padding(.vertical, 8)
                        .background(activeMc.primary)
                        .foregroundColor(.white)
                        .cornerRadius(9)
                }
            }

            if showMonthTabs && store.chronologicalSheets.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(store.chronologicalSheets, id: \.self) { key in
                            let isCurrent = key == store.activeSheetKey
                            let shortLabel = ShiftClassifier.shortMonthTabLabel(for: key, sheet: store.sheets[key])
                            let tabMc = TraditionalMonthColor.forIsoDate(store.sheets[key]?.dates.first?.date ?? "")
                            Button {
                                store.selectSheet(key)
                            } label: {
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(isCurrent ? Color.white : tabMc.primary)
                                        .frame(width: 6, height: 6)
                                    Text(shortLabel)
                                        .font(.system(size: 11, weight: .bold))
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 6)
                                .background(isCurrent ? tabMc.primary : (store.theme.isDark ? tabMc.darkTint : tabMc.soft.opacity(0.6)))
                                .foregroundColor(isCurrent ? .white : (store.theme.isDark ? Color.white : tabMc.primary))
                                .overlay(RoundedRectangle(cornerRadius: 9).stroke(tabMc.primary.opacity(isCurrent ? 0 : 0.45), lineWidth: 1))
                                .cornerRadius(9)
                            }
                        }
                    }
                }
            }
        }
        .padding(10)
        .background(store.theme.card)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(store.theme.cardBorder, lineWidth: store.theme.isNeon ? 1.4 : 1)
        )
        .cornerRadius(14)
    }
}

// MARK: - 1. ANA SAYFA (Madde 1, 2, 16)
struct HomeTabView: View {
    @EnvironmentObject var store: AppStore
    @State private var yearlyStats = false
    @State private var nowDate = Date()
    private let clockTimer = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    activeWeekCard
                    dutyInfoCard
                    workStatsCard
                    liveShiftBanner
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            .background(store.theme.bg.ignoresSafeArea())
            .navigationTitle("BakımEvi-Vardiya")
            .navigationBarTitleDisplayMode(.inline)
            .onReceive(clockTimer) { val in nowDate = val }
            .task {
                if store.lastSyncDate != nil || !store.gasUrl.isEmpty {
                    await store.checkForRemoteUpdates()
                }
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Menu {
                        ForEach(store.chronologicalSheets, id: \.self) { key in
                            Button(key) { store.selectSheet(key) }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if let uiImg = UIImage(named: "AppLogo") {
                                Image(uiImage: uiImg)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 24, height: 24)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                            } else {
                                Image(systemName: "pawprint.fill")
                            }
                            Circle()
                                .fill(ShiftClassifier.staffColor(for: store.selectedUser))
                                .frame(width: 8, height: 8)
                            Text(store.selectedUser.split(separator: " ").first.map(String.init) ?? "Profil")
                                .font(.caption.bold())
                                .lineLimit(1)
                        }
                        .foregroundColor(store.theme.accent)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 6) {
                        compactTopSyncPill
                        Button {
                            Task { await store.syncNow() }
                        } label: {
                            if store.isSyncing {
                                ProgressView()
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                        }
                        .foregroundColor(store.theme.accent)
                    }
                }
            }
        }
    }

    // Madde 16: E-Tablo son güncelleme tarihi & 3 durum göstergesi (Kırmızı Ünlem / Sarı Ünlem / Yeşil Onay)
    private var compactTopSyncPill: some View {
        let now = nowDate
        let ageHrs: Double = store.lastSyncDate.map { max(0, now.timeIntervalSince($0) / 3600.0) } ?? 999
        let days = Int(ageHrs / 24.0)
        let remHrs = Int(ageHrs.truncatingRemainder(dividingBy: 24.0))
        let isRed = store.syncHealth == .failed || ageHrs >= 96
        let isWarn = !isRed && ageHrs >= 24
        let tint: Color = isRed ? .red : (isWarn ? .orange : .green)
        let label: String = isRed
            ? (store.lastSyncDate != nil ? "❗ \(days)g Vakti!" : "❗ Güncelle!")
            : (isWarn ? "⚠️ \(days)g \(remHrs)s" : "✓ Güncel")
        return Button {
            Task { await store.syncNow() }
        } label: {
            Text(label)
                .font(.system(size: 10, weight: .heavy))
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(tint.opacity(0.16))
                .foregroundColor(tint)
                .cornerRadius(8)
        }
    }

    private var syncStatusCard: some View {
        let iconName: String
        let iconColor: Color
        let bgTint: Color
        let titleText: String
        let subText: String
        let buttonLabel: String

        switch store.syncHealth {
        case .failed:
            iconName = "exclamationmark.triangle.fill"
            iconColor = .red
            bgTint = Color.red.opacity(store.theme.isDark ? 0.22 : 0.11)
            titleText = "E-Tablo Aktarılamadı"
            subText = store.lastSyncError.isEmpty ? "Bağlantı hatası • Son aktarım: \(ShiftClassifier.formatSyncTimestamp(store.lastSyncDate))" : "\(store.lastSyncError)"
            buttonLabel = "Tekrar Dene"
        case .updateAvailable:
            iconName = "exclamationmark.circle.fill"
            iconColor = Color(hex: "EAB308")
            bgTint = Color.yellow.opacity(store.theme.isDark ? 0.20 : 0.16)
            titleText = "E-Tablo Güncellemesi Bekliyor"
            subText = store.lastSyncDate != nil
                ? "Yeni veri var • Son aktarım: \(ShiftClassifier.formatSyncTimestamp(store.lastSyncDate))"
                : "Canlı tablo henüz aktarılmadı (yerel kopya aktif)"
            buttonLabel = "Güncelle"
        case .upToDate:
            iconName = "checkmark.circle.fill"
            iconColor = Color(hex: "16A34A")
            bgTint = Color.green.opacity(store.theme.isDark ? 0.20 : 0.11)
            titleText = "E-Tablo Güncel"
            subText = "Son güncelleme: \(ShiftClassifier.formatSyncTimestamp(store.lastSyncDate))"
            buttonLabel = "Yenile"
        }

        return HStack(spacing: 10) {
            Image(systemName: iconName)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(iconColor)

            VStack(alignment: .leading, spacing: 2) {
                Text(titleText)
                    .font(.caption.bold())
                    .foregroundColor(store.theme.text)
                Text(subText)
                    .font(.system(size: 11))
                    .foregroundColor(store.theme.muted)
                    .lineLimit(2)
            }

            Spacer(minLength: 4)

            Button {
                Task { await store.syncNow() }
            } label: {
                if store.isSyncing {
                    ProgressView()
                        .scaleEffect(0.8)
                        .padding(.horizontal, 8)
                } else {
                    Text(buttonLabel)
                        .font(.caption2.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(iconColor.opacity(0.20))
                        .foregroundColor(store.theme.isDark ? .white : iconColor)
                        .cornerRadius(8)
                }
            }
            .disabled(store.isSyncing)
        }
        .padding(12)
        .background(bgTint)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(iconColor.opacity(0.45), lineWidth: 1.2)
        )
        .cornerRadius(14)
    }

    private var liveShiftBanner: some View {
        let live = ShiftClassifier.computeLiveStatus(now: nowDate, sheets: store.sheets, userName: store.selectedUser)
        let pill = store.theme.pillColors(for: live.category)
        let holName = ShiftClassifier.holidayName(for: store.selectedDate, in: store.activeSheet)

        return VStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Circle()
                        .fill(live.isActiveNow ? Color.green : store.theme.accent)
                        .frame(width: 10, height: 10)
                    Text(live.badge)
                        .font(.caption.bold())
                        .foregroundColor(store.theme.heading)
                    Spacer()
                    Text(store.selectedUser.split(separator: " ").first.map(String.init) ?? "")
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(pill.bg)
                        .foregroundColor(pill.fg)
                        .cornerRadius(8)
                }
                Text(live.headline)
                    .font(.headline.bold())
                    .foregroundColor(store.theme.text)
                Text(live.detail)
                    .font(.caption)
                    .foregroundColor(store.theme.muted)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(live.isActiveNow ? store.theme.accent.opacity(store.theme.isDark ? 0.25 : 0.14) : store.theme.card)
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .stroke(live.isActiveNow ? store.theme.accent : store.theme.cardBorder, lineWidth: live.isActiveNow || store.theme.isNeon ? 2 : 1)
            )
            .cornerRadius(18)

            if let hName = holName {
                HStack(spacing: 8) {
                    Image(systemName: "flag.fill").foregroundColor(.red)
                    Text("Miladi Tatil / Milli İzin: \(hName)")
                        .font(.caption.bold())
                        .foregroundColor(store.theme.isDark ? Color(hex: "FCA5A5") : Color(hex: "991B1B"))
                    Spacer()
                }
                .padding(10)
                .background(Color.red.opacity(store.theme.isDark ? 0.24 : 0.12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.red.opacity(0.45), lineWidth: 1))
                .cornerRadius(12)
            }
        }
    }

    // Madde 1 & 2: Aktif Hafta — Çalışma / Tatil / Bugün ayrı renkler + tam okunabilir 2 satırlı saatler + Güncel kısayolu
    private var activeWeekCard: some View {
        let sh = store.activeSheet
        let slice = Array((sh?.dates ?? []).dropFirst(store.weekStartIdx).prefix(7))
        let userRec = sh?.staff.first(where: { $0.name == store.selectedUser })
        let myShift = ShiftClassifier.classify(userRec?.shifts[store.selectedDate])
        let today = ShiftClassifier.todayIso()

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                SectionHeadingRow(title: "🐾 AKTİF HAFTA", icon: "calendar.day.timeline.left", headingColor: store.theme.heading)
                Spacer()
                Button {
                    store.jumpToToday()
                } label: {
                    Label("Bugün", systemImage: "calendar.badge.clock")
                        .font(.caption2.bold())
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(store.theme.todayBg)
                        .foregroundColor(store.theme.todayFg)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(store.theme.todayBorder, lineWidth: 1))
                        .cornerRadius(8)
                }
                HStack(spacing: 4) {
                    Button { store.shiftWeek(by: -7) } label: {
                        Image(systemName: "chevron.left").padding(7).background(store.theme.soft).cornerRadius(8)
                    }
                    Button { store.shiftWeek(by: 7) } label: {
                        Image(systemName: "chevron.right").padding(7).background(store.theme.soft).cornerRadius(8)
                    }
                }
                .foregroundColor(store.theme.text)
            }

            HStack {
                if let f = slice.first, let l = slice.last {
                    Text("\(ShiftClassifier.shortDate(f.date)) – \(ShiftClassifier.shortDate(l.date))")
                        .font(.subheadline.bold())
                        .foregroundColor(store.theme.muted)
                }
                Spacer()
                // Renk açıklaması
                HStack(spacing: 8) {
                    legendDot(color: store.theme.workDayFg, label: "Çalışma")
                    legendDot(color: store.theme.leaveDayFg, label: "İzin/Tatil")
                    legendDot(color: store.theme.todayBorder, label: "Bugün")
                }
            }

            HStack(spacing: 4) {
                ForEach(slice) { d in
                    let info = ShiftClassifier.classify(userRec?.shifts[d.date])
                    let isSel = d.date == store.selectedDate
                    let isToday = d.date == today
                    let isHol = sh != nil ? ShiftClassifier.isOfficialHoliday(d, in: sh!) : false
                    let isWorking = info.category == .day || info.category == .night || info.category == .field
                    let isOff = info.category == .leave || info.category == .report || isHol
                    let colors = store.theme.pillColors(for: info.category)

                    // Renk ayrımı: Bugün > Resmi Tatil > İzin > Gece Çalışma > Gündüz Çalışma
                    let cellBg: Color = {
                        if isToday { return store.theme.todayBg }
                        if isHol { return store.theme.holidayDayBg }
                        if info.category == .leave || info.category == .report { return store.theme.leaveDayBg }
                        if info.category == .night { return store.theme.nightWorkBg }
                        if isWorking { return store.theme.workDayBg }
                        return store.theme.soft
                    }()

                    let headerFg: Color = {
                        if isToday { return store.theme.todayFg }
                        if isHol { return store.theme.holidayDayFg }
                        if isOff { return store.theme.leaveDayFg }
                        if info.category == .night { return store.theme.nightWorkFg }
                        return store.theme.workDayFg
                    }()

                    Button {
                        store.selectedDate = d.date
                    } label: {
                        VStack(spacing: 3) {
                            if isToday {
                                Text("BUGÜN")
                                    .font(.system(size: 7.5, weight: .black))
                                    .foregroundColor(store.theme.todayFg)
                                    .lineLimit(1)
                            } else {
                                Text(ShiftClassifier.shortDay(d.dayName))
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(headerFg)
                                    .lineLimit(1)
                            }

                            let dayKey = ShiftClassifier.shortDay(d.dayName).uppercased()
                            let petBadge = dayKey.hasPrefix("PZT") ? "🐱" : (dayKey.hasPrefix("PAZ") ? "🐶" : "🐾")
                            Text(petBadge)
                                .font(.system(size: (petBadge == "🐾") ? 8 : 11))
                                .opacity(petBadge == "🐾" ? 0.55 : 1.0)
                            Text(String(d.date.suffix(2)))
                                .font(.system(size: 14, weight: .heavy))
                                .foregroundColor(isToday ? store.theme.todayFg : store.theme.text)

                            // 2 satırlı tam okunabilir vardiya saatleri / izin / tatil etiketi
                            VStack(spacing: 1) {
                                Text(info.line1)
                                    .font(.system(size: 10.5, weight: .heavy))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.70)
                                Text(info.line2.isEmpty ? (isHol ? "Tatil" : " ") : info.line2)
                                    .font(.system(size: 9.5, weight: .bold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.70)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .padding(.horizontal, 2)
                            .background(colors.bg)
                            .foregroundColor(colors.fg)
                            .cornerRadius(6)
                        }
                        .frame(maxWidth: .infinity, minHeight: 96)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 3)
                        .background(cellBg)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(
                                    isSel ? store.theme.accent : (isToday ? store.theme.todayBorder : Color.clear),
                                    lineWidth: isSel ? 2.5 : (isToday ? 2.2 : 0)
                                )
                        )
                        .cornerRadius(12)
                    }
                }
            }

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(ShiftClassifier.shortDate(store.selectedDate)) • \(store.selectedUser)")
                        .font(.caption2.bold())
                        .foregroundColor(store.theme.muted)
                    Text(myShift.label)
                        .font(.subheadline.bold())
                        .foregroundColor(store.theme.text)
                }
                Spacer()
                if let startMin = myShift.startMinutes {
                    let targetMin = ((startMin - store.autoAlarmLeadMinutes) % 1440 + 1440) % 1440
                    Button {
                        store.addAlarm(hour: targetMin / 60, minute: targetMin % 60, label: "\(ShiftClassifier.shortDate(store.selectedDate)) \(myShift.label)")
                    } label: {
                        Label(ShiftClassifier.formatMinutes(targetMin), systemImage: "alarm.fill")
                            .font(.caption2.bold())
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(store.theme.accent.opacity(0.18))
                            .foregroundColor(store.theme.accent)
                            .cornerRadius(8)
                    }
                }
            }
            .padding(10)
            .background(store.theme.soft)
            .cornerRadius(12)
        }
        .padding(14)
        .background(store.theme.card)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(store.theme.cardBorder, lineWidth: store.theme.isNeon ? 1.5 : 1)
        )
        .cornerRadius(18)
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label).font(.system(size: 9.5, weight: .semibold)).foregroundColor(store.theme.muted)
        }
    }

    private var dutyInfoCard: some View {
        let sh = store.activeSheet
        let icapci = sh?.icapci[store.selectedDate] ?? "Atanmamış"
        let staff = sh?.staff ?? []
        let geceToplama = staff.filter { p in
            let inf = ShiftClassifier.classify(p.shifts[store.selectedDate])
            return inf.category == .night && p.role.uppercased().contains("TOPLAMA")
        }
        let gecePersoneli = staff.filter { p in
            let inf = ShiftClassifier.classify(p.shifts[store.selectedDate])
            return inf.category == .night && !p.role.uppercased().contains("TOPLAMA")
        }
        let gunduzEkibi = staff.filter { p in
            let inf = ShiftClassifier.classify(p.shifts[store.selectedDate])
            return inf.category == .day || inf.category == .field
        }

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionHeadingRow(title: "🐕 NÖBET & EKİP (\(ShiftClassifier.shortDate(store.selectedDate)))", icon: "person.3.fill", headingColor: store.theme.heading)
                Spacer()
                Text("\(gunduzEkibi.count) G • \(geceToplama.count + gecePersoneli.count) N")
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(store.theme.accent.opacity(0.16))
                    .foregroundColor(store.theme.heading)
                    .cornerRadius(8)
            }

            HStack {
                Image(systemName: "stethoscope")
                    .foregroundColor(.red)
                VStack(alignment: .leading, spacing: 2) {
                    Text("İCAPÇI HEKİM").font(.caption2.bold()).foregroundColor(store.theme.heading)
                    Text(icapci).font(.subheadline.bold()).foregroundColor(store.theme.text)
                }
                Spacer()
            }
            .padding(10)
            .background(store.theme.soft)
            .cornerRadius(12)

            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Gece Toplama (\(geceToplama.count))").font(.caption.bold()).foregroundColor(store.theme.heading)
                    if geceToplama.isEmpty {
                        Text("Kayıt yok").font(.caption2).foregroundColor(store.theme.muted)
                    } else {
                        ForEach(geceToplama) { p in
                            HStack(spacing: 5) {
                                Circle().fill(ShiftClassifier.staffColor(for: p.name)).frame(width: 7, height: 7)
                                Text("\(p.name) (\(ShiftClassifier.classify(p.shifts[store.selectedDate]).short))").font(.caption2).foregroundColor(store.theme.text).lineLimit(1)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(store.theme.soft)
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Gece Personeli (\(gecePersoneli.count))").font(.caption.bold()).foregroundColor(store.theme.heading)
                    if gecePersoneli.isEmpty {
                        Text("Kayıt yok").font(.caption2).foregroundColor(store.theme.muted)
                    } else {
                        ForEach(gecePersoneli) { p in
                            HStack(spacing: 5) {
                                Circle().fill(ShiftClassifier.staffColor(for: p.name)).frame(width: 7, height: 7)
                                Text("\(p.name) (\(ShiftClassifier.classify(p.shifts[store.selectedDate]).short))").font(.caption2).foregroundColor(store.theme.text).lineLimit(1)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(store.theme.soft)
                .cornerRadius(12)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Gündüz Çalışanlar (\(gunduzEkibi.count) kişi)")
                    .font(.caption.bold())
                    .foregroundColor(store.theme.heading)
                if gunduzEkibi.isEmpty {
                    Text("Bu gün için gündüz çalışan kaydı yok").font(.caption2).foregroundColor(store.theme.muted)
                } else {
                    ForEach(gunduzEkibi) { p in
                        let inf = ShiftClassifier.classify(p.shifts[store.selectedDate])
                        let pill = store.theme.pillColors(for: inf.category)
                        HStack(spacing: 7) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(ShiftClassifier.staffColor(for: p.name))
                                .frame(width: 4, height: 26)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(p.name).font(.caption.bold()).foregroundColor(store.theme.text).lineLimit(1)
                                Text(p.role).font(.caption2).foregroundColor(store.theme.muted).lineLimit(1)
                            }
                            Spacer()
                            Text("\(inf.line1)–\(inf.line2)")
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(pill.bg)
                                .foregroundColor(pill.fg)
                                .cornerRadius(7)
                        }
                    }
                }
            }
            .padding(10)
            .background(store.theme.soft)
            .cornerRadius(12)
        }
        .padding(14)
        .background(store.theme.card)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(store.theme.cardBorder, lineWidth: store.theme.isNeon ? 1.5 : 1)
        )
        .cornerRadius(18)
    }

    private var workStatsCard: some View {
        let stats = store.computeStats(yearly: yearlyStats)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionHeadingRow(title: "ÇALIŞMA GÜNÜ HESAPLAMA", icon: "chart.bar.fill", headingColor: store.theme.heading)
                Spacer()
                Picker("", selection: $yearlyStats) {
                    Text("Aylık").tag(false)
                    Text("Yıllık").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(width: 130)
            }

            HStack(spacing: 8) {
                statBox(title: "Çalışma Günü", value: "\(stats.workDays) gün", sub: "\(stats.dayDays)G • \(stats.nightDays)N")
                statBox(title: "Toplam Saat", value: "\(Int(stats.totalHours.rounded())) sa", sub: yearlyStats ? "\(stats.perMonth.count) ay" : "Bu ay")
                statBox(title: "İzin / Rapor", value: "\(stats.leaveDays + stats.reportDays)", sub: "\(stats.reportDays) rapor")
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(yearlyStats ? "Aylara Göre Yıllık Döküm" : "Geçmiş Çalışma Günleri")
                    .font(.caption.bold())
                    .foregroundColor(store.theme.heading)
                if yearlyStats {
                    ForEach(stats.perMonth, id: \.title) { row in
                        HStack {
                            Text(row.title).font(.caption2).foregroundColor(store.theme.text)
                            Spacer()
                            Text("\(row.workDays) gün • \(Int(row.hours.rounded())) sa")
                                .font(.caption2.bold())
                                .foregroundColor(store.theme.heading)
                        }
                    }
                } else {
                    ForEach(Array(stats.pastDays.suffix(8).reversed()), id: \.date) { item in
                        HStack {
                            Text("\(ShiftClassifier.shortDate(item.date)) (\(ShiftClassifier.shortDay(item.dayName)))")
                                .font(.caption2)
                                .foregroundColor(store.theme.text)
                            Spacer()
                            Text("\(item.info.label) (\(Int(item.info.hours)) sa)")
                                .font(.caption2.bold())
                                .foregroundColor(store.theme.accent)
                        }
                    }
                }
            }
            .padding(10)
            .background(store.theme.soft)
            .cornerRadius(12)
        }
        .padding(14)
        .background(store.theme.card)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(store.theme.cardBorder, lineWidth: store.theme.isNeon ? 1.5 : 1)
        )
        .cornerRadius(18)
    }

    private func statBox(title: String, value: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 11, weight: .bold)).foregroundColor(store.theme.heading)
            Text(value).font(.headline.bold()).foregroundColor(store.theme.text)
            Text(sub).font(.system(size: 10)).foregroundColor(store.theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(store.theme.soft)
        .cornerRadius(12)
    }
}

// MARK: - 2. EXCEL MATRİSİ (Madde 3, 4, 5, 6, 9)
struct ExcelTabView: View {
    @EnvironmentObject var store: AppStore
    @State private var searchText = ""
    @State private var selectedRoleFilter = "TÜMÜ"
    @State private var selectedStaffNames: Set<String> = []
    @State private var selectedDates: Set<String> = []
    @State private var dayShiftFilter: ExcelDayShiftFilter = .all
    @State private var highlightHolidays = true
    @State private var showStaffPicker = false
    @State private var showDayPicker = false
    @State private var showRolePicker = false
    @State private var showSearchBar = false
    @State private var showExcelPngSheet = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                // Madde 3 & 9: Her ayı seçebilen takvim sekmesi + Güncel Ay tuşu
                MonthNavigatorBar(showMonthTabs: true)
                    .padding(.horizontal, 12)

                // Tek Satır Kompakt Telefon Araç Çubuğu: Ara + Tarih + Görev + Kişi + Tatil + PNG
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) { showSearchBar.toggle() }
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "magnifyingglass")
                                Text(searchText.isEmpty ? "Ara" : "Ara ✓")
                            }
                            .font(.caption2.bold())
                            .padding(.horizontal, 9)
                            .padding(.vertical, 7)
                            .background((showSearchBar || !searchText.isEmpty) ? store.theme.accent : store.theme.card)
                            .foregroundColor((showSearchBar || !searchText.isEmpty) ? .white : store.theme.text)
                            .cornerRadius(10)
                        }

                        Button {
                            showDayPicker = true
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "calendar.badge.checkmark")
                                Text(selectedDates.isEmpty ? "Tarih" : "Tarih (\(selectedDates.count))")
                            }
                            .font(.caption2.bold())
                            .padding(.horizontal, 9)
                            .padding(.vertical, 7)
                            .background(selectedDates.isEmpty ? store.theme.card : store.theme.accent)
                            .foregroundColor(selectedDates.isEmpty ? store.theme.text : .white)
                            .cornerRadius(10)
                        }

                        Button {
                            showRolePicker = true
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "tag.fill")
                                Text(selectedRoleFilter == "TÜMÜ" ? "Görev" : selectedRoleFilter)
                                    .lineLimit(1)
                            }
                            .font(.caption2.bold())
                            .padding(.horizontal, 9)
                            .padding(.vertical, 7)
                            .background(selectedRoleFilter == "TÜMÜ" ? store.theme.card : store.theme.accent)
                            .foregroundColor(selectedRoleFilter == "TÜMÜ" ? store.theme.text : .white)
                            .cornerRadius(10)
                        }

                        Button {
                            showStaffPicker = true
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "person.2.fill")
                                Text(selectedStaffNames.isEmpty ? "Kişi" : "Kişi (\(selectedStaffNames.count))")
                            }
                            .font(.caption2.bold())
                            .padding(.horizontal, 9)
                            .padding(.vertical, 7)
                            .background(selectedStaffNames.isEmpty ? store.theme.card : store.theme.accent)
                            .foregroundColor(selectedStaffNames.isEmpty ? store.theme.text : .white)
                            .cornerRadius(10)
                        }

                        Button {
                            highlightHolidays.toggle()
                        } label: {
                            Text("🇹🇷")
                                .font(.caption.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(highlightHolidays ? Color.red.opacity(0.22) : store.theme.card)
                                .cornerRadius(10)
                        }

                        Button {
                            showExcelPngSheet = true
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "square.and.arrow.up")
                                Text("PNG")
                            }
                            .font(.caption2.bold())
                            .padding(.horizontal, 9)
                            .padding(.vertical, 7)
                            .background(TraditionalMonthColor.forIsoDate(store.activeSheet?.dates.first?.date ?? "").primary)
                            .foregroundColor(.white)
                            .cornerRadius(10)
                        }
                    }
                    .padding(.horizontal, 12)
                }

                if showSearchBar {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass").foregroundColor(store.theme.muted)
                        TextField("Personel veya görev ara...", text: $searchText)
                            .font(.subheadline)
                        if !searchText.isEmpty {
                            Button { searchText = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundColor(store.theme.muted)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(store.theme.card)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(store.theme.accent.opacity(0.45), lineWidth: 1))
                    .cornerRadius(10)
                    .padding(.horizontal, 12)
                }

                if let sh = store.activeSheet {
                    let roleGroups = buildRoleGroups(for: sh)
                    let displayedDates: [DateEntry] = selectedDates.isEmpty
                        ? sh.dates
                        : sh.dates.filter { selectedDates.contains($0.date) }

                    let filteredStaff = sh.staff.filter { p in
                        let grp = ShiftClassifier.normalizeRoleGroup(p.role)
                        if selectedRoleFilter != "TÜMÜ" && grp != selectedRoleFilter { return false }
                        if !selectedStaffNames.isEmpty && !selectedStaffNames.contains(p.name) { return false }
                        if !searchText.isEmpty {
                            let match = p.name.localizedCaseInsensitiveContains(searchText) ||
                                        p.role.localizedCaseInsensitiveContains(searchText) ||
                                        grp.localizedCaseInsensitiveContains(searchText)
                            if !match { return false }
                        }
                        // Madde 5: Seçili günlerde vardiya durumuna göre filtreleme
                        if !selectedDates.isEmpty && dayShiftFilter != .all {
                            let matchesDay = displayedDates.contains { d in
                                let cat = ShiftClassifier.classify(p.shifts[d.date]).category
                                switch dayShiftFilter {
                                case .all: return true
                                case .working: return cat == .day || cat == .night || cat == .field
                                case .day: return cat == .day || cat == .field
                                case .night: return cat == .night
                                case .off: return cat == .leave || cat == .report
                                }
                            }
                            if !matchesDay { return false }
                        }
                        return true
                    }

                    // 12 Ay Geleneksel Dünya Renk Şeridi
                    let excelMc = TraditionalMonthColor.forIsoDate(sh.dates.first?.date ?? "")
                    HStack {
                        Text("🐾 \(excelMc.name) • \(excelMc.label)")
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundColor(.white)
                        Spacer()
                        Text("\(filteredStaff.count) kişi • \(displayedDates.count) gün")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white.opacity(0.92))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(excelMc.primary)
                    .cornerRadius(10)
                    .padding(.horizontal, 12)

                    // Madde 5: Seçili gün filtresi aktifse vardiya durumu çubuğu ve temizleme tuşu
                    if !selectedDates.isEmpty || !selectedStaffNames.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                if !selectedDates.isEmpty {
                                    ForEach(ExcelDayShiftFilter.allCases) { f in
                                        Button {
                                            dayShiftFilter = f
                                        } label: {
                                            Text(f.rawValue)
                                                .font(.system(size: 10.5, weight: .bold))
                                                .padding(.horizontal, 9)
                                                .padding(.vertical, 5)
                                                .background(dayShiftFilter == f ? store.theme.heading : store.theme.soft)
                                                .foregroundColor(dayShiftFilter == f ? .white : store.theme.text)
                                                .cornerRadius(8)
                                        }
                                    }
                                }
                                Button {
                                    selectedDates.removeAll()
                                    selectedStaffNames.removeAll()
                                    selectedRoleFilter = "TÜMÜ"
                                    dayShiftFilter = .all
                                    searchText = ""
                                } label: {
                                    Label("Filtreyi Temizle", systemImage: "xmark.circle.fill")
                                        .font(.system(size: 10.5, weight: .bold))
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 5)
                                        .background(Color.red.opacity(0.18))
                                        .foregroundColor(.red)
                                        .cornerRadius(8)
                                }
                            }
                            .padding(.horizontal, 12)
                        }
                    }

                    // Excel Tablosu (Madde 6: Hafta sonu turuncu/kehribar, Resmi tatil kırmızı R.T; gün başlığına basınca gün filtresi ekler/çıkarır)
                    ScrollView([.horizontal, .vertical]) {
                        LazyVStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 4) {
                                Text("PERSONEL (\(filteredStaff.count))")
                                    .font(.caption2.bold())
                                    .foregroundColor(store.theme.heading)
                                    .frame(width: 138, alignment: .leading)
                                ForEach(displayedDates) { d in
                                    let isHol = ShiftClassifier.isOfficialHoliday(d, in: sh)
                                    let isWknd = ShiftClassifier.isWeekend(d)
                                    let isPicked = selectedDates.contains(d.date)
                                    let hBg: Color = isPicked
                                        ? store.theme.accent
                                        : ((highlightHolidays && isHol)
                                           ? Color.red.opacity(store.theme.isDark ? 0.36 : 0.24)
                                           : ((highlightHolidays && isWknd) ? Color.orange.opacity(store.theme.isDark ? 0.30 : 0.22) : Color.clear))
                                    let hFg: Color = isPicked
                                        ? .white
                                        : ((highlightHolidays && isHol) ? .red : ((highlightHolidays && isWknd) ? .orange : store.theme.text))

                                    Button {
                                        if selectedDates.contains(d.date) {
                                            selectedDates.remove(d.date)
                                        } else {
                                            selectedDates.insert(d.date)
                                        }
                                    } label: {
                                        VStack(spacing: 1) {
                                            Text(String(d.date.suffix(2)))
                                                .font(.caption2.bold())
                                                .foregroundColor(hFg)
                                            Text(highlightHolidays && isHol ? "R.T" : ShiftClassifier.shortDay(d.dayName))
                                                .font(.system(size: 8.5, weight: .bold))
                                                .foregroundColor(isPicked ? .white.opacity(0.9) : (hBg == .clear ? store.theme.muted : hFg))
                                        }
                                        .frame(width: 48, height: 32)
                                        .background(hBg)
                                        .cornerRadius(6)
                                    }
                                }
                            }
                            .padding(.vertical, 4)

                            ForEach(filteredStaff) { p in
                                let grp = ShiftClassifier.normalizeRoleGroup(p.role)
                                let members = roleGroups.members[grp] ?? [p.name]
                                let idxInGrp = members.firstIndex(of: p.name) ?? 0
                                let rowBg = ShiftClassifier.staffRowBgColor(group: grp, indexInGroup: idxInGrp, groupCount: members.count, isDark: store.theme.isDark)
                                let barCol = ShiftClassifier.staffColor(for: p.name)

                                HStack(spacing: 4) {
                                    HStack(spacing: 5) {
                                        RoundedRectangle(cornerRadius: 2)
                                            .fill(barCol)
                                            .frame(width: 4, height: 28)
                                        VStack(alignment: .leading, spacing: 1) {
                                            HStack(spacing: 4) {
                                                Circle().fill(barCol).frame(width: 6, height: 6)
                                                Text(p.name)
                                                    .font(.caption2.bold())
                                                    .lineLimit(1)
                                                    .foregroundColor(store.theme.text)
                                            }
                                            Text(grp)
                                                .font(.system(size: 8.5, weight: .semibold))
                                                .lineLimit(1)
                                                .foregroundColor(barCol)
                                        }
                                    }
                                    .frame(width: 138, alignment: .leading)

                                    ForEach(displayedDates) { d in
                                        let info = ShiftClassifier.classify(p.shifts[d.date])
                                        let col = store.theme.pillColors(for: info.category)
                                        let isHol = ShiftClassifier.isOfficialHoliday(d, in: sh)
                                        let isWknd = ShiftClassifier.isWeekend(d)
                                        let overlay: Color = (highlightHolidays && isHol)
                                            ? Color.red.opacity(store.theme.isDark ? 0.24 : 0.16)
                                            : ((highlightHolidays && isWknd) ? Color.orange.opacity(store.theme.isDark ? 0.20 : 0.14) : Color.clear)
                                        Text(info.short)
                                            .font(.system(size: 9.5, weight: .bold))
                                            .frame(width: 44, height: 24)
                                            .background(col.bg)
                                            .foregroundColor(col.fg)
                                            .cornerRadius(5)
                                            .padding(2)
                                            .background(overlay)
                                            .cornerRadius(6)
                                    }
                                }
                                .padding(.vertical, 3)
                                .padding(.horizontal, 4)
                                .background(rowBg)
                                .cornerRadius(8)
                            }
                        }
                        .padding(10)
                    }
                    .background(store.theme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(store.theme.cardBorder, lineWidth: store.theme.isNeon ? 1.4 : 1)
                    )
                    .cornerRadius(16)
                    .padding(.horizontal, 12)
                    .sheet(isPresented: $showStaffPicker) {
                        ExcelStaffFilterSheet(staff: sh.staff, selectedNames: $selectedStaffNames)
                    }
                    .sheet(isPresented: $showDayPicker) {
                        ExcelDayFilterSheet(sheet: sh, selectedDates: $selectedDates, shiftFilter: $dayShiftFilter)
                    }
                    .sheet(isPresented: $showRolePicker) {
                        ExcelRoleFilterSheet(roleOrder: roleGroups.order, roleMembers: roleGroups.members, totalCount: sh.staff.count, selectedRole: $selectedRoleFilter)
                    }
                    .sheet(isPresented: $showExcelPngSheet) {
                        ExcelSharePngSheet(
                            sheetTitle: store.activeSheetKey,
                            filterSummary: excelFilterSummary(),
                            dates: displayedDates,
                            staff: filteredStaff,
                            sheet: sh
                        )
                    }
                }
            }
            .padding(.top, 6)
            .background(store.theme.bg.ignoresSafeArea())
            .navigationTitle("Excel Çizelgesi")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: store.activeSheetKey) { _ in
                selectedRoleFilter = "TÜMÜ"
                selectedDates.removeAll()
                dayShiftFilter = .all
            }
        }
    }

    private func excelFilterSummary() -> String {
        var parts: [String] = []
        if selectedRoleFilter != "TÜMÜ" { parts.append("Görev: \(selectedRoleFilter)") }
        if !selectedStaffNames.isEmpty { parts.append("\(selectedStaffNames.count) Kişi") }
        if !selectedDates.isEmpty { parts.append("\(selectedDates.count) Gün") }
        return parts.isEmpty ? "Tüm Çizelge" : parts.joined(separator: " • ")
    }

    private func buildRoleGroups(for sh: SheetData) -> (order: [String], members: [String: [String]]) {
        var order: [String] = []
        var members: [String: [String]] = [:]
        for p in sh.staff {
            let grp = ShiftClassifier.normalizeRoleGroup(p.role)
            if members[grp] == nil {
                members[grp] = []
                order.append(grp)
            }
            members[grp]?.append(p.name)
        }
        return (order, members)
    }
}

struct ExcelStaffFilterSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let staff: [StaffMember]
    @Binding var selectedNames: Set<String>
    @State private var query = ""

    private var filtered: [StaffMember] {
        if query.isEmpty { return staff }
        return staff.filter {
            $0.name.localizedCaseInsensitiveContains(query) ||
            $0.role.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(filtered) { p in
                    let isOn = selectedNames.contains(p.name)
                    Button {
                        if isOn { selectedNames.remove(p.name) } else { selectedNames.insert(p.name) }
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(ShiftClassifier.staffColor(for: p.name))
                                .frame(width: 10, height: 10)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.name).font(.subheadline.bold()).foregroundColor(store.theme.text)
                                Text(ShiftClassifier.normalizeRoleGroup(p.role)).font(.caption).foregroundColor(store.theme.muted)
                            }
                            Spacer()
                            Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(isOn ? store.theme.accent : store.theme.muted)
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "Personel veya görev ara...")
            .navigationTitle("Personel Filtresi (\(selectedNames.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Temizle") { selectedNames.removeAll() }
                        .foregroundColor(.red)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Tamam") { dismiss() }
                        .bold()
                }
            }
        }
    }
}

struct ExcelDayFilterSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let sheet: SheetData
    @Binding var selectedDates: Set<String>
    @Binding var shiftFilter: ExcelDayShiftFilter

    private let cols = Array(repeating: GridItem(.flexible(), spacing: 6), count: 5)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Seçili Günlerde Vardiya Durumu")
                        .font(.caption.bold())
                        .foregroundColor(store.theme.heading)
                    Picker("Durum", selection: $shiftFilter) {
                        ForEach(ExcelDayShiftFilter.allCases) { f in
                            Text(f.rawValue).tag(f)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text("Filtrelenecek Günleri Seç (\(selectedDates.count) gün)")
                        .font(.caption.bold())
                        .foregroundColor(store.theme.heading)

                    LazyVGrid(columns: cols, spacing: 6) {
                        ForEach(sheet.dates) { d in
                            let isOn = selectedDates.contains(d.date)
                            let isHol = ShiftClassifier.isOfficialHoliday(d, in: sheet)
                            let isWknd = ShiftClassifier.isWeekend(d)
                            Button {
                                if isOn { selectedDates.remove(d.date) } else { selectedDates.insert(d.date) }
                            } label: {
                                VStack(spacing: 2) {
                                    Text(String(d.date.suffix(2)))
                                        .font(.subheadline.bold())
                                    Text(isHol ? "R.T" : ShiftClassifier.shortDay(d.dayName))
                                        .font(.caption2.bold())
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(isOn ? store.theme.accent : (isHol ? Color.red.opacity(0.18) : (isWknd ? Color.orange.opacity(0.18) : store.theme.soft)))
                                .foregroundColor(isOn ? .white : (isHol ? .red : (isWknd ? .orange : store.theme.text)))
                                .cornerRadius(10)
                            }
                        }
                    }
                }
                .padding(14)
            }
            .background(store.theme.bg.ignoresSafeArea())
            .navigationTitle("Gün Bazlı Filtreleme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Temizle") {
                        selectedDates.removeAll()
                        shiftFilter = .all
                    }
                    .foregroundColor(.red)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Uygula") { dismiss() }
                        .bold()
                }
            }
        }
    }
}

// MARK: - 3. GENİŞ TAKVİM, GÖRSEL PAYLAŞIM & SİSTEM ALARMI (Madde 7, 8, 10, 15)
struct CalendarAlarmTabView: View {
    @EnvironmentObject var store: AppStore
    @State private var newAlarmDate = Date()
    @State private var newAlarmLabel = ""
    @State private var showShareSheet = false
    @State private var editingAlarm: CustomAlarm? = nil

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // Madde 7 & 8: İleri/geri ay, tüm ay sekmeleri ve Güncel Ay tuşu
                    MonthNavigatorBar(showMonthTabs: true)

                    if let sh = store.activeSheet, !sh.staff.isEmpty {
                        let staffNames = sh.staff.map { $0.name }
                        let activeCalUser = staffNames.contains(store.calendarUser)
                            ? store.calendarUser
                            : (staffNames.contains(store.selectedUser) ? store.selectedUser : staffNames[0])
                        let person = sh.staff.first(where: { $0.name == activeCalUser }) ?? sh.staff[0]
                        let today = ShiftClassifier.todayIso()
                        let selEntry = sh.dates.first(where: { $0.date == store.selectedDate }) ?? sh.dates.first
                        let selInfo = selEntry != nil ? ShiftClassifier.classify(person.shifts[selEntry!.date]) : nil

                        let calMc = TraditionalMonthColor.forIsoDate(sh.dates.first?.date ?? "")
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("🐾 \(calMc.name) • \(calMc.label.uppercased())")
                                    .font(.system(size: 10.5, weight: .black))
                                    .foregroundColor(.white)
                                Spacer()
                                Text(store.activeSheetKey)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.white.opacity(0.92))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(calMc.primary)
                            .cornerRadius(9)

                            HStack {
                                SectionHeadingRow(title: "GENİŞ TAKVİM", icon: "calendar", headingColor: calMc.primary)
                                Spacer()
                                // Madde 15: Görsel olarak dışarıya paylaşma
                                Button {
                                    showShareSheet = true
                                } label: {
                                    Label("Görsel Paylaş", systemImage: "square.and.arrow.up")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(store.theme.accent)
                                        .foregroundColor(.white)
                                        .cornerRadius(9)
                                }
                            }

                            HStack {
                                Circle()
                                    .fill(ShiftClassifier.staffColor(for: person.name))
                                    .frame(width: 10, height: 10)
                                Picker("Personel", selection: $store.calendarUser) {
                                    ForEach(sh.staff) { p in
                                        Text("\(p.name) (\(ShiftClassifier.normalizeRoleGroup(p.role)))").tag(p.name)
                                    }
                                }
                                .labelsHidden()
                                Spacer()
                                if activeCalUser != store.selectedUser && staffNames.contains(store.selectedUser) {
                                    Button("Ben") { store.calendarUser = store.selectedUser }
                                        .font(.caption.bold())
                                        .foregroundColor(store.theme.heading)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(store.theme.soft)
                            .cornerRadius(12)

                            LazyVGrid(columns: columns, spacing: 6) {
                                ForEach(sh.dates) { d in
                                    let info = ShiftClassifier.classify(person.shifts[d.date])
                                    let col = store.theme.pillColors(for: info.category)
                                    let isSel = d.date == store.selectedDate
                                    let isToday = d.date == today
                                    let isHol = ShiftClassifier.isOfficialHoliday(d, in: sh)
                                    let isWknd = ShiftClassifier.isWeekend(d)
                                    let isWorking = info.category == .day || info.category == .night || info.category == .field
                                    let cellBg: Color = isToday
                                        ? store.theme.todayBg
                                        : (isHol ? store.theme.holidayDayBg : (isWknd ? Color.orange.opacity(store.theme.isDark ? 0.20 : 0.14) : store.theme.soft))

                                    Button {
                                        store.selectedDate = d.date
                                    } label: {
                                        VStack(spacing: 4) {
                                            HStack {
                                                Text(String(d.date.suffix(2)))
                                                    .font(.system(size: 13, weight: .heavy))
                                                    .foregroundColor(isToday ? store.theme.todayFg : (isHol ? .red : store.theme.text))
                                                Spacer(minLength: 1)
                                                Text(ShiftClassifier.shortDay(d.dayName))
                                                    .font(.system(size: 8.5, weight: .bold))
                                                    .foregroundColor(isToday ? store.theme.todayFg : (isHol ? .red : (isWknd ? .orange : store.theme.muted)))
                                            }
                                            VStack(spacing: 1) {
                                                Text(info.line1)
                                                    .font(.system(size: isWorking ? 11.5 : 10.5, weight: .heavy))
                                                    .lineLimit(1)
                                                    .minimumScaleFactor(0.72)
                                                if !info.line2.isEmpty {
                                                    Text(info.line2)
                                                        .font(.system(size: isWorking ? 10.5 : 9, weight: .bold))
                                                        .lineLimit(1)
                                                        .minimumScaleFactor(0.72)
                                                }
                                            }
                                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                                            .padding(.vertical, 4)
                                            .padding(.horizontal, 2)
                                            .background(col.bg)
                                            .foregroundColor(col.fg)
                                            .cornerRadius(7)
                                        }
                                        .padding(5)
                                        .frame(maxWidth: .infinity, minHeight: 84)
                                        .background(cellBg)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 11)
                                                .stroke(isSel ? store.theme.accent : (isToday ? store.theme.todayBorder : Color.clear), lineWidth: isSel ? 2.5 : 2)
                                        )
                                        .cornerRadius(11)
                                    }
                                }
                            }

                            if let entry = selEntry, let info = selInfo {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(ShiftClassifier.shortDate(entry.date)) (\(entry.dayName)) • \(person.name)")
                                            .font(.caption.bold())
                                            .foregroundColor(store.theme.heading)
                                        Text("Vardiya: \(info.label) • İcapçı: \(sh.icapci[entry.date] ?? "Atanmamış")")
                                            .font(.caption2.bold())
                                            .foregroundColor(store.theme.text)
                                        if let hName = ShiftClassifier.holidayName(for: entry.date, in: sh) {
                                            Text("🇹🇷 \(hName)")
                                                .font(.caption2.bold())
                                                .foregroundColor(.red)
                                        }
                                    }
                                    Spacer()
                                    if let startMin = info.startMinutes {
                                        let targetMin = ((startMin - store.autoAlarmLeadMinutes) % 1440 + 1440) % 1440
                                        Button {
                                            store.addAlarm(hour: targetMin / 60, minute: targetMin % 60, label: "\(ShiftClassifier.shortDate(entry.date)) \(info.label)")
                                        } label: {
                                            Image(systemName: "alarm.fill")
                                                .padding(8)
                                                .background(store.theme.accent.opacity(0.18))
                                                .foregroundColor(store.theme.accent)
                                                .cornerRadius(8)
                                        }
                                    }
                                }
                                .padding(10)
                                .background(store.theme.soft)
                                .cornerRadius(12)
                            }
                        }
                        .padding(14)
                        .background(store.theme.card)
                        .overlay(
                            RoundedRectangle(cornerRadius: 18)
                                .stroke(store.theme.cardBorder, lineWidth: store.theme.isNeon ? 1.5 : 1)
                        )
                        .cornerRadius(18)
                        .sheet(isPresented: $showShareSheet) {
                            ShareScheduleSheet(userName: activeCalUser)
                        }
                    }

                    // Madde 10: Sistem Alarmı (Sadece uygulama içinden kurulan vardiya alarmları düzenlenebilir)
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            SectionHeadingRow(title: "SİSTEM VARDİYA ALARMLARI", icon: "alarm.fill", headingColor: store.theme.heading)
                            Spacer()
                            Text("Yalnızca uygulama içi")
                                .font(.system(size: 9.5, weight: .bold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(store.theme.accent.opacity(0.16))
                                .foregroundColor(store.theme.heading)
                                .cornerRadius(6)
                        }

                        Text("Buradan kurulan alarmlar iPhone bildirimlerine ve izin verildiyse Sistem Takvim alarmına otomatik işlenir. Sadece uygulama içinden oluşturulan vardiya alarmları düzenlenebilir.")
                            .font(.caption2)
                            .foregroundColor(store.theme.muted)

                        HStack {
                            DatePicker("Saat", selection: $newAlarmDate, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                            TextField("Alarm notu...", text: $newAlarmLabel)
                                .font(.caption)
                                .padding(8)
                                .background(store.theme.soft)
                                .cornerRadius(10)
                            Button("Kur") {
                                let comps = Calendar.current.dateComponents([.hour, .minute], from: newAlarmDate)
                                store.addAlarm(hour: comps.hour ?? 7, minute: comps.minute ?? 0, label: newAlarmLabel)
                                newAlarmLabel = ""
                            }
                            .font(.caption.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(store.theme.accent)
                            .foregroundColor(.white)
                            .cornerRadius(10)
                        }

                        ForEach(store.alarms) { alarm in
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(alarm.formattedTime).font(.headline.bold()).foregroundColor(store.theme.text)
                                        if alarm.syncedToSystem {
                                            Text("Sistem")
                                                .font(.system(size: 9, weight: .bold))
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 2)
                                                .background(Color.green.opacity(0.20))
                                                .foregroundColor(.green)
                                                .cornerRadius(5)
                                        }
                                    }
                                    Text(alarm.label).font(.caption2).foregroundColor(store.theme.muted)
                                }
                                Spacer()
                                if alarm.isAppManaged {
                                    Button {
                                        editingAlarm = alarm
                                    } label: {
                                        Image(systemName: "pencil")
                                            .font(.caption.bold())
                                            .padding(6)
                                            .background(store.theme.accent.opacity(0.15))
                                            .foregroundColor(store.theme.accent)
                                            .cornerRadius(7)
                                    }
                                    Toggle("", isOn: Binding(
                                        get: { alarm.enabled },
                                        set: { _ in store.toggleAlarm(alarm.id) }
                                    ))
                                    .labelsHidden()
                                    Button {
                                        store.deleteAlarm(alarm.id)
                                    } label: {
                                        Image(systemName: "trash").foregroundColor(.red)
                                    }
                                }
                            }
                            .padding(10)
                            .background(store.theme.soft)
                            .cornerRadius(12)
                        }
                    }
                    .padding(14)
                    .background(store.theme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(store.theme.cardBorder, lineWidth: store.theme.isNeon ? 1.5 : 1)
                    )
                    .cornerRadius(18)
                }
                .padding(14)
            }
            .background(store.theme.bg.ignoresSafeArea())
            .navigationTitle("Geniş Takvim & Alarm")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $editingAlarm) { alarm in
                EditAlarmSheet(alarm: alarm)
            }
        }
    }
}

// MARK: - 4. PROFİL VE AYARLAR (Madde 10, 11, 12, 13, 14)
struct SettingsTabView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // Profile + App Icon
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            if let uiImg = UIImage(named: "AppLogo") {
                                Image(uiImage: uiImg)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 50, height: 50)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("BakımEvi-Vardiya")
                                    .font(.headline.bold())
                                    .foregroundColor(store.theme.heading)
                                Text("Kişisel profil ve canlı vardiya ayarları")
                                    .font(.caption)
                                    .foregroundColor(store.theme.muted)
                            }
                        }

                        SectionHeadingRow(title: "KULLANICI PROFİLİ", icon: "person.fill", headingColor: store.theme.heading)
                        Picker("Personel", selection: $store.selectedUser) {
                            ForEach(store.allUsers, id: \.self) { name in
                                Text(name).tag(name)
                            }
                        }
                        .onChange(of: store.selectedUser) { newVal in
                            store.calendarUser = newVal
                            store.savePrefs()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(store.theme.card)
                    .cornerRadius(18)

                    // Excel Link & Auto Update Interval
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            SectionHeadingRow(title: "OTOMATİK GÜNCELLEME", icon: "arrow.triangle.2.circlepath", headingColor: store.theme.heading)
                            Spacer()
                            Text(store.syncStatusText).font(.caption2.bold()).foregroundColor(store.theme.accent)
                        }

                        TextField("Google E-Tablo Linki", text: $store.excelUrl)
                            .font(.caption)
                            .padding(10)
                            .background(store.theme.soft)
                            .cornerRadius(10)
                            .onChange(of: store.excelUrl) { _ in store.savePrefs() }

                        TextField("Apps Script URL (Özel tablo için isteğe bağlı)", text: $store.gasUrl)
                            .font(.caption)
                            .padding(10)
                            .background(store.theme.soft)
                            .cornerRadius(10)
                            .onChange(of: store.gasUrl) { _ in store.savePrefs() }

                        Text("Güncelleme Vakit Aralığı").font(.caption.bold()).foregroundColor(store.theme.heading)
                        HStack(spacing: 8) {
                            ForEach(SyncIntervalOption.allCases) { opt in
                                Button {
                                    store.syncInterval = opt
                                    store.savePrefs()
                                    store.startAutoSyncTimer()
                                } label: {
                                    Text(opt.title)
                                        .font(.caption.bold())
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(store.syncInterval == opt ? store.theme.accent : store.theme.soft)
                                        .foregroundColor(store.syncInterval == opt ? .white : store.theme.text)
                                        .cornerRadius(10)
                                }
                            }
                        }

                        Button {
                            Task { await store.syncNow() }
                        } label: {
                            Text("Linkten Şimdi Güncelle")
                                .font(.caption.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(store.theme.accent)
                                .foregroundColor(.white)
                                .cornerRadius(12)
                        }
                    }
                    .padding(14)
                    .background(store.theme.card)
                    .cornerRadius(18)

                    // Permissions (Bildirim + Sistem Takvim Alarmı)
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeadingRow(title: "SİSTEM ALARM & BİLDİRİM İZİNLERİ", icon: "bell.badge.fill", headingColor: store.theme.heading)

                        HStack {
                            VStack(alignment: .leading) {
                                Text("Bildirim Alarmı (Zaman Hassas)").font(.caption.bold()).foregroundColor(store.theme.text)
                                Text(store.notificationStatus).font(.caption2).foregroundColor(store.theme.muted)
                            }
                            Spacer()
                            Button("İzin Ver") { store.requestNotificationPermission() }
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(store.theme.accent.opacity(0.18))
                                .foregroundColor(store.theme.accent)
                                .cornerRadius(8)
                        }
                        .padding(10)
                        .background(store.theme.soft)
                        .cornerRadius(12)

                        HStack {
                            VStack(alignment: .leading) {
                                Text("iPhone Sistem Takvim Alarmı").font(.caption.bold()).foregroundColor(store.theme.text)
                                Text(store.calendarPermissionStatus).font(.caption2).foregroundColor(store.theme.muted)
                            }
                            Spacer()
                            Button("Bağla") { store.requestCalendarPermission() }
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(store.theme.accent.opacity(0.18))
                                .foregroundColor(store.theme.accent)
                                .cornerRadius(8)
                        }
                        .padding(10)
                        .background(store.theme.soft)
                        .cornerRadius(12)
                    }
                    .padding(14)
                    .background(store.theme.card)
                    .cornerRadius(18)

                    // Madde 11–14: 6 Tema × 2 Mod (Aydınlık & Koyu = 12 Görünüm)
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            SectionHeadingRow(title: "TEMALAR (6 TEMA × AYDINLIK / KOYU)", icon: "paintpalette.fill", headingColor: store.theme.heading)
                            Spacer()
                        }

                        // Global Aydınlık / Koyu hızlı geçişi
                        Picker("Görünüm Modu", selection: Binding(
                            get: { store.themeMode },
                            set: { store.setThemeMode($0) }
                        )) {
                            ForEach(AppThemeMode.allCases) { m in
                                Label(m.title, systemImage: m.icon).tag(m)
                            }
                        }
                        .pickerStyle(.segmented)

                        ForEach(AppThemeCategory.allCases) { cat in
                            let palettes = AppThemePalette.allCases.filter { $0.category == cat }
                            VStack(alignment: .leading, spacing: 8) {
                                Text(cat.rawValue)
                                    .font(.caption.bold())
                                    .foregroundColor(store.theme.heading)

                                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                                    ForEach(palettes) { pal in
                                        let preview = pal.resolved(mode: store.themeMode)
                                        let isPalActive = store.themePalette == pal

                                        VStack(alignment: .leading, spacing: 8) {
                                            HStack(spacing: 5) {
                                                Circle().fill(preview.bg).frame(width: 18, height: 18).overlay(Circle().stroke(Color.gray.opacity(0.4), lineWidth: 1))
                                                Circle().fill(preview.accent).frame(width: 18, height: 18)
                                                Circle().fill(preview.secondaryAccent).frame(width: 18, height: 18)
                                                Spacer()
                                                if isPalActive {
                                                    Image(systemName: "checkmark.circle.fill")
                                                        .foregroundColor(store.theme.accent)
                                                        .font(.caption)
                                                }
                                            }

                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(pal.name)
                                                    .font(.subheadline.bold())
                                                    .foregroundColor(store.theme.text)
                                                    .lineLimit(1)
                                                Text(pal.subtitle)
                                                    .font(.system(size: 10.5))
                                                    .foregroundColor(store.theme.muted)
                                                    .lineLimit(2)
                                            }

                                            // Her tema kartının içinde doğrudan Aydınlık & Koyu seçim düğmeleri
                                            HStack(spacing: 6) {
                                                ForEach(AppThemeMode.allCases) { m in
                                                    let isExact = store.themePalette == pal && store.themeMode == m
                                                    Button {
                                                        store.setTheme(palette: pal, mode: m)
                                                    } label: {
                                                        HStack(spacing: 3) {
                                                            Image(systemName: m.icon).font(.system(size: 9))
                                                            Text(m.title).font(.system(size: 10, weight: .bold))
                                                        }
                                                        .frame(maxWidth: .infinity)
                                                        .padding(.vertical, 6)
                                                        .background(isExact ? store.theme.accent : store.theme.card)
                                                        .foregroundColor(isExact ? .white : store.theme.text)
                                                        .cornerRadius(8)
                                                    }
                                                }
                                            }
                                        }
                                        .padding(11)
                                        .background(store.theme.soft)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 15)
                                                .stroke(
                                                    isPalActive ? store.theme.accent : (pal.isNeon ? preview.accent.opacity(0.45) : store.theme.muted.opacity(0.2)),
                                                    lineWidth: isPalActive ? 2.4 : 1
                                                )
                                        )
                                        .cornerRadius(15)
                                    }
                                }
                            }
                        }
                    }
                    .padding(14)
                    .background(store.theme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(store.theme.cardBorder, lineWidth: store.theme.isNeon ? 1.5 : 1)
                    )
                    .cornerRadius(18)
                    // Sokak Hayvanı Piksel Dostlar Ayarı
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeadingRow(title: "🐾 SOKAK DOSTLARI (PİKSEL)", icon: "pawprint.fill", headingColor: store.theme.heading)
                        Toggle(isOn: Binding(
                            get: { store.pixelPetsEnabled },
                            set: { val in
                                store.pixelPetsEnabled = val
                                store.savePrefs()
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Gezinen Piksel Kedi & Köpek")
                                    .font(.subheadline.bold())
                                    .foregroundColor(store.theme.text)
                                Text("Alt kenarda gezinen etkileşimli 2B piksel dostlar (dokununca zıplar ve sevgi balonu çıkar).")
                                    .font(.caption2)
                                    .foregroundColor(store.theme.muted)
                            }
                        }
                        .tint(store.theme.accent)
                    }
                    .padding(14)
                    .background(store.theme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(store.theme.cardBorder, lineWidth: store.theme.isNeon ? 1.5 : 1)
                    )
                    .cornerRadius(18)
                }
                .padding(14)
            }
            .background(store.theme.bg.ignoresSafeArea())
            .navigationTitle("Profil ve Ayarlar")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}


// MARK: - Tek Tuşla Açılan Görev Filtresi Modalı (Madde 3)
struct ExcelRoleFilterSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let roleOrder: [String]
    let roleMembers: [String: [String]]
    let totalCount: Int
    @Binding var selectedRole: String

    var body: some View {
        NavigationStack {
            List {
                Button {
                    selectedRole = "TÜMÜ"
                    dismiss()
                } label: {
                    HStack {
                        Text("Tümü (\(totalCount) personel)")
                            .font(.subheadline.bold())
                            .foregroundColor(store.theme.text)
                        Spacer()
                        if selectedRole == "TÜMÜ" {
                            Image(systemName: "checkmark.circle.fill").foregroundColor(store.theme.accent)
                        }
                    }
                }
                ForEach(roleOrder, id: \.self) { grp in
                    let cnt = roleMembers[grp]?.count ?? 0
                    Button {
                        selectedRole = grp
                        dismiss()
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(ShiftClassifier.roleDotColor(grp, isDark: store.theme.isDark))
                                .frame(width: 10, height: 10)
                            Text("\(grp) (\(cnt))")
                                .font(.subheadline.bold())
                                .foregroundColor(store.theme.text)
                            Spacer()
                            if selectedRole == grp {
                                Image(systemName: "checkmark.circle.fill").foregroundColor(store.theme.accent)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Görev Filtresi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Etkileşimli 2B Piksel Gezinen Kedi & Köpek (Madde 12)
struct PixelPetsOverlayView: View {
    @State private var catX: CGFloat = 0.22
    @State private var catDir: CGFloat = 1
    @State private var catJump: CGFloat = 0
    @State private var catMsg: String? = nil

    @State private var dogX: CGFloat = 0.76
    @State private var dogDir: CGFloat = -1
    @State private var dogJump: CGFloat = 0
    @State private var dogMsg: String? = nil

    @State private var walkFrame: Int = 0
    private let timer = Timer.publish(every: 0.16, on: .main, in: .common).autoconnect()

    private let catQuotes = ["Miyav! Kolay gelsin! 🐾", "Pati gücü! ❤️", "EsEs! ❤️🖤"]
    private let dogQuotes = ["Hav! İyi nöbetler! 🐾", "Sadık dostun burada! ❤️", "EsEs! ❤️🖤"]

    var body: some View {
        GeometryReader { geo in
            let w = max(CGFloat(240), geo.size.width)
            ZStack(alignment: .bottomLeading) {
                // Piksel Kedi
                VStack(spacing: 2) {
                    if let msg = catMsg {
                        Text(msg)
                            .font(.system(size: 10, weight: .heavy))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.78))
                            .foregroundColor(.white)
                            .cornerRadius(8)
                    }
                    PixelSpriteView(isDog: false, step: walkFrame % 2)
                        .scaleEffect(x: catDir, y: 1)
                }
                .offset(x: catX * (w - 48) + 8, y: -catJump)
                .onTapGesture {
                    catMsg = catQuotes.randomElement()
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.45)) { catJump = 22 }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                        withAnimation(.easeOut(duration: 0.22)) { catJump = 0 }
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { catMsg = nil }
                }

                // Piksel Köpek
                VStack(spacing: 2) {
                    if let msg = dogMsg {
                        Text(msg)
                            .font(.system(size: 10, weight: .heavy))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.78))
                            .foregroundColor(.white)
                            .cornerRadius(8)
                    }
                    PixelSpriteView(isDog: true, step: (walkFrame + 1) % 2)
                        .scaleEffect(x: dogDir, y: 1)
                }
                .offset(x: dogX * (w - 48) + 8, y: -dogJump)
                .onTapGesture {
                    dogMsg = dogQuotes.randomElement()
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.45)) { dogJump = 24 }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                        withAnimation(.easeOut(duration: 0.22)) { dogJump = 0 }
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { dogMsg = nil }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .frame(height: 62)
        .onReceive(timer) { _ in
            walkFrame += 1
            catX += catDir * 0.008
            if catX > 0.92 { catX = 0.92; catDir = -1 }
            if catX < 0.04 { catX = 0.04; catDir = 1 }
            dogX += dogDir * 0.010
            if dogX > 0.92 { dogX = 0.92; dogDir = -1 }
            if dogX < 0.04 { dogX = 0.04; dogDir = 1 }
        }
    }
}

struct PixelSpriteView: View {
    let isDog: Bool
    let step: Int

    var body: some View {
        Canvas { ctx, size in
            let grid: [String] = isDog ? [
                "........oo..",
                ".......oooo.",
                ".o....oowoo.",
                "..o..ooooob.",
                "..oooooooo..",
                "..oooooooo..",
                "...o....o...",
                step == 0 ? "..o......o.." : "...o....o..."
            ] : [
                ".......o..o.",
                ".o....oooooo",
                "..o...owwwwo",
                "..o...oooooo",
                "...oooooooo.",
                "...oooooooo.",
                "....o....o..",
                step == 0 ? "...o......o." : "....o....o.."
            ]
            let px: CGFloat = 3.2
            let bodyColor: Color = isDog ? Color(hex: "D97706") : Color(hex: "F59E0B")
            for (r, row) in grid.enumerated() {
                for (c, ch) in row.enumerated() {
                    if ch == "." { continue }
                    let rect = CGRect(x: CGFloat(c) * px, y: CGFloat(r) * px, width: px, height: px)
                    let col: Color = (ch == "w") ? .white : ((ch == "b") ? .black : bodyColor)
                    ctx.fill(Path(rect), with: .color(col))
                }
            }
        }
        .frame(width: 40, height: 28)
    }
}
