# Akıllı Stok ve Demirbaş Takip Sistemi

Flutter ve Dart ile Android ve iOS için geliştirilen, çevrimdışı çalışan yerel
envanter uygulaması. İş kuralları ve veriler cihazda çalışır; merkezi bir
backend sunucusu veya internet bağlantısı gerekmez. SQLite, uygulama içine
gömülü veri katmanı olarak kullanılır.

## Geliştirme ortamı

- Flutter stable (bu temel kurulum Flutter 3.50.1 / Dart 3.14.0 ile oluşturuldu)
- Android SDK ve JDK 17 (Android derlemesi için)
- macOS ve Xcode (iOS derlemesi için)

Projeyi çalıştırmak ve test etmek için:

```shell
flutter pub get
flutter run
flutter test
```

## Çalışan özellikler

- Android ve iOS Flutter proje iskeleti
- Riverpod ile uygulama sağlayıcıları
- Sistem/açık/koyu tema seçimi ve SharedPreferences ile kalıcı kullanıcı tercihi
- Material 3 arayüz ve responsive navigasyon
- Sürüm numarası bulunan SQLite şeması; yabancı anahtarlar, kontroller ve indeksler
- Ürün ve kategori kayıtları, düzenleme, arama ve güvenli pasife alma
- İşlem geçmişini saklayan, transaction tabanlı stok girişi ve çıkışı
- Negatif stok engeli ve çoklu depo bakiyesi/transferi
- Demirbaş kaydı, durum değişimi ve demirbaş hareket geçmişi
- Personel kaydı, ürün/demirbaş zimmeti ve kısmi iade akışı
- Gerçek SQLite verisinden hesaplanan dashboard metrikleri
- SQLite FFI birim testleri ve dashboard widget testi
- Katmanlı klasör yapısı ve veritabanı tasarım belgesi

SQLite sunucusu ayrıca kurulmaz. Android/iOS'ta dosya, uygulamanın özel yerel
veri alanındaki `stok_demirbas.db` dosyasıdır. İlk çalıştırmada `Ana Depo` ve
`Genel` kategorisi oluşturulur.

## Kullanım ayrımı

- **Stoklu ürün:** miktarı depolara göre artıp azalan sarf/ticari kalemdir
  (toner, kablo, temizlik malzemesi). Stok girişi, çıkışı ve depo transferi
  yapılır.
- **Demirbaş:** her biri tekil kod/seri numarasıyla izlenen uzun ömürlü
  varlıktır (bilgisayar, yazıcı, masa). Adet stoğu tutulmaz; durum, konum,
  garanti ve zimmet geçmişi izlenir.

Ürün ve demirbaş adları/kodları Türkçe karakterleri destekler. Formdaki dil
simge menüsünden Türkçe harf eklenebilir; böylece klavyede Türkçe düzeni
bulunmasa da giriş yapılabilir. Stok miktarı sıfır olan aktif ürünler, minimum
stok eşiği sıfır olsa da kritik stokta sayılır; bu sayı ayrıca “Stokta yok”
göstergesinde de yer alır.

## VS Code SQLite Explorer

`alexcvzz.vscode-sqlite` eklentisini kurun. Emülatörde **debug** uygulaması
çalışırken VS Code'da `Terminal > Run Task > SQLite: copy emulator database to
workspace` görevini çalıştırın. Bu, uygulamanın özel alanındaki SQLite
dosyasını `database/emulator-stok.db` dosyasına kopyalar; `.db` dosyası
Explorer'da görünür. SQLite Explorer görünümünde `Open Database` ile bu dosyayı
seçerek tabloları inceleyebilirsiniz. Bu dosya cihazdaki
veritabanının anlık kopyasıdır; uygulamadaki sonraki işlemler kopyayı kendiliğinden
güncellemez. Android uygulama sandbox'ı nedeniyle görev yalnızca debug
kurulumunda `run-as` ile erişebilir.

## Mimari ve veritabanı

Katmanlar, ilişki şeması, önemli alanlar, bütünlük kuralları ve migration planı
[docs/architecture.md](docs/architecture.md) dosyasındadır.

## Yol haritası

1. Flutter kurulumu, bağımlılıklar, tema ve temel mimari — tamamlandı
2. SQLite şeması, ürün/stok CRUD, dashboard, demirbaş temel işlemleri ve
   çoklu depo transferi — ilk çalışan yerel akış tamamlandı
3. Barkod ve QR
4. Envanter sayımı
5. PDF, Excel ve raporlama
6. Yerel analiz ve bildirimler
7. Yedekleme, geri yükleme ve kullanıcı güvenliği
8. Kalan testler ve performans iyileştirmeleri
