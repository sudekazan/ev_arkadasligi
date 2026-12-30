# Elle yapılacak adımlar

Bu adımlar konsol erişimi, hesap veya ödeme gerektirdiği için kodla yapılamaz. Sırayla ilerle: her bölüm bir öncekinin çıktısını kullanır. Bitirdiğin maddeyi `[x]` yap.

> **2026-12-04:** Uygulama şimdilik yalnızca App Store'da yayınlanıyor. Android'e özel adımlar (Play Console, Android ürünleri, Play Integrity, Android SDK anahtarı) bekletiliyor; bunlar işaretli maddelerin içinde "Android bekletiliyor" diye geçer.

Uygulama bu adımlar olmadan da `demo-evkasa` projesi ve Firebase Emulator ile tamamen çalışır (bkz. [README](../README.md)).

## 0. Yerel geliştirme ortamı

- [x] **Java 21 veya üstü kur.** `firebase-tools` artık Java 17 ile emulator başlatmıyor. En kolayı `brew install openjdk@21`; ya da Android Studio'nun içindeki JDK'yı kullan:
  ```bash
  export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
  ```
- [x] Emulator'ın ve testlerin çalıştığını doğrula (README'deki komutlar). *(Artık GitHub Actions'ta çalışıyor.)*

## 1. Uygulama adı

- [x] Uygulama adı **Ödeşelim** olarak belirlendi ve kodda güncellendi. Adın App Store ve Google Play'de boşta olduğunu kontrol et. Yeniden değişirse `lib/l10n/app_*.arb` içindeki `appName`, `ios/Runner/Info.plist` içindeki `CFBundleDisplayName`, `android/app/src/main/AndroidManifest.xml` içindeki `android:label`, `hosting/public/*.html` ve `docs/STORE_LISTING.md` güncellenmeli. İstersen bunu bana yaptırabilirsin.

## 2. Firebase `dev` projesi

- [x] [Firebase konsolunda](https://console.firebase.google.com) `odeselim-dev` gibi bir proje oluştur. Google Analytics'i aç.
- [x] **Blaze (kullandıkça öde) planına geç.** Cloud Functions, zamanlanmış görevler ve gizli anahtarlar Blaze ister. Google Cloud'da düşük tutarlı bir **bütçe uyarısı** kur.
- [ ] **Authentication → Sign-in method:** E-posta/Şifre, Google ve Apple'ı etkinleştir (Apple için 5. bölüme bak). *(Prod'da (`odeselimapp`) üçü de açık, 2026-12-04. Dev'de Apple bekliyor.)*
- [x] **Firestore:** üretim modunda, konum `europe-west1` olarak oluştur.
- [x] **Storage:** varsayılan kovayı aynı bölgede oluştur.
- [x] **Uygulamaları kaydet:**
  - Android: paket adı `com.sudekazan.evarkadasligi`. Debug SHA-1 ve SHA-256 değerlerini ekle (`cd android && ./gradlew signingReport`); sürüm anahtarı oluşunca (7. bölüm) onunkileri de ekle.
  - iOS: bundle ID `com.sudekazan.evarkadasligi`.
- [x] `google-services.json` dosyasını `android/app/`, `GoogleService-Info.plist` dosyasını `ios/Runner/` altına koy. İkisi de git'e girmez (`.gitignore`'da).
- [x] `env/dev.example.json` dosyasını `env/dev.json` olarak kopyala ve doldur (bu dosya da git'e girmez):

  | Alan | Nereden |
  | --- | --- |
  | `FIREBASE_PROJECT_ID` | Proje ayarları → Proje kimliği |
  | `FIREBASE_MESSAGING_SENDER_ID` | Proje ayarları → Cloud Messaging → Gönderen kimliği |
  | `FIREBASE_STORAGE_BUCKET` | Storage sayfasının üstündeki `gs://` adresi (`gs://` olmadan) |
  | `FIREBASE_ANDROID_API_KEY`, `FIREBASE_ANDROID_APP_ID` | `google-services.json` → `api_key.current_key`, `mobilesdk_app_id` |
  | `FIREBASE_IOS_API_KEY`, `FIREBASE_IOS_APP_ID`, `FIREBASE_IOS_CLIENT_ID` | `GoogleService-Info.plist` → `API_KEY`, `GOOGLE_APP_ID`, `CLIENT_ID` |
  | `REVENUECAT_*_KEY` | 8. bölüm |

- [x] **iOS'ta Google girişi için URL şeması:** dev uygulamasının kodlanmış app ID'si `ios/Runner/Info.plist` içine eklendi (prod için 9. bölüme bak).
- [x] `.firebaserc` dosyasında dev projesi `dev` takma adıyla tanımlı. Seçmek için:
  ```bash
  firebase use dev
  ```
- [x] Kuralları, indeksleri, fonksiyonları ve Hosting'i yükle:
  ```bash
  firebase deploy --only firestore,storage,functions,hosting
  ```
- [ ] **Analytics veri saklama süresi:** Analytics → Yönetici → Veri saklama → **14 ay**. Gizlilik politikası bu süreyi yazıyor; varsayılan 2 aydır.
- [x] Uygulamayı gerçek projeyle çalıştır:
  ```bash
  flutter run --dart-define-from-file=env/dev.json
  ```

## 3. Bildirimler (FCM)

- [x] [Apple Developer](https://developer.apple.com/account/resources/authkeys/list) → Keys bölümünde **Apple Push Notifications service (APNs)** anahtarı oluştur. `.p8` dosyasını, Key ID ve Team ID (`75W22TJ5MZ`) ile birlikte Firebase → Proje ayarları → Cloud Messaging → Apple uygulama yapılandırmasına yükle.
- [ ] Gerçek bir iPhone'da gider ekleyerek diğer üyeye bildirim geldiğini doğrula. Simülatör push almaz.

## 4. App Check

- [x] Firebase → App Check:
  - Android'i **Play Integrity** (bekliyor) ile kaydet (önce uygulama Play Console'da olmalı, 7. bölüm).
  - iOS'u **App Attest** ile kaydet; DeviceCheck yedeği için DeviceCheck anahtarını da yükle.
- [x] Debug derlemelerde konsola yazılan **debug token**'ı App Check → Uygulamalar → Debug token'ları yönet bölümüne ekle; yoksa debug derlemede fiş okuma reddedilir.
- [ ] Bir hafta metrikleri izledikten sonra Storage ve Firestore için **zorunlu kıl**. `scanReceipt` zaten App Check istiyor.

## 5. Apple ile Giriş

Kodu ve `ios/Runner/Runner.entitlements` hazır. Gerekenler:

- [x] Apple Developer → Identifiers → `com.sudekazan.evarkadasligi` için **Sign in with Apple** ve **Push Notifications** yeteneklerini aç. **App Attest** de açık olmalı.
- [x] Xcode'da Runner hedefini açıp *Signing & Capabilities* sekmesinde hata olmadığını kontrol et; otomatik imzalama profili yeni yetenekleri içerecek şekilde yeniler.
- [ ] Firebase → Authentication → Apple sağlayıcısında Services ID, Team ID, Key ID ve özel anahtarı gir. iOS'ta giriş bunlarsız çalışır, ama hesap silinirken Apple izninin iptali Team ID, Key ID ve özel anahtarı ister; Firebase bunlarla birlikte bir Services ID de istiyor ("Analiz sonrası elle adımlar" bölümüne bak).

## 6. Fiş okuma sağlayıcısı

- [x] Sağlayıcıyı seç. Seçilen: **OpenRouter** (`google/gemini-2.5-flash`), `functions/.env` içinde. Doğrudan Gemini için `RECEIPT_PROVIDER=gemini`, `RECEIPT_MODEL=gemini-2.5-flash` yaz.
- [x] Anahtarı al ([Google AI Studio](https://aistudio.google.com/apikey) veya OpenRouter) ve gizli anahtar olarak kaydet:
  ```bash
  firebase functions:secrets:set RECEIPT_API_KEY
  ```
- [ ] Varsayılanı değiştirmek istersen `functions/.env.<proje-id>` dosyasına `RECEIPT_PROVIDER=openrouter` ve `RECEIPT_MODEL=<model>` yaz. Bu dosyada sır yok, git'e girebilir; anahtar yalnızca secret olarak tutulur.
- [x] Fonksiyonları yeniden yükle ve gerçek bir fişle dene:
  ```bash
  firebase deploy --only functions
  ```

## 7. Mağaza hesapları ve imzalama

- [x] **Apple Developer Program** üyeliği (yıllık ücretli) ve App Store Connect'te `com.sudekazan.evarkadasligi` ile uygulama kaydı.
- [ ] **Google Play Console** geliştirici hesabı ve uygulama kaydı. *(Android bekletiliyor.)*
- [x] **Android yükleme anahtarı:** (`~/odeselim-upload.jks` ve `android/key.properties` oluşturuldu; SHA-1 `47:7A:D5:…:69:8F`)
  ```bash
  keytool -genkey -v -keystore ~/odeselim-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
  ```
  `android/key.properties` dosyasını oluştur (git'e girmez):
  ```
  storeFile=/Users/sude/odeselim-upload.jks
  storePassword=...
  keyAlias=upload
  keyPassword=...
  ```
  Anahtarı ve şifreleri güvenli bir yere yedekle. Play App Signing'i aç ve SHA-1/SHA-256 değerlerini Firebase'e ekle.
- [x] *(App Store tamam; Google Play: Android bekletiliyor.)* Mağaza kayıtlarını `docs/STORE_LISTING.md` dosyasındaki metinlerle doldur: açıklamalar, anahtar kelimeler, gizlilik etiketleri ve Veri güvenliği formu.
- [x] Gizlilik ve koşul sayfalarındaki iletişim adresi `sudekazan1907@gmail.com` olarak yazıldı (ileride ayrı bir destek adresiyle değiştirilebilir). Metinler bir şablon; yayından önce hukuki açıdan gözden geçirilmesi önerilir.
- [x] *(App Store'a TR/EN/DE 6'şar görsel yüklü.)* Ekran görüntüleri: `flutter test test_screenshots --update-goldens` (veya Actions → "Mağaza ekran görüntüleri") hem App Store (`out/<dil>/`) hem Google Play (`out/<dil>/play/`: 6 ekran görüntüsü + `feature_graphic.png`) görsellerini TR/EN/DE üretir; indirip ilgili konsola yükle.
- [x] *(Demo hesap girildi; prod'da e-postayla giriş, örnek veri ve e-posta doğrulaması 2026-12-04'te kontrol edildi.)* **App Review Information → Sign-In Required:** reviewer'ın uygulamaya girebileceği bir hesabın e-posta/şifresini gir. Daha önce oluşturulan sandbox (StoreKit) test hesabı sadece satın alma testi için; prod'da gerçekten "Apple ile Giriş Yap" ile girilip içinde örnek veri (gider, ev arkadaşı vb.) olduğu doğrulanmadan review hesabı olarak kullanılmamalı — gerekirse boş ise veri eklenmeli ya da ayrı bir e-posta/şifre hesabı açılmalı.
- [x] *(Not ve ekran kaydı yüklendi; 1.0 derleme 4 ile incelemede.)* **Guideline 2.1 (Information Needed) yanıtı:** ilk gönderimde Apple ekran kaydı ve 5 maddelik açıklama istedi. Notes metni `docs/STORE_LISTING.md`'deki "App Review notları" bölümünde hazır; eksik olan tek şey gerçek cihazda çekilecek ekran kaydı (aynı bölümde ne gösterileceği yazıyor) — Attachment alanına o video yüklenip yeniden gönderilmeli.

## 8. Abonelik (RevenueCat)

- [x] **Mağaza ürünleri:** (iOS tamam: aylık 79,99 ₺, yıllık 549,99 ₺ + 1 hafta deneme; Android bekletiliyor)
  - App Store Connect → Abonelikler: `odeselim_pro` grubu altında `odeselim_pro_monthly` ve `odeselim_pro_yearly`. Yıllık pakette 7 günlük ücretsiz deneme olsun.
  - Play Console → Abonelikler: aynı kimliklerle iki ürün; yıllıkta 7 günlük deneme teklifi.
  - Fiyat: Türkiye fiyat seviyesinden seç, yıllık ≈ aylık × 7. Uygulama fiyatı mağazadan okur.
- [x] [RevenueCat](https://app.revenuecat.com)'te proje oluştur (iOS bağlı; Android bekletiliyor), iOS ve Android uygulamalarını bağla (App Store Connect API anahtarı ve Play servis hesabı gerekir).
- [x] Entitlement kimliği tam olarak **`pro`** olmalı; iki ürünü de buna bağla.
- [x] Varsayılan (*current*) offering'e **Monthly** ve **Annual** paketlerini ekle.
- [x] Genel SDK anahtarlarını (iOS yazıldı; Android bekletiliyor) `env/dev.json` → `REVENUECAT_IOS_KEY` / `REVENUECAT_ANDROID_KEY` alanlarına yaz.
- [x] **Webhook:** (dev ve prod bağlı; prod satın alma ve yenilemeleri işliyor, 2026-12-04)
  1. Uzun, rastgele bir gizli değer üret ve kaydet:
     ```bash
     firebase functions:secrets:set REVENUECAT_WEBHOOK_SECRET
     ```
  2. RevenueCat → Integrations → Webhooks: URL `https://europe-west1-<proje-id>.cloudfunctions.net/revenueCatWebhook`, Authorization başlığı `Bearer <gizli değer>`.
  3. Fonksiyonları yeniden yükle.
- [ ] Sandbox (iOS: satın alma, yenileme ve `proUntil` tamam; iptal ve geri yükleme bekliyor; Android bekletiliyor) ve lisanslı test hesabı (Android) ile satın alma, deneme, iptal ve geri yüklemeyi dene. `users/{uid}.proUntil` alanının dolduğunu kontrol et.

## 9. `prod` ortamı

- [x] 2. bölümü `odeselimapp` (prod) projesiyle tekrarla ve değerleri `env/prod.json` dosyasına yaz. `APP_ENV` değeri `prod`, `USE_EMULATOR` değeri `false` olmalı.
- [x] `prod` iOS uygulamasının `GOOGLE_APP_ID` değerini (`1:…:ios:…`) `app-1-…-ios-…` biçimine çevirip (`:` yerine `-`, başa `app-`) `ios/Runner/Info.plist` içindeki `CFBundleURLSchemes` listesine dev şemasının yanına ekle. Google girişi iOS'ta buna ihtiyaç duyar. İstersen bunu bana yaptırabilirsin.
- [x] `prod` için ayrı gizli anahtarlar (gizli anahtarlar, deploy, APNs, App Check ve RevenueCat webhook'u tamam, 2026-12-04) (3, 4, 6 ve 8. bölümler) ve ayrı RevenueCat webhook'u tanımla.
- [x] Sürüm derlemeleri (iOS; Android bekletiliyor):
  ```bash
  flutter build appbundle --dart-define-from-file=env/prod.json
  ```
  ```bash
  flutter build ipa --dart-define-from-file=env/prod.json
  ```
- [x] *(iOS: TestFlight'ta denendi, incelemeye gönderildi.)* Önce TestFlight ve Play dahili test kanalına yükle, gerçek cihazlarda deneyip sonra incelemeye gönder.

## Yayından önce son kontrol

- [x] *(Prod'da ikisi de açılıyor, 2026-12-04.)* Gizlilik ve koşul sayfaları `https://<prod-proje>.web.app/privacy` ve `/terms` adreslerinde açılıyor; uygulamadaki Hesap sekmesinden ulaşılabiliyor.
- [ ] Hesap silme gerçek projede çalışıyor (Apple ve Google bunu zorunlu tutuyor).
- [ ] Crashlytics'te bir test çökmesi görünüyor; Analytics'te `expense_added` olayı geliyor.
- [ ] Fiş okuma kotaları (ücretsiz 5, Pro 200) beklenen şekilde çalışıyor.

## Kullanıcı düzeltmeleri sonrası (30 Aralık 2026)

- [ ] **Bildirim metni:** Alacaklı "Ödeme aldım" deyince borçluya giden bildirim sunucuda değişti. Bu düzeltmeleri içeren uygulama yayınlanmadan önce sunucuyu gönder; yoksa borçluya kendi adıyla yanlış bir cümle gider.
  ```bash
  firebase deploy --only functions:onSettlementWritten --project odeselimapp
  ```
- [ ] **İndirme bağlantısı:** Davet mesajı `https://odeselimapp.web.app` adresini gönderiyor, ama sayfada indirme düğmesi yok. Uygulama App Store'da yayınlanınca bağlantısını `hosting/public/index.html` sayfasına ekle ve hosting'i gönder.

## Analiz sonrası elle adımlar

Analiz düzeltmeleri kodda bitince bunları sırayla yap.

- [x] **App Store Connect fiyatları:** `odeselim_pro_monthly` için aylık 79,99 ₺, `odeselim_pro_yearly` için yıllık 549,99 ₺ seç. Fiyat koda yazılmaz; uygulama mağazadan okur.
- [x] *(2026-12-04'te girildi.)* **Firebase → Authentication → Apple sağlayıcısı:** prod projede (`odeselimapp`) Team ID, Key ID ve özel anahtarı gir. Hesap silinirken Apple izni iptal ediliyor (App Store 5.1.1(v)); Firebase bunu bu bilgilerle yapar. Anahtar: Apple Developer → Keys → **Sign in with Apple** yetkili bir anahtar (`.p8`). Firebase bu alanlar doluyken bir **Services ID** de istiyor: Apple Developer → Identifiers → Services IDs ile `com.sudekazan.evarkadasligi.signin` oluştur, Sign in with Apple'ı aç, alan adı `odeselimapp.firebaseapp.com`, dönüş adresi `https://odeselimapp.firebaseapp.com/__/auth/handler`.
- [x] **Prod App Check:** *(App Attest ve DeviceCheck kayıtlı.)* App Attest'i kaydet. Xcode'dan çalıştırdığında konsola yazılan hata ayıklama anahtarını (debug token) App Check → Uygulamalar → Debug token'ları yönet bölümüne ekle.
- [x] **Prod APNs anahtarı:** *(Geliştirme ve üretim anahtarı yüklü.)* Firebase → Proje ayarları → Cloud Messaging bölümünde prod iOS uygulamasına APNs anahtarını yükle (3. bölüm).
- [ ] *(Prod tamam; dev'de `REVENUECAT_API_KEY` yok, dev'de Pro eşitlemesi çalışmaz.)* **RevenueCat gizli API anahtarı:** RevenueCat'te gizli (secret) bir API anahtarı oluştur; sunucu Pro durumunu bununla sorar. Prod ve dev için ayrı ayrı kaydet:
  ```bash
  firebase functions:secrets:set REVENUECAT_API_KEY --project odeselimapp
  ```
  ```bash
  firebase functions:secrets:set REVENUECAT_API_KEY --project odeselim-dev
  ```
- [x] ~~**RevenueCat → Firebase entegrasyonu**~~ Gerekmiyor: sunucu Pro durumunu webhook + REST API ile kendisi alıyor.
- [x] **Sandbox kontrolü:** Sandbox hesabıyla bir satın alma yap, sonra Firestore'da `users/{uid}.proUntil` alanının dolduğunu kontrol et.
- [x] *(2026-12-04'te doğrulandı.)* **Demo hesabın e-postası:** Bir sonraki gönderimden önce Firebase Console → Authentication bölümünde App Review demo hesabının e-postasını doğrulanmış olarak işaretle. Yoksa uygulamada "E-postanı doğrula" satırı görünür.
- [ ] **Eski görevler:** Bu düzeltmeden önce açılan görevlerde evden ayrılmış kişiler hâlâ sırada olabilir. Böyle her görevi düzenleyicide aç ve bir kez kaydet (düzenleyici evde olmayanları çıkarır); "Tamamlandı" yeniden çalışır.
- [x] *(16 Kasım kaydı yüklü; Apple yeniden isterse güncel derlemeyle çek.)* **Ekran kaydı:** App Review için ekran kaydını yeni TestFlight sürümüyle çek (7. bölümdeki Guideline 2.1 maddesi).
