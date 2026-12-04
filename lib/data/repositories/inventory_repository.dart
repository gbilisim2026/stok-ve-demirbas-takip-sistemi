import 'package:sqflite/sqflite.dart';

import '../../core/database/app_database.dart';
import '../../core/database/id_generator.dart';
import '../../domain/entities/inventory_product.dart';

class InsufficientStockException implements Exception {
  const InsufficientStockException();

  @override
  String toString() => 'Stok miktarı mevcut miktardan fazla olamaz.';
}

class InventoryRepository {
  InventoryRepository(this._database);

  static const defaultWarehouseId = 'warehouse-default';
  static const _incomingTypes = {
    'initial_in',
    'purchase_in',
    'return_in',
    'count_surplus',
    'correction_in',
  };
  static const _outgoingTypes = {
    'issue_out',
    'sale_out',
    'damage_out',
    'count_shortage',
    'correction_out',
  };

  final AppDatabase _database;

  Future<Database> get _db => _database.database;

  Future<String> get databasePath => _database.filePath;

  Future<List<InventoryCategory>> getCategories() async {
    final rows = await (await _db).query(
      'categories',
      columns: ['id', 'name'],
      where: 'is_active = 1 AND deleted_at IS NULL',
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map(InventoryCategory.fromMap).toList(growable: false);
  }

  Future<String> createCategory(String name) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Kategori adı boş olamaz.');
    }

    final id = newId();
    final now = _now();
    await (await _db).insert('categories', {
      'id': id,
      'name': trimmedName,
      'entity_type': 'product',
      'created_at': now,
      'updated_at': now,
    });
    return id;
  }

  Future<List<InventoryProduct>> getProducts({String search = ''}) async {
    final query = search.trim();
    final whereArgs = <Object?>[];
    var where = 'p.is_active = 1 AND p.deleted_at IS NULL';
    if (query.isNotEmpty) {
      where += ' AND (p.name LIKE ? OR p.code LIKE ? OR p.barcode LIKE ?)';
      final pattern = '%$query%';
      whereArgs.addAll([pattern, pattern, pattern]);
    }

    final rows = await (await _db).rawQuery('''
      SELECT p.*, c.name AS category_name,
             COALESCE(SUM(ws.quantity), 0) AS total_quantity
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      LEFT JOIN warehouse_stock ws ON ws.product_id = p.id
      WHERE $where
      GROUP BY p.id
      ORDER BY p.name COLLATE NOCASE
    ''', whereArgs);
    return rows.map(InventoryProduct.fromMap).toList(growable: false);
  }

  Future<String> createProduct({
    required String code,
    required String name,
    required String unit,
    required double minStock,
    required int purchasePriceMinor,
    required double initialQuantity,
    String? categoryId,
    String? barcode,
  }) async {
    _validateProduct(code, name, minStock, purchasePriceMinor, initialQuantity);
    final id = newId();
    final now = _now();
    final db = await _db;
    await db.transaction((txn) async {
      await txn.insert('products', {
        'id': id,
        'code': code.trim(),
        'name': name.trim(),
        'unit': unit.trim().isEmpty ? 'Adet' : unit.trim(),
        'category_id': categoryId,
        'barcode': _nullableTrimmed(barcode),
        'min_stock': minStock,
        'purchase_price_minor': purchasePriceMinor,
        'is_active': 1,
        'created_at': now,
        'updated_at': now,
      });
      if (initialQuantity > 0) {
        await _applyMovement(
          txn,
          productId: id,
          warehouseId: defaultWarehouseId,
          type: 'initial_in',
          quantity: initialQuantity,
          unitPriceMinor: purchasePriceMinor,
          description: 'İlk stok kaydı',
        );
      }
    });
    return id;
  }

  Future<void> updateProduct({
    required String id,
    required String code,
    required String name,
    required String unit,
    required double minStock,
    required int purchasePriceMinor,
    String? categoryId,
    String? barcode,
  }) async {
    _validateProduct(code, name, minStock, purchasePriceMinor, 0);
    await (await _db).update(
      'products',
      {
        'code': code.trim(),
        'name': name.trim(),
        'unit': unit.trim().isEmpty ? 'Adet' : unit.trim(),
        'category_id': categoryId,
        'barcode': _nullableTrimmed(barcode),
        'min_stock': minStock,
        'purchase_price_minor': purchasePriceMinor,
        'updated_at': _now(),
      },
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
  }

  Future<void> softDeleteProduct(String id) async {
    final now = _now();
    await (await _db).update(
      'products',
      {'is_active': 0, 'deleted_at': now, 'updated_at': now},
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
  }

  Future<void> changeStock({
    required String productId,
    required String type,
    required double quantity,
    required int unitPriceMinor,
    String? description,
    String warehouseId = defaultWarehouseId,
  }) async {
    if (!_incomingTypes.contains(type) && !_outgoingTypes.contains(type)) {
      throw ArgumentError.value(type, 'type', 'Geçersiz stok hareket türü.');
    }
    if (!quantity.isFinite || quantity <= 0) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'Miktar sıfırdan büyük olmalı.',
      );
    }
    if (unitPriceMinor < 0) {
      throw ArgumentError.value(unitPriceMinor, 'unitPriceMinor');
    }

    await (await _db).transaction((txn) async {
      await _applyMovement(
        txn,
        productId: productId,
        warehouseId: warehouseId,
        type: type,
        quantity: quantity,
        unitPriceMinor: unitPriceMinor,
        description: description,
      );
    });
  }

  Future<void> transferStock({
    required String productId,
    required String sourceWarehouseId,
    required String targetWarehouseId,
    required double quantity,
    String? description,
  }) async {
    if (sourceWarehouseId == targetWarehouseId) {
      throw ArgumentError('Kaynak ve hedef depo aynı olamaz.');
    }
    if (!quantity.isFinite || quantity <= 0) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'Miktar sıfırdan büyük olmalı.',
      );
    }

    final db = await _db;
    await db.transaction((txn) async {
      final sourceBefore = await _quantity(txn, productId, sourceWarehouseId);
      if (sourceBefore < quantity) {
        throw const InsufficientStockException();
      }
      final targetBefore = await _quantity(txn, productId, targetWarehouseId);
      final sourceAfter = sourceBefore - quantity;
      final targetAfter = targetBefore + quantity;
      final now = _now();
      await _setQuantity(txn, productId, sourceWarehouseId, sourceAfter, now);
      await _setQuantity(txn, productId, targetWarehouseId, targetAfter, now);
      await txn.insert('stock_movements', {
        'id': newId(),
        'product_id': productId,
        'movement_type': 'transfer',
        'quantity': quantity,
        'source_warehouse_id': sourceWarehouseId,
        'target_warehouse_id': targetWarehouseId,
        'source_before': sourceBefore,
        'source_after': sourceAfter,
        'target_before': targetBefore,
        'target_after': targetAfter,
        'description': _nullableTrimmed(description),
        'occurred_at': now,
      });
    });
  }

  Future<List<StockMovement>> getRecentMovements({int limit = 50}) async {
    final rows = await (await _db).rawQuery(
      '''
      SELECT m.*, p.name AS product_name, w.name AS warehouse_name
      FROM stock_movements m
      JOIN products p ON p.id = m.product_id
      LEFT JOIN warehouses w
        ON w.id = COALESCE(m.target_warehouse_id, m.source_warehouse_id)
      ORDER BY m.occurred_at DESC
      LIMIT ?
      ''',
      [limit],
    );
    return rows.map(StockMovement.fromMap).toList(growable: false);
  }

  Future<DashboardSummary> getDashboardSummary() async {
    final rows = await (await _db).rawQuery('''
      SELECT
        (SELECT COUNT(*) FROM products
          WHERE is_active = 1 AND deleted_at IS NULL) AS product_count,
        (SELECT COALESCE(SUM(quantity), 0) FROM warehouse_stock) AS total_stock,
        (SELECT COUNT(*) FROM (
          SELECT p.id, p.min_stock, COALESCE(SUM(ws.quantity), 0) AS total
          FROM products p
          LEFT JOIN warehouse_stock ws ON ws.product_id = p.id
          WHERE p.is_active = 1 AND p.deleted_at IS NULL
          GROUP BY p.id
          HAVING total <= p.min_stock OR total = 0
        )) AS critical_count,
        (SELECT COUNT(*) FROM (
          SELECT p.id, COALESCE(SUM(ws.quantity), 0) AS total
          FROM products p
          LEFT JOIN warehouse_stock ws ON ws.product_id = p.id
          WHERE p.is_active = 1 AND p.deleted_at IS NULL
          GROUP BY p.id HAVING total <= 0
        )) AS out_of_stock_count,
        (SELECT COUNT(*) FROM assets WHERE deleted_at IS NULL
          AND status NOT IN ('scrapped', 'inactive')) AS asset_count,
        (SELECT COUNT(*) FROM assignments WHERE status IN ('active', 'partial'))
          AS active_assignment_count
    ''');
    return DashboardSummary.fromMap(rows.single);
  }

  Future<List<Map<String, Object?>>> getWarehouses() async {
    return (await _db).rawQuery('''
      SELECT w.id, w.code, w.name, COALESCE(SUM(ws.quantity), 0) AS total_quantity
      FROM warehouses w
      LEFT JOIN warehouse_stock ws ON ws.warehouse_id = w.id
      WHERE w.is_active = 1 AND w.deleted_at IS NULL
      GROUP BY w.id
      ORDER BY w.name COLLATE NOCASE
    ''');
  }

  Future<String> createWarehouse({
    required String code,
    required String name,
    String? description,
    String? address,
  }) async {
    if (code.trim().isEmpty || name.trim().isEmpty) {
      throw ArgumentError('Depo kodu ve adı boş olamaz.');
    }
    final id = newId();
    final now = _now();
    await (await _db).insert('warehouses', {
      'id': id,
      'code': code.trim(),
      'name': name.trim(),
      'description': _nullableTrimmed(description),
      'address': _nullableTrimmed(address),
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    });
    return id;
  }

  Future<List<Map<String, Object?>>> getEmployees() async {
    return (await _db).query(
      'employees',
      where: 'is_active = 1 AND deleted_at IS NULL',
      orderBy: 'last_name COLLATE NOCASE, first_name COLLATE NOCASE',
    );
  }

  Future<String> createEmployee({
    required String registrationNumber,
    required String firstName,
    required String lastName,
    String? department,
    String? title,
  }) async {
    if (registrationNumber.trim().isEmpty ||
        firstName.trim().isEmpty ||
        lastName.trim().isEmpty) {
      throw ArgumentError('Sicil numarası, ad ve soyad zorunludur.');
    }
    final id = newId();
    final now = _now();
    await (await _db).insert('employees', {
      'id': id,
      'registration_number': registrationNumber.trim(),
      'first_name': firstName.trim(),
      'last_name': lastName.trim(),
      'department': _nullableTrimmed(department),
      'title': _nullableTrimmed(title),
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    });
    return id;
  }

  Future<List<Map<String, Object?>>> getAssignments() async {
    return (await _db).rawQuery('''
      SELECT a.id, a.assignment_number, a.assigned_at, a.planned_return_at,
             a.status, e.first_name, e.last_name,
             COUNT(ai.id) AS item_count,
             GROUP_CONCAT(COALESCE(p.name, asset.name), ', ') AS item_names,
             MIN(ai.id) AS item_id,
             COALESCE(SUM(ai.quantity - ai.returned_quantity), 0) AS remaining_quantity
      FROM assignments a
      JOIN employees e ON e.id = a.employee_id
      LEFT JOIN assignment_items ai ON ai.assignment_id = a.id
      LEFT JOIN products p ON p.id = ai.product_id
      LEFT JOIN assets asset ON asset.id = ai.asset_id
      GROUP BY a.id
      ORDER BY a.assigned_at DESC
    ''');
  }

  Future<String> createAssignment({
    required String employeeId,
    required double quantity,
    String? productId,
    String? assetId,
    String warehouseId = defaultWarehouseId,
    String? plannedReturnAt,
    String? description,
  }) async {
    if ((productId == null) == (assetId == null)) {
      throw ArgumentError('Bir ürün veya bir demirbaş seçilmelidir.');
    }
    if (!quantity.isFinite ||
        quantity <= 0 ||
        (assetId != null && quantity != 1)) {
      throw ArgumentError.value(quantity, 'quantity');
    }
    final id = newId();
    final itemId = newId();
    final now = _now();
    final number = 'Z-${DateTime.now().toUtc().microsecondsSinceEpoch}';

    await (await _db).transaction((txn) async {
      if (productId != null) {
        await _applyMovement(
          txn,
          productId: productId,
          warehouseId: warehouseId,
          type: 'issue_out',
          quantity: quantity,
          unitPriceMinor: 0,
          description: 'Zimmet teslimi $number',
        );
      } else {
        final assets = await txn.query(
          'assets',
          columns: ['status', 'warehouse_id', 'location'],
          where: 'id = ? AND deleted_at IS NULL',
          whereArgs: [assetId],
          limit: 1,
        );
        if (assets.isEmpty || assets.single['status'] != 'in_stock') {
          throw StateError('Demirbaş depoda değil veya bulunamadı.');
        }
        await txn.update(
          'assets',
          {
            'status': 'assigned',
            'responsible_employee_id': employeeId,
            'updated_at': now,
          },
          where: 'id = ?',
          whereArgs: [assetId],
        );
        await txn.insert('asset_movements', {
          'id': newId(),
          'asset_id': assetId,
          'movement_type': 'assigned',
          'from_warehouse_id': assets.single['warehouse_id'],
          'to_warehouse_id': assets.single['warehouse_id'],
          'employee_id': employeeId,
          'description': 'Zimmet teslimi $number',
          'occurred_at': now,
        });
      }

      await txn.insert('assignments', {
        'id': id,
        'assignment_number': number,
        'employee_id': employeeId,
        'assigned_at': now,
        'planned_return_at': plannedReturnAt,
        'status': 'active',
        'description': _nullableTrimmed(description),
      });
      await txn.insert('assignment_items', {
        'id': itemId,
        'assignment_id': id,
        'product_id': productId,
        'asset_id': assetId,
        'quantity': quantity,
        'returned_quantity': 0,
        'item_status': 'active',
        'description': _nullableTrimmed(description),
      });
    });
    return id;
  }

  Future<void> returnAssignmentItem({
    required String itemId,
    required double quantity,
    String warehouseId = defaultWarehouseId,
  }) async {
    if (!quantity.isFinite || quantity <= 0) {
      throw ArgumentError.value(quantity, 'quantity');
    }
    final db = await _db;
    await db.transaction((txn) async {
      final rows = await txn.rawQuery(
        '''
        SELECT ai.*, a.id AS assignment_id, a.status AS assignment_status
        FROM assignment_items ai
        JOIN assignments a ON a.id = ai.assignment_id
        WHERE ai.id = ?
        ''',
        [itemId],
      );
      if (rows.isEmpty || rows.single['assignment_status'] == 'returned') {
        throw StateError('Aktif zimmet kalemi bulunamadı.');
      }
      final item = rows.single;
      final assignedQuantity = (item['quantity'] as num).toDouble();
      final alreadyReturned = (item['returned_quantity'] as num).toDouble();
      if (alreadyReturned + quantity > assignedQuantity) {
        throw ArgumentError('İade miktarı kalan zimmet miktarını aşamaz.');
      }
      final productId = item['product_id'] as String?;
      final assetId = item['asset_id'] as String?;
      final now = _now();

      if (productId != null) {
        await _applyMovement(
          txn,
          productId: productId,
          warehouseId: warehouseId,
          type: 'return_in',
          quantity: quantity,
          unitPriceMinor: 0,
          description: 'Zimmet iadesi',
        );
      } else {
        if (quantity != 1 || alreadyReturned != 0) {
          throw ArgumentError('Demirbaş iadesi tek seferde yapılmalıdır.');
        }
        final asset = await txn.query(
          'assets',
          columns: ['warehouse_id', 'location'],
          where: 'id = ?',
          whereArgs: [assetId],
          limit: 1,
        );
        if (asset.isEmpty) throw StateError('Demirbaş bulunamadı.');
        await txn.update(
          'assets',
          {
            'status': 'in_stock',
            'responsible_employee_id': null,
            'updated_at': now,
          },
          where: 'id = ?',
          whereArgs: [assetId],
        );
        await txn.insert('asset_movements', {
          'id': newId(),
          'asset_id': assetId,
          'movement_type': 'returned',
          'from_warehouse_id': asset.single['warehouse_id'],
          'to_warehouse_id': asset.single['warehouse_id'],
          'description': 'Zimmet iadesi',
          'occurred_at': now,
        });
      }

      final totalReturned = alreadyReturned + quantity;
      await txn.update(
        'assignment_items',
        {
          'returned_quantity': totalReturned,
          'returned_at': now,
          'item_status': totalReturned == assignedQuantity
              ? 'returned'
              : 'partial',
        },
        where: 'id = ?',
        whereArgs: [itemId],
      );
      final totals = await txn.rawQuery(
        '''
        SELECT SUM(quantity) AS assigned, SUM(returned_quantity) AS returned
        FROM assignment_items
        WHERE assignment_id = ?
        ''',
        [item['assignment_id']],
      );
      final assigned = (totals.single['assigned'] as num).toDouble();
      final returned = (totals.single['returned'] as num).toDouble();
      await txn.update(
        'assignments',
        {
          'status': returned == assigned
              ? 'returned'
              : returned > 0
              ? 'partial'
              : 'active',
        },
        where: 'id = ?',
        whereArgs: [item['assignment_id']],
      );
    });
  }

  Future<List<TrackedAsset>> getAssets() async {
    final rows = await (await _db).rawQuery('''
      SELECT a.*, w.name AS warehouse_name
      FROM assets a
      LEFT JOIN warehouses w ON w.id = a.warehouse_id
      WHERE a.deleted_at IS NULL
      ORDER BY a.name COLLATE NOCASE
    ''');
    return rows.map(TrackedAsset.fromMap).toList(growable: false);
  }

  Future<String> createAsset({
    required String code,
    required String name,
    required int purchasePriceMinor,
    String? serialNumber,
    String? purchaseDate,
    String? warrantyEndDate,
    String? notes,
  }) async {
    if (code.trim().isEmpty || name.trim().isEmpty) {
      throw ArgumentError('Demirbaş kodu ve adı boş olamaz.');
    }
    if (purchasePriceMinor < 0) {
      throw ArgumentError.value(purchasePriceMinor, 'purchasePriceMinor');
    }

    final id = newId();
    final now = _now();
    await (await _db).transaction((txn) async {
      await txn.insert('assets', {
        'id': id,
        'code': code.trim(),
        'name': name.trim(),
        'serial_number': _nullableTrimmed(serialNumber),
        'qr_token': newId(),
        'purchase_date': purchaseDate,
        'purchase_price_minor': purchasePriceMinor,
        'warranty_end_date': warrantyEndDate,
        'warehouse_id': defaultWarehouseId,
        'status': 'in_stock',
        'notes': _nullableTrimmed(notes),
        'created_at': now,
        'updated_at': now,
      });
      await txn.insert('asset_movements', {
        'id': newId(),
        'asset_id': id,
        'movement_type': 'registered',
        'to_warehouse_id': defaultWarehouseId,
        'description': 'Demirbaş kaydı oluşturuldu',
        'occurred_at': now,
      });
    });
    return id;
  }

  Future<void> updateAssetStatus(String assetId, String status) async {
    const statuses = {
      'in_stock',
      'in_use',
      'assigned',
      'maintenance',
      'broken',
      'scrapped',
      'inactive',
    };
    if (!statuses.contains(status)) {
      throw ArgumentError.value(status, 'status', 'Geçersiz demirbaş durumu.');
    }

    final db = await _db;
    await db.transaction((txn) async {
      final assets = await txn.query(
        'assets',
        columns: ['status', 'warehouse_id', 'location'],
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [assetId],
        limit: 1,
      );
      if (assets.isEmpty) throw StateError('Demirbaş bulunamadı.');

      final row = assets.single;
      final now = _now();
      await txn.update(
        'assets',
        {'status': status, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [assetId],
      );
      await txn.insert('asset_movements', {
        'id': newId(),
        'asset_id': assetId,
        'movement_type': 'status_changed',
        'from_warehouse_id': row['warehouse_id'],
        'to_warehouse_id': row['warehouse_id'],
        'from_location': row['location'],
        'to_location': row['location'],
        'description': 'Durum: ${row['status']} → $status',
        'occurred_at': now,
      });
    });
  }

  Future<void> _applyMovement(
    DatabaseExecutor txn, {
    required String productId,
    required String warehouseId,
    required String type,
    required double quantity,
    required int unitPriceMinor,
    String? description,
  }) async {
    final before = await _quantity(txn, productId, warehouseId);
    final incoming = _incomingTypes.contains(type);
    if (!incoming && before < quantity) {
      throw const InsufficientStockException();
    }
    final after = incoming ? before + quantity : before - quantity;
    final now = _now();
    await _setQuantity(txn, productId, warehouseId, after, now);
    await txn.insert('stock_movements', {
      'id': newId(),
      'product_id': productId,
      'movement_type': type,
      'quantity': quantity,
      'unit_price_minor': unitPriceMinor,
      'total_minor': (quantity * unitPriceMinor).round(),
      'source_warehouse_id': incoming ? null : warehouseId,
      'target_warehouse_id': incoming ? warehouseId : null,
      'source_before': incoming ? null : before,
      'source_after': incoming ? null : after,
      'target_before': incoming ? before : null,
      'target_after': incoming ? after : null,
      'description': _nullableTrimmed(description),
      'occurred_at': now,
    });
  }

  Future<double> _quantity(
    DatabaseExecutor txn,
    String productId,
    String warehouseId,
  ) async {
    final rows = await txn.query(
      'warehouse_stock',
      columns: ['quantity'],
      where: 'product_id = ? AND warehouse_id = ?',
      whereArgs: [productId, warehouseId],
      limit: 1,
    );
    return rows.isEmpty ? 0 : (rows.single['quantity'] as num).toDouble();
  }

  Future<void> _setQuantity(
    DatabaseExecutor txn,
    String productId,
    String warehouseId,
    double quantity,
    String updatedAt,
  ) async {
    await txn.insert('warehouse_stock', {
      'product_id': productId,
      'warehouse_id': warehouseId,
      'quantity': quantity,
      'updated_at': updatedAt,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  void _validateProduct(
    String code,
    String name,
    double minStock,
    int purchasePriceMinor,
    double initialQuantity,
  ) {
    if (code.trim().isEmpty || name.trim().isEmpty) {
      throw ArgumentError('Ürün kodu ve adı boş olamaz.');
    }
    if (!minStock.isFinite || minStock < 0) {
      throw ArgumentError.value(minStock, 'minStock');
    }
    if (purchasePriceMinor < 0) {
      throw ArgumentError.value(purchasePriceMinor, 'purchasePriceMinor');
    }
    if (!initialQuantity.isFinite || initialQuantity < 0) {
      throw ArgumentError.value(initialQuantity, 'initialQuantity');
    }
  }

  String _now() => DateTime.now().toUtc().toIso8601String();

  String? _nullableTrimmed(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
