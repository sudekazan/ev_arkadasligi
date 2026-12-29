# Ödeşelim

Ev arkadaşlarının kira, fatura ve market giderlerini kuruşu kuruşuna bölüştüren ve kimin kime ne kadar borçlu olduğunu tek bakışta gösteren iPhone uygulaması.

**Durum:** Sürüm 1.0 · App Store: [Sude dolduracak] · [Web sitesi](https://odeselimapp.web.app) · Türkçe, İngilizce, Almanca

| Kim kime borçlu | Kirayı paya göre böl | Fişten gider oluştur |
| --- | --- | --- |
| <img src="docs/images/ana-ekran.png" width="230" alt="Ana ekran: net borç ve kimin kime ödeyeceği"> | <img src="docs/images/kira-bolusme.png" width="230" alt="Gider ekleme: kiranın paylara göre bölünmesi"> | <img src="docs/images/fis-okuma.png" width="230" alt="Gider ayrıntısı: kişi payları ve fiş kalemleri"> |

Görsellerdeki kişiler ve tutarlar örnektir. Uygulamada tekrarlayan giderler, ortak alışveriş listesi ve ev işi sırası da var.

## Mimari

```mermaid
flowchart LR
  App["Flutter uygulaması<br/>(Riverpod, go_router)"]
  DB[("Firestore<br/>+ telefondaki kopyası")]
  St[("Storage<br/>fiş fotoğrafları")]
  Fn["Cloud Functions<br/>(TypeScript)"]
  RC["RevenueCat<br/>abonelik"]
  AI["OpenRouter → Gemini<br/>fiş okuma"]
  App <-->|"güvenlik kuralları"| DB
  App --> St
  App -->|"davet, fiş, hesap silme"| Fn
  Fn <--> DB
  Fn --> St
  Fn <--> RC
  Fn --> AI
  App --> RC
```

## Üç zor karar

**1. Kalan kuruş kime yazılır?** 100 lira 3 kişiye tam bölünmez. Tutarlar ondalıklı sayı yerine kuruş cinsinden tam sayı olarak tutulur. Herkesin payı aşağı yuvarlanır, artan kuruşlar kesirli kısmı en büyük olandan başlayarak birer birer dağıtılır. Eşitlikte kullanıcı kimliği alfabetik olarak önce gelen alır: 33,34 + 33,33 + 33,33. Böylece payların toplamı her zaman tutara eşittir ve aynı gider her telefonda aynı sonucu verir. Kod: [`split_calculator.dart`](lib/core/money/split_calculator.dart).

**2. İnternet yokken kayıt ne olur?** Firestore kaydı hemen telefona yazar, ama sunucu onayı bağlantı gelene kadar gelmez. Onayı süresiz beklersek ekran takılır, kullanıcı gideri ikinci kez ekleyebilir. Bu yüzden gider ve ödeme ekranları en fazla 4 saniye bekler; sonra kaydı sırada bırakıp kapanır ve bunu kullanıcıya söyler. Kod: [`queued_write.dart`](lib/core/firebase/queued_write.dart).

**3. Kimin Pro olduğuna kim karar verir?** RevenueCat'in bildirimleri geç ya da sırasız gelebilir. Sunucu bu yüzden bildirimin içeriğine güvenmez; onu yalnızca "bir şey değişti" işareti sayar ve güncel durumu RevenueCat'e sorar. Kod: [`billing.ts`](functions/src/billing.ts), [`revenuecat.ts`](functions/src/revenuecat.ts).

## Kurulum

Flutter, Node.js 22, Java 21+ ve `firebase-tools` gerekir. Gerçek bir Firebase projesi gerekmez; uygulama varsayılan olarak yerel emulator'lara bağlanır.

```bash
npm --prefix functions install && npm --prefix functions run build
firebase emulators:start --project demo-evkasa
flutter run   # ayrı bir terminalde
```

Gerçek projeyle çalıştırma, klasör yapısı ve simge üretimi: [docs/GELISTIRME.md](docs/GELISTIRME.md).

## Testler

```bash
flutter test                  # para hesabı, ekranlar
npm --prefix functions test   # sunucu kodu
firebase emulators:exec --project demo-evkasa-rules --only firestore,storage "npm --prefix functions run test:rules"
```

Üçü de `main` dalına her gönderimde ve her PR'da [GitHub Actions](.github/workflows/test.yml)'ta çalışır. Para testlerinden biri, rastgele 200 giderlik bir evde hiç kuruş kaybolmadığını denetler.

## Bilinen sınırlar

- Şimdilik yalnızca iPhone hedefleniyor; Android sürümü bekletiliyor.
- Ev kurma, eve katılma, fiş okuma ve hesap silme internet ister.
- Ödeme önerileri "en çok borçlu, en çok alacaklıya öder" yöntemiyle hesaplanır; işlem sayısı azalır ama her durumda en az olması garanti değildir.
- Entegrasyon testi simülatör istediği için Actions'ta çalışmaz.

## Yapay zekâ kullanımı

- **Geliştirirken:** Kod, Claude Code ile birlikte yazıldı; commit'lerdeki `Co-Authored-By` satırları bunu gösterir.
- **Uygulamada:** Yalnızca fiş okumada kullanılır. İlk fiş gönderilmeden önce kullanıcıdan bir kez izin istenir; sonuç forma yazılır, kullanıcı kontrol edip kaydeder.
