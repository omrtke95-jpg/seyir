# Seyir — CarPlay Yolculuk Defteri

Seyir; iPhone'unuz CarPlay'e bağlandığında yolculuğu arka planda otomatik kaydeden, ayrıldığında bitirip
haritalı özet ve tıklanabilir bildirim gönderen; haftalık/aylık/yıllık istatistikler çıkaran ve CarPlay
ekranında şablon tabanlı bir **Tarayıcı** sunan SwiftUI uygulamasıdır (iOS 17+).

> **Önemli not:** Proje Windows üzerinde hazırlandı. `Seyir` ve `SeyirVideo` hedefleri **CircleCI'daki
> macOS M4 Pro koşucusunda Xcode 16.4 ile imzasız olarak derlendi** (23 Aralık 2026). Güncel sürüm
> **SeyirVideo 1.1.0**: `dist/SeyirVideo.ipa` ya da GitHub Releases
> [`video-v1.1.0`](https://github.com/omrtke95-jpg/seyir/releases/tag/video-v1.1.0); içinde GitHub Releases
> üzerinden uzaktan güncelleme denetleyicisi vardır (bölüm 10). GitHub Actions'ın macOS koşucuları o gün
> kapasite nedeniyle kuyrukta kalınca alternatif CI yapılandırmaları eklendi. **Fiziksel cihaz/araç testi
> yapılmadı**; App Store'a yükleme için Apple geliştirici hesabınızla Xcode'da imzalamanız gerekir,
> `SeyirVideo` ise App Store dışı, TrollStore'a yönelik deneysel bir hedeftir.

---

## 1. Özellikler

- **Otomatik kayıt:** CarPlay sahnesi bağlanınca (`CarPlaySceneDelegate`) konum takibi başlar, ayrılınca
  durur; 50 m / 8 sn üzerindeki yolculuklar kaydedilir.
- **Güçlü arka plan kaydı:** `CLLocationManager` + `UIBackgroundModes: location`, GPS sıçraması filtresi,
  düşük doğruluklu nokta eleme, 5 saniyede bir taslak (`active_trip.json`) yazma ve çökme sonrası kurtarma.
- **Tıklanabilir bildirim:** Yolculuk bitince "Yolculuk tamamlandı" bildirimi gelir; dokununca o
  yolculuğun özeti açılır (`SEYIR_TRIP_FINISHED`, `tripID`).
- **Yolculuk özeti:** Hız renkli rota (`MapKit` SwiftUI `Map`), başlangıç/bitiş işaretleri, araç konumuyla
  **rota oynatma (replay)**, mesafe, süre, ortalama / maksimum / hareketli ortalama hız, sürüş pürüzsüzlük
  puanı, sert fren ve sert ivmelenme sayısı, hız profili (`Swift Charts`), not, favori, GPX / CSV / JSON
  dışa aktarma ve paylaşma.
- **Ters coğrafi kodlama:** Başlangıç/bitiş yer adlarından otomatik başlık: `"Kadıköy → Ataşehir"`.
- **Geçmiş:** Aya göre gruplanmış liste, arama, favori filtresi, silme, kaydırarak menü.
- **İstatistikler:** Hafta / ay / yıl / tümü dönemleri; mesafe çubuk grafiği, haftanın günleri grafiği,
  öne çıkanlar (en uzun yolculuk, en yoğun gün, tahmini yakıt, sert manevra), haftalık hedef ilerlemesi.
- **CarPlay arayüzü:** `CPTabBarTemplate` ile 3 sekme: **Seyir** (canlı kayıt + son yolculuklar + özet),
  **Tarayıcı** (DuckDuckGo HTML arama + sadeleştirilmiş sayfa okuma + bağlantı listesi), **İstatistik**.
- **Uzaktan yapılandırma:** HTTPS JSON adresinden duyuru, hızlı bağlantılar, özellik anahtarları, yeni
  sürüm bilgisi; gömülü yedek JSON ve `UserDefaults` önbelleği.
- **Kısayollar köprüsü:** `seyir://carplay/connected`, `seyir://carplay/disconnected`, `seyir://start`,
  `seyir://stop`, `seyir://trip/<uuid>` URL şemaları; Kısayollar otomasyonuyla tam otomatik başlatma.
- **Ekstralar:** Örnek veri üreteci (13 yolculuk), ilk açılış onboarding'i, koyu lacivert/nane teması,
  özel uygulama ikonu (1024×1024), gizlilik manifestosu.

---

## 2. Klasör Yapısı

```
Seyir/
├── .github/workflows/ios-build.yml   GitHub Actions bulut derlemesi (macOS runner → imzasız derleme + IPA)
├── .github/workflows/auto-build.yml  macOS koşucu alınamazsa derlemeyi otomatik yeniden dener
├── .circleci/config.yml        CircleCI alternatifi (ücretsiz macOS M4 Pro planı, imzasız IPA)
├── codemagic.yaml              Codemagic alternatifi (ücretsiz Mac mini M2 dakikaları, imzasız IPA)
├── Seyir.xcodeproj/            Xcode 16 projesi (objectVersion 77, senkronize klasörler)
│   └── xcshareddata/xcschemes/  Seyir.xcscheme, SeyirVideo.xcscheme
├── project.yml                 XcodeGen alternatifi (Xcode 15 ve altı için; iki hedef)
├── Config/
│   ├── Info.plist              (Seyir) Konum/bildirim metinleri, CarPlay sahnesi, URL şeması, REMOTE_CONFIG_URL
│   ├── Seyir.entitlements      (Seyir) com.apple.developer.carplay-maps
│   ├── SeyirVideo-Info.plist   (SeyirVideo) Stark CarPlay sahnesi, ses arka plan modu, seyirvideo:// URL şeması
│   └── SeyirVideo.entitlements (SeyirVideo) SBStarkCapable + özel yetkiler; yalnızca ldid/TrollStore imzasıyla
├── RemoteConfig/
│   └── remote-config.example.json   Sunucuya koyabileceğiniz örnek (duyuru + 1.1.0 güncellemesi)
├── Seyir/                      (Seyir hedefi) Senkronize kaynak klasörü
│   ├── SeyirApp.swift, AppDelegate.swift, AppModel.swift
│   ├── Models/                 Trip.swift, TripStats.swift
│   ├── Services/               TripRecorder, TripStore, CarPlaySession, NotificationManager,
│   │                           RemoteConfigService, TripExporter, SampleTrips, AppSettings
│   ├── CarPlay/                CarPlaySceneDelegate, CarPlayCoordinator, CarPlayBrowser
│   ├── Views/                  RootView, HomeView, TripListView, TripDetailView, TripMapView,
│   │                           StatsView, SpeedChartView, SettingsView, ShortcutsSetupView,
│   │                           OnboardingView, SharedViews
│   ├── Theme/Theme.swift, Utilities/Formatters.swift
│   └── Resources/
│       ├── Assets.xcassets     AppIcon, AccentColor, LaunchBackground
│       ├── remote-config.json  Gömülü yedek yapılandırma
│       └── PrivacyInfo.xcprivacy
├── SeyirVideo/                 (SeyirVideo hedefi — App Store dışı, deneysel TrollStore uygulaması)
│   ├── SeyirVideoApp.swift, VideoCarPlaySceneDelegate.swift
│   ├── VideoCarPlayController.swift   CarPlay penceresinde tam ekran WKWebView + araç çubuğu + hata ekranı
│   ├── CarKeyboardView.swift          CarPlay ekran klavyesi (Türkçe Q + semboller)
│   ├── CarVideoSession.swift          Telefon ↔ CarPlay köprüsü, adres/arama çözümleme
│   ├── VideoRuntime.swift             Ses oturumu (.playback / .moviePlayback) + ekran uyanıklığı
│   ├── VideoUpdateService.swift       Uzaktan güncelleme: GitHub Releases denetimi + TrollStore kurulumu
│   └── VideoHomeView.swift            Telefon kontrol ekranı (durum, güncelleme, adres gönderme, hızlı bağlantılar)
│   ├── Assets.xcassets         AppIcon, AccentColor, LaunchBackground
│   └── Resources/              start.html (başlangıç sayfası), CarPlayIcon120x120.png, CarPlayIcon180x180.png
├── Tools/
│   ├── make_icon.py            Uygulama ikonunu yeniden üretir (Pillow + numpy)
│   └── gen_xcodeproj.py        project.pbxproj + iki paylaşılan şemayı yeniden üretir
└── .gitignore
```

---

## 3. Mac'te Derleme ve Çalıştırma

### Gereksinimler
- macOS + **Xcode 16 veya üzeri** (proje `objectVersion = 77` ve `PBXFileSystemSynchronizedRootGroup`
  kullanır; Xcode 16'da klasöre eklenen yeni dosyalar kendiliğinden hedefe dahil olur).
- Xcode 15 veya altı kullanıyorsanız `project.yml` ile üretin:
  ```bash
  brew install xcodegen
  cd Seyir
  xcodegen generate        # Seyir.xcodeproj'u project.yml'den üretir
  open Seyir.xcodeproj
  ```

### Simülatör
1. `open Seyir.xcodeproj`
2. Şemayı **Seyir** seçin, hedef olarak bir iPhone simülatörü (ör. iPhone 16 / iOS 18) seçin.
3. **⌘R** ile çalıştırın. İlk açılışta onboarding gelir; "Örnek verilerle keşfet" ile tüm ekranları
   veri olmadan deneyebilirsiniz.
4. Komut satırı:
   ```bash
   xcodebuild -project Seyir.xcodeproj -scheme Seyir \
     -destination 'platform=iOS Simulator,name=iPhone 16' build
   ```

### Gerçek iPhone
1. **Signing & Capabilities → Team** olarak Apple ID'nizi seçin. Gerekirse `PRODUCT_BUNDLE_IDENTIFIER` ve
   `project.yml` içindeki `com.omer.seyir` değerini kendi benzersiz kimliğinizle değiştirin.
2. **CarPlay yetkisi uyarısı:** `Config/Seyir.entitlements` içinde `com.apple.developer.carplay-maps = true`
   vardır. Bu yetki Apple'dan onaylı bir **CarPlay Entitlement** ve buna uygun provisioning profile
   gerektirir. Ücretsiz kişisel takımla veya onaysız bir profille cihaza imzalarken Xcode şu hatayı verir:
   *"Provisioning profile doesn't include the com.apple.developer.carplay-maps entitlement"*.
   - **Onayınız yoksa cihazda denemek için:** `Config/Seyir.entitlements` içindeki anahtarı geçici olarak
     kaldırın (dosyayı boş `<dict/>` yapın) veya Xcode'da Signing & Capabilities'ten yetkiyi silin.
     Uygulama telefondaki tüm özellikleriyle (manuel kayıt, harita, istatistik, bildirim, Kısayol URL
     akışı) çalışır; ancak CarPlay ekranında görünmez.
   - **Simülatörde** CarPlay ekranını açmak için `carplay-maps` anahtarı dosyada kalmalıdır; Simulator
     imza doğrulaması yapmadığından onay gerekmez.
3. Cihazda arka plan kaydı için: **Her Zaman** konum izni + bildirim izni verin. (Ayarlar → Gizlilik →
   Konum Hizmetleri → Seyir → **Her Zaman**.)

---

## 4. CarPlay: Test, Entitlement ve Sınırlar

### Simülatörde CarPlay
1. Uygulamayı simülatörde bir kez çalıştırın (≥ iOS 17 simülatörü).
2. Simulator menüsü: **I/O → External Displays → CarPlay**.
3. Açılan CarPlay ekranında **Seyir** ikonuna dokunun. Sekmeler: **Seyir**, **Tarayıcı**, **İstatistik**.
4. Simulator → **Features → Location → Custom Location…** ile sürüş rotası taklit ederek kayıt akışını
   test edebilirsiniz.

### CarPlay Entitlement (gerçek cihaz / App Store)
- Apple, CarPlay uygulamalarını kategori bazlı yetkilendirir (ses `carplay-audio`, iletişim
  `carplay-communication`, navigasyon `carplay-maps`, şarj, park, yemek siparişi vb.) ve her yetki için
  başvuruda bulunulmasını ister: <https://developer.apple.com/carplay/>.
- **Seyir'in Tarayıcı sekmesi standart CarPlay kategorilerinden birine tam oturmaz.** Bu nedenle Apple
  incelemesinde tarayıcı özelliği reddedilebilir; navigasyon (`carplay-maps`) yetkisi genellikle adım adım
  yol tarifi veren navigasyon uygulamalarına verilir.
- Simülatörde CarPlay ekranını açmak için projede `carplay-maps` anahtarı bırakılmıştır. Başvurunuz
  onaylanırsa bunu Apple'dan gelen profille değiştirin; yalnızca kendi cihazınızda test edecekseniz
  yukarıdaki gibi anahtarı kaldırıp Kısayollar köprüsüyle (aşağıya bakın) cihazda test edebilirsiniz.

### CarPlay'de Tarayıcı sınırlamaları
- CarPlay'de `WKWebView` çalıştırılamaz; bu yüzden Tarayıcı **gerçek bir web tarayıcısı değildir**.
- Akış: adres/arama girişi (`CPSearchTemplate`) → DuckDuckGo HTML sonuçları (`CPListTemplate`) → sayfa
  getirilir, HTML etiketleri temizlenir, okunabilir paragraflar ve bağlantılar `CPInformationTemplate` /
  `CPListTemplate` ile gösterilir. JavaScript, form gönderimi, video ve oturum çerezli sayfalar çalışmaz;
  bazı siteler bot korumasıyla HTML yanıtını engelleyebilir. Hata durumunda "Tekrar Dene" ekranı çıkar.
- Arama, DuckDuckGo'nun herkese açık HTML (`html.duckduckgo.com`) ve yedek `lite.duckduckgo.com`
  uçlarını kullanır; bu uçların kullanılabilirliği DuckDuckGo'ya bağlıdır.
- Cihazda CarPlay'de uygulamanın görünmesi için CarPlay yetkisi şarttır; `seyir://` URL şemaları ve
  Kısayollar otomasyonu yetkiden bağımsız çalışır.

---

## 5. Otomatik Kayıt ve Kısayollar

### CarPlay sahnesiyle (uygulama içi)
- Araç ekranında **Seyir** açıldığında CarPlay sahnesi bağlanır → `CarPlaySession.sceneDidConnect()` →
  `TripRecorder.carPlayDidConnect()`. Kayıt anında başlar.
- CarPlay bağlantısı kesildiğinde sahne kapanır → kayıt biter, yolculuk kaydedilir ve bildirim gönderilir.
- CarPlay sahnesi yalnızca uygulama araç ekranında başlatıldığında (veya sistem uygun gördüğünde) oluşur;
  iOS, CarPlay bağlantısını arka planda üçüncü taraf uygulamalara ayrıca bildirmez. Bu nedenle gerçek
  "hiç dokunmadan başlatma" için aşağıdaki Kısayol otomasyonlarını kurun.

### Kısayollar otomasyonuyla (tam otomatik)
1. **Kısayollar → Otomasyon → + → CarPlay → Bağlandığında (Connected)** seçin, **Hemen Çalıştır**
   (Çalıştırmadan Önce Sor kapalı) ve **Yeni Boş Otomasyon**.
2. Eylem ekle → **URL'yi Aç** → `seyir://carplay/connected`
3. Aynı adımlarla ikinci otomasyon: CarPlay → **Ayrıldığında (Disconnected)** → **URL'yi Aç** →
   `seyir://carplay/disconnected`
4. Uygulama içinde **Ayarlar → CarPlay & Kayıt → Tam otomatik başlatma** ekranında adresleri kopyalayabilir,
   `seyir://carplay/connected` / `disconnected` ile akışı **simüle edebilirsiniz** (kayıt başlar/biter,
   bildirim gelir).

URL şemaları:

| URL | Etki |
|---|---|
| `seyir://carplay/connected` | CarPlay bağlanmış gibi davranır, kaydı başlatır |
| `seyir://carplay/disconnected` | CarPlay kaynaklı kaydı bitirir, kaydeder, bildirim gönderir |
| `seyir://start` | Manuel kaydı başlatır |
| `seyir://stop` | Manuel kaydı bitirir |
| `seyir://trip/<uuid>` | İlgili yolculuğun özetini açar |

Not: Ayar "Otomatik kaydet" kapalıysa veya uzaktan yapılandırmada `carPlayRecordingEnabled` `false` ise
`seyir://carplay/connected` kayıt başlatmaz. Kayıt için konum izni ve konum servisleri açık olmalıdır;
50 m'den kısa veya 8 saniyeden kısa yolculuklar kaydedilmez. Pil tasarrufu/Arka Plan Yenileme kapalıysa
arka plan konum güncellemeleri etkilenebilir.

---

## 6. Uzaktan Yapılandırma

Uygulama açılışta ve ön plana dönünce (son denemeden 10 dakika geçtiyse), ayrıca **Ayarlar → Şimdi
Güncelle** ile bir JSON adresinden yapılandırmayı çeker.

**Adres kaynağı (öncelik sırası):** Ayarlar ekranında girilen adres → `Config/Info.plist` içindeki
`REMOTE_CONFIG_URL` → boşsa `Seyir/Resources/remote-config.json` (gömülü). Başarılı her çekim
`UserDefaults`'a önbelleklenir; ağ hatasında son önbellek/gömülü yapılandırma kullanılmaya devam eder.
Şema bilinmeyen alanlarda yeni alanlar eklendiğinde eski sürümler bozulmaz; tüm alanlar isteğe bağlıdır ve
güvenli varsayılanlarla tamamlanır.

### Şema

| Alan | Tip | Açıklama |
|---|---|---|
| `configVersion` | Int | Yapılandırma sürümü (gösterim amaçlı) |
| `latestVersion` | String? | En son uygulama sürümü. Uygulama sürümünden yüksekse ana ekranda güncelleme kartı çıkar (ör. `"1.1.0"`) |
| `minSupportedVersion` | String? | Zorunlu alt sürüm; şu an yalnızca çözümlenir (`isUpdateRequired`), zorunlu güncelleme ekranı bağlı değildir |
| `updateMessage` | String? | Güncelleme kartındaki açıklama |
| `appStoreURL` | String? | Güncelleme kartındaki "App Store'da Aç" bağlantısı |
| `announcement` | String? | Duyuru metni; ana ekranda kart olarak görünür |
| `announcementID` | String? | Duyuru kimliği; kullanıcı "Kapat" dediğinde aynı kimlik tekrar gösterilmez. Yeni duyuru için değeri değiştirin |
| `browserEnabled` | Bool | `false` ise CarPlay Tarayıcı sekmesi "geçici olarak kapalı" gösterir |
| `carPlayRecordingEnabled` | Bool | `false` ise CarPlay kaynaklı otomatik kayıt başlamaz |
| `browserQuickLinks` | `[{title,url}]` | Tarayıcı ana sayfasındaki hızlı bağlantılar (en fazla 8, yalnızca http/https) |
| `weeklyGoalKm` | Double? | Haftalık hedef (km); pozitif değilse yok sayılır |

Örnek dosya: [`RemoteConfig/remote-config.example.json`](RemoteConfig/remote-config.example.json)
(`latestVersion: "1.1.0"` → güncelleme kartını tetikler, `announcementID: "ornek-duyuru-2"` → duyuruyu
gösterir; `appStoreURL` alanındaki `id0000000000` yer tutucudur, kendi App Store bağlantınızla değiştirin).
JSON'u herhangi bir statik HTTPS adresine koyun (GitHub raw, GitHub Pages, Cloudflare R2, kendi sunucunuz…):

```
https://raw.githubusercontent.com/<kullanici>/<repo>/main/remote-config.json
```

Test için yerel ağdan da servis edebilirsiniz (simülatör): `python -m http.server 8000` →
`http://localhost:8000/remote-config.json`. Çağrılar `Cache-Control: no-cache` ile yapılır.

> **Önemli:** Uzaktan güncelleme yalnızca yapılandırmayı, duyuruları, bağlantıları ve özellik bayraklarını
> günceller. **Uygulama ikilisini (binary) uzaktan güncellemek App Store kuralları gereği mümkün değildir**;
> yeni sürümler App Store / TestFlight üzerinden dağıtılır. `latestVersion` alanı yalnızca kullanıcıya
> bildirim ve App Store bağlantısı sunar.

---

## 7. Veriler, Gizlilik ve Test

- **Depolama:** Yolculuklar `Application Support/Seyir/trips.json`, devam eden kayıt taslağı
  `Application Support/Seyir/active_trip.json`; ayarlar ve yapılandırma önbelleği `UserDefaults`.
  Konum verisi işlenmek üzere hiçbir sunucuya gönderilmez; yalnızca yapılandırma JSON'u indirilir.
- **Ters coğrafi kodlama:** Yalnızca başlangıç/bitiş koordinatları Apple `CLGeocoder` ile yer adına
  çevrilir (Apple'a koordinat gönderilir). Bu, Apple'ın konum servisleri kapsamındadır.
- **Bildirimler:** `UNUserNotificationCenter`; izin verilmezse kayıt çalışmaya devam eder, bildirim
  gönderilmez. Ön plandayken de banner görünür (`AppDelegate`).
- **Örnek veriler:** Ayarlar → Veriler veya boş ekranlardan yüklenir (`isSample` işaretli, silinebilir).
  `. Örnek yolculuklar son ~30 günü kapsar; bu yüzden "Yıl" ve "Tümü" grafiklerinde yalnızca son ay
  dolu, önceki aylar sıfır görünür.
- **Dışa aktarma:** GPX (iz), yolculuk CSV (nokta nokta), tüm yolculuklar CSV (özet; `;` ayraç, Türkçe
  Excel uyumlu) ve JSON yedek, sistem paylaşım sayfasıyla paylaşılır.
- **Simülatörde kayıt testi:** Harita uygulamasında rota başlatın veya Simulator → Features → Location →
  Custom Location / Freeway Drive; ardından Ayarlar → "Tam otomatik başlatma" → "Bağlanmayı Simüle Et".
  Yolculuğu bitirmek için "Ayrılmayı Simüle Et". En az ~50 m hareket ve 8 saniye gerekir.
- **Seyir açılmadan gelen bildirim:** Bildirim izni ilk kez onboarding'deki "Bildirimleri Aç" ile istenir;
  simülatörde bildirimlerin görünmesi için izin verdiğinizden emin olun.

---

## 8. Bilinen Sınırlamalar

- Kod Windows'ta yazıldı; iki hedef de 23 Aralık 2026'da CircleCI macOS M4 Pro koşucusunda Xcode 16.4 ile
  imzasız derlendi (ilk derlemede `AppModel.swift` içindeki `URLComponents.pathComponents` ve
  `SeyirVideo` tarafındaki 3 derleme hatası düzeltildi). **Fiziksel cihazda/araçta CarPlay davranışı,
  App Store imzası ve Apple incelemesi bu ortamda doğrulanamadı.**
- CarPlay yetkisi ve App Store incelemesi (yukarıya bakın); tarayıcı şablon tabanlıdır, tam web tarayıcı
  değildir.
- Gerçek "tam otomatik" başlatma için Kısayollar otomasyonu gerekir; iOS arka planda CarPlay
  bağlantısını üçüncü taraf uygulamalara doğrudan bildirmez. Otomasyon çalışırken iOS kısa bir bildirim
  gösterebilir.
- `minSupportedVersion` verisi çözümlenir ancak zorunlu güncelleme ekranı yoktur; yeni sürüm yalnızca
  App Store bağlantılı bir kartla duyurulur.
- Sürüş puanı ve yakıt tahmini (7,5 L/100 km varsayımı) bilgilendirme amaçlıdır; güvenlik veya tüketim
  ölçümü değildir.
- Yalnızca iPhone hedeflenir (TARGETED_DEVICE_FAMILY = 1), iOS 17.0+.

---

## 9. Geliştirici Notları

- **Xcode projesini yeniden üretme:** `python Tools/gen_xcodeproj.py` (yalnızca Python standart kütüphanesi;
  `Seyir.xcodeproj/project.pbxproj` ve `Seyir.xcscheme`, `SeyirVideo.xcscheme` dosyalarını yeniden yazar).
- **İkonu yeniden üretme:** `python Tools/make_icon.py` (Pillow + numpy gerekir; çıktı
  `Seyir/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`).
- **Yeni Swift dosyası ekleme:** Dosyayı `Seyir/` altındaki uygun klasöre koymanız yeterlidir (Xcode 16
  senkronize klasör). Xcode 15 + XcodeGen kullanıyorsanız `xcodegen generate` komutunu yeniden çalıştırın.
- **CarPlay yetkisi için ipucu:** Projede hem navigasyon dışı (`didConnect(_:)` /
  `didDisconnectInterfaceController(_:)`) hem de navigasyonlu (`didConnect:to:` / `didDisconnect:from:`)
  sahne delegesi yöntemleri uygulanmıştır; CarPlay uygulama türünüze göre doğru olanı çağırır.
- **Güvenlik:** Sürücüyken telefonla etkileşime girmeyin; CarPlay testlerini yalnızca uygun koşullarda
  (park hâlinde veya simülatörde) yapın.

---

## 10. SeyirVideo — TrollStore ile deneysel CarPlay video hedefi

> **Uyarı:** Bu hedef App Store'a gönderilemez. Yalnızca **TrollStore** kurulu, desteklenen iOS
> sürümündeki (iOS 15.0–16.6.1, 16.7 RC 20H18 veya 17.0) iPhone'larda `SeyirVideo.ipa` olarak yüklenir.
> iOS 17.0.1 ve sonrasında TrollStore çalışmadığı için bu IPA kurulamaz. Yalnızca park hâlinde veya
> yolcu için kullanın.

### Nasıl çalışır?

- App Store'daki şablon CarPlay akışı yerine **stark (şablon dışı) pencere** kullanır:
  `Config/SeyirVideo-Info.plist` içinde `UIWindowSceneSessionRoleCarPlay` sahnesi
  `VideoCarPlaySceneDelegate`'e bağlanır; bu delege `UIWindowSceneDelegate` olarak kendi `UIWindow`'unu
  oluşturur ve içine tam ekran `WKWebView` tabanlı `VideoCarPlayController`'ı koyar.
- Bunun çalışması için `Config/SeyirVideo.entitlements` içindeki **`SBStarkCapable`** ve özel yetkiler
  (`com.apple.runningboard.assertions.webkit`, `com.apple.multitasking.systemappassertions`,
  `com.apple.private.security.no-container` vb.) gerekir. Bu yetkiler Apple'dan alınamaz; GitHub Actions
  derlemesinde `ldid -SConfig/SeyirVideo.entitlements` ile ikiliye gömülür ve TrollStore'un imza
  denetimini atlaması sayesinde cihazda çalışır. Bu yöntem CarTube (iOS 14–15.4.1, WKWebView + YouTube)
  ve CarMovie (`SBStarkCapable` + AVPlayer) projelerinin kaynak/ikilileri incelenerek uygulanmıştır.
- **Web görüntüleme:** Kalıcı çerez/`localStorage` (girişler hatırlanır), mobil Safari User-Agent,
  `allowsInlineMediaPlayback`, `mediaTypesRequiringUserActionForPlayback = []`; `target="_blank"` ve
  `window.open` aynı pencerede açılır. `http/https/file/about` dışındaki şemalar (`youtube://`,
  `snssdk...`, `tel:`, `mailto:`) engellenir.
- **Ses ve ekran:** `AVAudioSession` `.playback` / `.moviePlayback`, `UIBackgroundModes: audio` ve
  CarPlay sahnesi açıkken `isIdleTimerDisabled = true`. Böylece video sesi arka planda ve iPhone ekranı
  kilitlenmeden devam eder.
- **Ekran klavyesi:** CarPlay penceresine sistem klavyesi gelmediği için `CarKeyboardView` (Türkçe Q,
  `ğüşiöçı`, büyük harf, sembol sayfası, `.com`, `boşluk`, `Git`) SwiftUI ile çizilir. Odaklanan alana
  yazma önce `WKWebView`'ın `_simulateTextEntered:` seçicisiyle denenir; yoksa JS
  `document.execCommand('insertText', …)` yedeğine düşer. Silme JS `execCommand('delete')`, `Git` ise
  `form.requestSubmit()` (yoksa Enter tuş olayı) gönderir. Odak değişimleri sayfaya enjekte edilen
  `keyboardHookScript` ile dinlenir.
- **Araç çubuğu:** Üstte geri, ileri, yenile, ana sayfa, klavye düğmeleri, sağda site adı, altta ince
  ilerleme çubuğu; hata durumunda "Tekrar Dene / Ana Sayfa" ekranı.
- **Başlangıç sayfası (`Resources/start.html`):** Koyu tema; adres/arama kutusu + `Git`; YouTube
  (`m.youtube.com`), TikTok, Netflix, Google, Vikipedi, MGM hava durumu kutuları.
- **Telefon tarafı (`VideoHomeView`):** CarPlay bağlantı durumu, adres yazıp "CarPlay'de Aç", aynı hızlı
  bağlantılar ve sınırlama notları. `seyirvideo://open?url=<yüzde-kodlu-adres>` URL şeması ve Kısayollar →
  "URL'yi Aç" ile de adres gönderilebilir.

### Kurulum (Mac gerekmez)

1. Derlenmiş IPA'yı indirin: GitHub → `omrtke95-jpg/seyir` → **Actions → iOS Cloud Build** → en son
   başarılı çalışma → artifact **`seyir-cloud-build`** → `SeyirVideo.ipa` (yerel kopya: `dist/SeyirVideo.ipa`).
2. IPA'yı iPhone'a aktarın (AirDrop, iCloud Drive veya Dosyalar).
3. **TrollStore → + → `SeyirVideo.ipa` → Install** (TrollStore kalıcı imzalar; 7 günlük sertifika gerekmez).
4. iPhone'da **Seyir Video** uygulamasını açıp durum kartının "CarPlay bağlı" olmasını bekleyin; adres
   yazıp "CarPlay'de Aç" ile de gönderebilirsiniz.
5. Araca bağlanınca CarPlay ana ekranında **Seyir Video** simgesine dokunun. Başlangıç sayfası gelir;
   adres kutusuna dokunun, ekran klavyesiyle yazıp **Git**'e dokunun.

### Dürüst sınırlar

- **YouTube:** `m.youtube.com` WKWebView'da genellikle açılır ve video oynatır; ancak Google'ın "uygulamada
  aç" ekranları, oturum/bot kontrolleri veya site değişiklikleri akışı bozabilir. (CarTube'un kullandığı
  `youtube.com/embed/<id>` yaklaşımı bu genel tarayıcıdan daha dayanıklıdır ama bu sürüme eklenmedi.)
- **TikTok:** Mobil web sitesi açılabilir; giriş doğrulaması, captcha veya video oynatıcı sürüme göre
  değişebilir. TikTok/Netflix'in kendi uygulamalarını CarPlay'e taşımaz.
- **Netflix:** `WKWebView` içinde FairPlay DRM oynatma güvenilir değildir; Netflix web oynatıcı büyük
  olasılıkla "desteklenmeyen tarayıcı" verir. Netflix, Disney+, Prime Video gibi DRM'li servisleri araç
  ekranında göstermenin bilinen yolları jailbreak'li **CarBridge** veya Android çalıştıran **AI box /
  dongle**'lardır; bu proje onları içermez.
- **Cihazda test edilmedi:** Kod yalnızca GitHub Actions'ta derlendi; CarPlay'in gerçek bir araçta stark
  pencereyi nasıl açacağı (iOS sürümü, araç ünitesi, ekran boyutu) sahada doğrulanmalıdır. Topluluk
  raporlarına göre bu yöntem iOS 14–16'da çalışır, iOS 17.0'da kısmen çalışır; iOS 17.0.1+ zaten
  TrollStore desteklemez.
- **Özel seçici yedeği:** `_simulateTextEntered:` bir iOS sürümünde kaldırılırsa JS yedeği React tabanlı
  sitelerde (ör. TikTok arama alanı) metni uygulamaya bazen işlemeyebilir.
- **Dağıtım/uyarı:** Bu bir App Store dışı yöntemdir; Apple'ın geliştirici şartlarına aykırı olabilir,
  üçüncü taraf sitelerin (YouTube, TikTok, Netflix) hizmet şartlarını etkileyebilir. `SBStarkCapable`
  gibi özel yetkiler güvenlik riski taşır; yalnızca kendi cihazınızda, güvendiğiniz kodu test edin.
  Sürüş sırasında ekranla etkileşim yasalara aykırıdır ve tehlikelidir; yalnızca park hâlinde veya yolcu
  için kullanın.
- **Seyir (App Store hedefi):** Bu deneysel hedeften etkilenmez; hâlâ `com.omer.seyir` kimliğiyle,
  `carplay-maps` yetkisi ve şablon arayüzüyle ayrı bir hedef olarak derlenir.

### Uzaktan güncelleme (SeyirVideo 1.1.0+)

- Telefon ekranındaki **Uygulama Güncellemesi** kartı, uygulama açılışta
  `https://api.github.com/repos/omrtke95-jpg/seyir/releases/latest` adresini sorgular. `video-vX.Y.Z`
  etiketli en son sürüm, kurulu `CFBundleShortVersionString` değerinden yeniyse sürüm notlarıyla birlikte
  **TrollStore ile Güncelle** düğmesi görünür.
- Düğme, TrollStore'un `apple-magnifier://install?url=<SeyirVideo.ipa adresi>` şemasını açar
  (`LSApplicationQueriesSchemes` içinde `apple-magnifier` kayıtlıdır). TrollStore yeni IPA'yı indirip aynı
  bundle kimliğinin (`com.omer.seyir.video`) üzerine kurar; **uygulama verileri korunur**. TrollStore yoksa
  veya şema açılmazsa sürümün GitHub sayfası Safari'de açılır.
- **Sınırlar:** iOS, uygulamaların arka planda kendi kendine IPA kurmasına izin vermez; bu yüzden güncelleme
  sessiz değildir, TrollStore kurulum ekranında kullanıcı onayıyla tamamlanır. Uygulama hiç açılmıyorsa
  (ör. açılışta çöküyorsa) kart çalışmaz; bu durumda
  [Releases](https://github.com/omrtke95-jpg/seyir/releases) sayfasından en son `SeyirVideo.ipa` indirilip
  TrollStore ile üzerine kurulur, veriler yine korunur. GitHub API'si anahtarsız saatte 60 istek/IP ile
  sınırlıdır; manuel **Denetle** düğmesi bu sınırı aşarsa geçici olarak hata gösterebilir.
- **Yeni sürüm yayınlama (bakım):** `Tools/gen_xcodeproj.py` içindeki `SeyirVideo` `marketing` değeri
  (ve `project.yml`) artırılır → `python Tools/gen_xcodeproj.py` → commit/push → CircleCI derlemesi
  tamamlanınca `dist/SeyirVideo.ipa` indirilir →
  `gh release create video-vX.Y.Z dist/SeyirVideo.ipa ...` ile yeni GitHub Release yayınlanır. Cihazdaki
  uygulama bir sonraki açılışta bu sürümü görür.
- **Seyir (App Store hedefi):** Uzaktan yapılandırma yalnızca duyuru, hızlı bağlantılar, özellik bayrakları
  ve yeni sürüm/App Store kartını günceller (bölüm 6); uygulama ikilisini App Store dışında güncellemez.

### GitHub Actions bulut derlemesi

- **Depo:** <https://github.com/omrtke95-jpg/seyir>. macOS koşucuları ücretsiz çalışsın diye depo
  **public** yapıldı; projede API anahtarı, sertifika veya gizli bilgi yoktur.
- **Workflow'lar:** `.github/workflows/auto-build.yml` (**Cloud Build (auto-retry)**) ve
  `.github/workflows/ios-build.yml` (**iOS Cloud Build**).
  1. `auto-build.yml` bir `ubuntu-latest` koşucusunda başlar; `ios-build.yml`'i dönüşümlü macOS runner
     etiketleriyle (`macos-15`, `macos-26`, `macos-15-intel`, `macos-26-intel`, `xcode-27`) aynı anda
     tetikler. macOS işi 0 adımla iptal edilirse (koşucu alınamadıysa) yeni tur dener; başarılı ilk
     derlemenin `seyir-cloud-build` artifact'ını indirip kendi çalışmasına yükler.
  2. `ios-build.yml` (workflow_dispatch, `runner` girdisi): `Seyir` ve `SeyirVideo` hedeflerini
     `xcodebuild -configuration Release -sdk iphoneos -destination 'generic/platform=iOS'
     CODE_SIGNING_ALLOWED=NO` ile Apple imzası olmadan derler.
  3. `SeyirVideo.app/SeyirVideo` ikilisine Procursus `ldid` ile `Config/SeyirVideo.entitlements` gömülür,
     `dist/SeyirVideo.ipa` paketlenir. `Seyir` hedefi de `dist/Seyir-unsigned.ipa` olarak paketlenir (bu
     yalnızca derleme kanıtıdır; App Store/cihaz için Xcode'da kendi ekibinizle imzalanmalıdır).
  4. Başarılı çalışmanın artifact'ı **`seyir-cloud-build`** içinde iki IPA bulunur.
- **Yerelden komutlar (Windows PowerShell, `gh` CLI):**
  ```powershell
  # Önerilen: macOS koşucu bulunana kadar otomatik yeniden dener, IPA'yı artifact olarak yükler
  gh workflow run auto-build.yml -R omrtke95-jpg/seyir --ref main -f rounds=10
  gh run watch -R omrtke95-jpg/seyir
  gh run download -R omrtke95-jpg/seyir -n seyir-cloud-build -D dist

  # Tek seferlik, belirli bir runner etiketiyle (örn. macos-26-intel)
  gh workflow run ios-build.yml -R omrtke95-jpg/seyir --ref main -f runner=macos-26-intel
  ```
- **Koşucu kapasitesi:** GitHub'ın macOS hosted koşucularında 2026 sonunda yaşanan kapasite/edinme
  sorunu nedeniyle macOS işleri bir süre `queued` kalıp ~15 dakika sonra 0 adımla iptal edilebilir
  (`actions/runner-images#15291`). Linux koşucuları etkilenmez; bu yüzden `auto-build.yml` ubuntu
  üzerinde çalışıp macOS derlemesini otomatik tekrar dener. Sorun sürerse `rounds` değerini artırın veya
  `labels` girdisiyle farklı etiketler verin (`xcode-27 macos-26-intel ...`).
- **Elle derleme (Apple Silicon veya Intel Mac):** `xcodebuild` komutları workflow'dakiyle aynıdır;
  `ldid` için `brew install ldid-procursus` veya Procursus'un `ldid_macosx_*` ikilisi kullanılabilir.
  Xcode 16'dan eski Xcode için `xcodegen generate` `project.yml` dosyasından iki hedefli projeyi üretir.

### Alternatif bulut CI'lar (Mac gerekmez)

GitHub'ın macOS koşucuları kuyrukta kaldığında aynı işi yapabilecek iki alternatif servis için hazır
yapılandırma depoda bulunur. Her ikisi de **GitHub hesabıyla ücretsiz giriş** ister ve Apple imzası
kullanmaz; üretilen IPA'lar GitHub'dakilerle birebir aynıdır (ldid ile `SBStarkCapable` gömülü).

- **CircleCI (önerilen alternatif):** `.circleci/config.yml`. Free planda ayda **30.000 kredi** vardır;
  `m4pro.medium` (M4 Pro, 6 vCPU, 28 GB RAM) dakikası 200 kredi olduğundan yaklaşık **150 macOS
  dakikası/ay** bedavadır. Yapılandırma `xcode: 16.4.0` imajı ve `m4pro.medium` kullanır.
  1. <https://app.circleci.com> → **GitHub ile giriş** (omrtke95-jpg hesabı) → GitHub'a CircleCI erişimini onayla.
  2. **Projects** → `omrtke95-jpg/seyir` → **Set Up Project** → **Use existing config** (`.circleci/config.yml`)
     → **Run pipeline** (`main` dalı).
  3. Derleme bitince **Artifacts → ipa** altından `SeyirVideo.ipa` ve `Seyir-unsigned.ipa` indirilir.
- **Codemagic:** `codemagic.yaml`. Kişisel ücretsiz planda (16 Aralık 2026'dan itibaren) ayda **250 Mac
  mini M2 dakikası**, 1 eşzamanlı derleme vardır. Codemagic 15 Aralık 2026 blogunda M2 kuyruklarının
  uzun olduğunu duyurmuştur; yine de denenebilir.
  1. <https://codemagic.io> → **GitHub ile giriş** → **Add application** → `omrtke95-jpg/seyir`.
  2. `codemagic.yaml` otomatik algılanır → **Start new build** → workflow **Seyir Cloud Build (unsigned)**.
  3. Derleme bitince **Artifacts → ipa** → `SeyirVideo.ipa`.
- Hesap girişi oturum bilgisi gerektirdiğinden bu adım kullanıcı tarafından yapılmalıdır; GitHub'daki
  `auto-build.yml` otomatik tekrar denemesi ise bu sırada arka planda çalışmaya devam eder. İki
  alternatifte de Xcode `16.4` seçilidir; ilgili servis bu sürümü kaldırdıysa `latest` (veya mevcut bir
  16+/26+/27+ sürümü) yazmak yeterlidir.
- **Kapasite notu (Aralık 2026):** GitHub'da sorun geçici bir kesinti değil, kullanım artışına bağlı
  süregelen bir macOS kapasite darlığıdır (GitHub çalışanı 13 Aralık 2026'da yeni Mac kapasitesinin Ocak ayında
  geleceğini, normalleşmenin Ocak–Şubat'ı bulacağını belirtmiştir: `orgs/community/discussions/211885`).
  Bu yüzden alternatif servisler kısa vadede daha hızlı sonuç verebilir.
