# Seyir — Yolculuk Defteri

Seyir; iPhone'da (iOS 17+) çalışan, yolculuklarınızı arka planda konum takibiyle kaydeden, haritada
özetleyen, haftalık/aylık/yıllık istatistikler çıkaran ve uzaktan yapılandırılabilen bir SwiftUI
uygulamasıdır.

> **Not:** Projenin önceki CarPlay entegrasyonu (şablon arayüzü, CarPlay Tarayıcı, `carplay-maps`
> yetkisi ve deneysel `SeyirVideo` hedefi) **tamamen kaldırılmıştır**. Uygulama artık yalnızca bir
> iPhone uygulamasıdır; CarPlay ekranında görünmez ve `com.apple.developer.carplay-*` yetkisi istemez.
> Otomatik başlatma/durdurma, uygulamadaki **otomatik sürüş algılama** ile yapılır (hız ~18 km/sa üstü).
>
> **Derleme durumu:** `Seyir` hedefi 23 Aralık 2026'da CircleCI'daki macOS M4 Pro koşucusunda
> **Xcode 16.4** ile imzasız olarak başarıyla derlendi (`Seyir-unsigned.ipa`). Uygulama fiziksel
> cihazda test edilmedi; App Store'a yüklenmedi. Cihaza kurmak için kendi Apple geliştirici
> hesabınızla imzalamanız gerekir.

---

## 1. Özellikler

- **Otomatik sürüş algılama (varsayılan açık):** Kayıt yokken konum, düşük güçle (`kCLLocationAccuracyHundredMeters`,
  80 m filtre; duraklatma kapalı) izlenir. Hız yaklaşık **18 km/sa** üstüne çıkınca yolculuk
  otomatik başlar ("Otomatik" kaynağı); otomatik başlayan yolculuk **5 dakika hareketsiz** kalınca kendiliğinden
  biter. Ayarlar → **Kayıt** bölümünden kapatılabilir. Konum izni **"Her Zaman"** olmalıdır. Uygulama
  çoklu görevden elle kapatılırsa iOS arka plan konum güncellemelerini durdurur.
- **Manuel kayıt:** "Yolculuğu Başlat" düğmesiyle de başlar; "Yolculuğu Bitir" ile biter. Arka planda
  konum takibi (`UIBackgroundModes: location`), GPS sıçraması filtresi, 5 saniyede bir taslak kaydı
  (`active_trip.json`) ve çökme sonrası kurtarma vardır. 50 m'den kısa veya 8 saniyeden kısa yolculuklar
  kaydedilmez.
- **Enerji ve yolculuk ücreti (elektrikli araç):** Ayarlar → **Enerji & Maliyet** bölümünde tüketim
  (varsayılan **17 kWh/100 km**) ve elektrik birim fiyatı (**₺/kWh**) girilir. Ücret =
  `mesafe (km) × tüketim / 100 × birim fiyat`. Yolculuk ücreti **geçmiş listesinde** her satırda ve
  yolculuk özetinde gösterilir. Birim fiyat 0 iken ücret etiketi gizlenir.
- **Tıklanabilir bildirim:** Yolculuk bitince "Yolculuk tamamlandı" bildirimi gelir; dokununca o
  yolculuğun özeti açılır (`SEYIR_TRIP_FINISHED`, `tripID`).
- **Yolculuk özeti:** Hız renkli rota haritası (MapKit/SwiftUI), başlangıç/bitiş işaretleri,
  rota oynatma, mesafe, süre, ortalama/en yüksek/hareketli ortalama hız, sürüş pürüzsüzlük puanı,
  sert fren ve sert ivmelenme sayısı, hız profili, not, favori, GPX/CSV/JSON dışa aktarma.
- **Ters coğrafi kodlama:** Başlangıç ve bitiş koordinatlarından otomatik başlık: `"Kadıköy → Ataşehir"`.
- **Geçmiş:** Aylara göre gruplanmış liste, arama, favori filtresi, silme.
- **İstatistikler:** Hafta/ay/yıl/tümü dönemleri; mesafe ve haftanın günleri grafikleri, öne çıkanlar
  (en uzun yolculuk, en yoğun gün, tahmini enerji (kWh), tahmini maliyet, sert manevra), haftalık hedef
  ilerlemesi.
- **URL şemaları:** `seyir://start`, `seyir://stop`, `seyir://trip/<uuid>` (bildirim/derin bağlantı için
  altyapıda korunur; Ayarlar'daki Kısayol otomasyonu ekranı kaldırılmıştır).
- **Uzaktan yapılandırma:** HTTPS JSON adresinden duyuru, haftalık hedef, yeni sürüm mesajı ve App Store
  bağlantısı; gömülü yedek JSON ve `UserDefaults` önbelleği.
- **Diğerleri:** 13 örnek yolculuk, ilk açılış onboarding'i, koyu lacivert/nane teması, 1024×1024 özel
  uygulama ikonu, gizlilik manifestosu (`PrivacyInfo.xcprivacy`). **CarPlay desteği yoktur.**

---

## 2. Klasör Yapısı

```
Seyir/
├── .circleci/config.yml        CircleCI bulut derlemesi (ücretsiz macOS M4 Pro; imzasız derleme)
├── Seyir.xcodeproj/            Xcode 16 projesi (objectVersion 77, senkronize klasör)
│   └── xcshareddata/xcschemes/Seyir.xcscheme
├── project.yml                 XcodeGen alternatifi (Xcode 15 ve altı için)
├── Config/
│   └── Info.plist              Konum/bildirim metinleri, arka plan modu, URL şeması, REMOTE_CONFIG_URL
├── RemoteConfig/
│   └── remote-config.example.json   Sunucuya koyabileceğiniz örnek (duyuru + 1.1.0 güncellemesi)
├── Seyir/                      Senkronize kaynak klasörü
│   ├── SeyirApp.swift, AppDelegate.swift, AppModel.swift
│   ├── Models/                 Trip.swift, TripStats.swift
│   ├── Services/               TripRecorder, TripStore, NotificationManager, RemoteConfigService,
│   │                           TripExporter, SampleTrips, AppSettings
│   ├── Views/                  RootView, HomeView, TripListView, TripDetailView, TripMapView,
│   │                           StatsView, SpeedChartView, SettingsView, OnboardingView, SharedViews
│   ├── Theme/Theme.swift, Utilities/Formatters.swift
│   └── Resources/
│       ├── Assets.xcassets     AppIcon, AccentColor, LaunchBackground
│       ├── remote-config.json  Gömülü yedek yapılandırma
│       └── PrivacyInfo.xcprivacy
├── Tools/
│   ├── make_icon.py            Uygulama ikonunu yeniden üretir (Pillow + numpy)
│   └── gen_xcodeproj.py        project.pbxproj + Seyir.xcscheme dosyalarını yeniden üretir
└── .gitignore
```

---

## 3. Derleme ve Çalıştırma

### Bulut derlemesi (Mac gerekmez)
- GitHub deposu: <https://github.com/omrtke95-jpg/seyir> (public).
- `.circleci/config.yml` — CircleCI `macos` executor, `xcode: 16.4.0`, `resource_class: m4pro.medium`
  (ücretsiz planda ayda 30.000 kredi ≈ 150 macOS dakikası).
- `main` dalına push yapıldığında CircleCI otomatik derler:
  ```bash
  xcodebuild -quiet -project Seyir.xcodeproj -scheme Seyir -configuration Release \
    -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build/DerivedData \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
  ```
  Ardından `Payload/Seyir.app` → `dist/Seyir-unsigned.ipa` olarak paketlenir.
- Build çıktısı: CircleCI → `cloud-build` işi → **Artifacts → ipa → Seyir-unsigned.ipa**.
- Lokal indirme (CircleCI'dan): artifact URL'si veya CircleCI arayüzünden indirilir.
- **Not:** `Seyir-unsigned.ipa` Apple imzası taşımaz; iPhone'a kurulamaz. Yalnızca derleme doğrulamasıdır.

### Mac ile / cihaza kurulum
1. `open Seyir.xcodeproj` → **Seyir** şeması → iPhone hedefi.
2. **Signing & Capabilities → Team** olarak Apple ID'nizi seçin; gerekirse `com.omer.seyir` yerine kendi
   benzersiz bundle ID'nizi kullanın. Projede özel yetki (entitlement) dosyası yoktur.
3. **⌘R** ile cihaza kurun. Ücretsiz kişisel ekip 7 günlük imza verir; uzun süreli kullanım için ücretli
   Apple Developer Program gerekir.
4. İlk açılışta **Konum izni**: önce "Kullanırken", ardından **"Her Zaman"** seçilmelidir. Arka plan
   kaydı için Ayarlar → Gizlilik → Konum Hizmetleri → Seyir → **Her Zaman** açık olmalıdır.
5. Xcode 15 ve altı için `brew install xcodegen && xcodegen generate` (`project.yml` dosyasından üretir).

### Komut satırı (Mac)
```bash
xcodebuild -project Seyir.xcodeproj -scheme Seyir \
  -destination 'generic/platform=iOS' -configuration Release \
  -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO build
```

---

## 4. Enerji ve Yolculuk Ücreti

Ayarlar → **Enerji & Maliyet** bölümünde:

- **Tüketim (kWh / 100 km):** Varsayılan **17**; aracınızın ortalama tüketimine göre değiştirilebilir.
- **Birim fiyat (₺ / kWh):** Elektrik birim fiyatı; ondalık ayırıcı olarak virgül veya nokta kullanılabilir.

Hesaplama: `enerji (kWh) = mesafe (km) × tüketim / 100`, `ücret = enerji × birim fiyat`.

- **Geçmiş listesi:** Birim fiyat girildiğinde her yolculuk satırının sağında yeşil ücret etiketi görünür.
- **Yolculuk özeti:** "Tahmini Ücret" kutusu tutarı ve kWh değerini gösterir.
- **İstatistikler:** Seçili dönem için "Tahmini enerji" (kWh) ve birim fiyat girildiyse "Tahmini maliyet"
  satırı gösterilir.

Tutarlar bilgilendirme amaçlı tahminlerdir; gerçek tüketim hava, hız, klima ve sürüşe göre değişir.

---

## 5. Uzaktan Yapılandırma

Uygulama açılışta ve ön plana dönünce (son denemeden 10 dakika geçtiyse), ayrıca **Ayarlar → Şimdi
Güncelle** ile bir JSON adresinden yapılandırmayı çeker.

**Adres önceliği:** Ayarlar'da girilen adres → `Config/Info.plist` içindeki `REMOTE_CONFIG_URL` → boşsa
gömülü `Seyir/Resources/remote-config.json`. Başarılı her çekim `UserDefaults`'a önbelleğe alınır.

### Şema

| Alan | Tip | Açıklama |
|---|---|---|
| `configVersion` | Int | Yapılandırma sürümü |
| `latestVersion` | String? | En son uygulama sürümü. Kurulu sürümden yüksekse ana ekranda güncelleme kartı çıkar |
| `minSupportedVersion` | String? | Zorunlu alt sürüm; çözümlenir (`isUpdateRequired`), zorunlu güncelleme ekranı yoktur |
| `updateMessage` | String? | Güncelleme kartındaki açıklama |
| `appStoreURL` | String? | Güncelleme kartındaki "App Store'da Aç" bağlantısı |
| `announcement` | String? | Duyuru metni; ana ekranda kart olarak görünür |
| `announcementID` | String? | Duyuru kimliği; kullanıcı "Kapat" dediğinde aynı kimlik tekrar gösterilmez |
| `weeklyGoalKm` | Double? | Haftalık hedef (km); pozitif değilse yok sayılır |

Eski sürümlerdeki `browserEnabled`, `carPlayRecordingEnabled` ve `browserQuickLinks` alanları artık
kullanılmaz; JSON'da bulunsalar bile yok sayılır. Örnek dosya:
[`RemoteConfig/remote-config.example.json`](RemoteConfig/remote-config.example.json)
(`latestVersion: "1.1.0"` → güncelleme kartını tetikler, `announcementID: "ornek-duyuru-2"` → duyuruyu
gösterir; `appStoreURL` içindeki `id0000000000` yer tutucudur).

> Uzaktan yapılandırma yalnızca duyuru, hedef ve sürüm bilgisini günceller. **Uygulama ikilisi** App
> Store / TestFlight üzerinden güncellenir; uygulama kendini kuramaz.

---

## 6. Veriler, Gizlilik ve Test

- **Depolama:** Yolculuklar `Application Support/Seyir/trips.json`, devam eden kayıt taslağı
  `Application Support/Seyir/active_trip.json`; ayarlar ve yapılandırma önbelleği `UserDefaults`.
  Konum verisi hiçbir sunucuya gönderilmez; yalnızca yapılandırma JSON'u indirilir.
- **Ters coğrafi kodlama:** Başlangıç/bitiş koordinatları Apple `CLGeocoder` ile yer adına çevrilir.
- **Bildirimler:** `UNUserNotificationCenter`; izin verilmezse kayıt çalışmaya devam eder, bildirim
  gönderilmez. Ön plandayken de banner görünür (`AppDelegate`).
- **Örnek veriler:** Ayarlar → Veriler veya onboarding'deki "Örnek verilerle keşfet" ile yüklenir
  (`isSample` işaretli, silinebilir). Örnek yolculuklar son ~30 günü kapsar.
- **Dışa aktarma:** GPX (iz), yolculuk CSV (nokta nokta), tüm yolculuklar CSV (özet; `;` ayraç, Türkçe
  Excel uyumlu) ve JSON yedek, sistem paylaşım sayfasıyla paylaşılır.
- **Simülatörde test:** Harita uygulamasında rota başlatın veya Simulator → Features → Location →
  Custom Location / Freeway Drive; Seyir'de **Yolculuğu Başlat** → biraz hareket → **Yolculuğu Bitir**.
  En az ~50 m ve 8 saniye gerekir.

---

## 7. Bilinen Sınırlamalar

- Kod Windows'ta yazıldı; derleme CircleCI'da Xcode 16.4 ile doğrulandı (23 Aralık 2026). **Fiziksel
  cihazda/araçta test edilmedi**, App Store'da yayınlanmadı. Cihaza kurulum için Apple imzası gerekir.
- **CarPlay desteği yoktur:** CarPlay sahnesi, şablon arayüzü, tarayıcı, ilgili yetki ve deneysel
  `SeyirVideo` hedefi kaldırıldı. Uygulama CarPlay ekranında görünmez.
- **Otomatik sürüş algılama sezgiseldir:** Araç hareketi hız eşiğiyle (~18 km/sa) algılanır; CarPlay veya
  Bluetooth bağlantısına özel değildir. Otobüs, taksi veya yolcu olarak gidilen araçlarda da başlayabilir;
  uzun trafik molaları (>5 dk) yolculuğu bitirip hareket edince yenisini başlatabilir. Arka plan konum
  takibi pili etkileyebilir. Uygulama çoklu görevden kapatılırsa otomatik algılama durur. Konum izni
  **"Her Zaman"** değilse (yalnızca "Kullanırken") kayıt arka planda başlamaz; uygulamayı açtığınızda
  başlar. Güncelleme/kurulum sonrası uygulamayı bir kez açmak gerekir.
- Kısayol otomasyonu ekranı Ayarlar'dan kaldırılmıştır; otomatik başlatma uygulama içi sürüş algılamayla
  yapılır. (`seyir://` URL işleyicileri altyapıda durur.)
- Uygulama arka planda konum kullanırken pil tüketimi artabilir; düşük güç modu ve arka plan yenileme
  kapalıysa kayıt kesintileri yaşanabilir.
- `minSupportedVersion` çözümlenir ancak zorunlu güncelleme ekranı yoktur.
- Sürüş puanı ve enerji/maliyet tahmini bilgilendirme amaçlıdır; güvenlik veya tüketim ölçümü değildir.
- Yalnızca iPhone hedeflenir (`TARGETED_DEVICE_FAMILY = 1`), iOS 17.0+.

---

## 8. Geliştirici Notları

- **Xcode projesini yeniden üretme:** `python Tools/gen_xcodeproj.py` (`project.pbxproj` ve
  `Seyir.xcscheme` dosyalarını yeniden yazar).
- **İkonu yeniden üretme:** `python Tools/make_icon.py` (Pillow + numpy gerekir; çıktı
  `Seyir/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`).
- **Yeni Swift dosyası:** `Seyir/` altındaki uygun klasöre koymanız yeterlidir (Xcode 16 senkronize
  klasör). Xcode 15 + XcodeGen kullanıyorsanız `xcodegen generate` komutunu yeniden çalıştırın.
- **URL yönlendirmeleri:** `AppModel.handle(url:)` — `start`, `stop`, `trip/<uuid>`.
- **Güvenlik:** Sürüş sırasında telefonla etkileşime girmeyin; yolculuk kaydını park hâlindeyken
  başlatıp durdurun veya yolcu kullanın.
