import SwiftUI
import UIKit

// MARK: - iOS Sistem Paylaşım Penceresi (UIActivityViewController)
struct ActivityShareView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Görsel Olarak Paylaşılacak Vardiya Kartı (ImageRenderer ile PNG üretilir)
struct TraditionalMonthColor {
    let name: String
    let label: String
    let primary: Color
    let soft: Color
    let tint: Color
    let darkTint: Color

    static func forIsoDate(_ iso: String) -> TraditionalMonthColor {
        let parts = iso.split(separator: "-")
        let m = parts.count >= 2 ? (Int(parts[1]) ?? 12) : 12
        switch m {
        case 1:  return .init(name: "OCAK",    label: "Lal Kırmızısı",      primary: Color(hex: "991B1B"), soft: Color(hex: "FEE2E2"), tint: Color(hex: "FEF2F2"), darkTint: Color(hex: "220B0B"))
        case 2:  return .init(name: "ŞUBAT",   label: "Ametist Moru",       primary: Color(hex: "6D28D9"), soft: Color(hex: "EDE9FE"), tint: Color(hex: "F5F3FF"), darkTint: Color(hex: "190E2B"))
        case 3:  return .init(name: "MART",    label: "Akuamarin",          primary: Color(hex: "0E7490"), soft: Color(hex: "CFFAFE"), tint: Color(hex: "ECFEFF"), darkTint: Color(hex: "091E24"))
        case 4:  return .init(name: "NİSAN",   label: "Bahar Pembesi",      primary: Color(hex: "BE185D"), soft: Color(hex: "FCE7F3"), tint: Color(hex: "FDF2F8"), darkTint: Color(hex: "240B18"))
        case 5:  return .init(name: "MAYIS",   label: "Zümrüt Yeşili",      primary: Color(hex: "047857"), soft: Color(hex: "D1FAE5"), tint: Color(hex: "ECFDF5"), darkTint: Color(hex: "071F17"))
        case 6:  return .init(name: "HAZİRAN", label: "Lavanta İndigo",     primary: Color(hex: "4338CA"), soft: Color(hex: "E0E7FF"), tint: Color(hex: "EEF2FF"), darkTint: Color(hex: "11102B"))
        case 7:  return .init(name: "TEMMUZ",  label: "Yakut Kırmızısı",    primary: Color(hex: "BE123C"), soft: Color(hex: "FFE4E6"), tint: Color(hex: "FFF1F2"), darkTint: Color(hex: "260A13"))
        case 8:  return .init(name: "AĞUSTOS", label: "Peridot Yeşili",     primary: Color(hex: "4D7C0F"), soft: Color(hex: "ECFCCB"), tint: Color(hex: "F7FEE7"), darkTint: Color(hex: "152107"))
        case 9:  return .init(name: "EYLÜL",   label: "Safir Mavisi",       primary: Color(hex: "1D4ED8"), soft: Color(hex: "DBEAFE"), tint: Color(hex: "EFF6FF"), darkTint: Color(hex: "0B162E"))
        case 10: return .init(name: "EKİM",    label: "Sonbahar Turuncusu", primary: Color(hex: "C2410C"), soft: Color(hex: "FFEDD5"), tint: Color(hex: "FFF7ED"), darkTint: Color(hex: "261207"))
        case 11: return .init(name: "KASIM",   label: "Topaz Altın",        primary: Color(hex: "B45309"), soft: Color(hex: "FEF3C7"), tint: Color(hex: "FFFBEB"), darkTint: Color(hex: "241607"))
        default: return .init(name: "ARALIK",  label: "Kış Turkuazı",       primary: Color(hex: "0F766E"), soft: Color(hex: "CCFBF1"), tint: Color(hex: "F0FDFA"), darkTint: Color(hex: "081F1E"))
        }
    }
}

struct ScheduleExportCardView: View {
    let userName: String
    let roleName: String
    let rangeTitle: String
    let items: [ShareScheduleDayItem]
    let theme: ResolvedTheme

    private var workCount: Int {
        items.filter { $0.info.category == .day || $0.info.category == .night || $0.info.category == .field }.count
    }

    private var totalHours: Int {
        Int(items.reduce(0.0) { $0 + $1.info.hours }.rounded())
    }

    private var leaveCount: Int {
        items.filter { $0.info.category == .leave || $0.info.category == .report }.count
    }

    private var monthColor: TraditionalMonthColor {
        TraditionalMonthColor.forIsoDate(items.first?.date ?? "")
    }

    var body: some View {
        let mc = monthColor
        VStack(alignment: .leading, spacing: 12) {
            // 12 Ay Geleneksel Dünya Renk Şeridi
            HStack {
                Text("\(mc.name) • \(mc.label.uppercased())")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(.white)
                Spacer()
                Text(rangeTitle)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.92))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(mc.primary)
            .cornerRadius(12)

            // Üst marka başlığı
            HStack(spacing: 10) {
                if let uiImg = UIImage(named: "AppLogo") {
                    Image(uiImage: uiImg)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 42, height: 42)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("BAKIMEVİ VARDİYA")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundColor(theme.heading)
                    Text(userName)
                        .font(.system(size: 18, weight: .heavy))
                        .foregroundColor(theme.text)
                    Text("\(roleName) • \(rangeTitle)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(theme.muted)
                }
                Spacer()
            }

            // Özet istatistik şeridi
            HStack(spacing: 8) {
                summaryChip(title: "Çalışma", value: "\(workCount) gün", color: theme.workDayFg, bg: theme.workDayBg)
                summaryChip(title: "Toplam Saat", value: "\(totalHours) sa", color: theme.heading, bg: theme.soft)
                summaryChip(title: "İzin / Tatil", value: "\(leaveCount) gün", color: theme.leaveDayFg, bg: theme.leaveDayBg)
            }

            // Günler tablosu (7 sütunlu görsel takvim veya kompakt liste)
            if items.count <= 14 {
                VStack(spacing: 6) {
                    ForEach(items) { item in
                        let pill = theme.pillColors(for: item.info.category)
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("\(ShiftClassifier.shortDate(item.date)) • \(ShiftClassifier.shortDay(item.dayName))")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(item.holidayName != nil ? theme.holidayDayFg : theme.text)
                                if let hol = item.holidayName {
                                    Text("🇹🇷 \(hol)")
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .foregroundColor(theme.holidayDayFg)
                                }
                            }
                            Spacer()
                            Text(item.info.label)
                                .font(.system(size: 11, weight: .heavy))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(pill.bg)
                                .foregroundColor(pill.fg)
                                .cornerRadius(8)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(item.holidayName != nil ? theme.holidayDayBg.opacity(0.6) : theme.soft)
                        .cornerRadius(10)
                    }
                }
            } else {
                let cols = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)
                LazyVGrid(columns: cols, spacing: 5) {
                    ForEach(items) { item in
                        let pill = theme.pillColors(for: item.info.category)
                        let isWorking = item.info.category == .day || item.info.category == .night || item.info.category == .field
                        VStack(spacing: 3) {
                            HStack(spacing: 1) {
                                Text(String(item.date.suffix(2)))
                                    .font(.system(size: 10, weight: .heavy))
                                    .foregroundColor(item.holidayName != nil ? theme.holidayDayFg : theme.text)
                                Spacer(minLength: 0)
                                Text(ShiftClassifier.shortDay(item.dayName))
                                    .font(.system(size: 7.5, weight: .bold))
                                    .foregroundColor(item.holidayName != nil ? theme.holidayDayFg : (item.isWeekend ? .orange : theme.muted))
                            }
                            VStack(spacing: 0) {
                                Text(item.info.line1)
                                    .font(.system(size: isWorking ? 9 : 8.5, weight: .heavy))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.65)
                                if !item.info.line2.isEmpty {
                                    Text(item.info.line2)
                                        .font(.system(size: 8, weight: .bold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.65)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .background(pill.bg)
                            .foregroundColor(pill.fg)
                            .cornerRadius(6)
                        }
                        .padding(4)
                        .background(item.holidayName != nil ? theme.holidayDayBg : (item.isWeekend ? Color.orange.opacity(theme.isDark ? 0.2 : 0.12) : theme.soft))
                        .cornerRadius(8)
                    }
                }
            }

            HStack {
                Text("Bakımevi Vardiya • \(ShiftClassifier.formatSyncTimestamp(Date()))")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(theme.muted)
                Spacer()
                Text("\(items.count) gün")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundColor(theme.heading)
            }
        }
        .padding(16)
        .frame(width: 400)
        .background(theme.isDark ? mc.darkTint : mc.tint)
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(mc.primary, lineWidth: 2.5)
        )
        .cornerRadius(20)
    }

    private func summaryChip(title: String, value: String, color: Color, bg: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.system(size: 9.5, weight: .bold)).foregroundColor(color.opacity(0.85))
            Text(value).font(.system(size: 13, weight: .heavy)).foregroundColor(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(bg)
        .cornerRadius(10)
    }
}

// MARK: - Vardiya Görseli Paylaşım Ekranı (Madde 15)
struct ShareScheduleSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let userName: String

    @State private var preset: ShareRangePreset = .week
    @State private var startDate: Date = Date()
    @State private var endDate: Date = Date()
    @State private var renderedImage: UIImage? = nil
    @State private var showActivitySheet = false

    private var scheduleItems: [ShareScheduleDayItem] {
        store.collectShifts(for: userName, from: startDate, to: endDate)
    }

    private var rangeTitle: String {
        let s = ShiftClassifier.dateToIso(min(startDate, endDate))
        let e = ShiftClassifier.dateToIso(max(startDate, endDate))
        return "\(ShiftClassifier.shortDate(s)) – \(ShiftClassifier.shortDate(e))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // Aralık modu seçimi
                    Picker("Paylaşım Aralığı", selection: $preset) {
                        ForEach(ShareRangePreset.allCases) { opt in
                            Text(opt.rawValue).tag(opt)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: preset) { newPreset in
                        applyPreset(newPreset)
                    }

                    // Tarih aralığı seçiciler (tüm modlarda özgürce düzenlenebilir)
                    VStack(spacing: 10) {
                        HStack {
                            Text("Başlangıç")
                                .font(.caption.bold())
                                .foregroundColor(store.theme.heading)
                            Spacer()
                            DatePicker("", selection: $startDate, displayedComponents: .date)
                                .labelsHidden()
                                .environment(\.locale, Locale(identifier: "tr_TR"))
                        }
                        Divider()
                        HStack {
                            Text("Bitiş")
                                .font(.caption.bold())
                                .foregroundColor(store.theme.heading)
                            Spacer()
                            DatePicker("", selection: $endDate, displayedComponents: .date)
                                .labelsHidden()
                                .environment(\.locale, Locale(identifier: "tr_TR"))
                        }
                    }
                    .padding(12)
                    .background(store.theme.card)
                    .cornerRadius(14)

                    // Canlı görsel önizleme
                    VStack(alignment: .leading, spacing: 6) {
                        Text("GÖRSEL ÖNİZLEME (\(scheduleItems.count) GÜN)")
                            .font(.caption.bold())
                            .foregroundColor(store.theme.heading)

                        ScrollView(.horizontal, showsIndicators: false) {
                            ScheduleExportCardView(
                                userName: userName,
                                roleName: store.roleForUser(userName),
                                rangeTitle: rangeTitle,
                                items: scheduleItems,
                                theme: store.theme
                            )
                            .scaleEffect(0.88, anchor: .topLeading)
                            .frame(width: 356, alignment: .topLeading)
                        }
                    }

                    Button {
                        renderAndShare()
                    } label: {
                        Label("Görsel Olarak Paylaş (PNG)", systemImage: "square.and.arrow.up.fill")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(store.theme.accent)
                            .foregroundColor(.white)
                            .cornerRadius(14)
                    }
                }
                .padding(14)
            }
            .background(store.theme.bg.ignoresSafeArea())
            .navigationTitle("Vardiya Görseli Paylaş")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                        .foregroundColor(store.theme.accent)
                }
            }
            .onAppear {
                applyPreset(.week)
            }
            .sheet(isPresented: $showActivitySheet) {
                if let img = renderedImage {
                    ActivityShareView(items: [img])
                }
            }
        }
    }

    private func applyPreset(_ p: ShareRangePreset) {
        let cal = Calendar.current
        let baseDate = ShiftClassifier.isoToDate(store.selectedDate) ?? Date()
        switch p {
        case .week:
            if let sh = store.activeSheet, !sh.dates.isEmpty {
                let slice = Array(sh.dates.dropFirst(store.weekStartIdx).prefix(7))
                if let f = slice.first.flatMap({ ShiftClassifier.isoToDate($0.date) }),
                   let l = slice.last.flatMap({ ShiftClassifier.isoToDate($0.date) }) {
                    startDate = f
                    endDate = l
                    return
                }
            }
            startDate = baseDate
            endDate = cal.date(byAdding: .day, value: 6, to: baseDate) ?? baseDate
        case .month:
            if let sh = store.activeSheet,
               let f = sh.dates.first.flatMap({ ShiftClassifier.isoToDate($0.date) }),
               let l = sh.dates.last.flatMap({ ShiftClassifier.isoToDate($0.date) }) {
                startDate = f
                endDate = l
            } else {
                startDate = baseDate
                endDate = cal.date(byAdding: .day, value: 29, to: baseDate) ?? baseDate
            }
        case .custom:
            break
        }
    }

    @MainActor
    private func renderAndShare() {
        let card = ScheduleExportCardView(
            userName: userName,
            roleName: store.roleForUser(userName),
            rangeTitle: rangeTitle,
            items: scheduleItems,
            theme: store.theme
        )
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3.0
        if let uiImage = renderer.uiImage {
            renderedImage = uiImage
            showActivitySheet = true
        }
    }
}

// MARK: - Uygulama İçi Vardiya Alarmı Düzenleme Sayfası (Madde 10)
struct EditAlarmSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let alarm: CustomAlarm
    @State private var alarmTime: Date = Date()
    @State private var label: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Vardiya Alarmı Saati") {
                    DatePicker("Saat", selection: $alarmTime, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                        .frame(maxWidth: .infinity)
                }
                Section("Alarm Notu") {
                    TextField("Örn: Gece Nöbeti Hazırlık", text: $label)
                }
                Section {
                    HStack {
                        Image(systemName: "lock.shield.fill").foregroundColor(store.theme.accent)
                        Text("Yalnızca Bakımevi Vardiya içinden oluşturulan alarmlar düzenlenebilir ve iPhone sistem alarmına aktarılır.")
                            .font(.caption)
                            .foregroundColor(store.theme.muted)
                    }
                }
            }
            .navigationTitle("Vardiya Alarmını Düzenle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("İptal") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kaydet") {
                        let comps = Calendar.current.dateComponents([.hour, .minute], from: alarmTime)
                        store.updateAlarm(alarm.id, hour: comps.hour ?? alarm.hour, minute: comps.minute ?? alarm.minute, label: label)
                        dismiss()
                    }
                    .bold()
                }
            }
            .onAppear {
                label = alarm.label
                var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
                comps.hour = alarm.hour
                comps.minute = alarm.minute
                alarmTime = Calendar.current.date(from: comps) ?? Date()
            }
        }
    }
}


// MARK: - Filtrelenmiş Excel Tablosu PNG Görsel Paylaşım (Madde 4 & 12 Ay Rengi)
struct ExcelExportCardView: View {
    let sheetTitle: String
    let filterSummary: String
    let dates: [DateEntry]
    let staff: [StaffMember]
    let sheet: SheetData
    let theme: ResolvedTheme

    private var monthColor: TraditionalMonthColor {
        TraditionalMonthColor.forIsoDate(dates.first?.date ?? sheet.dates.first?.date ?? "")
    }

    var body: some View {
        let mc = monthColor
        let maxDates = Array(dates.prefix(16))
        let maxStaff = Array(staff.prefix(24))
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("🐾 \(mc.name) • \(mc.label.uppercased())")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(.white)
                Spacer()
                Text(sheetTitle)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.92))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(mc.primary)
            .cornerRadius(10)

            HStack {
                Text("BakımEvi-Vardiya • Excel Çıktısı")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundColor(theme.heading)
                Spacer()
                Text(filterSummary)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(theme.muted)
                    .lineLimit(1)
            }

            VStack(spacing: 3) {
                HStack(spacing: 3) {
                    Text("PERSONEL (\(staff.count))")
                        .font(.system(size: 8.5, weight: .heavy))
                        .foregroundColor(mc.primary)
                        .frame(width: 112, alignment: .leading)
                    ForEach(maxDates) { d in
                        VStack(spacing: 0) {
                            Text(String(d.date.suffix(2)))
                                .font(.system(size: 8.5, weight: .heavy))
                                .foregroundColor(theme.text)
                            Text(ShiftClassifier.shortDay(d.dayName))
                                .font(.system(size: 7, weight: .bold))
                                .foregroundColor(theme.muted)
                        }
                        .frame(width: 34)
                    }
                }
                .padding(.vertical, 3)

                ForEach(maxStaff) { p in
                    let pCol = ShiftClassifier.staffColor(for: p.name)
                    HStack(spacing: 3) {
                        HStack(spacing: 4) {
                            Circle().fill(pCol).frame(width: 6, height: 6)
                            Text(p.name)
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundColor(theme.text)
                                .lineLimit(1)
                        }
                        .frame(width: 112, alignment: .leading)

                        ForEach(maxDates) { d in
                            let info = ShiftClassifier.classify(p.shifts[d.date])
                            let pill = theme.pillColors(for: info.category)
                            Text(info.short)
                                .font(.system(size: 7.5, weight: .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)
                                .frame(width: 34, height: 18)
                                .background(pill.bg)
                                .foregroundColor(pill.fg)
                                .cornerRadius(4)
                        }
                    }
                    .padding(.vertical, 2)
                    .padding(.horizontal, 4)
                    .background(theme.soft.opacity(0.65))
                    .cornerRadius(5)
                }
            }

            HStack {
                Text("BakımEvi-Vardiya • \(ShiftClassifier.formatSyncTimestamp(Date()))")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundColor(theme.muted)
                Spacer()
                Text("\(staff.count) kişi • \(dates.count) gün")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundColor(mc.primary)
            }
        }
        .padding(14)
        .frame(width: max(CGFloat(380), CGFloat(140 + maxDates.count * 37)))
        .background(theme.isDark ? mc.darkTint : mc.tint)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(mc.primary, lineWidth: 2)
        )
        .cornerRadius(16)
    }
}

struct ExcelSharePngSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let sheetTitle: String
    let filterSummary: String
    let dates: [DateEntry]
    let staff: [StaffMember]
    let sheet: SheetData

    @State private var renderedImage: UIImage? = nil
    @State private var showActivitySheet = false

    var body: some View {
        NavigationStack {
            ScrollView([.vertical, .horizontal]) {
                VStack(spacing: 14) {
                    ExcelExportCardView(
                        sheetTitle: sheetTitle,
                        filterSummary: filterSummary,
                        dates: dates,
                        staff: staff,
                        sheet: sheet,
                        theme: store.theme
                    )
                    .padding(12)
                }
            }
            .background(store.theme.bg.ignoresSafeArea())
            .navigationTitle("Excel PNG Çıktısı")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Kapat") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        renderAndShare()
                    } label: {
                        Label("PNG Paylaş", systemImage: "square.and.arrow.up")
                            .bold()
                    }
                }
            }
            .sheet(isPresented: $showActivitySheet) {
                if let img = renderedImage {
                    ActivityShareView(items: [img])
                }
            }
        }
    }

    @MainActor
    private func renderAndShare() {
        let card = ExcelExportCardView(
            sheetTitle: sheetTitle,
            filterSummary: filterSummary,
            dates: dates,
            staff: staff,
            sheet: sheet,
            theme: store.theme
        )
        let renderer = ImageRenderer(content: card)
        renderer.scale = 2.0
        if let uiImg = renderer.uiImage {
            renderedImage = uiImg
            showActivitySheet = true
        }
    }
}
