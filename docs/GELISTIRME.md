# Geliştirme notları

Hızlı kurulum ve test komutları [README](../README.md)'de. Burada ayrıntılar var.

## Java

Firebase Emulator Java 21 veya üstünü ister. Android Studio'nun JDK'sı da olur:

```bash
export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
```

## Emulator'lar

Uygulama `--dart-define` verilmeden açılırsa `demo-evkasa` demo projesine ve yerel emulator'lara bağlanır. Emulator arayüzü: http://localhost:4000.

Android emulator'ü bilgisayara `10.0.2.2` üzerinden bağlanır; gerçek telefon için `env/emulator.example.json` dosyasındaki `EMULATOR_HOST` alanına bilgisayarın yerel IP'sini yazıp `--dart-define-from-file` ile ver.

## Gerçek Firebase projesi

[MANUAL_STEPS.md](MANUAL_STEPS.md) dosyasını izle, ardından:

```bash
flutter run --dart-define-from-file=env/dev.json
```

## Entegrasyon testi

Ev oluştur → gider ekle → bakiye gör. Emulator'lar açıkken ve bir simülatör çalışırken:

```bash
flutter test integration_test -d <simülatör-kimliği>
```

## Proje yapısı

| Klasör | İçerik |
| --- | --- |
| `lib/core/money/` | Bölüşme, bakiye ve borç sadeleştirme (saf Dart, kuruş cinsinden `int`) |
| `lib/features/*/` | Özellik başına `data/`, `domain/`, `presentation/` |
| `lib/l10n/` | `tr`, `en` ve `de` çeviri dosyaları |
| `functions/` | TypeScript Cloud Functions ve testleri |
| `hosting/public/` | Web sitesi, gizlilik politikası ve kullanım koşulları |
| `docs/` | Elle yapılacak adımlar, mağaza metinleri, README görselleri |
| `test_screenshots/` | Örnek veriyle mağaza görsellerini üretir |
| `tool/make_icons.py` | Uygulama simgesini ve açılış görselini çizer |

Ürün ve mimari kararların tamamı: [PLAN.md](../PLAN.md).

## Simge

Simgeyi değiştirdikten sonra:

```bash
python3 tool/make_icons.py
```

```bash
dart run flutter_launcher_icons && dart run flutter_native_splash:create
```

`flutter_launcher_icons` iOS projesinde `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS` ayarını yanlışlıkla değiştiriyor; komuttan sonra `ios/Runner.xcodeproj/project.pbxproj` dosyasındaki bu değişikliği geri al.
