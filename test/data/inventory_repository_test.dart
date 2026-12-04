import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:stok_demirbas_takip/core/database/app_database.dart';
import 'package:stok_demirbas_takip/data/repositories/inventory_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Directory databaseDirectory;
  late AppDatabase database;
  late InventoryRepository repository;

  setUp(() async {
    databaseDirectory = await Directory.systemTemp.createTemp('stok-repo-');
    database = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${databaseDirectory.path}\\inventory.db',
    );
    repository = InventoryRepository(database);
  });

  tearDown(() async {
    await database.close();
    await databaseDirectory.delete(recursive: true);
  });

  test(
    'stock receipts and issues are transactional and update dashboard',
    () async {
      final productId = await repository.createProduct(
        code: 'P-100',
        name: 'Test ürünü',
        unit: 'Adet',
        minStock: 3,
        purchasePriceMinor: 1250,
        initialQuantity: 10,
      );

      await repository.changeStock(
        productId: productId,
        type: 'issue_out',
        quantity: 4,
        unitPriceMinor: 1250,
        description: 'Kullanım',
      );

      var products = await repository.getProducts();
      expect(products.single.quantity, 6);
      expect((await repository.getDashboardSummary()).criticalProductCount, 0);

      await expectLater(
        repository.changeStock(
          productId: productId,
          type: 'issue_out',
          quantity: 7,
          unitPriceMinor: 1250,
        ),
        throwsA(isA<InsufficientStockException>()),
      );

      products = await repository.getProducts();
      expect(products.single.quantity, 6);
      expect((await repository.getRecentMovements()).length, 2);
    },
  );

  test(
    'zero quantity is critical even with a zero minimum threshold',
    () async {
      final productId = await repository.createProduct(
        code: 'P-ZERO',
        name: 'Sıfır stok',
        unit: 'Adet',
        minStock: 0,
        purchasePriceMinor: 0,
        initialQuantity: 0,
      );

      var summary = await repository.getDashboardSummary();
      expect(summary.criticalProductCount, 1);
      expect(summary.outOfStockCount, 1);
      expect((await repository.getProducts()).single.isCritical, isTrue);

      await repository.changeStock(
        productId: productId,
        type: 'purchase_in',
        quantity: 1,
        unitPriceMinor: 0,
      );
      summary = await repository.getDashboardSummary();
      expect(summary.criticalProductCount, 0);
      expect(summary.outOfStockCount, 0);
    },
  );

  test(
    'product and asset names and codes preserve Turkish characters',
    () async {
      final categoryId = await repository.createCategory(
        'İçecekler ve Gıdalar',
      );
      final productId = await repository.createProduct(
        code: 'ÜR-İĞÜŞÇÖı',
        name: 'Öğrenci İçin Şişe',
        unit: 'Adet',
        minStock: 1,
        purchasePriceMinor: 100,
        initialQuantity: 1,
        categoryId: categoryId,
      );
      await repository.createAsset(
        code: 'DM-İĞÜŞÇÖı',
        name: 'Öğretmen bilgisayarı',
        serialNumber: 'ŞĞİıÖÇÜ-01',
        purchasePriceMinor: 250000,
      );

      final product = (await repository.getProducts()).single;
      final asset = (await repository.getAssets()).single;
      expect(product.id, productId);
      expect(product.code, 'ÜR-İĞÜŞÇÖı');
      expect(product.name, 'Öğrenci İçin Şişe');
      expect(product.categoryName, 'İçecekler ve Gıdalar');
      expect(asset.code, 'DM-İĞÜŞÇÖı');
      expect(asset.name, 'Öğretmen bilgisayarı');
      expect(asset.serialNumber, 'ŞĞİıÖÇÜ-01');
    },
  );

  test('warehouse transfers keep both balances in sync', () async {
    final productId = await repository.createProduct(
      code: 'P-200',
      name: 'Transfer ürünü',
      unit: 'Kutu',
      minStock: 0,
      purchasePriceMinor: 0,
      initialQuantity: 12,
    );
    final db = await database.database;
    await db.insert('warehouses', {
      'id': 'warehouse-secondary',
      'code': 'SEC',
      'name': 'İkinci depo',
      'is_active': 1,
      'created_at': DateTime.now().toUtc().toIso8601String(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });

    await repository.transferStock(
      productId: productId,
      sourceWarehouseId: InventoryRepository.defaultWarehouseId,
      targetWarehouseId: 'warehouse-secondary',
      quantity: 5,
    );

    final balances = await db.query(
      'warehouse_stock',
      columns: ['warehouse_id', 'quantity'],
      where: 'product_id = ?',
      whereArgs: [productId],
    );
    expect(balances, hasLength(2));
    expect(
      balances.singleWhere(
        (row) => row['warehouse_id'] == InventoryRepository.defaultWarehouseId,
      )['quantity'],
      7,
    );
    expect(
      balances.singleWhere(
        (row) => row['warehouse_id'] == 'warehouse-secondary',
      )['quantity'],
      5,
    );
  });

  test(
    'product assignments support partial return and restore stock',
    () async {
      final employeeId = await repository.createEmployee(
        registrationNumber: 'E-01',
        firstName: 'Ada',
        lastName: 'Yılmaz',
      );
      final productId = await repository.createProduct(
        code: 'P-300',
        name: 'Zimmet ürünü',
        unit: 'Adet',
        minStock: 1,
        purchasePriceMinor: 500,
        initialQuantity: 10,
      );

      await repository.createAssignment(
        employeeId: employeeId,
        productId: productId,
        quantity: 4,
      );
      expect((await repository.getProducts()).single.quantity, 6);
      expect((await repository.getDashboardSummary()).activeAssignmentCount, 1);

      var assignment = (await repository.getAssignments()).single;
      final itemId = assignment['item_id']! as String;
      await repository.returnAssignmentItem(itemId: itemId, quantity: 2);

      assignment = (await repository.getAssignments()).single;
      expect(assignment['status'], 'partial');
      expect(assignment['remaining_quantity'], 2);
      expect((await repository.getProducts()).single.quantity, 8);

      await repository.returnAssignmentItem(itemId: itemId, quantity: 2);
      assignment = (await repository.getAssignments()).single;
      expect(assignment['status'], 'returned');
      expect((await repository.getProducts()).single.quantity, 10);
      expect((await repository.getDashboardSummary()).activeAssignmentCount, 0);
    },
  );

  test('asset assignment updates asset state and its history', () async {
    final employeeId = await repository.createEmployee(
      registrationNumber: 'E-02',
      firstName: 'Deniz',
      lastName: 'Kaya',
    );
    final assetId = await repository.createAsset(
      code: 'A-100',
      name: 'Test dizüstü',
      purchasePriceMinor: 150000,
    );

    await repository.createAssignment(
      employeeId: employeeId,
      assetId: assetId,
      quantity: 1,
    );
    var assets = await repository.getAssets();
    expect(assets.single.status, 'assigned');

    final assignment = (await repository.getAssignments()).single;
    await repository.returnAssignmentItem(
      itemId: assignment['item_id']! as String,
      quantity: 1,
    );
    assets = await repository.getAssets();
    expect(assets.single.status, 'in_stock');

    final assetMovements = await (await database.database).query(
      'asset_movements',
      where: 'asset_id = ?',
      whereArgs: [assetId],
    );
    expect(assetMovements, hasLength(3));
  });
}
