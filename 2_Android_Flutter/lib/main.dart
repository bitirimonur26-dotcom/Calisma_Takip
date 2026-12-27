import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();
  runApp(const BakimeviVardiyaApp());
}

// ============================================================================
// DATA MODELS
// ============================================================================
class DateEntry {
  final String date;
  final String dayName;
  const DateEntry({required this.date, required this.dayName});
  factory DateEntry.fromJson(Map<String, dynamic> j) =>
      DateEntry(date: j['date'] ?? '', dayName: j['dayName'] ?? '');
}

class StaffMember {
  final String name;
  final String role;
  final Map<String, String> shifts;
  const StaffMember({required this.name, required this.role, required this.shifts});
  factory StaffMember.fromJson(Map<String, dynamic> j) {
    final raw = (j['shifts'] as Map<String, dynamic>? ?? {});
    return StaffMember(
      name: j['name'] ?? '',
      role: j['role'] ?? '',
      shifts: raw.map((k, v) => MapEntry(k, v.toString())),
    );
  }
}

class SheetData {
  final String title;
  final List<DateEntry> dates;
  final List<StaffMember> staff;
  final Map<String, String> icapci;
  const SheetData({required this.title, required this.dates, required this.staff, required this.icapci});
  factory SheetData.fromJson(Map<String, dynamic> j) => SheetData(
        title: j['title'] ?? '',
        dates: (j['dates'] as List<dynamic>? ?? []).map((e) => DateEntry.fromJson(e)).toList(),
        staff: (j['staff'] as List<dynamic>? ?? []).map((e) => StaffMember.fromJson(e)).toList(),
        icapci: (j['icapci'] as Map<String, dynamic>? ?? {}).map((k, v) => MapEntry(k, v.toString())),
      );
}

enum ShiftCategory { day, night, leave, report, field, empty }

class ShiftInfo {
  final ShiftCategory category;
  final String label;
  final String short;
  final String line1;
  final String line2;
  final double hours;
  final int? startMinutes;
  final int? endMinutes;
  final bool crossesMidnight;
  const ShiftInfo({
    required this.category,
    required this.label,
    required this.short,
    required this.line1,
    required this.line2,
    required this.hours,
    this.startMinutes,
    this.endMinutes,
    this.crossesMidnight = false,
  });
}

class LiveShiftStatus {
  final String badge;
  final String headline;
  final String detail;
  final bool isActiveNow;
  final ShiftCategory category;
  const LiveShiftStatus({
    required this.badge,
    required this.headline,
    required this.detail,
    required this.isActiveNow,
    required this.category,
  });
}

enum SyncHealthState { upToDate, updateAvailable, failed }

enum ExcelDayShiftFilter { all, working, day, night, off }

enum ShareRangePreset { week, month, custom }

class CustomAlarm {
  final String id;
  int hour;
  int minute;
  String label;
  bool enabled;
  final bool isAppManaged;

  CustomAlarm({
    required this.id,
    required this.hour,
    required this.minute,
    required this.label,
    required this.enabled,
    this.isAppManaged = true,
  });

  String get formatted => '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {
        'id': id,
        'hour': hour,
        'minute': minute,
        'label': label,
        'enabled': enabled,
        'isAppManaged': isAppManaged,
      };

  factory CustomAlarm.fromJson(Map<String, dynamic> j) => CustomAlarm(
        id: j['id'] ?? '',
        hour: j['hour'] ?? 7,
        minute: j['minute'] ?? 0,
        label: j['label'] ?? 'Vardiya Alarmı',
        enabled: j['enabled'] ?? true,
        isAppManaged: j['isAppManaged'] ?? true,
      );
}

class ShareDayItem {
  final String date;
  final String dayName;
  final ShiftInfo info;
  final String? holidayName;
  final bool isWeekend;
  const ShareDayItem({
    required this.date,
    required this.dayName,
    required this.info,
    this.holidayName,
    required this.isWeekend,
  });
}

// ============================================================================
// 6 TEMA × 2 MOD (AYDINLIK / KOYU) = 12 GÖRÜNÜM (Madde 11–14)
// ============================================================================
enum AppThemeMode { light, dark }

enum AppThemeCategory { fanatik, contrast, calm, vibrant }

class TraditionalMonthColor {
  final String name;
  final String label;
  final Color primary;
  final Color soft;
  final Color tint;
  final Color darkTint;
  const TraditionalMonthColor(this.name, this.label, this.primary, this.soft, this.tint, this.darkTint);

  static TraditionalMonthColor forMonth(int m) {
    switch (m) {
      case 1:  return const TraditionalMonthColor('OCAK',    'Lal Kırmızısı',      Color(0xFF991B1B), Color(0xFFFEE2E2), Color(0xFFFEF2F2), Color(0xFF220B0B));
      case 2:  return const TraditionalMonthColor('ŞUBAT',   'Ametist Moru',       Color(0xFF6D28D9), Color(0xFFEDE9FE), Color(0xFFF5F3FF), Color(0xFF190E2B));
      case 3:  return const TraditionalMonthColor('MART',    'Akuamarin',          Color(0xFF0E7490), Color(0xFFCFFAFE), Color(0xFFECFEFF), Color(0xFF091E24));
      case 4:  return const TraditionalMonthColor('NİSAN',   'Bahar Pembesi',      Color(0xFFBE185D), Color(0xFFFCE7F3), Color(0xFFFDF2F8), Color(0xFF240B18));
      case 5:  return const TraditionalMonthColor('MAYIS',   'Zümrüt Yeşili',      Color(0xFF047857), Color(0xFFD1FAE5), Color(0xFFECFDF5), Color(0xFF071F17));
      case 6:  return const TraditionalMonthColor('HAZİRAN', 'Lavanta İndigo',     Color(0xFF4338CA), Color(0xFFE0E7FF), Color(0xFFEEF2FF), Color(0xFF11102B));
      case 7:  return const TraditionalMonthColor('TEMMUZ',  'Yakut Kırmızısı',    Color(0xFFBE123C), Color(0xFFFFE4E6), Color(0xFFFFF1F2), Color(0xFF260A13));
      case 8:  return const TraditionalMonthColor('AĞUSTOS', 'Peridot Yeşili',     Color(0xFF4D7C0F), Color(0xFFECFCCB), Color(0xFFF7FEE7), Color(0xFF152107));
      case 9:  return const TraditionalMonthColor('EYLÜL',   'Safir Mavisi',       Color(0xFF1D4ED8), Color(0xFFDBEAFE), Color(0xFFEFF6FF), Color(0xFF0B162E));
      case 10: return const TraditionalMonthColor('EKİM',    'Sonbahar Turuncusu', Color(0xFFC2410C), Color(0xFFFFEDD5), Color(0xFFFFF7ED), Color(0xFF261207));
      case 11: return const TraditionalMonthColor('KASIM',   'Topaz Altın',        Color(0xFFB45309), Color(0xFFFEF3C7), Color(0xFFFFFBEB), Color(0xFF241607));
      default: return const TraditionalMonthColor('ARALIK',  'Kış Turkuazı',       Color(0xFF0F766E), Color(0xFFCCFBF1), Color(0xFFF0FDFA), Color(0xFF081F1E));
    }
  }

  static TraditionalMonthColor forIsoDate(String iso) {
    final parts = iso.split('-');
    final m = parts.length >= 2 ? (int.tryParse(parts[1]) ?? 12) : 12;
    return forMonth(m);
  }
}

enum AppThemePalette { eses, pastel, neon, orman, deniz, gunbatimi, tropikal }

class ResolvedTheme {
  final AppThemePalette palette;
  final AppThemeMode mode;
  final Color bg;
  final Color card;
  final Color soft;
  final Color text;
  final Color muted;
  final Color accent;
  final Color secondaryAccent;
  final Color heading;

  const ResolvedTheme({
    required this.palette,
    required this.mode,
    required this.bg,
    required this.card,
    required this.soft,
    required this.text,
    required this.muted,
    required this.accent,
    required this.secondaryAccent,
    required this.heading,
  });

  bool get isDark => mode == AppThemeMode.dark;
  bool get isNeon => palette == AppThemePalette.neon;

  Color get cardBorder => isNeon
      ? accent.withValues(alpha: isDark ? 0.65 : 0.45)
      : muted.withValues(alpha: isDark ? 0.22 : 0.14);

  // Aktif Hafta belirgin renk ayrımları (Çalışma ≠ İzin/Tatil ≠ Bugün)
  Color get workDayBg => isDark ? const Color(0xFF1C3B57) : const Color(0xFFDBEAFE);
  Color get workDayFg => isDark ? const Color(0xFF93C5FD) : const Color(0xFF1E40AF);
  Color get nightWorkBg => isDark ? const Color(0xFF2E235C) : const Color(0xFFE0E7FF);
  Color get nightWorkFg => isDark ? const Color(0xFFC7D2FE) : const Color(0xFF3730A3);
  Color get leaveDayBg => isDark ? const Color(0xFF163D2E) : const Color(0xFFD1FAE5);
  Color get leaveDayFg => isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46);
  Color get holidayDayBg => isDark ? const Color(0xFF4C1D24) : const Color(0xFFFFE4E6);
  Color get holidayDayFg => isDark ? const Color(0xFFFDA4AF) : const Color(0xFFBE123C);

  Color get todayBg => isNeon
      ? (isDark ? const Color(0xFF4A1152) : const Color(0xFFFCE7F3))
      : (isDark ? const Color(0xFF59380C) : const Color(0xFFFEF08A));
  Color get todayFg => isNeon
      ? (isDark ? const Color(0xFFFF6BF8) : const Color(0xFF9D174D))
      : (isDark ? const Color(0xFFFDE047) : const Color(0xFF854D0E));
  Color get todayBorder => isNeon
      ? secondaryAccent
      : (isDark ? const Color(0xFFFACC15) : const Color(0xFFCA8A04));

  (Color bg, Color fg) pillColors(ShiftCategory cat) {
    if (isDark) {
      switch (cat) {
        case ShiftCategory.day:
          return (const Color(0xFF78350F).withValues(alpha: 0.72), const Color(0xFFFDE68A));
        case ShiftCategory.night:
          return (const Color(0xFF312E81).withValues(alpha: 0.80), const Color(0xFFE0E7FF));
        case ShiftCategory.leave:
          return (const Color(0xFF065F46).withValues(alpha: 0.70), const Color(0xFF6EE7B7));
        case ShiftCategory.report:
          return (const Color(0xFF881337).withValues(alpha: 0.75), const Color(0xFFFDA4AF));
        case ShiftCategory.field:
          return (const Color(0xFF155E75).withValues(alpha: 0.75), const Color(0xFF67E8F9));
        case ShiftCategory.empty:
          return (Colors.grey.withValues(alpha: 0.22), muted);
      }
    } else {
      switch (cat) {
        case ShiftCategory.day:
          return (const Color(0xFFFEF3C7), const Color(0xFF92400E));
        case ShiftCategory.night:
          return (const Color(0xFFE0E7FF), const Color(0xFF3730A3));
        case ShiftCategory.leave:
          return (const Color(0xFFD1FAE5), const Color(0xFF065F46));
        case ShiftCategory.report:
          return (const Color(0xFFFFE4E6), const Color(0xFFBE123C));
        case ShiftCategory.field:
          return (const Color(0xFFCFFAFE), const Color(0xFF155E75));
        case ShiftCategory.empty:
          return (const Color(0xFFE2E8F0), const Color(0xFF64748B));
      }
    }
  }

  static String paletteName(AppThemePalette p) {
    switch (p) {
      case AppThemePalette.eses:
        return ResolvedTheme(
          palette: p, mode: m, text: txt,
          bg: d ? const Color(0xFF08080A) : const Color(0xFFFFF5F5),
          card: d ? const Color(0xFF121216) : const Color(0xFFFFFFFF),
          soft: d ? const Color(0xFF1C1C22) : const Color(0xFFFCE8E8),
          muted: d ? const Color(0xFFB0B0BC) : const Color(0xFF4A4A52),
          accent: d ? const Color(0xFFE50924) : const Color(0xFFD6001C),
          secondaryAccent: d ? const Color(0xFFFFFFFF) : const Color(0xFF111111),
          heading: d ? const Color(0xFFFF3B52) : const Color(0xFFB00017),
        );
      case AppThemePalette.pastel:
        return 'Pastel Rüya';
      case AppThemePalette.neon:
        return 'Neon Siber';
      case AppThemePalette.orman:
        return 'Sakin Orman';
      case AppThemePalette.deniz:
        return 'Huzurlu Deniz';
      case AppThemePalette.gunbatimi:
        return 'Canlı Gün Batımı';
      case AppThemePalette.tropikal:
        return 'Canlı Tropikal';
    }
  }

  static String paletteSubtitle(AppThemePalette p) {
    switch (p) {
      case AppThemePalette.pastel:
        return 'Yumuşak lavanta & şeftali';
      case AppThemePalette.neon:
        return 'Elektrik neon ışıklı kontrast';
      case AppThemePalette.orman:
        return 'Dingin adaçayı & okaliptüs';
      case AppThemePalette.deniz:
        return 'Ferah sahil mavisi & kum';
      case AppThemePalette.gunbatimi:
        return 'Sıcak mercan kırmızısı & derin siyah';
      case AppThemePalette.tropikal:
        return 'Parlak turkuaz & fuşya enerji';
    }
  }

  static AppThemeCategory paletteCategory(AppThemePalette p) {
    switch (p) {
      case AppThemePalette.eses:
        return AppThemeCategory.fanatik;
      case AppThemePalette.pastel:
      case AppThemePalette.neon:
        return AppThemeCategory.contrast;
      case AppThemePalette.orman:
      case AppThemePalette.deniz:
        return AppThemeCategory.calm;
      case AppThemePalette.gunbatimi:
      case AppThemePalette.tropikal:
        return AppThemeCategory.vibrant;
    }
  }

  static String categoryTitle(AppThemeCategory c) {
    switch (c) {
      case AppThemeCategory.contrast:
        return 'Zıt Temalar (Pastel & Neon)';
      case AppThemeCategory.calm:
        return 'Sakin & Huzurlu Temalar';
      case AppThemeCategory.vibrant:
        return 'Canlı & Enerjik Temalar';
    }
  }

  static ResolvedTheme resolve(AppThemePalette p, AppThemeMode m) {
    final d = m == AppThemeMode.dark;
    final txt = d ? const Color(0xFFF5F7FA) : const Color(0xFF18202C);
    switch (p) {
      case AppThemePalette.pastel:
        return ResolvedTheme(
          palette: p, mode: m, text: txt,
          bg: d ? const Color(0xFF1E1929) : const Color(0xFFFBF6FA),
          card: d ? const Color(0xFF2A2338) : const Color(0xFFFFFFFF),
          soft: d ? const Color(0xFF362D47) : const Color(0xFFF3EBF6),
          muted: d ? const Color(0xFFBFAFD0) : const Color(0xFF6E5D7A),
          accent: d ? const Color(0xFFD5A6F5) : const Color(0xFFB37BD6),
          secondaryAccent: d ? const Color(0xFFFFB5A7) : const Color(0xFFF29E8E),
          heading: d ? const Color(0xFFE3C0FA) : const Color(0xFF8A4FB3),
        );
      case AppThemePalette.neon:
        return ResolvedTheme(
          palette: p, mode: m, text: txt,
          bg: d ? const Color(0xFF070812) : const Color(0xFFF2F7FF),
          card: d ? const Color(0xFF101326) : const Color(0xFFFFFFFF),
          soft: d ? const Color(0xFF181D38) : const Color(0xFFE6F0FF),
          muted: d ? const Color(0xFF8FA4D6) : const Color(0xFF3F5175),
          accent: d ? const Color(0xFF00F5FF) : const Color(0xFF00A8E8),
          secondaryAccent: d ? const Color(0xFFFF2CF7) : const Color(0xFFD900FF),
          heading: d ? const Color(0xFF3BF7FF) : const Color(0xFF0077CC),
        );
      case AppThemePalette.orman:
        return ResolvedTheme(
          palette: p, mode: m, text: txt,
          bg: d ? const Color(0xFF0E1A16) : const Color(0xFFF2F7F4),
          card: d ? const Color(0xFF162620) : const Color(0xFFFFFFFF),
          soft: d ? const Color(0xFF1F342C) : const Color(0xFFE7F1EB),
          muted: d ? const Color(0xFF9AB8A8) : const Color(0xFF4F665B),
          accent: d ? const Color(0xFF52C28F) : const Color(0xFF2E7D5B),
          secondaryAccent: d ? const Color(0xFF87CBB9) : const Color(0xFF639A88),
          heading: d ? const Color(0xFF74DBA9) : const Color(0xFF216346),
        );
      case AppThemePalette.deniz:
        return ResolvedTheme(
          palette: p, mode: m, text: txt,
          bg: d ? const Color(0xFF0A1724) : const Color(0xFFF0F6FA),
          card: d ? const Color(0xFF122436) : const Color(0xFFFFFFFF),
          soft: d ? const Color(0xFF1A3147) : const Color(0xFFE4EFF7),
          muted: d ? const Color(0xFF93B3CC) : const Color(0xFF4A6278),
          accent: d ? const Color(0xFF58B4E8) : const Color(0xFF256D9B),
          secondaryAccent: d ? const Color(0xFF7AC7E8) : const Color(0xFF4E93B8),
          heading: d ? const Color(0xFF7BC8F5) : const Color(0xFF1B547A),
        );
      case AppThemePalette.gunbatimi:
        return ResolvedTheme(
          palette: p, mode: m, text: txt,
          bg: d ? const Color(0xFF050507) : const Color(0xFFFDF2F2),
          card: d ? const Color(0xFF0E0E12) : const Color(0xFFFFFFFF),
          soft: d ? const Color(0xFF18181F) : const Color(0xFFFCE4E4),
          muted: d ? const Color(0xFFA6A6B2) : const Color(0xFF82494F),
          accent: d ? const Color(0xFFE0484D) : const Color(0xFFC93B4B),
          secondaryAccent: d ? const Color(0xFFFF7A7E) : const Color(0xFFE86F68),
          heading: d ? const Color(0xFFFF7A7E) : const Color(0xFF9E2A38),
        );
      case AppThemePalette.tropikal:
        return ResolvedTheme(
          palette: p, mode: m, text: txt,
          bg: d ? const Color(0xFF091C1F) : const Color(0xFFF0FDFC),
          card: d ? const Color(0xFF112A2E) : const Color(0xFFFFFFFF),
          soft: d ? const Color(0xFF193B40) : const Color(0xFFE1F9F7),
          muted: d ? const Color(0xFF8EC8CC) : const Color(0xFF3E686B),
          accent: d ? const Color(0xFF2EC4B6) : const Color(0xFF00A896),
          secondaryAccent: d ? const Color(0xFFFF4D97) : const Color(0xFFE11D74),
          heading: d ? const Color(0xFF5CEAD8) : const Color(0xFF008274),
        );
    }
  }
}

// ============================================================================
// SHIFT CLASSIFIER & TURKISH HOLIDAYS
// ============================================================================
class ShiftClassifier {
  static Color staffColor(String name) {
    const pal = [0xFFE11D48,0xFF2563EB,0xFF059669,0xFFD97706,0xFF7C3AED,0xFF0891B2,0xFFDB2777,0xFF4F46E5,0xFF16A34A,0xFFEA580C,0xFF9333EA,0xFF0284C7,0xFFBE123C,0xFF0D9488,0xFFCA8A04,0xFF6366F1];
    int h = 0;
    for (final c in name.toUpperCase().codeUnits) { h = (h * 31 + c) & 0x7FFFFFFF; }
    return Color(pal[h % pal.length]);
  }

  static const Map<String, String> fixedHolidays = {
    '01-01': 'Yılbaşı (Resmi Tatil)',
    '04-23': '23 Nisan Ulusal Egemenlik ve Çocuk Bayramı',
    '05-01': '1 Mayıs Emek ve Dayanışma Günü',
    '05-19': '19 Mayıs Atatürk\'ü Anma, Gençlik ve Spor Bayramı',
    '07-15': '15 Temmuz Demokrasi ve Millî Birlik Günü',
    '08-30': '30 Ağustos Zafer Bayramı',
    '10-28': 'Cumhuriyet Bayramı Arifesi (Yarım Gün)',
    '10-29': '29 Ekim Cumhuriyet Bayramı',
  };

  static const Map<String, String> datedHolidays = {
    '2026-03-19': 'Ramazan Bayramı Arifesi (Yarım Gün)',
    '2026-03-20': 'Ramazan Bayramı 1. Gün',
    '2026-03-21': 'Ramazan Bayramı 2. Gün',
    '2026-03-22': 'Ramazan Bayramı 3. Gün',
    '2026-05-26': 'Kurban Bayramı Arifesi (Yarım Gün)',
    '2026-05-27': 'Kurban Bayramı 1. Gün',
    '2026-05-28': 'Kurban Bayramı 2. Gün',
    '2026-05-29': 'Kurban Bayramı 3. Gün',
    '2026-05-30': 'Kurban Bayramı 4. Gün',
    '2027-03-08': 'Ramazan Bayramı Arifesi (Yarım Gün)',
    '2027-03-09': 'Ramazan Bayramı 1. Gün',
    '2027-03-10': 'Ramazan Bayramı 2. Gün',
    '2027-03-11': 'Ramazan Bayramı 3. Gün',
    '2027-05-15': 'Kurban Bayramı Arifesi (Yarım Gün)',
    '2027-05-16': 'Kurban Bayramı 1. Gün',
    '2027-05-17': 'Kurban Bayramı 2. Gün',
    '2027-05-18': 'Kurban Bayramı 3. Gün',
    '2027-05-19': '19 Mayıs & Kurban Bayramı 4. Gün',
  };

  static ShiftInfo classify(String? raw) {
    final trimmed = (raw ?? '').trim();
    final code = trimmed.toUpperCase();
    if (code.isEmpty) {
      return const ShiftInfo(category: ShiftCategory.empty, label: 'Kayıt Yok', short: '—', line1: '—', line2: '', hours: 0);
    }
    if (code == 'H.İ' || code == 'H.I') {
      return const ShiftInfo(category: ShiftCategory.leave, label: 'Haftalık İzin', short: 'H.İ', line1: 'H.İ', line2: 'İzin', hours: 0);
    }
    if (code == 'Y.İ' || code == 'Y.I') {
      return const ShiftInfo(category: ShiftCategory.leave, label: 'Yıllık İzin', short: 'Y.İ', line1: 'Y.İ', line2: 'İzin', hours: 0);
    }
    if (code == 'R' || code == 'R.') {
      return const ShiftInfo(category: ShiftCategory.report, label: 'Raporlu', short: 'Rapor', line1: 'Rapor', line2: 'Sağlık', hours: 0);
    }
    if (code == 'R.T') {
      return const ShiftInfo(category: ShiftCategory.leave, label: 'Resmi Tatil', short: 'R.T', line1: 'R.T', line2: 'Tatil', hours: 0);
    }
    if (code == 'İ.İ' || code == 'I.I') {
      return const ShiftInfo(category: ShiftCategory.leave, label: 'İdari İzin', short: 'İ.İ', line1: 'İ.İ', line2: 'İzin', hours: 0);
    }
    if (code == 'M.İ' || code == 'M.I') {
      return const ShiftInfo(category: ShiftCategory.leave, label: 'Mazeret İzni', short: 'M.İ', line1: 'M.İ', line2: 'İzin', hours: 0);
    }

    final parts = code.replaceAll('-', '/').split('/');
    if (parts.length == 2) {
      final s = parts[0].split(':').map((e) => int.tryParse(e)).toList();
      final e = parts[1].split(':').map((x) => int.tryParse(x)).toList();
      if (s.length == 2 && e.length == 2 && s[0] != null && s[1] != null && e[0] != null && e[1] != null) {
        final sh = s[0]!, sm = s[1]!, eh = e[0]!, em = e[1]!;
        final sMin = sh * 60 + sm;
        final eMin = eh * 60 + em;
        final crosses = eMin <= sMin;
        var diff = (eh + em / 60.0) - (sh + sm / 60.0);
        if (diff <= 0) diff += 24.0;
        final l1 = '${sh.toString().padLeft(2, '0')}:${sm.toString().padLeft(2, '0')}';
        final l2 = '${eh.toString().padLeft(2, '0')}:${em.toString().padLeft(2, '0')}';
        final compact = '${sh.toString().padLeft(2, '0')}-${eh.toString().padLeft(2, '0')}';
        final isNight = sh >= 17 || sh < 6;
        return ShiftInfo(
          category: isNight ? ShiftCategory.night : ShiftCategory.day,
          label: '${isNight ? 'Gece ' : 'Gündüz '}$l1–$l2',
          short: compact,
          line1: l1,
          line2: l2,
          hours: diff,
          startMinutes: sMin,
          endMinutes: eMin,
          crossesMidnight: crosses,
        );
      }
    }
    final shortTxt = trimmed.length > 7 ? trimmed.substring(0, 7) : trimmed;
    return ShiftInfo(
      category: ShiftCategory.field,
      label: 'Saha: $trimmed',
      short: shortTxt,
      line1: shortTxt,
      line2: 'Saha',
      hours: 9,
      startMinutes: 480,
      endMinutes: 1020,
    );
  }

  static String formatDiff(int mins) {
    final safe = mins < 0 ? 0 : mins;
    final h = safe ~/ 60;
    final m = safe % 60;
    if (h > 0 && m > 0) return '$h sa $m dk';
    if (h > 0) return '$h saat';
    return '$m dk';
  }

  static LiveShiftStatus computeLiveStatus(DateTime now, Map<String, SheetData> sheets, String userName) {
    final todayIso = dateToIso(now);
    final yestIso = dateToIso(now.subtract(const Duration(days: 1)));
    final tomIso = dateToIso(now.add(const Duration(days: 1)));

    String? rawShift(String iso) {
      for (final sh in sheets.values) {
        if (sh.dates.any((d) => d.date == iso)) {
          for (final p in sh.staff) {
            if (p.name == userName) return p.shifts[iso];
          }
        }
      }
      return null;
    }

    final nowMin = now.hour * 60 + now.minute;
    final nowStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final yest = classify(rawShift(yestIso));
    final today = classify(rawShift(todayIso));
    final tom = classify(rawShift(tomIso));

    if (yest.crossesMidnight && yest.endMinutes != null && nowMin < yest.endMinutes!) {
      return LiveShiftStatus(
        badge: 'CANLI • $nowStr • AKTİF NÖBET',
        headline: '${yest.label} (Devam Ediyor)',
        detail: 'Bitişe ${formatDiff(yest.endMinutes! - nowMin)} kaldı • 08:00 sonrası: ${today.label}',
        isActiveNow: true,
        category: ShiftCategory.night,
      );
    }

    if (today.category == ShiftCategory.leave || today.category == ShiftCategory.report) {
      if (nowMin < 480) {
        return LiveShiftStatus(
          badge: 'CANLI • $nowStr • 08:00 DEVİR',
          headline: '${today.label} (08:00 sonrası)',
          detail: '08:00 geçişine ${formatDiff(480 - nowMin)} kaldı • Yarın: ${tom.label}',
          isActiveNow: false,
          category: today.category,
        );
      }
      return LiveShiftStatus(
        badge: 'CANLI • $nowStr • GÜNCEL DURUM',
        headline: '${today.label} (08:00 itibarıyla)',
        detail: 'Bugün aktif mesai yok • Yarın: ${tom.label}',
        isActiveNow: false,
        category: today.category,
      );
    }

    if (today.startMinutes != null && today.endMinutes != null) {
      final s = today.startMinutes!;
      final e = today.crossesMidnight ? today.endMinutes! + 1440 : today.endMinutes!;
      if (nowMin >= s && nowMin < e) {
        return LiveShiftStatus(
          badge: 'CANLI • $nowStr • AKTİF ÇALIŞMA',
          headline: '${today.label} (Şu An Mesai)',
          detail: 'Vardiya bitimine ${formatDiff(e - nowMin)} kaldı (${today.line2})',
          isActiveNow: true,
          category: today.category,
        );
      } else if (nowMin < s) {
        return LiveShiftStatus(
          badge: 'CANLI • $nowStr • SIRADAKİ',
          headline: '${today.label} (Bugün)',
          detail: 'Başlangıca ${formatDiff(s - nowMin)} kaldı (${today.line1})',
          isActiveNow: false,
          category: today.category,
        );
      } else {
        return LiveShiftStatus(
          badge: 'CANLI • $nowStr • TAMAMLANDI',
          headline: '${today.label} (Bitti)',
          detail: 'Bugünkü mesai tamamlandı • Yarın: ${tom.label}',
          isActiveNow: false,
          category: ShiftCategory.leave,
        );
      }
    }

    return LiveShiftStatus(
      badge: 'CANLI • $nowStr',
      headline: today.label,
      detail: 'Yarın: ${tom.label}',
      isActiveNow: false,
      category: today.category,
    );
  }

  static String? holidayName(String iso, SheetData? sheet) {
    if (datedHolidays.containsKey(iso)) return datedHolidays[iso];
    if (iso.length >= 10) {
      final mmdd = iso.substring(5, 10);
      if (fixedHolidays.containsKey(mmdd)) return fixedHolidays[mmdd];
    }
    if (sheet != null) {
      int rt = 0;
      for (final p in sheet.staff) {
        if ((p.shifts[iso] ?? '').trim().toUpperCase() == 'R.T') rt++;
        if (rt >= 2) return 'Resmi Tatil (R.T)';
      }
    }
    return null;
  }

  static bool isWeekend(DateEntry d) {
    final u = d.dayName.trim().toUpperCase();
    if (u.contains('CUMARTES') || u == 'PAZAR') return true;
    final dt = DateTime.tryParse(d.date);
    if (dt != null) return dt.weekday == DateTime.saturday || dt.weekday == DateTime.sunday;
    return false;
  }

  static String normalizeRoleGroup(String raw) {
    final r = raw.trim().toUpperCase();
    if (r.isEmpty) return 'DİĞER';
    if (r.contains('SORUMLU')) return 'BAKIMEVİ SORUMLUSU';
    if (r.contains('HEKİM') || r.contains('HEKIM')) return 'VETERİNER HEKİM';
    if (r.contains('TEKNİKER') || r.contains('TEKNIKER')) return 'VETERİNER TEKNİKERİ';
    if (r.contains('EKİP BAŞI') || r.contains('EKIP BASI')) return 'EKİP BAŞI';
    if (r.contains('GECE') && r.contains('TOPLAMA')) return 'GECE TOPLAMA';
    if (r.contains('GECE')) return 'GECE BAKIM';
    if (r.contains('BAKIM')) return 'BAKIM PERSONELİ';
    if (r.contains('TEMİZLİK') || r.contains('TEMIZLIK')) return 'TEMİZLİK';
    if (r.contains('SANTRAL')) return 'SANTRAL';
    if (r.contains('BÜRO') || r.contains('BURO')) return 'BÜRO PERSONELİ';
    return r;
  }

  static double roleBaseHue(String grp) {
    switch (grp) {
      case 'BAKIMEVİ SORUMLUSU':
        return 42;
      case 'VETERİNER HEKİM':
        return 212;
      case 'VETERİNER TEKNİKERİ':
        return 188;
      case 'EKİP BAŞI':
        return 162;
      case 'BAKIM PERSONELİ':
        return 132;
      case 'GECE BAKIM':
        return 256;
      case 'GECE TOPLAMA':
        return 22;
      case 'TEMİZLİK':
        return 336;
      case 'SANTRAL':
        return 288;
      case 'BÜRO PERSONELİ':
        return 198;
      default:
        return 86;
    }
  }

  static Color roleDotColor(String grp, bool isDark) =>
      HSLColor.fromAHSL(1, roleBaseHue(grp), isDark ? 0.65 : 0.72, isDark ? 0.65 : 0.45).toColor();

  static Color staffRowBgColor(String grp, int idx, int count, bool isDark) {
    final t = count <= 1 ? 0.5 : (idx / (count - 1)).clamp(0.0, 1.0);
    final hue = (roleBaseHue(grp) + (t - 0.5) * 24 + 360) % 360;
    return HSLColor.fromAHSL(1, hue, isDark ? 0.36 : 0.42, isDark ? (0.18 + t * 0.08) : (0.95 - t * 0.06)).toColor();
  }

  static Color staffRowAccentBar(String grp, int idx, int count, bool isDark) {
    final t = count <= 1 ? 0.5 : (idx / (count - 1)).clamp(0.0, 1.0);
    final hue = (roleBaseHue(grp) + (t - 0.5) * 24 + 360) % 360;
    return HSLColor.fromAHSL(1, hue, 0.74, isDark ? 0.65 : 0.42).toColor();
  }

  static String dateToIso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String todayIso() => dateToIso(DateTime.now());

  static String shortDay(String dn) {
    switch (dn.trim().toUpperCase()) {
      case 'PAZARTESİ':
        return 'Pzt';
      case 'SALI':
        return 'Sal';
      case 'ÇARŞAMBA':
        return 'Çar';
      case 'PERŞEMBE':
        return 'Per';
      case 'CUMA':
        return 'Cum';
      case 'CUMARTESİ':
        return 'Cmt';
      case 'PAZAR':
        return 'Paz';
      default:
        return dn.length >= 3 ? dn.substring(0, 3) : dn;
    }
  }

  static String shortDate(String iso) {
    const months = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
    final p = iso.split('-');
    if (p.length != 3) return iso;
    final d = int.tryParse(p[2]);
    final m = int.tryParse(p[1]);
    if (d == null || m == null || m < 1 || m > 12) return iso;
    return '$d ${months[m - 1]}';
  }

  static String shortMonthTab(String key, SheetData? sheet) {
    const months = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
    if (sheet != null && sheet.dates.isNotEmpty) {
      final p = sheet.dates.first.date.split('-');
      if (p.length == 3) {
        final m = int.tryParse(p[1]);
        if (m != null && m >= 1 && m <= 12) {
          return '${months[m - 1]} ${p[0].substring(2)}';
        }
      }
    }
    return key.replaceAll(' BAKIMEVİ', '');
  }

  static String formatTimestamp(int epochMs) {
    if (epochMs <= 0) return 'Henüz aktarılmadı';
    final d = DateTime.fromMillisecondsSinceEpoch(epochMs);
    const months = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
    return '${d.day} ${months[d.month - 1]} ${d.year}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  static String formatMinutes(int total) {
    final m = ((total % 1440) + 1440) % 1440;
    return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
  }
}

// ============================================================================
// APP ROOT & STATE
// ============================================================================
class BakimeviVardiyaApp extends StatefulWidget {
  const BakimeviVardiyaApp({super.key});
  @override
  State<BakimeviVardiyaApp> createState() => _BakimeviVardiyaAppState();
}

class _BakimeviVardiyaAppState extends State<BakimeviVardiyaApp> {
  final FlutterLocalNotificationsPlugin _notifs = FlutterLocalNotificationsPlugin();
  Map<String, SheetData> _sheets = {};
  List<String> _sheetOrder = [];
  String _activeSheetKey = 'ARALIK BAKIMEVİ';
  String _selectedUser = 'ONUR SÖNMEZ';
  String _calendarUser = 'ONUR SÖNMEZ';
  String _selectedDate = ShiftClassifier.todayIso();
  int _weekStartIdx = 0;
  int _tabIndex = 0;

  // 6×2 Theme state
  AppThemePalette _themePalette = AppThemePalette.pastel;
  AppThemeMode _themeMode = AppThemeMode.light;

  // Sync state (Madde 16)
  String _excelUrl = 'https://docs.google.com/spreadsheets/d/1qJoUQurM7AY_d777f3SRsMQMf0TaOsnSHXmLMB9Ry2o/edit?gid=1531792429#gid=1531792429';
  static const String _defaultGasUrl = 'https://script.google.com/macros/s/AKfycbwFAf5i_xvyhIdxK1ogZYdJVkKBYqHC2aUpyo4Djohiwk0znmH4Jh1ZU3TUq0pCwF8/exec';
  String _gasUrl = _defaultGasUrl;
  String _syncInterval = '30m';
  SyncHealthState _syncHealth = SyncHealthState.updateAvailable;
  int _lastSyncMs = 0;
  String _lastSyncError = '';
  String _lastFingerprint = '';
  bool _isSyncing = false;

  // Alarms (Madde 10)
  List<CustomAlarm> _alarms = [
    CustomAlarm(id: 'a1', hour: 17, minute: 0, label: 'Gece Nöbeti Hazırlık (18:00)', enabled: true, isAppManaged: true),
    CustomAlarm(id: 'a2', hour: 7, minute: 0, label: 'Gündüz Vardiyası (08:00)', enabled: false, isAppManaged: true),
  ];

  // Excel filters (Madde 4, 5, 6)
  String _excelSearch = '';
  String _excelRole = 'TÜMÜ';
  final Set<String> _excelStaffSet = {};
  final Set<String> _excelDaySet = {};
  ExcelDayShiftFilter _excelDayMode = ExcelDayShiftFilter.all;
  bool _highlightHolidays = true;
  bool _excelSearchOpen = false;
  bool _pixelPetsEnabled = true;

  bool _yearlyStats = false;
  DateTime _now = DateTime.now();
  Timer? _clockTimer;
  Timer? _syncTimer;

  ResolvedTheme get _theme => ResolvedTheme.resolve(_themePalette, _themeMode);

  SheetData? get _activeSheet =>
      _sheets[_activeSheetKey] ?? (_sheetOrder.isNotEmpty ? _sheets[_sheetOrder.first] : null);

  List<String> get _chronoKeys {
    final keys = List<String>.from(_sheetOrder);
    keys.sort((a, b) {
      final da = (_sheets[a]?.dates.isNotEmpty == true) ? _sheets[a]!.dates.first.date : '';
      final db = (_sheets[b]?.dates.isNotEmpty == true) ? _sheets[b]!.dates.first.date : '';
      return da.compareTo(db);
    });
    return keys;
  }

  List<String> get _allUsers {
    final set = <String>{};
    for (final sh in _sheets.values) {
      for (final p in sh.staff) {
        set.add(p.name);
      }
    }
    final list = set.toList()..sort();
    return list;
  }

  @override
  void initState() {
    super.initState();
    _initAll();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _syncTimer?.cancel();
    super.dispose();
  }

  Future<void> _initAll() async {
    await _initNotifs();
    await _loadPrefs();
    await _loadSeedData();
    _startAutoSync();
    if (_gasUrl.trim().isNotEmpty) {
      _checkRemoteUpdates();
    }
  }

  Future<void> _initNotifs() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _notifs.initialize(const InitializationSettings(android: androidInit));
  }

  Future<void> _loadPrefs() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      final palName = p.getString('bv_theme_pal');
      if (palName != null) {
        _themePalette = AppThemePalette.values.firstWhere((e) => e.name == palName, orElse: () => AppThemePalette.pastel);
      }
      final modeName = p.getString('bv_theme_mode');
      if (modeName != null) {
        _themeMode = AppThemeMode.values.firstWhere((e) => e.name == modeName, orElse: () => AppThemeMode.light);
      }
      _selectedUser = p.getString('bv_user') ?? _selectedUser;
      _calendarUser = _selectedUser;
      _excelUrl = p.getString('bv_url') ?? _excelUrl;
      final savedGas = (p.getString('bv_gas') ?? '').trim();
      _gasUrl = savedGas.isNotEmpty ? savedGas : _defaultGasUrl;
      _syncInterval = p.getString('bv_interval') ?? '30m';
      final healthName = p.getString('bv_sync_health');
      if (healthName != null) {
        _syncHealth = SyncHealthState.values.firstWhere((e) => e.name == healthName, orElse: () => SyncHealthState.updateAvailable);
      }
      _lastSyncMs = p.getInt('bv_last_sync_ms') ?? 0;
      _lastSyncError = p.getString('bv_sync_err') ?? '';
      _lastFingerprint = p.getString('bv_sync_fp') ?? '';
      _pixelPetsEnabled = p.getBool('bv_pets') ?? true;
      final rawAlarms = p.getString('bv_alarms');
      if (rawAlarms != null) {
        try {
          final list = jsonDecode(rawAlarms) as List<dynamic>;
          _alarms = list.map((e) => CustomAlarm.fromJson(e)).toList();
        } catch (_) {}
      }
    });
  }

  Future<void> _savePrefs() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('bv_theme_pal', _themePalette.name);
    await p.setString('bv_theme_mode', _themeMode.name);
    await p.setString('bv_user', _selectedUser);
    await p.setString('bv_url', _excelUrl);
    await p.setString('bv_gas', _gasUrl);
    await p.setString('bv_interval', _syncInterval);
    await p.setString('bv_sync_health', _syncHealth.name);
    await p.setInt('bv_last_sync_ms', _lastSyncMs);
    await p.setString('bv_sync_err', _lastSyncError);
    await p.setString('bv_sync_fp', _lastFingerprint);
    await p.setBool('bv_pets', _pixelPetsEnabled);
    await p.setString('bv_alarms', jsonEncode(_alarms.map((e) => e.toJson()).toList()));
  }

  Future<void> _loadSeedData() async {
    final raw = await rootBundle.loadString('assets/bakimevi_seed.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final map = <String, SheetData>{};
    decoded.forEach((k, v) => map[k] = SheetData.fromJson(v));
    setState(() {
      _sheets = map;
      _sheetOrder = map.keys.toList();
      _jumpToTodayInternal();
    });
  }

  void _alignWeekInternal() {
    final sh = _activeSheet;
    if (sh == null || sh.dates.isEmpty) return;
    final idx = sh.dates.indexWhere((d) => d.date == _selectedDate);
    if (idx >= 0) {
      final maxS = (sh.dates.length - 7).clamp(0, sh.dates.length);
      _weekStartIdx = ((idx ~/ 7) * 7).clamp(0, maxS);
    } else {
      _selectedDate = sh.dates.first.date;
      _weekStartIdx = 0;
    }
  }

  void _jumpToTodayInternal() {
    final td = ShiftClassifier.todayIso();
    for (final k in _chronoKeys) {
      if (_sheets[k]!.dates.any((d) => d.date == td)) {
        _activeSheetKey = k;
        _selectedDate = td;
        _alignWeekInternal();
        return;
      }
    }
    if (_chronoKeys.isNotEmpty) {
      _activeSheetKey = _chronoKeys.last;
      _selectedDate = _sheets[_activeSheetKey]!.dates.first.date;
      _alignWeekInternal();
    }
  }

  void _selectSheet(String key) {
    setState(() {
      _activeSheetKey = key;
      _excelRole = 'TÜMÜ';
      _excelDaySet.clear();
      _excelDayMode = ExcelDayShiftFilter.all;
      final sh = _sheets[key];
      final td = ShiftClassifier.todayIso();
      if (sh != null && sh.dates.isNotEmpty) {
        _selectedDate = sh.dates.any((d) => d.date == td) ? td : sh.dates.first.date;
      }
      _alignWeekInternal();
    });
  }

  void _stepMonth(int delta) {
    final list = _chronoKeys;
    final idx = list.indexOf(_activeSheetKey);
    if (idx + delta >= 0 && idx + delta < list.length) {
      _selectSheet(list[idx + delta]);
    }
  }

  bool _canStepMonth(int delta) {
    final list = _chronoKeys;
    final idx = list.indexOf(_activeSheetKey);
    return idx + delta >= 0 && idx + delta < list.length;
  }

  void _startAutoSync() {
    _syncTimer?.cancel();
    final mins = _syncInterval == '30m' ? 30 : 60;
    _syncTimer = Timer.periodic(Duration(minutes: mins), (_) => _checkRemoteUpdates());
  }

  String _fingerprint(String body) {
    int h = 2166136261;
    for (int i = 0; i < body.length; i++) {
      h ^= body.codeUnitAt(i);
      h = (h * 16777619) & 0xFFFFFFFF;
    }
    return h.toRadixString(16);
  }

  Future<void> _checkRemoteUpdates() async {
    if (_isSyncing) return;
    final gas = _gasUrl.trim();
    if (gas.isEmpty) return;
    try {
      final res = await http.get(Uri.parse(gas)).timeout(const Duration(seconds: 15));
      if (res.statusCode >= 400) {
        setState(() {
          _syncHealth = SyncHealthState.failed;
          _lastSyncError = 'Sunucu hatası (${res.statusCode})';
        });
        _savePrefs();
        return;
      }
      final fp = _fingerprint(res.body);
      setState(() {
        if (_lastFingerprint.isEmpty || fp != _lastFingerprint) {
          _syncHealth = SyncHealthState.updateAvailable;
          _lastSyncError = '';
        } else {
          _syncHealth = SyncHealthState.upToDate;
          _lastSyncError = '';
        }
      });
      _savePrefs();
    } catch (_) {
      setState(() {
        _syncHealth = SyncHealthState.failed;
        _lastSyncError = 'Bağlantı kontrol edilemedi';
      });
      _savePrefs();
    }
  }

  Future<void> _syncNow() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    try {
      final gas = _gasUrl.trim();
      if (gas.isEmpty) {
        throw Exception('Profil ayarlarına Apps Script URL girin');
      }
      final res = await http.get(Uri.parse(gas)).timeout(const Duration(seconds: 25));
      if (res.statusCode >= 400) throw Exception('Sunucu hatası (${res.statusCode})');
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final rawSheets = json['sheets'] as Map<String, dynamic>?;
      int cnt = 0;
      if (rawSheets != null) {
        for (final entry in rawSheets.entries) {
          final rows = (entry.value as List<dynamic>)
              .map((r) => (r as List<dynamic>).map((c) => c.toString()).toList())
              .toList();
          final parsed = _parseMatrix(rows, entry.key);
          if (parsed != null) {
            _sheets[entry.key] = parsed;
            if (!_sheetOrder.contains(entry.key)) _sheetOrder.insert(0, entry.key);
            cnt++;
          }
        }
      }
      if (cnt == 0) throw Exception('Tablo verisi ayrıştırılamadı');
      setState(() {
        _lastSyncMs = DateTime.now().millisecondsSinceEpoch;
        _lastFingerprint = _fingerprint(res.body);
        _syncHealth = SyncHealthState.upToDate;
        _lastSyncError = '';
      });
      await _savePrefs();
    } catch (e) {
      setState(() {
        _syncHealth = SyncHealthState.failed;
        _lastSyncError = e.toString().replaceFirst('Exception: ', '');
      });
      await _savePrefs();
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  SheetData? _parseMatrix(List<List<String>> rows, String title) {
    int hIdx = -1;
    for (int i = 0; i < rows.length && i < 12; i++) {
      if (rows[i].isNotEmpty && rows[i][0].toUpperCase().contains('AD SOYAD')) {
        hIdx = i;
        break;
      }
    }
    if (hIdx < 0) return null;
    final hRow = rows[hIdx];
    final dRow = hIdx + 1 < rows.length ? rows[hIdx + 1] : <String>[];
    final hasDays = dRow.skip(2).take(5).any((c) {
      final u = c.toUpperCase();
      return u.contains('PAZ') || u.contains('SAL') || u.contains('CUM');
    });
    final dates = <(int col, DateEntry entry)>[];
    for (int c = 2; c < hRow.length; c++) {
      final norm = _normalizeDate(hRow[c]);
      if (norm.isNotEmpty) {
        final dn = (hasDays && c < dRow.length) ? dRow[c].trim() : '';
        dates.add((c, DateEntry(date: norm, dayName: dn)));
      }
    }
    if (dates.isEmpty) return null;
    final staff = <StaffMember>[];
    final icapci = <String, String>{};
    for (int r = hasDays ? hIdx + 2 : hIdx + 1; r < rows.length; r++) {
      final row = rows[r];
      if (row.isEmpty) continue;
      final name = row[0].trim();
      if (name.isEmpty) continue;
      final role = row.length > 1 ? row[1].trim() : '';
      if (name.toUpperCase().contains('İCAP') || name.toUpperCase().contains('ICAP')) {
        for (final d in dates) {
          if (d.$1 < row.length && row[d.$1].trim().isNotEmpty) icapci[d.$2.date] = row[d.$1].trim();
        }
        continue;
      }
      final shifts = <String, String>{};
      for (final d in dates) {
        if (d.$1 < row.length && row[d.$1].trim().isNotEmpty) shifts[d.$2.date] = row[d.$1].trim();
      }
      staff.add(StaffMember(name: name, role: role, shifts: shifts));
    }
    return staff.isEmpty ? null : SheetData(title: title, dates: dates.map((e) => e.$2).toList(), staff: staff, icapci: icapci);
  }

  String _normalizeDate(String raw) {
    final s = raw.trim();
    if (s.length >= 10 && s.contains('-')) return s.substring(0, 10);
    final p = s.replaceAll('/', '.').split('.');
    if (p.length == 3) {
      final d = int.tryParse(p[0]), m = int.tryParse(p[1]), y = int.tryParse(p[2]);
      if (d != null && m != null && y != null) {
        final fy = y < 100 ? 2000 + y : y;
        return '${fy.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
      }
    }
    return '';
  }

  // System Alarms (Madde 10 — sadece uygulama içi alarmlar düzenlenebilir)
  Future<void> _scheduleAllAlarms() async {
    await _notifs.cancelAll();
    final androidImpl = _notifs.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.requestNotificationsPermission();
    await androidImpl?.requestExactAlarmsPermission();
    int nid = 100;
    for (final a in _alarms.where((x) => x.enabled && x.isAppManaged)) {
      final now = tz.TZDateTime.now(tz.local);
      var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, a.hour, a.minute);
      if (scheduled.isBefore(now)) scheduled = scheduled.add(const Duration(days: 1));
      await _notifs.zonedSchedule(
        nid++,
        '⏰ Bakımevi Vardiya Alarmı',
        '${a.formatted} — ${a.label}',
        scheduled,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'bakimevi_system_alarm',
            'Bakımevi Sistem Vardiya Alarmları',
            importance: Importance.max,
            priority: Priority.max,
            audioAttributesUsage: AudioAttributesUsage.alarm,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  void _addAlarm(int hour, int minute, String label) {
    setState(() {
      _alarms.insert(
        0,
        CustomAlarm(
          id: 'a_${DateTime.now().millisecondsSinceEpoch}',
          hour: hour,
          minute: minute,
          label: label.trim().isEmpty ? 'Vardiya Alarmı' : label.trim(),
          enabled: true,
          isAppManaged: true,
        ),
      );
    });
    _savePrefs();
    _scheduleAllAlarms();
  }

  void _updateAlarm(String id, int hour, int minute, String label) {
    final idx = _alarms.indexWhere((a) => a.id == id && a.isAppManaged);
    if (idx < 0) return;
    setState(() {
      _alarms[idx].hour = hour;
      _alarms[idx].minute = minute;
      _alarms[idx].label = label.trim().isEmpty ? 'Vardiya Alarmı' : label.trim();
    });
    _savePrefs();
    _scheduleAllAlarms();
  }

  void _toggleAlarm(String id) {
    final idx = _alarms.indexWhere((a) => a.id == id && a.isAppManaged);
    if (idx < 0) return;
    setState(() => _alarms[idx].enabled = !_alarms[idx].enabled);
    _savePrefs();
    _scheduleAllAlarms();
  }

  void _deleteAlarm(String id) {
    setState(() => _alarms.removeWhere((a) => a.id == id && a.isAppManaged));
    _savePrefs();
    _scheduleAllAlarms();
  }

  List<ShareDayItem> _collectShiftsRange(String userName, DateTime start, DateTime end) {
    final sDay = DateTime(start.year, start.month, start.day);
    final eDay = DateTime(end.year, end.month, end.day);
    final first = sDay.isBefore(eDay) ? sDay : eDay;
    final last = sDay.isBefore(eDay) ? eDay : sDay;

    final lookup = <String, (DateEntry, SheetData)>{};
    for (final k in _chronoKeys) {
      final sh = _sheets[k]!;
      for (final d in sh.dates) {
        lookup[d.date] = (d, sh);
      }
    }
    const wdNames = ['', 'PAZARTESİ', 'SALI', 'ÇARŞAMBA', 'PERŞEMBE', 'CUMA', 'CUMARTESİ', 'PAZAR'];
    final out = <ShareDayItem>[];
    var cur = first;
    int guard = 0;
    while (!cur.isAfter(last) && guard < 93) {
      guard++;
      final iso = ShiftClassifier.dateToIso(cur);
      final found = lookup[iso];
      final dn = (found != null && found.$1.dayName.isNotEmpty) ? found.$1.dayName : wdNames[cur.weekday];
      String? raw;
      if (found != null) {
        for (final p in found.$2.staff) {
          if (p.name == userName) {
            raw = p.shifts[iso];
            break;
          }
        }
      }
      out.add(ShareDayItem(
        date: iso,
        dayName: dn,
        info: ShiftClassifier.classify(raw),
        holidayName: ShiftClassifier.holidayName(iso, found?.$2),
        isWeekend: cur.weekday == DateTime.saturday || cur.weekday == DateTime.sunday,
      ));
      cur = cur.add(const Duration(days: 1));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final t = _theme;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'BakımEvi-Vardiya',
      theme: ThemeData(
        useMaterial3: true,
        brightness: t.isDark ? Brightness.dark : Brightness.light,
        scaffoldBackgroundColor: t.bg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: t.accent,
          brightness: t.isDark ? Brightness.dark : Brightness.light,
        ),
        cardTheme: CardThemeData(
          color: t.card,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: t.cardBorder, width: t.isNeon ? 1.5 : 1),
          ),
        ),
      ),
      home: Builder(
        builder: (ctx) => Scaffold(
          appBar: AppBar(
            backgroundColor: t.card,
            surfaceTintColor: Colors.transparent,
            title: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset('assets/app_icon.png', width: 28, height: 28, fit: BoxFit.cover),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('BakımEvi-Vardiya', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: t.heading)),
                      Row(
                        children: [
                          Container(width: 7, height: 7, decoration: BoxDecoration(color: ShiftClassifier.staffColor(_selectedUser), shape: BoxShape.circle)),
                          const SizedBox(width: 5),
                          Expanded(child: Text(_selectedUser, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, color: t.muted, fontWeight: FontWeight.w600))),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              _buildTopSyncPill(),
              IconButton(
                onPressed: _isSyncing ? null : _syncNow,
                icon: _isSyncing
                    ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: t.accent))
                    : Icon(Icons.refresh, color: t.accent),
              ),
            ],
          ),
          body: Stack(
            children: [
              IndexedStack(
                index: _tabIndex,
                children: [
                  _buildHomeTab(ctx),
                  _buildExcelTab(ctx),
                  _buildCalendarTab(ctx),
                  _buildSettingsTab(ctx),
                ],
              ),
              if (_pixelPetsEnabled)
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 2,
                  child: PixelPetsOverlay(),
                ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tabIndex,
            backgroundColor: t.card,
            indicatorColor: t.accent.withValues(alpha: 0.2),
            onDestinationSelected: (i) => setState(() => _tabIndex = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Ana Sayfa'),
              NavigationDestination(icon: Icon(Icons.table_chart_outlined), selectedIcon: Icon(Icons.table_chart), label: 'Excel'),
              NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Geniş Takvim'),
              NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil / Ayarlar'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeading(String title, IconData icon) {
    final t = _theme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 4, height: 18, decoration: BoxDecoration(color: t.heading, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 7),
        Icon(icon, size: 17, color: t.heading),
        const SizedBox(width: 6),
        Flexible(
          child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: t.heading)),
        ),
      ],
    );
  }

  // Madde 3, 7, 8, 9: Ortak Ay Seçici + Sekmeler + Güncel Ay Tuşu
  Widget _monthNavigatorBar() {
    final t = _theme;
    final keys = _chronoKeys;
    final activeIso = (_activeSheet?.dates.isNotEmpty == true) ? _activeSheet!.dates.first.date : '';
    final activeMc = TraditionalMonthColor.forIsoDate(activeIso);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Row(
              children: [
                IconButton.filledTonal(
                  onPressed: _canStepMonth(-1) ? () => _stepMonth(-1) : null,
                  icon: const Icon(Icons.chevron_left, size: 18),
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(backgroundColor: t.soft, foregroundColor: t.heading),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: t.isDark ? activeMc.darkTint : activeMc.soft.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: activeMc.primary.withValues(alpha: 0.45)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: keys.contains(_activeSheetKey) ? _activeSheetKey : (keys.isNotEmpty ? keys.first : null),
                        isExpanded: true,
                        dropdownColor: t.card,
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: t.isDark ? Colors.white : activeMc.primary),
                        items: keys.map((k) => DropdownMenuItem(value: k, child: Text(k, overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: (v) {
                          if (v != null) _selectSheet(v);
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton.filledTonal(
                  onPressed: _canStepMonth(1) ? () => _stepMonth(1) : null,
                  icon: const Icon(Icons.chevron_right, size: 18),
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(backgroundColor: t.soft, foregroundColor: t.heading),
                ),
                const SizedBox(width: 4),
                FilledButton.icon(
                  onPressed: () => setState(_jumpToTodayInternal),
                  icon: const Icon(Icons.today, size: 14),
                  label: const Text('Güncel Ay', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                  style: FilledButton.styleFrom(
                    backgroundColor: activeMc.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
                  ),
                ),
              ],
            ),
            if (keys.length > 1) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: keys.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, i) {
                    final k = keys[i];
                    final active = k == _activeSheetKey;
                    final kIso = (_sheets[k]?.dates.isNotEmpty == true) ? _sheets[k]!.dates.first.date : '';
                    final tabMc = TraditionalMonthColor.forIsoDate(kIso);
                    return InkWell(
                      onTap: () => _selectSheet(k),
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                        decoration: BoxDecoration(
                          color: active ? tabMc.primary : (t.isDark ? tabMc.darkTint : tabMc.soft.withValues(alpha: 0.65)),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: tabMc.primary.withValues(alpha: active ? 0 : 0.45)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(width: 6, height: 6, decoration: BoxDecoration(color: active ? Colors.white : tabMc.primary, shape: BoxShape.circle)),
                            const SizedBox(width: 4),
                            Text(
                              ShiftClassifier.shortMonthTab(k, _sheets[k]),
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: active ? Colors.white : (t.isDark ? Colors.white : tabMc.primary)),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ============================================================================
  // TAB 1: ANA SAYFA (Madde 1, 2, 16)
  // ============================================================================
  Widget _buildHomeTab(BuildContext ctx) {
    final t = _theme;
    final sh = _activeSheet;
    final live = ShiftClassifier.computeLiveStatus(_now, _sheets, _selectedUser);
    final hol = ShiftClassifier.holidayName(_selectedDate, sh);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      children: [
        _buildActiveWeekCard(),
        const SizedBox(height: 10),
        _buildDutyInfoCard(),
        const SizedBox(height: 10),
        _buildWorkStatsCard(),
        const SizedBox(height: 10),
        // Live Shift Banner (En Altta)
        Card(
          margin: EdgeInsets.zero,
          color: live.isActiveNow ? t.accent.withValues(alpha: t.isDark ? 0.24 : 0.13) : t.card,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: live.isActiveNow ? Colors.green : t.accent)),
                    const SizedBox(width: 6),
                    Expanded(child: Text(live.badge, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: t.heading))),
                  ],
                ),
                const SizedBox(height: 6),
                Text(live.headline, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: t.text)),
                const SizedBox(height: 2),
                Text(live.detail, style: TextStyle(fontSize: 12, color: t.muted)),
                if (hol != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(color: t.holidayDayBg, borderRadius: BorderRadius.circular(10)),
                    child: Row(
                      children: [
                        Icon(Icons.flag, size: 16, color: t.holidayDayFg),
                        const SizedBox(width: 6),
                        Expanded(child: Text('Miladi Tatil / Milli İzin: $hol', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: t.holidayDayFg))),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Madde 16: Kırmızı Ünlem / Sarı Ünlem / Yeşil Onay + Tarih
  Widget _buildTopSyncPill() {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final ageHrs = _lastSyncMs > 0 ? ((nowMs - _lastSyncMs) / 3600000.0) : 999.0;
    final days = ageHrs ~/ 24;
    final remHrs = (ageHrs % 24).floor();
    final isRed = _syncHealth == SyncHealthState.failed || ageHrs >= 96;
    final isWarn = !isRed && ageHrs >= 24;
    final col = isRed ? Colors.red : (isWarn ? Colors.orange : Colors.green);
    final label = _isSyncing
        ? '⏳...'
        : (isRed ? (_lastSyncMs > 0 ? '❗ ${days}g Vakti!' : '❗ Güncelle!') : (isWarn ? '⚠️ ${days}g ${remHrs}s' : '✓ Güncel'));
    return GestureDetector(
      onTap: _isSyncing ? null : _syncNow,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(color: col.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(9), border: Border.all(color: col.withValues(alpha: 0.5))),
        child: Text(label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: col)),
      ),
    );
  }

  Widget _buildSyncStatusCard() {
    final t = _theme;
    late IconData ico;
    late Color col;
    late String title;
    late String sub;
    late String btn;

    switch (_syncHealth) {
      case SyncHealthState.failed:
        ico = Icons.warning_amber_rounded;
        col = Colors.red;
        title = 'E-Tablo Aktarılamadı';
        sub = _lastSyncError.isEmpty ? 'Bağlantı hatası' : _lastSyncError;
        btn = 'Tekrar Dene';
        break;
      case SyncHealthState.updateAvailable:
        ico = Icons.error_outline_rounded;
        col = const Color(0xFFD97706);
        title = 'E-Tablo Güncellemesi Bekliyor';
        sub = _lastSyncMs > 0
            ? 'Yeni veri var • Son aktarım: ${ShiftClassifier.formatTimestamp(_lastSyncMs)}'
            : 'Canlı tablo henüz aktarılmadı (yerel kopya aktif)';
        btn = 'Güncelle';
        break;
      case SyncHealthState.upToDate:
        ico = Icons.check_circle_rounded;
        col = const Color(0xFF16A34A);
        title = 'E-Tablo Güncel';
        sub = 'Son güncelleme: ${ShiftClassifier.formatTimestamp(_lastSyncMs)}';
        btn = 'Yenile';
        break;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: col.withValues(alpha: t.isDark ? 0.20 : 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: col.withValues(alpha: 0.45), width: 1.3),
      ),
      child: Row(
        children: [
          Icon(ico, color: col, size: 26),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: t.text)),
                Text(sub, style: TextStyle(fontSize: 11, color: t.muted), maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 6),
          TextButton(
            onPressed: _isSyncing ? null : _syncNow,
            style: TextButton.styleFrom(
              backgroundColor: col.withValues(alpha: 0.20),
              foregroundColor: t.isDark ? Colors.white : col,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            child: Text(btn, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  // Madde 1 & 2: Aktif Hafta — Çalışma / Tatil / Bugün ayrı renkler + 2 satır tam okunabilir saatler + Güncel kısayolu
  Widget _buildActiveWeekCard() {
    final t = _theme;
    final sh = _activeSheet;
    final dates = sh?.dates ?? [];
    final slice = dates.skip(_weekStartIdx).take(7).toList();
    StaffMember? userRec;
    if (sh != null) {
      for (final p in sh.staff) {
        if (p.name == _selectedUser) {
          userRec = p;
          break;
        }
      }
    }
    final myShift = ShiftClassifier.classify(userRec?.shifts[_selectedDate]);
    final td = ShiftClassifier.todayIso();

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: _sectionHeading('🐾 AKTİF HAFTA', Icons.view_week_rounded)),
                InkWell(
                  onTap: () => setState(_jumpToTodayInternal),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: t.todayBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: t.todayBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.today, size: 13, color: t.todayFg),
                        const SizedBox(width: 3),
                        Text('Bugün', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: t.todayFg)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  onPressed: () {
                    final maxS = (dates.length - 7).clamp(0, dates.length);
                    setState(() {
                      _weekStartIdx = (_weekStartIdx - 7).clamp(0, maxS);
                      if (_weekStartIdx < dates.length) _selectedDate = dates[_weekStartIdx].date;
                    });
                  },
                  icon: const Icon(Icons.chevron_left, size: 20),
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  onPressed: () {
                    final maxS = (dates.length - 7).clamp(0, dates.length);
                    setState(() {
                      _weekStartIdx = (_weekStartIdx + 7).clamp(0, maxS);
                      if (_weekStartIdx < dates.length) _selectedDate = dates[_weekStartIdx].date;
                    });
                  },
                  icon: const Icon(Icons.chevron_right, size: 20),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                if (slice.isNotEmpty)
                  Text('${ShiftClassifier.shortDate(slice.first.date)} – ${ShiftClassifier.shortDate(slice.last.date)}',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: t.muted)),
                const Spacer(),
                _legendDot(t.workDayFg, 'Çalışma'),
                const SizedBox(width: 8),
                _legendDot(t.leaveDayFg, 'İzin/Tatil'),
                const SizedBox(width: 8),
                _legendDot(t.todayBorder, 'Bugün'),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: slice.map((d) {
                final info = ShiftClassifier.classify(userRec?.shifts[d.date]);
                final pill = t.pillColors(info.category);
                final isSel = d.date == _selectedDate;
                final isTd = d.date == td;
                final isHol = ShiftClassifier.holidayName(d.date, sh) != null;

                Color cellBg = t.soft;
                Color headFg = t.muted;
                if (isTd) {
                  cellBg = t.todayBg;
                  headFg = t.todayFg;
                } else if (isHol) {
                  cellBg = t.holidayDayBg;
                  headFg = t.holidayDayFg;
                } else if (info.category == ShiftCategory.leave || info.category == ShiftCategory.report) {
                  cellBg = t.leaveDayBg;
                  headFg = t.leaveDayFg;
                } else if (info.category == ShiftCategory.night) {
                  cellBg = t.nightWorkBg;
                  headFg = t.nightWorkFg;
                } else if (info.category == ShiftCategory.day || info.category == ShiftCategory.field) {
                  cellBg = t.workDayBg;
                  headFg = t.workDayFg;
                }

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: InkWell(
                      onTap: () => setState(() => _selectedDate = d.date),
                      borderRadius: BorderRadius.circular(11),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 96),
                        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                        decoration: BoxDecoration(
                          color: cellBg,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: isSel ? t.accent : (isTd ? t.todayBorder : Colors.transparent),
                            width: isSel ? 2.4 : (isTd ? 2 : 0),
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(isTd ? 'BUGÜN' : ShiftClassifier.shortDay(d.dayName),
                                maxLines: 1,
                                style: TextStyle(fontSize: isTd ? 7.5 : 9, fontWeight: FontWeight.w900, color: headFg)),
                            Text(
                              ShiftClassifier.shortDay(d.dayName).toUpperCase().startsWith('PZT')
                                  ? '🐱'
                                  : (ShiftClassifier.shortDay(d.dayName).toUpperCase().startsWith('PAZ') ? '🐶' : '🐾'),
                              style: TextStyle(fontSize: (ShiftClassifier.shortDay(d.dayName).toUpperCase().startsWith('PZT') || ShiftClassifier.shortDay(d.dayName).toUpperCase().startsWith('PAZ')) ? 11 : 7.5),
                            ),
                            Text(d.date.substring(8, 10),
                                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: isTd ? t.todayFg : t.text)),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                              decoration: BoxDecoration(color: pill.$1, borderRadius: BorderRadius.circular(6)),
                              child: Column(
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(info.line1, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: pill.$2)),
                                  ),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(info.line2.isEmpty ? (isHol ? 'Tatil' : ' ') : info.line2,
                                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: pill.$2)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${ShiftClassifier.shortDate(_selectedDate)} • $_selectedUser',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: t.muted)),
                        Text(myShift.label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: t.text)),
                      ],
                    ),
                  ),
                  if (myShift.startMinutes != null)
                    FilledButton.icon(
                      onPressed: () {
                        final tm = ((myShift.startMinutes! - 60) % 1440 + 1440) % 1440;
                        _addAlarm(tm ~/ 60, tm % 60, '${ShiftClassifier.shortDate(_selectedDate)} ${myShift.label}');
                      },
                      icon: const Icon(Icons.alarm_add, size: 15),
                      label: Text(ShiftClassifier.formatMinutes(((myShift.startMinutes! - 60) % 1440 + 1440) % 1440),
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                      style: FilledButton.styleFrom(backgroundColor: t.accent, foregroundColor: Colors.white),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _legendDot(Color c, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 3),
          Text(label, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: _theme.muted)),
        ],
      );

  Widget _buildDutyInfoCard() {
    final t = _theme;
    final sh = _activeSheet;
    final staff = sh?.staff ?? [];
    final icapci = sh?.icapci[_selectedDate] ?? 'Atanmamış';
    final geceTop = staff.where((p) => ShiftClassifier.classify(p.shifts[_selectedDate]).category == ShiftCategory.night && p.role.toUpperCase().contains('TOPLAMA')).toList();
    final gecePer = staff.where((p) => ShiftClassifier.classify(p.shifts[_selectedDate]).category == ShiftCategory.night && !p.role.toUpperCase().contains('TOPLAMA')).toList();
    final gunduz = staff.where((p) {
      final c = ShiftClassifier.classify(p.shifts[_selectedDate]).category;
      return c == ShiftCategory.day || c == ShiftCategory.field;
    }).toList();

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: _sectionHeading('🐕 NÖBET & EKİP (${ShiftClassifier.shortDate(_selectedDate)})', Icons.groups_rounded)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: t.accent.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
                  child: Text('${gunduz.length} G • ${geceTop.length + gecePer.length} N',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: t.heading)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('İCAPÇI HEKİM', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: t.heading)),
                  Text(icapci, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: t.text)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(12)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Gece Toplama (${geceTop.length})', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: t.heading)),
                        const SizedBox(height: 4),
                        if (geceTop.isEmpty)
                          Text('Kayıt yok', style: TextStyle(fontSize: 11, color: t.muted))
                        else
                          ...geceTop.map((p) => Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: Row(
                                  children: [
                                    Container(width: 7, height: 7, decoration: BoxDecoration(color: ShiftClassifier.staffColor(p.name), shape: BoxShape.circle)),
                                    const SizedBox(width: 5),
                                    Expanded(child: Text('${p.name} (${ShiftClassifier.classify(p.shifts[_selectedDate]).short})', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: t.text))),
                                  ],
                                ),
                              )),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(12)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Gece Personeli (${gecePer.length})', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: t.heading)),
                        const SizedBox(height: 4),
                        if (gecePer.isEmpty)
                          Text('Kayıt yok', style: TextStyle(fontSize: 11, color: t.muted))
                        else
                          ...gecePer.map((p) => Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: Row(
                                  children: [
                                    Container(width: 7, height: 7, decoration: BoxDecoration(color: ShiftClassifier.staffColor(p.name), shape: BoxShape.circle)),
                                    const SizedBox(width: 5),
                                    Expanded(child: Text('${p.name} (${ShiftClassifier.classify(p.shifts[_selectedDate]).short})', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: t.text))),
                                  ],
                                ),
                              )),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Gündüz Çalışanlar (${gunduz.length} kişi)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: t.heading)),
                  const SizedBox(height: 6),
                  if (gunduz.isEmpty)
                    Text('Bu gün için gündüz çalışan kaydı yok', style: TextStyle(fontSize: 11, color: t.muted))
                  else
                    ...gunduz.map((p) {
                      final inf = ShiftClassifier.classify(p.shifts[_selectedDate]);
                      final pill = t.pillColors(inf.category);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Container(width: 4, height: 26, decoration: BoxDecoration(color: ShiftClassifier.staffColor(p.name), borderRadius: BorderRadius.circular(2))),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: t.text)),
                                  Text(p.role, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: t.muted)),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: pill.$1, borderRadius: BorderRadius.circular(7)),
                              child: Text('${inf.line1}–${inf.line2}', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: pill.$2)),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWorkStatsCard() {
    final t = _theme;
    final targets = _yearlyStats ? _chronoKeys.map((k) => _sheets[k]!).toList() : (_activeSheet != null ? [_activeSheet!] : <SheetData>[]);
    int workDays = 0, dayDays = 0, nightDays = 0, leaveDays = 0, reportDays = 0;
    double totalHours = 0;
    final perMonth = <(String, int, double)>[];
    final pastDays = <(String, String, ShiftInfo)>[];
    final td = ShiftClassifier.todayIso();

    for (final s in targets) {
      StaffMember? p;
      for (final x in s.staff) {
        if (x.name == _selectedUser) {
          p = x;
          break;
        }
      }
      if (p == null) continue;
      int mw = 0;
      double mh = 0;
      for (final d in s.dates) {
        final inf = ShiftClassifier.classify(p.shifts[d.date]);
        if (inf.category == ShiftCategory.day || inf.category == ShiftCategory.field) {
          workDays++; dayDays++; mw++; totalHours += inf.hours; mh += inf.hours;
        } else if (inf.category == ShiftCategory.night) {
          workDays++; nightDays++; mw++; totalHours += inf.hours; mh += inf.hours;
        } else if (inf.category == ShiftCategory.leave) {
          leaveDays++;
        } else if (inf.category == ShiftCategory.report) {
          reportDays++;
        }
        if (!_yearlyStats && (inf.category == ShiftCategory.day || inf.category == ShiftCategory.night || inf.category == ShiftCategory.field) && d.date.compareTo(td) <= 0) {
          pastDays.add((d.date, d.dayName, inf));
        }
      }
      perMonth.add((s.title, mw, mh));
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: _sectionHeading('ÇALIŞMA GÜNÜ HESAPLAMA', Icons.bar_chart_rounded)),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Aylık', style: TextStyle(fontSize: 11))),
                    ButtonSegment(value: true, label: Text('Yıllık', style: TextStyle(fontSize: 11))),
                  ],
                  selected: {_yearlyStats},
                  onSelectionChanged: (s) => setState(() => _yearlyStats = s.first),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _statBox('Çalışma', '$workDays gün', '${dayDays}G • ${nightDays}N')),
                const SizedBox(width: 8),
                Expanded(child: _statBox('Toplam Saat', '${totalHours.round()} sa', _yearlyStats ? '${perMonth.length} ay' : 'Bu ay')),
                const SizedBox(width: 8),
                Expanded(child: _statBox('İzin / Rapor', '${leaveDays + reportDays}', '$reportDays rapor')),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_yearlyStats ? 'Aylara Göre Yıllık Döküm' : 'Geçmiş Çalışma Günleri',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: t.heading)),
                  const SizedBox(height: 5),
                  if (_yearlyStats)
                    ...perMonth.map((r) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(r.$1, style: TextStyle(fontSize: 11.5, color: t.text)),
                              Text('${r.$2} gün • ${r.$3.round()} sa', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: t.heading)),
                            ],
                          ),
                        ))
                  else
                    ...pastDays.reversed.take(8).map((i) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${ShiftClassifier.shortDate(i.$1)} (${ShiftClassifier.shortDay(i.$2)})', style: TextStyle(fontSize: 11.5, color: t.text)),
                              Text('${i.$3.label} (${i.$3.hours.round()} sa)', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: t.accent)),
                            ],
                          ),
                        )),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statBox(String title, String val, String sub) {
    final t = _theme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: t.heading)),
          Text(val, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: t.text)),
          Text(sub, style: TextStyle(fontSize: 10, color: t.muted)),
        ],
      ),
    );
  }

  // ============================================================================
  // TAB 2: EXCEL MATRİSİ (Madde 3, 4, 5, 6, 9)
  // ============================================================================
  Widget _buildExcelTab(BuildContext ctx) {
    final t = _theme;
    final sh = _activeSheet;
    if (sh == null) return const Center(child: Text('Veri yükleniyor...'));

    final groups = <String, List<String>>{};
    final order = <String>[];
    for (final p in sh.staff) {
      final g = ShiftClassifier.normalizeRoleGroup(p.role);
      if (!groups.containsKey(g)) {
        groups[g] = [];
        order.add(g);
      }
      groups[g]!.add(p.name);
    }

    final dates = _excelDaySet.isEmpty ? sh.dates : sh.dates.where((d) => _excelDaySet.contains(d.date)).toList();
    final q = _excelSearch.trim().toLowerCase();
    final filtered = sh.staff.where((p) {
      final g = ShiftClassifier.normalizeRoleGroup(p.role);
      if (_excelRole != 'TÜMÜ' && g != _excelRole) return false;
      if (_excelStaffSet.isNotEmpty && !_excelStaffSet.contains(p.name)) return false;
      if (q.isNotEmpty && !p.name.toLowerCase().contains(q) && !p.role.toLowerCase().contains(q) && !g.toLowerCase().contains(q)) {
        return false;
      }
      if (_excelDaySet.isNotEmpty && _excelDayMode != ExcelDayShiftFilter.all) {
        final ok = dates.any((d) {
          final c = ShiftClassifier.classify(p.shifts[d.date]).category;
          switch (_excelDayMode) {
            case ExcelDayShiftFilter.all:
              return true;
            case ExcelDayShiftFilter.working:
              return c == ShiftCategory.day || c == ShiftCategory.night || c == ShiftCategory.field;
            case ExcelDayShiftFilter.day:
              return c == ShiftCategory.day || c == ShiftCategory.field;
            case ExcelDayShiftFilter.night:
              return c == ShiftCategory.night;
            case ExcelDayShiftFilter.off:
              return c == ShiftCategory.leave || c == ShiftCategory.report;
          }
        });
        if (!ok) return false;
      }
      return true;
    }).toList();

    return Column(
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 6), child: _monthNavigatorBar()),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              ActionChip(
                avatar: Icon(Icons.search, size: 15, color: (_excelSearchOpen || _excelSearch.isNotEmpty) ? Colors.white : t.text),
                label: Text(_excelSearch.isEmpty ? 'Ara' : 'Ara ✓', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: (_excelSearchOpen || _excelSearch.isNotEmpty) ? Colors.white : t.text)),
                backgroundColor: (_excelSearchOpen || _excelSearch.isNotEmpty) ? t.accent : t.card,
                onPressed: () => setState(() => _excelSearchOpen = !_excelSearchOpen),
              ),
              const SizedBox(width: 6),
              ActionChip(
                label: Text(_excelDaySet.isEmpty ? '📅 Tarih' : '📅 Tarih (${_excelDaySet.length})', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _excelDaySet.isEmpty ? t.text : Colors.white)),
                backgroundColor: _excelDaySet.isEmpty ? t.card : t.accent,
                onPressed: () => _openDayFilterSheet(ctx, sh),
              ),
              const SizedBox(width: 6),
              ActionChip(
                label: Text(_excelRole == 'TÜMÜ' ? '🏷️ Görev' : '🏷️ $_excelRole', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _excelRole == 'TÜMÜ' ? t.text : Colors.white)),
                backgroundColor: _excelRole == 'TÜMÜ' ? t.card : t.accent,
                onPressed: () => _openRoleFilterSheet(ctx, order, groups, sh.staff.length),
              ),
              const SizedBox(width: 6),
              ActionChip(
                label: Text(_excelStaffSet.isEmpty ? '👤 Kişi' : '👤 Kişi (${_excelStaffSet.length})', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _excelStaffSet.isEmpty ? t.text : Colors.white)),
                backgroundColor: _excelStaffSet.isEmpty ? t.card : t.accent,
                onPressed: () => _openStaffFilterSheet(ctx, sh),
              ),
              const SizedBox(width: 6),
              ActionChip(
                label: const Text('🇹🇷', style: TextStyle(fontSize: 12)),
                backgroundColor: _highlightHolidays ? Colors.red.withValues(alpha: 0.22) : t.card,
                onPressed: () => setState(() => _highlightHolidays = !_highlightHolidays),
              ),
              const SizedBox(width: 6),
              ActionChip(
                label: const Text('📤 PNG', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                backgroundColor: TraditionalMonthColor.forIsoDate(sh.dates.isNotEmpty ? sh.dates.first.date : '').primary,
                onPressed: () => _openExcelPngShareSheet(ctx, sh, dates, filtered),
              ),
            ],
          ),
        ),
        if (_excelSearchOpen) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Personel veya görev ara...',
                prefixIcon: const Icon(Icons.search, size: 18),
                suffixIcon: _excelSearch.isNotEmpty
                    ? IconButton(icon: const Icon(Icons.clear, size: 18), onPressed: () => setState(() => _excelSearch = ''))
                    : null,
                isDense: true,
                filled: true,
                fillColor: t.card,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: t.accent.withValues(alpha: 0.45))),
              ),
              onChanged: (v) => setState(() => _excelSearch = v),
            ),
          ),
        ],
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Builder(builder: (_) {
            final mc = TraditionalMonthColor.forIsoDate(sh.dates.isNotEmpty ? sh.dates.first.date : '');
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: mc.primary, borderRadius: BorderRadius.circular(10)),
              child: Row(
                children: [
                  Text('🐾 ${mc.name} • ${mc.label}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                  const Spacer(),
                  Text('${filtered.length} kişi • ${dates.length} gün', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white70)),
                ],
              ),
            );
          }),
        ),
        if (_excelDaySet.isNotEmpty || _excelStaffSet.isNotEmpty) ...[
          const SizedBox(height: 6),
          SizedBox(
            height: 32,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                if (_excelDaySet.isNotEmpty)
                  ...ExcelDayShiftFilter.values.map((m) {
                    const labels = {
                      ExcelDayShiftFilter.all: 'Tümü',
                      ExcelDayShiftFilter.working: 'Çalışanlar',
                      ExcelDayShiftFilter.day: 'Gündüz',
                      ExcelDayShiftFilter.night: 'Gece',
                      ExcelDayShiftFilter.off: 'İzin/Tatil',
                    };
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(labels[m]!, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
                        selected: _excelDayMode == m,
                        onSelected: (_) => setState(() => _excelDayMode = m),
                      ),
                    );
                  }),
                ActionChip(
                  label: const Text('Filtreyi Temizle', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.red)),
                  backgroundColor: Colors.red.withValues(alpha: 0.16),
                  onPressed: () => setState(() {
                    _excelDaySet.clear();
                    _excelStaffSet.clear();
                    _excelRole = 'TÜMÜ';
                    _excelDayMode = ExcelDayShiftFilter.all;
                  }),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 6),
        Expanded(
          child: Card(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 146,
                          child: Text('PERSONEL (${filtered.length})', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: t.heading)),
                        ),
                        ...dates.map((d) {
                          final isHol = ShiftClassifier.holidayName(d.date, sh) != null;
                          final isWk = ShiftClassifier.isWeekend(d);
                          final picked = _excelDaySet.contains(d.date);
                          final bg = picked
                              ? t.accent
                              : (_highlightHolidays && isHol
                                  ? Colors.red.withValues(alpha: 0.25)
                                  : (_highlightHolidays && isWk ? Colors.orange.withValues(alpha: 0.22) : Colors.transparent));
                          final fg = picked
                              ? Colors.white
                              : (_highlightHolidays && isHol ? Colors.red : (_highlightHolidays && isWk ? Colors.orange : t.text));
                          return InkWell(
                            onTap: () => setState(() {
                              if (picked) {
                                _excelDaySet.remove(d.date);
                              } else {
                                _excelDaySet.add(d.date);
                              }
                            }),
                            child: Container(
                              width: 48,
                              height: 32,
                              margin: const EdgeInsets.symmetric(horizontal: 1.5),
                              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(d.date.substring(8, 10), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: fg)),
                                  Text(_highlightHolidays && isHol ? 'R.T' : ShiftClassifier.shortDay(d.dayName),
                                      style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: fg)),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ...filtered.map((p) {
                      final g = ShiftClassifier.normalizeRoleGroup(p.role);
                      final mem = groups[g] ?? [p.name];
                      final idx = mem.indexOf(p.name).clamp(0, mem.length - 1);
                      final rowBg = ShiftClassifier.staffRowBgColor(g, idx, mem.length, t.isDark);
                      final barCol = ShiftClassifier.staffColor(p.name);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 3),
                        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
                        decoration: BoxDecoration(color: rowBg, borderRadius: BorderRadius.circular(8)),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 142,
                              child: Row(
                                children: [
                                  Container(width: 4, height: 26, decoration: BoxDecoration(color: barCol, borderRadius: BorderRadius.circular(2))),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(children: [Container(width: 6, height: 6, decoration: BoxDecoration(color: barCol, shape: BoxShape.circle)), const SizedBox(width: 4), Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: t.text)))]),
                                        Text(g, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: barCol)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ...dates.map((d) {
                              final inf = ShiftClassifier.classify(p.shifts[d.date]);
                              final col = t.pillColors(inf.category);
                              final isHol = ShiftClassifier.holidayName(d.date, sh) != null;
                              final isWk = ShiftClassifier.isWeekend(d);
                              final ov = _highlightHolidays && isHol
                                  ? Colors.red.withValues(alpha: 0.16)
                                  : (_highlightHolidays && isWk ? Colors.orange.withValues(alpha: 0.14) : Colors.transparent);
                              return Container(
                                width: 48,
                                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(color: ov, borderRadius: BorderRadius.circular(6)),
                                child: Container(
                                  height: 24,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(color: col.$1, borderRadius: BorderRadius.circular(5)),
                                  child: Text(inf.short, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: col.$2)),
                                ),
                              );
                            }),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _openStaffFilterSheet(BuildContext ctx, SheetData sh) {
    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(
        builder: (c, setM) {
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.7,
              child: Column(
                children: [
                  ListTile(
                    title: Text('Personel Filtresi (${_excelStaffSet.length})', style: const TextStyle(fontWeight: FontWeight.w800)),
                    trailing: TextButton(
                      onPressed: () {
                        setState(() => _excelStaffSet.clear());
                        setM(() {});
                      },
                      child: const Text('Temizle', style: TextStyle(color: Colors.red)),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: sh.staff.length,
                      itemBuilder: (_, i) {
                        final p = sh.staff[i];
                        final on = _excelStaffSet.contains(p.name);
                        return CheckboxListTile(
                          value: on,
                          title: Text(p.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                          subtitle: Text(ShiftClassifier.normalizeRoleGroup(p.role), style: const TextStyle(fontSize: 11)),
                          onChanged: (v) {
                            setState(() {
                              if (v == true) {
                                _excelStaffSet.add(p.name);
                              } else {
                                _excelStaffSet.remove(p.name);
                              }
                            });
                            setM(() {});
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openDayFilterSheet(BuildContext ctx, SheetData sh) {
    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(
        builder: (c, setM) {
          final t = _theme;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('Gün Bazlı Filtreleme (${_excelDaySet.length})', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _excelDaySet.clear();
                            _excelDayMode = ExcelDayShiftFilter.all;
                          });
                          setM(() {});
                        },
                        child: const Text('Temizle', style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 6, crossAxisSpacing: 6, mainAxisSpacing: 6, childAspectRatio: 1.1),
                    itemCount: sh.dates.length,
                    itemBuilder: (_, i) {
                      final d = sh.dates[i];
                      final on = _excelDaySet.contains(d.date);
                      final isH = ShiftClassifier.holidayName(d.date, sh) != null;
                      return InkWell(
                        onTap: () {
                          setState(() {
                            if (on) {
                              _excelDaySet.remove(d.date);
                            } else {
                              _excelDaySet.add(d.date);
                            }
                          });
                          setM(() {});
                        },
                        borderRadius: BorderRadius.circular(9),
                        child: Container(
                          decoration: BoxDecoration(
                            color: on ? t.accent : (isH ? Colors.red.withValues(alpha: 0.18) : t.soft),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(d.date.substring(8, 10), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: on ? Colors.white : (isH ? Colors.red : t.text))),
                              Text(isH ? 'R.T' : ShiftClassifier.shortDay(d.dayName), style: TextStyle(fontSize: 9, color: on ? Colors.white70 : t.muted)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ============================================================================
  // TAB 3: GENİŞ TAKVİM, GÖRSEL PAYLAŞIM & SİSTEM ALARMI (Madde 7, 8, 10, 15)
  // ============================================================================
  Widget _buildCalendarTab(BuildContext ctx) {
    final t = _theme;
    final sh = _activeSheet;
    final staff = sh?.staff ?? [];
    final names = staff.map((e) => e.name).toList();
    final activeUser = names.contains(_calendarUser) ? _calendarUser : (names.contains(_selectedUser) ? _selectedUser : (names.isNotEmpty ? names.first : ''));
    StaffMember? person;
    for (final p in staff) {
      if (p.name == activeUser) {
        person = p;
        break;
      }
    }
    final td = ShiftClassifier.todayIso();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _monthNavigatorBar(),
        const SizedBox(height: 12),
        if (sh != null && person != null)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Builder(builder: (_) {
                    final mc = TraditionalMonthColor.forIsoDate(sh.dates.isNotEmpty ? sh.dates.first.date : '');
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: mc.primary, borderRadius: BorderRadius.circular(9)),
                      child: Row(
                        children: [
                          Text('🐾 ${mc.name} • ${mc.label.toUpperCase()}', style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: Colors.white)),
                          const Spacer(),
                          Text(_activeSheetKey, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white70)),
                        ],
                      ),
                    );
                  }),
                  Row(
                    children: [
                      Expanded(child: _sectionHeading('GENİŞ TAKVİM', Icons.calendar_month_rounded)),
                      FilledButton.icon(
                        onPressed: () => _openShareScheduleSheet(ctx, activeUser),
                        icon: const Icon(Icons.share, size: 15),
                        label: const Text('Görsel Paylaş', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                        style: FilledButton.styleFrom(backgroundColor: t.accent, foregroundColor: Colors.white),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(12)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: activeUser,
                        isExpanded: true,
                        dropdownColor: t.card,
                        items: staff.map((p) => DropdownMenuItem(value: p.name, child: Text('${p.name} (${ShiftClassifier.normalizeRoleGroup(p.role)})', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)))).toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _calendarUser = v);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, crossAxisSpacing: 5, mainAxisSpacing: 5, childAspectRatio: 0.62),
                    itemCount: sh.dates.length,
                    itemBuilder: (_, i) {
                      final d = sh.dates[i];
                      final inf = ShiftClassifier.classify(person!.shifts[d.date]);
                      final col = t.pillColors(inf.category);
                      final isSel = d.date == _selectedDate;
                      final isTd = d.date == td;
                      final isH = ShiftClassifier.holidayName(d.date, sh) != null;
                      final isW = ShiftClassifier.isWeekend(d);
                      final bg = isTd ? t.todayBg : (isH ? t.holidayDayBg : (isW ? Colors.orange.withValues(alpha: t.isDark ? 0.2 : 0.14) : t.soft));
                      return InkWell(
                        onTap: () => setState(() => _selectedDate = d.date),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: isSel ? t.accent : (isTd ? t.todayBorder : Colors.transparent), width: isSel ? 2.4 : 1.8),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(d.date.substring(8, 10), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: isTd ? t.todayFg : (isH ? Colors.red : t.text))),
                                  Text(ShiftClassifier.shortDay(d.dayName), style: TextStyle(fontSize: 7.5, fontWeight: FontWeight.w700, color: isH ? Colors.red : (isW ? Colors.orange : t.muted))),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Expanded(
                                child: Container(
                                  width: double.infinity,
                                  decoration: BoxDecoration(color: col.$1, borderRadius: BorderRadius.circular(6)),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      FittedBox(fit: BoxFit.scaleDown, child: Text(inf.line1, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: col.$2))),
                                      if (inf.line2.isNotEmpty)
                                        FittedBox(fit: BoxFit.scaleDown, child: Text(inf.line2, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: col.$2))),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        // Madde 10: Sistem Vardiya Alarmları (Yalnızca uygulama içi alarmlar düzenlenebilir)
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: _sectionHeading('SİSTEM VARDİYA ALARMLARI', Icons.alarm_rounded)),
                    FilledButton.icon(
                      onPressed: () => _openAlarmEditor(ctx, null),
                      icon: const Icon(Icons.add_alarm, size: 15),
                      label: const Text('Kur', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                      style: FilledButton.styleFrom(backgroundColor: t.accent, foregroundColor: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('Uygulamadan kurulan alarmlar Android sistem alarm kanalına (tam zamanlı) işlenir. Sadece uygulama içinden oluşturulan vardiya alarmları düzenlenebilir.',
                    style: TextStyle(fontSize: 11, color: t.muted)),
                const SizedBox(height: 10),
                ..._alarms.map((a) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: t.soft, borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(a.formatted, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: t.text)),
                                Text(a.label, style: TextStyle(fontSize: 11.5, color: t.muted)),
                              ],
                            ),
                          ),
                          if (a.isAppManaged) ...[
                            IconButton(
                              onPressed: () => _openAlarmEditor(ctx, a),
                              icon: Icon(Icons.edit, size: 18, color: t.accent),
                              tooltip: 'Düzenle',
                            ),
                            Switch(value: a.enabled, onChanged: (_) => _toggleAlarm(a.id)),
                            IconButton(
                              onPressed: () => _deleteAlarm(a.id),
                              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                            ),
                          ],
                        ],
                      ),
                    )),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openAlarmEditor(BuildContext ctx, CustomAlarm? existing) async {
    TimeOfDay picked = existing != null ? TimeOfDay(hour: existing.hour, minute: existing.minute) : const TimeOfDay(hour: 7, minute: 0);
    final ctrl = TextEditingController(text: existing?.label ?? '');
    await showDialog(
      context: ctx,
      builder: (dCtx) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: Text(existing == null ? 'Yeni Sistem Alarmı Kur' : 'Vardiya Alarmını Düzenle'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Saat: ${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}', style: const TextStyle(fontWeight: FontWeight.w800)),
                trailing: TextButton(
                  onPressed: () async {
                    final res = await showTimePicker(context: c, initialTime: picked);
                    if (res != null) setD(() => picked = res);
                  },
                  child: const Text('Seç'),
                ),
              ),
              TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Alarm Notu')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('İptal')),
            FilledButton(
              onPressed: () {
                if (existing == null) {
                  _addAlarm(picked.hour, picked.minute, ctrl.text);
                } else {
                  _updateAlarm(existing.id, picked.hour, picked.minute, ctrl.text);
                }
                Navigator.pop(dCtx);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  // Madde 15: Haftalık / Aylık / Özel Aralık Görsel (PNG) Paylaşım Sayfası
  void _openShareScheduleSheet(BuildContext ctx, String userName) {
    final sh = _activeSheet;
    DateTime start = DateTime.tryParse(_selectedDate) ?? DateTime.now();
    DateTime end = start.add(const Duration(days: 6));
    if (sh != null && sh.dates.isNotEmpty) {
      final slice = sh.dates.skip(_weekStartIdx).take(7).toList();
      if (slice.isNotEmpty) {
        start = DateTime.tryParse(slice.first.date) ?? start;
        end = DateTime.tryParse(slice.last.date) ?? end;
      }
    }
    ShareRangePreset preset = ShareRangePreset.week;
    final boundaryKey = GlobalKey();

    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(
        builder: (c, setM) {
          final t = _theme;
          final items = _collectShiftsRange(userName, start, end);
          final workCnt = items.where((i) => i.info.category == ShiftCategory.day || i.info.category == ShiftCategory.night || i.info.category == ShiftCategory.field).length;
          final hrs = items.fold<double>(0, (a, b) => a + b.info.hours).round();
          final offCnt = items.where((i) => i.info.category == ShiftCategory.leave || i.info.category == ShiftCategory.report).length;

          void applyPreset(ShareRangePreset p) {
            preset = p;
            if (p == ShareRangePreset.week && sh != null) {
              final sl = sh.dates.skip(_weekStartIdx).take(7).toList();
              if (sl.isNotEmpty) {
                start = DateTime.tryParse(sl.first.date) ?? start;
                end = DateTime.tryParse(sl.last.date) ?? end;
              }
            } else if (p == ShareRangePreset.month && sh != null && sh.dates.isNotEmpty) {
              start = DateTime.tryParse(sh.dates.first.date) ?? start;
              end = DateTime.tryParse(sh.dates.last.date) ?? end;
            }
            setM(() {});
          }

          return SafeArea(
            child: DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.85,
              maxChildSize: 0.95,
              builder: (_, scrollCtrl) => ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.all(14),
                children: [
                  Row(
                    children: [
                      const Text('Vardiya Görseli Paylaş', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      const Spacer(),
                      IconButton(onPressed: () => Navigator.pop(c), icon: const Icon(Icons.close)),
                    ],
                  ),
                  SegmentedButton<ShareRangePreset>(
                    segments: const [
                      ButtonSegment(value: ShareRangePreset.week, label: Text('Haftalık')),
                      ButtonSegment(value: ShareRangePreset.month, label: Text('Aylık')),
                      ButtonSegment(value: ShareRangePreset.custom, label: Text('Özel Aralık')),
                    ],
                    selected: {preset},
                    onSelectionChanged: (s) => applyPreset(s.first),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(context: c, initialDate: start, firstDate: DateTime(2025), lastDate: DateTime(2028));
                            if (picked != null) {
                              setM(() {
                                preset = ShareRangePreset.custom;
                                start = picked;
                              });
                            }
                          },
                          icon: const Icon(Icons.date_range, size: 16),
                          label: Text('Baş: ${ShiftClassifier.shortDate(ShiftClassifier.dateToIso(start))}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(context: c, initialDate: end, firstDate: DateTime(2025), lastDate: DateTime(2028));
                            if (picked != null) {
                              setM(() {
                                preset = ShareRangePreset.custom;
                                end = picked;
                              });
                            }
                          },
                          icon: const Icon(Icons.date_range, size: 16),
                          label: Text('Bit: ${ShiftClassifier.shortDate(ShiftClassifier.dateToIso(end))}'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  RepaintBoundary(
                    key: boundaryKey,
                    child: Builder(builder: (context) {
                      final mc = TraditionalMonthColor.forMonth(start.month);
                      return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: t.isDark ? mc.darkTint : mc.tint,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: mc.primary, width: 2.5),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                            decoration: BoxDecoration(color: mc.primary, borderRadius: BorderRadius.circular(10)),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('${mc.name} ${start.year} • ${mc.label.toUpperCase()}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
                                Text('${items.length} gün', style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                          Row(
                            children: [
                              ClipRRect(borderRadius: BorderRadius.circular(9), child: Image.asset('assets/app_icon.png', width: 38, height: 38, fit: BoxFit.cover)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('BAKIMEVİ VARDİYA', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: t.heading)),
                                    Text(userName, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: t.text)),
                                    Text('${ShiftClassifier.shortDate(ShiftClassifier.dateToIso(start))} – ${ShiftClassifier.shortDate(ShiftClassifier.dateToIso(end))} (${items.length} gün)',
                                        style: TextStyle(fontSize: 11, color: t.muted)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(child: _statBox('Çalışma', '$workCnt gün', '')),
                              const SizedBox(width: 6),
                              Expanded(child: _statBox('Toplam Saat', '$hrs sa', '')),
                              const SizedBox(width: 6),
                              Expanded(child: _statBox('İzin / Tatil', '$offCnt gün', '')),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (items.length <= 14)
                            ...items.map((it) {
                              final pill = t.pillColors(it.info.category);
                              return Container(
                                margin: const EdgeInsets.only(bottom: 5),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(color: it.holidayName != null ? t.holidayDayBg : t.soft, borderRadius: BorderRadius.circular(9)),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text('${ShiftClassifier.shortDate(it.date)} • ${ShiftClassifier.shortDay(it.dayName)}${it.holidayName != null ? ' (Tatil)' : ''}',
                                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: t.text)),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(color: pill.$1, borderRadius: BorderRadius.circular(7)),
                                      child: Text(it.info.label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: pill.$2)),
                                    ),
                                  ],
                                ),
                              );
                            })
                          else
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, crossAxisSpacing: 4, mainAxisSpacing: 4, childAspectRatio: 0.72),
                              itemCount: items.length,
                              itemBuilder: (_, i) {
                                final it = items[i];
                                final pill = t.pillColors(it.info.category);
                                return Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(color: it.holidayName != null ? t.holidayDayBg : t.soft, borderRadius: BorderRadius.circular(7)),
                                  child: Column(
                                    children: [
                                      Text(it.date.substring(8, 10), style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: t.text)),
                                      Expanded(
                                        child: Container(
                                          width: double.infinity,
                                          decoration: BoxDecoration(color: pill.$1, borderRadius: BorderRadius.circular(5)),
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              FittedBox(fit: BoxFit.scaleDown, child: Text(it.info.line1, style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900, color: pill.$2))),
                                              if (it.info.line2.isNotEmpty)
                                                FittedBox(fit: BoxFit.scaleDown, child: Text(it.info.line2, style: TextStyle(fontSize: 7.5, color: pill.$2))),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    );
                    }),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () async {
                      final boundary = boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
                      if (boundary == null) return;
                      final image = await boundary.toImage(pixelRatio: 3.0);
                      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
                      if (byteData == null) return;
                      final dir = await getTemporaryDirectory();
                      final file = File('${dir.path}/bakimevi_vardiya_${DateTime.now().millisecondsSinceEpoch}.png');
                      await file.writeAsBytes(byteData.buffer.asUint8List());
                      await Share.shareXFiles([XFile(file.path)], text: 'Bakımevi Vardiya — $userName');
                    },
                    icon: const Icon(Icons.share),
                    label: const Text('Görsel Olarak Paylaş (PNG)'),
                    style: FilledButton.styleFrom(backgroundColor: t.accent, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 13)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ============================================================================
  // TAB 4: PROFİL & AYARLAR (Madde 11–14: 6 Tema × Aydınlık/Koyu = 12 Görünüm)
  // ============================================================================
  Widget _buildSettingsTab(BuildContext ctx) {
    final t = _theme;
    final users = _allUsers;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeading('KULLANICI PROFİLİ', Icons.person_rounded),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: users.contains(_selectedUser) ? _selectedUser : (users.isNotEmpty ? users.first : null),
                  isExpanded: true,
                  decoration: InputDecoration(filled: true, fillColor: t.soft, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)),
                  items: users.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _selectedUser = v;
                        _calendarUser = v;
                      });
                      _savePrefs();
                    }
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeading('OTOMATİK GÜNCELLEME', Icons.sync_rounded),
                const SizedBox(height: 8),
                TextFormField(
                  initialValue: _excelUrl,
                  decoration: InputDecoration(labelText: 'Google E-Tablo Linki', filled: true, fillColor: t.soft, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none)),
                  onChanged: (v) {
                    _excelUrl = v;
                    _savePrefs();
                  },
                ),
                const SizedBox(height: 8),
                TextFormField(
                  initialValue: _gasUrl,
                  decoration: InputDecoration(labelText: 'Apps Script URL', filled: true, fillColor: t.soft, border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none)),
                  onChanged: (v) {
                    _gasUrl = v;
                    _savePrefs();
                  },
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isSyncing ? null : _syncNow,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Linkten Şimdi Güncelle'),
                    style: FilledButton.styleFrom(backgroundColor: t.accent, foregroundColor: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Madde 11–14: 6 Tema × 2 Mod (Aydınlık & Koyu)
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeading('TEMALAR (6 TEMA × AYDINLIK / KOYU)', Icons.palette_rounded),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<AppThemeMode>(
                    segments: const [
                      ButtonSegment(value: AppThemeMode.light, icon: Icon(Icons.light_mode, size: 16), label: Text('Aydınlık')),
                      ButtonSegment(value: AppThemeMode.dark, icon: Icon(Icons.dark_mode, size: 16), label: Text('Koyu')),
                    ],
                    selected: {_themeMode},
                    onSelectionChanged: (s) {
                      setState(() => _themeMode = s.first);
                      _savePrefs();
                    },
                  ),
                ),
                const SizedBox(height: 12),
                ...AppThemeCategory.values.map((cat) {
                  final pals = AppThemePalette.values.where((p) => ResolvedTheme.paletteCategory(p) == cat).toList();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ResolvedTheme.categoryTitle(cat), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: t.heading)),
                        const SizedBox(height: 8),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.18),
                          itemCount: pals.length,
                          itemBuilder: (_, i) {
                            final pal = pals[i];
                            final prev = ResolvedTheme.resolve(pal, _themeMode);
                            final isPalActive = _themePalette == pal;
                            return Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: t.soft,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isPalActive ? t.accent : (pal == AppThemePalette.neon ? prev.accent.withValues(alpha: 0.45) : t.muted.withValues(alpha: 0.2)),
                                  width: isPalActive ? 2.4 : 1,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      _swatch(prev.bg),
                                      const SizedBox(width: 4),
                                      _swatch(prev.accent),
                                      const SizedBox(width: 4),
                                      _swatch(prev.secondaryAccent),
                                      const Spacer(),
                                      if (isPalActive) Icon(Icons.check_circle, size: 16, color: t.accent),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(ResolvedTheme.paletteName(pal), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: t.text)),
                                      Text(ResolvedTheme.paletteSubtitle(pal), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: t.muted)),
                                    ],
                                  ),
                                  Row(
                                    children: AppThemeMode.values.map((m) {
                                      final exact = _themePalette == pal && _themeMode == m;
                                      return Expanded(
                                        child: Padding(
                                          padding: EdgeInsets.only(right: m == AppThemeMode.light ? 4 : 0),
                                          child: InkWell(
                                            onTap: () {
                                              setState(() {
                                                _themePalette = pal;
                                                _themeMode = m;
                                              });
                                              _savePrefs();
                                            },
                                            borderRadius: BorderRadius.circular(7),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(vertical: 5),
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: exact ? t.accent : t.card,
                                                borderRadius: BorderRadius.circular(7),
                                              ),
                                              child: Text(m == AppThemeMode.light ? 'Aydınlık' : 'Koyu',
                                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: exact ? Colors.white : t.text)),
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionHeading('🐾 SOKAK DOSTLARI (PİKSEL)', Icons.pets_rounded),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Gezinen Piksel Kedi & Köpek', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: t.text)),
                  subtitle: Text('Alt kenarda gezinen etkileşimli 2B piksel dostlar (dokununca zıplar ve sevgi balonu çıkar).', style: TextStyle(fontSize: 11, color: t.muted)),
                  value: _pixelPetsEnabled,
                  activeColor: t.accent,
                  onChanged: (v) {
                    setState(() => _pixelPetsEnabled = v);
                    _savePrefs();
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openRoleFilterSheet(BuildContext ctx, List<String> order, Map<String, List<String>> groups, int totalCount) async {
    final t = _theme;
    await showModalBottomSheet(
      context: ctx,
      backgroundColor: t.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(14),
          children: [
            Text('🏷️ Görev Filtresi', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: t.heading)),
            const SizedBox(height: 8),
            ListTile(
              title: Text('Tümü ($totalCount personel)', style: TextStyle(fontWeight: FontWeight.w700, color: t.text)),
              trailing: _excelRole == 'TÜMÜ' ? Icon(Icons.check_circle, color: t.accent) : null,
              onTap: () {
                setState(() => _excelRole = 'TÜMÜ');
                Navigator.pop(ctx);
              },
            ),
            ...order.map((g) => ListTile(
                  leading: CircleAvatar(radius: 6, backgroundColor: ShiftClassifier.roleDotColor(g, t.isDark)),
                  title: Text('$g (${groups[g]?.length ?? 0})', style: TextStyle(fontWeight: FontWeight.w700, color: t.text)),
                  trailing: _excelRole == g ? Icon(Icons.check_circle, color: t.accent) : null,
                  onTap: () {
                    setState(() => _excelRole = g);
                    Navigator.pop(ctx);
                  },
                )),
          ],
        ),
      ),
    );
  }

  Future<void> _openExcelPngShareSheet(BuildContext ctx, SheetData sh, List<DateEntry> dates, List<StaffMember> staff) async {
    final t = _theme;
    final mc = TraditionalMonthColor.forIsoDate(dates.isNotEmpty ? dates.first.date : (sh.dates.isNotEmpty ? sh.dates.first.date : ''));
    final boundaryKey = GlobalKey();
    final maxDates = dates.take(14).toList();
    final maxStaff = staff.take(22).toList();
    await showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: t.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.82,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
                child: Row(
                  children: [
                    Expanded(child: Text('📤 Excel PNG Çıktısı', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: t.heading))),
                    FilledButton.icon(
                      onPressed: () async {
                        final boundary = boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
                        if (boundary == null) return;
                        final img = await boundary.toImage(pixelRatio: 2.0);
                        final bd = await img.toByteData(format: ui.ImageByteFormat.png);
                        if (bd == null) return;
                        final dir = await getTemporaryDirectory();
                        final file = File('${dir.path}/bakimevi_excel_${DateTime.now().millisecondsSinceEpoch}.png');
                        await file.writeAsBytes(bd.buffer.asUint8List());
                        await Share.shareXFiles([XFile(file.path)], text: 'BakımEvi-Vardiya Excel — $_activeSheetKey');
                      },
                      icon: const Icon(Icons.share, size: 16),
                      label: const Text('PNG Paylaş', style: TextStyle(fontWeight: FontWeight.w800)),
                      style: FilledButton.styleFrom(backgroundColor: mc.primary, foregroundColor: Colors.white),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: RepaintBoundary(
                      key: boundaryKey,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: t.isDark ? mc.darkTint : mc.tint,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: mc.primary, width: 2),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(color: mc.primary, borderRadius: BorderRadius.circular(8)),
                              child: Text('🐾 ${mc.name} • ${mc.label.toUpperCase()} — $_activeSheetKey', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white)),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                SizedBox(width: 110, child: Text('PERSONEL (${staff.length})', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: mc.primary))),
                                ...maxDates.map((d) => SizedBox(
                                      width: 34,
                                      child: Column(children: [
                                        Text(d.date.substring(8, 10), style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: t.text)),
                                        Text(ShiftClassifier.shortDay(d.dayName), style: TextStyle(fontSize: 7, color: t.muted)),
                                      ]),
                                    )),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ...maxStaff.map((p) {
                              final pCol = ShiftClassifier.staffColor(p.name);
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 110,
                                      child: Row(
                                        children: [
                                          Container(width: 6, height: 6, decoration: BoxDecoration(color: pCol, shape: BoxShape.circle)),
                                          const SizedBox(width: 4),
                                          Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: t.text))),
                                        ],
                                      ),
                                    ),
                                    ...maxDates.map((d) {
                                      final inf = ShiftClassifier.classify(p.shifts[d.date]);
                                      final pill = t.pillColors(inf.category);
                                      return Container(
                                        width: 32,
                                        height: 18,
                                        margin: const EdgeInsets.symmetric(horizontal: 1),
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(color: pill.$1, borderRadius: BorderRadius.circular(4)),
                                        child: Text(inf.short, maxLines: 1, style: TextStyle(fontSize: 7.5, fontWeight: FontWeight.w800, color: pill.$2)),
                                      );
                                    }),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _swatch(Color c) => Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: Colors.grey.withValues(alpha: 0.4))),
      );
}


// ============================================================================
// ETKİLEŞİMLİ 2B PİKSEL GEZİNEN KEDİ & KÖPEK (Madde 12)
// ============================================================================
class PixelPetsOverlay extends StatefulWidget {
  const PixelPetsOverlay({super.key});
  @override
  State<PixelPetsOverlay> createState() => _PixelPetsOverlayState();
}

class _PixelPetsOverlayState extends State<PixelPetsOverlay> {
  double _catX = 0.20;
  double _catDir = 1;
  double _catJump = 0;
  String? _catMsg;

  double _dogX = 0.78;
  double _dogDir = -1;
  double _dogJump = 0;
  String? _dogMsg;

  int _frame = 0;
  Timer? _timer;

  static const _catQuotes = ['Miyav! Kolay gelsin! 🐾', 'Pati gücü! ❤️', 'EsEs! ❤️🖤'];
  static const _dogQuotes = ['Hav! İyi nöbetler! 🐾', 'Sadık dostun burada! ❤️', 'EsEs! ❤️🖤'];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 160), (_) {
      if (!mounted) return;
      setState(() {
        _frame++;
        _catX += _catDir * 0.008;
        if (_catX > 0.90) { _catX = 0.90; _catDir = -1; }
        if (_catX < 0.04) { _catX = 0.04; _catDir = 1; }
        _dogX += _dogDir * 0.010;
        if (_dogX > 0.90) { _dogX = 0.90; _dogDir = -1; }
        if (_dogX < 0.04) { _dogX = 0.04; _dogDir = 1; }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tapPet(bool isDog) {
    setState(() {
      if (isDog) {
        _dogJump = 22;
        _dogMsg = _dogQuotes[_frame % _dogQuotes.length];
      } else {
        _catJump = 20;
        _catMsg = _catQuotes[_frame % _catQuotes.length];
      }
    });
    Future.delayed(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      setState(() {
        if (isDog) { _dogJump = 0; } else { _catJump = 0; }
      });
    });
    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() {
        if (isDog) { _dogMsg = null; } else { _catMsg = null; }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 62,
      child: LayoutBuilder(
        builder: (_, c) {
          final w = c.maxWidth.clamp(240.0, 900.0);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: _catX * (w - 48) + 6,
                bottom: _catJump,
                child: GestureDetector(
                  onTap: () => _tapPet(false),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_catMsg != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 2),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(7)),
                          child: Text(_catMsg!, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white)),
                        ),
                      Transform.scale(
                        scaleX: _catDir,
                        child: CustomPaint(size: const Size(38, 26), painter: _PixelPetPainter(isDog: false, step: _frame % 2)),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: _dogX * (w - 48) + 6,
                bottom: _dogJump,
                child: GestureDetector(
                  onTap: () => _tapPet(true),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_dogMsg != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 2),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(7)),
                          child: Text(_dogMsg!, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Colors.white)),
                        ),
                      Transform.scale(
                        scaleX: _dogDir,
                        child: CustomPaint(size: const Size(38, 26), painter: _PixelPetPainter(isDog: true, step: (_frame + 1) % 2)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PixelPetPainter extends CustomPainter {
  final bool isDog;
  final int step;
  const _PixelPetPainter({required this.isDog, required this.step});

  @override
  void paint(Canvas canvas, Size size) {
    final grid = isDog
        ? [
            '........oo..',
            '.......oooo.',
            '.o....oowoo.',
            '..o..ooooob.',
            '..oooooooo..',
            '..oooooooo..',
            '...o....o...',
            step == 0 ? '..o......o..' : '...o....o...',
          ]
        : [
            '.......o..o.',
            '.o....oooooo',
            '..o...owwwwo',
            '..o...oooooo',
            '...oooooooo.',
            '...oooooooo.',
            '....o....o..',
            step == 0 ? '...o......o.' : '....o....o..',
          ];
    final px = size.width / 12.0;
    final body = Paint()..color = isDog ? const Color(0xFFD97706) : const Color(0xFFF59E0B);
    final white = Paint()..color = Colors.white;
    final black = Paint()..color = Colors.black;
    for (int r = 0; r < grid.length; r++) {
      for (int c = 0; c < grid[r].length; c++) {
        final ch = grid[r][c];
        if (ch == '.') continue;
        final p = ch == 'w' ? white : (ch == 'b' ? black : body);
        canvas.drawRect(Rect.fromLTWH(c * px, r * px, px, px), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PixelPetPainter old) => old.step != step || old.isDog != isDog;
}
