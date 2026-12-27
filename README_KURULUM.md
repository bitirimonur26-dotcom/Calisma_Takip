# BakımEvi-Vardiya v2.4 — iOS, Android & Web Kurulum Rehberi

Bu paket, **BakımEvi-Vardiya v2.4** uygulamasının **gerçek yerel iOS (SwiftUI `.ipa`)**, **Android (Flutter `.apk`)** ve **Standalone Web/PWA (`index.html`)** sürümlerini tek depoda sunar. Mac bilgisayarınız olmadan GitHub Actions üzerinden 3 platform çıktısını tek seferde otomatik üretebilirsiniz.

## Paket İçeriği
- `1_iOS_SwiftUI/`: iPhone (iOS 16+) Native SwiftUI uygulaması — 7 Tema × 2 Mod (EsEs Fanatik 🔴⚫ dahil 14 görünüm), 12 Geleneksel Ay Rengi, personel renk kodları, kompakt Excel araç çubuğu + filtrelenmiş Excel PNG paylaşımı, Geniş Takvim PNG paylaşımı, üst sağ canlı senkronizasyon sayacı, `UNUserNotificationCenter` + sistem takvim alarmları, Aktif Hafta kedi/köpek/pati simgeleri ve etkileşimli 2B piksel kedi & köpek.
- `2_Android_Flutter/`: Android 8.0+ (`minSdk 26`) Flutter uygulaması — iOS ve HTML ile birebir aynı 14 tema, 12 ay rengi, personel renkleri, kompakt Excel + PNG dışa aktarma, sistem bildirim alarmları ve etkileşimli 2B piksel dostlar.
- `index.html`: Tek dosya Standalone HTML/PWA (iOS 12–18+, Android ve masaüstü tarayıcı uyumlu, üst sabit cam menü çubuğu ve mobil ekranlara tam uyumlu tasarım).
- `SharedLibrary/`: Ortak tema belirteçleri (`design_tokens.json`), 11 aylık gömülü tablo verisi (`bakimevi_seed.json`) ve `GoogleAppsScript_Code.gs`.
- `.github/workflows/build_ios_android.yml`: Tek `git push` ile **3 çıktı** (`BakimeviVardiya-iOS.ipa`, `app-release.apk` [Google Maven Mirror + 3x yeniden deneme ile HTTP 429 korumalı], `BakimeviVardiya-iOS.html`) üreten otomatik derleme hattı.

## Sabitlenmiş Canlı Bağlantılar
- **GitHub Deposu:** `https://github.com/bitirimonur26-dotcom/bakimevi_vardiya.git`
- **Canlı Web / PWA (GitHub Pages):** `https://bitirimonur26-dotcom.github.io/bakimevi_vardiya/`
- **Sabit Apps Script Web App URL (Varsayılan Yüklü):** `https://script.google.com/macros/s/AKfycbwFAf5i_xvyhIdxK1ogZYdJVkKBYqHC2aUpyo4Djohiwk0znmH4Jh1ZU3TUq0pCwF8/exec`
- **Google E-Tablo:** `https://docs.google.com/spreadsheets/d/1qJoUQurM7AY_d777f3SRsMQMf0TaOsnSHXmLMB9Ry2o/edit?gid=1531792429#gid=1531792429`

> **Not:** Sabit Apps Script URL'si iOS, Android ve HTML sürümlerinin tamamında varsayılan olarak kayıtlıdır. Siz **Profil / Ayarlar → Apps Script URL** alanından değiştirmediğiniz sürece ek kurulum yapmadan doğrudan canlı senkronizasyon çalışır.

## Adım 1 — Windows VS Code PowerShell ile GitHub'a Gönderme (Tek Satır)
ZIP içeriğini çalışma klasörünüze (ör. `BakimeviVardiya_iOS_Android-V4`) çıkarıp mevcut dosyaların üzerine yazın.

**Mevcut Git klasörünü güncellemek için (tek satır):**
```powershell
git add -A; git commit -m "BakimEvi-Vardiya v2.4: EsEs tema, 12 ay rengi, Excel PNG, piksel dostlar ve mobil uyum"; git push origin main
```

**Sıfır klasörden ilk kez göndermek için (tek satır):**
```powershell
git init; git add -A; git commit -m "BakimEvi-Vardiya v2.4"; git branch -M main; git remote add origin https://github.com/bitirimonur26-dotcom/bakimevi_vardiya.git; git push -u origin main --force
```

## Adım 2 — GitHub Actions Çıktılarını İndirme (~5 Dakika)
`https://github.com/bitirimonur26-dotcom/bakimevi_vardiya/actions` sayfasında son çalışan derlemeye girip **Artifacts** bölümünden 3 dosyayı indirin:
- **BakimeviVardiya-Android-APK** (`app-release.apk`) → Doğrudan Android telefonunuza aktarıp kurun.
- **BakimeviVardiya-iOS-IPA** (`BakimeviVardiya-iOS.ipa`) → Windows'tan **Sideloadly** veya **AltStore** ile iPhone'unuza yükleyin.
- **BakimeviVardiya-iOS-HTML** (`BakimeviVardiya-iOS.html`) → Safari/Chrome ile doğrudan açın veya Ana Ekrana Ekle ile uygulama gibi kullanın.

## Adım 3 — Canlı Güncelleme & Uyarı Sistemi
- Sağ üstteki yenileme düğmesinin yanındaki durum göstergesi son güncelleme tarihini gösterir:
  - **Yeşil (`✓`):** Son 24 saat içinde güncel.
  - **Sarı (`⚠️`):** 1 günü geçtiğinde canlı gün/saat sayacı başlar.
  - **Kırmızı (`❗`):** 4 günü geçtiğinde veya bağlantı hatasında **Güncelleme Vakti!** uyarısı verir.
- Otomatik güncelleme aralığını (`30 dk` / `1 saat` / `Her gün 18:00`) ve piksel kedi/köpek dostları **Profil / Ayarlar** sekmesinden dilediğiniz zaman açıp kapatabilirsiniz.
