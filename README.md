# Seyir — CarPlay Yolculuk Defteri

Seyir; iPhone'unuz CarPlay'e bağlandığında yolculuğu arka planda otomatik kaydeden, ayrıldığında bitirip
haritalı özet ve tıklanabilir bildirim gönderen; haftalık/aylık/yıllık istatistikler çıkaran ve CarPlay
ekranında şablon tabanlı bir **Tarayıcı** sunan SwiftUI uygulamasıdır (iOS 17+).

> **Önemli not:** Bu proje Windows üzerinde hazırlandı. Bu ortamda macOS, Xcode veya Swift derleyicisi
> bulunmadığından **derleme burada doğrulanamadı**. Kod ve proje dosyaları Xcode 16+ biçimine göre elle
> hazırlandı; ilk derlemede Xcode'da küçük uyarı/hatalar çıkarsa düzeltmek gerekebilir. Aşağıdaki adımlar
> bir Mac içindir.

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
├── Seyir.xcodeproj/            Xcode 16 projesi (objectVersion 77, senkronize klasör)
│   └── xcshareddata/xcschemes/Seyir.xcscheme
├── project.yml                 XcodeGen alternatifi (Xcode 15 ve altı için)
├── Config/
│   ├── Info.plist              Konum/bildirim metinleri, CarPlay sahnesi, URL şeması, REMOTE_CONFIG_URL
│   └── Seyir.entitlements      com.apple.developer.carplay-maps
├── RemoteConfig/
│   └── remote-config.example.json   Sunucuya koyabileceğiniz örnek (duyuru + 1.1.0 güncellemesi)
├── Seyir/                      Senkronize kaynak klasörü (Xcode bu klasörü otomatik dahil eder)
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
├── Tools/
│   ├── make_icon.py            Uygulama ikonunu yeniden üretir (Pillow + numpy)
│   └── gen_xcodeproj.py        project.pbxproj + paylaşılan şemayı yeniden üretir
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

- Proje Windows'ta üretildi; **Xcode'da derlenip çalıştırılmadı**. Özellikle CarPlay şablon API'leri,
  Swift 6 SDK'daki `@MainActor` izolasyon kuralları ve `MapKit`/`Charts` SwiftUI çağrıları Mac'te ilk kez
  derlenecek. Hata çıkarsa Xcode'un önerdiği düzeltmeleri uygulamak yeterli olmalıdır.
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
  `Seyir.xcodeproj/project.pbxproj` ve paylaşılan şemayı yeniden yazar).
- **İkonu yeniden üretme:** `python Tools/make_icon.py` (Pillow + numpy gerekir; çıktı
  `Seyir/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`).
- **Yeni Swift dosyası ekleme:** Dosyayı `Seyir/` altındaki uygun klasöre koymanız yeterlidir (Xcode 16
  senkronize klasör). Xcode 15 + XcodeGen kullanıyorsanız `xcodegen generate` komutunu yeniden çalıştırın.
- **CarPlay yetkisi için ipucu:** Projede hem navigasyon dışı (`didConnect(_:)` /
  `didDisconnectInterfaceController(_:)`) hem de navigasyonlu (`didConnect:to:` / `didDisconnect:from:`)
  sahne delegesi yöntemleri uygulanmıştır; CarPlay uygulama türünüze göre doğru olanı çağırır.
- **Güvenlik:** Sürücüyken telefonla etkileşime girmeyin; CarPlay testlerini yalnızca uygun koşullarda
  (park hâlinde veya simülatörde) yapın.
