# Mimari ve SQLite tasarımı

## Çalışma ve katman modeli

Uygulama tamamen cihaz üzerinde çalışır. Ayrı bir HTTP backend'i veya sürekli
internet bağlantısı yoktur; SQLite veritabanı uygulama içi kalıcı depodur.

```text
Presentation (screens, widgets, forms)
        ↓
Application (Riverpod controllers/providers, use-case orchestration)
        ↓
Domain (entities, business rules, repository contracts)
        ↓
Data (repository implementations, SQLite datasource)
        ↓
Core (database, errors, routing, theme, utilities, platform services)
```

Ekranlar SQLite'a doğrudan erişmez. İşlem akışı ekran → use case/controller →
repository → datasource şeklindedir. Veritabanına yazan her repository metodu
hata durumunu sonucu olarak iletir; işlem gerektiren birden çok yazma SQLite
transaction içinde yapılır. Kritik stok/zimmet/devir güncellemeleri ile audit
kaydı aynı transaction'da oluşturulur.

## Proje modülleri

```text
lib/
  application/       # Uygulama kabuğu, providers, controllers, use cases
  core/
    database/        # SQLite açılışı, şema ve migration'lar
    errors/          # Ortak hata türleri ve eşleme
    preferences/     # SharedPreferences sağlayıcıları
    router/          # GoRouter
    services/        # Platform servisleri
    theme/           # Açık/koyu Material 3 temaları
  data/
    datasources/     # Yerel SQLite datasource'ları
    models/          # DB eşlemeleri
    repositories/    # Repository uygulamaları
  domain/
    entities/        # UI bağımsız iş varlıkları
    repositories/    # Repository arayüzleri
    usecases/        # Uygulama iş akışları
  presentation/
    screens/         # dashboard, products, stock, assets, assignments, ...
    widgets/
test/
  unit/
  widget/
  integration/
```

`sqflite`/`path` veritabanı katmanında kullanılır; tarayıcı, rapor, dosya,
bildirim ve görsel bağımlılıkları ilgili özellik aşamalarında eklenecektir.
Şema kaynağı [`database/schema.sql`](../database/schema.sql) dosyasıdır ve
SQLite veritabanı cihazın uygulama-özel veritabanı klasörüne açılır.

## ER ilişkileri

```text
categories 1 ── * categories (parent)
categories 1 ── * products
categories 1 ── * assets
suppliers  1 ── * products / assets
products   1 ── * warehouse_stock * ── 1 warehouses
products   1 ── * stock_movements
warehouses 1 ── * stock_movements (source / target)
assets     1 ── * asset_movements
employees 1 ── * assignments 1 ── * assignment_items
products/assets 1 ── * assignment_items (item türüne göre yalnız biri)
assets     1 ── * maintenance_records
warehouses 1 ── * inventory_counts 1 ── * inventory_count_items
products   1 ── * inventory_count_items
local_users 1 ── * audit_logs
```

## Tablolar ve önemli alanlar

Tüm birincil anahtarlar kararlı `TEXT` UUID değerleridir; tarih/zamanlar UTC
ISO-8601 metni olarak tutulur. Parasal değerler `REAL` değil, para biriminin
küçük biriminde `INTEGER` (ör. kuruş) saklanır. Metinsel not alanları boş
olabilir; kimlik, ilişki ve iş kuralı alanları uygun şekilde `NOT NULL` olur.

| Tablo | Alanlar ve ilişkiler |
|---|---|
| `categories` | `id`, `name`, `parent_id` → categories, `entity_type` (product/asset/both), `is_active`, `deleted_at`, timestamps |
| `suppliers` | `id`, `name`, `contact_name`, `phone`, `email`, `address`, `tax_number`, `is_active`, `deleted_at` |
| `warehouses` | `id`, unique `code`, `name`, `description`, `manager_employee_id` → employees, `address`, `is_active`, `deleted_at` |
| `products` | unique `code`, nullable unique `barcode`/`qr_token`, `name`, `category_id`, `brand`, `model`, `description`, `unit`, `min_stock`, `max_stock`, `purchase_price_minor`, `sale_price_minor`, `supplier_id`, `shelf_location`, `image_path`, `is_active`, `deleted_at`, timestamps |
| `warehouse_stock` | `product_id`, `warehouse_id`, `quantity`; composite PK `(product_id, warehouse_id)`, `CHECK(quantity >= 0)` |
| `stock_movements` | `id`, `product_id`, `movement_type`, positive `quantity`, `unit_price_minor`, `total_minor`, `source_warehouse_id`, `target_warehouse_id`, before/after quantity snapshots for source and target, `description`, `related_person`, `occurred_at`, `reversal_of_id` → stock_movements, `created_by` → local_users |
| `assets` | unique `code`, nullable unique `serial_number`, `barcode`, `qr_token`, `name`, `category_id`, `brand`, `model`, `description`, `image_path`, `purchase_date`, `purchase_price_minor`, `supplier_id`, warranty dates, `warehouse_id`, `location`, `status`, `responsible_employee_id`, `depreciation_months`, `notes`, `deleted_at`, timestamps |
| `asset_movements` | `id`, `asset_id`, `movement_type`, `from_warehouse_id`, `to_warehouse_id`, from/to location, `employee_id`, `description`, `occurred_at`, `created_by` |
| `employees` | unique `registration_number`, `first_name`, `last_name`, `department`, `title`, `phone`, `email`, `hire_date`, `is_active`, `deleted_at` |
| `assignments` | unique `assignment_number`, `employee_id`, `assigned_at`, `delivered_by`, `received_by`, `description`, `planned_return_at`, `status`, `created_by` |
| `assignment_items` | `id`, `assignment_id`, nullable `product_id`/`asset_id` (exactly one), `quantity`, `returned_quantity`, `returned_at`, item status and description |
| `maintenance_records` | `id`, `asset_id`, `maintenance_type`, `scheduled_at`, `completed_at`, `cost_minor`, `description`, `status`, `created_by` |
| `inventory_counts` | `id`, unique `count_number`, `warehouse_id`, `status`, `started_at`, `completed_at`, `approved_at`, `approved_by`, `notes` |
| `inventory_count_items` | `id`, `inventory_count_id`, `product_id`, `system_quantity`, nullable `counted_quantity`, generated/maintained `difference`, `scanned_at`; unique `(inventory_count_id, product_id)` |
| `notifications` | `id`, `type`, `title`, `message`, `related_entity_type`, `related_entity_id`, `scheduled_at`, `read_at`, `created_at` |
| `app_settings` | `key` primary key, `value`, `updated_at` |
| `local_users` | `id`, unique `username`, `password_hash`, `password_salt`, `password_algorithm`, `role`, `is_active`, `created_at`, `updated_at` |
| `audit_logs` | `id`, `user_id`, `action`, `entity_type`, `entity_id`, non-sensitive `summary`, `occurred_at` |

### Türetilen stok miktarı

Ürünün toplam stoğu `SUM(warehouse_stock.quantity)` sorgusuyla; depo stoğu ise
ilgili `(product_id, warehouse_id)` satırından bulunur. Ürün tablosunda ikinci
bir güncellenebilir toplam-stok alanı tutulmaz; böylece depo toplamı ile ürün
toplamının ayrışması önlenir. Kritik stok ve stokta yok filtreleri bu
toplamlardan hesaplanır.

### Kısıtlar ve indeksler

- Foreign key'ler etkinleştirilir (`PRAGMA foreign_keys = ON`).
- Stok miktarı negatif olamaz; hareket miktarı pozitif olmalıdır.
- Zimmet kaleminde `product_id` ve `asset_id` alanlarından tam olarak biri dolu
  olmalı; `0 <= returned_quantity <= quantity` olmalıdır.
- Depo transferi hem kaynak çıkışını hem hedef girişini tek transaction içinde
  günceller. Kaynak yeterli değilse hiçbir değişiklik commit edilmez.
- Onaylanmamış envanter sayımı stoğu değiştirmez. Onay, fark hareketlerini ve
  sayım durumunu tek transaction'da kaydeder.
- Hareket/sayım/audit geçmişi fiziksel olarak silinmez. Ürün, demirbaş ve
  personel için uygun tablolarda soft-delete veya pasife alma uygulanır.
- Benzersiz iş kodları ve barkod/QR değerlerine unique constraint/index
  uygulanır; nullable barkodlar birden fazla kayıtta boş kalabilir.
- İndeksler: tüm FK alanları; `products(code)`, `products(barcode)`,
  `products(category_id, is_active)`, `stock_movements(product_id, occurred_at)`,
  `stock_movements(movement_type, occurred_at)`, `warehouse_stock(warehouse_id)`,
  `assets(code)`, `assets(warranty_end_date)`, `assignments(employee_id, status)`,
  `assignment_items(asset_id)`, `assignment_items(product_id)`,
  `inventory_counts(warehouse_id, status)`, `notifications(read_at, scheduled_at)`.

## Migration, transaction, hata ve arşivleme kuralları

Şema `PRAGMA user_version` ile sürümlenir. Veritabanı açılırken her sürüm
artırımı sıralı ve transaction içinde çalışır; başarısız migration rollback
edilir ve uygulamaya açık hata iletilir. İlk migration tabloları, foreign key
kurallarını ve indeksleri oluşturur; sonraki migration'lar eski veriyi koruyan
forward-only değişiklikler ekler. Veritabanı dosyası `path_provider` ile
platformun uygulama veri klasöründe saklanır.

Stok düzeltmeleri ve hatalı hareketlerin telafisi geçmiş kaydı silmek yerine
orijinal harekete bağlanan ters hareketle yapılır. Parola düz metin olarak
saklanmaz; seçilen parola türetme algoritmasının adı, tuzu ve çıktısı saklanır.
Uygulama sırları varsa platform güvenli depolamasında tutulur; hassas değerler
audit/log kayıtlarına yazılmaz.
