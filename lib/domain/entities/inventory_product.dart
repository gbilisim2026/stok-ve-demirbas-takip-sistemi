class InventoryProduct {
  const InventoryProduct({
    required this.id,
    required this.code,
    required this.name,
    required this.unit,
    required this.minStock,
    required this.purchasePriceMinor,
    required this.quantity,
    this.categoryName,
    this.barcode,
  });

  final String id;
  final String code;
  final String name;
  final String unit;
  final double minStock;
  final int purchasePriceMinor;
  final double quantity;
  final String? categoryName;
  final String? barcode;

  bool get isOutOfStock => quantity <= 0;
  bool get isCritical => isOutOfStock || quantity <= minStock;

  factory InventoryProduct.fromMap(Map<String, Object?> row) {
    return InventoryProduct(
      id: row['id']! as String,
      code: row['code']! as String,
      name: row['name']! as String,
      unit: row['unit']! as String,
      minStock: (row['min_stock'] as num).toDouble(),
      purchasePriceMinor: row['purchase_price_minor']! as int,
      quantity: (row['total_quantity'] as num?)?.toDouble() ?? 0,
      categoryName: row['category_name'] as String?,
      barcode: row['barcode'] as String?,
    );
  }
}

class InventoryCategory {
  const InventoryCategory({required this.id, required this.name});

  final String id;
  final String name;

  factory InventoryCategory.fromMap(Map<String, Object?> row) {
    return InventoryCategory(
      id: row['id']! as String,
      name: row['name']! as String,
    );
  }
}

class StockMovement {
  const StockMovement({
    required this.id,
    required this.productName,
    required this.type,
    required this.quantity,
    required this.previousQuantity,
    required this.nextQuantity,
    required this.occurredAt,
    this.warehouseName,
    this.description,
  });

  final String id;
  final String productName;
  final String type;
  final double quantity;
  final double previousQuantity;
  final double nextQuantity;
  final DateTime occurredAt;
  final String? warehouseName;
  final String? description;

  bool get isIncoming =>
      type.endsWith('_in') || type == 'count_surplus' || type == 'transfer';

  factory StockMovement.fromMap(Map<String, Object?> row) {
    return StockMovement(
      id: row['id']! as String,
      productName: row['product_name']! as String,
      type: row['movement_type']! as String,
      quantity: (row['quantity'] as num).toDouble(),
      previousQuantity:
          ((row['target_before'] ?? row['source_before']) as num?)
              ?.toDouble() ??
          0,
      nextQuantity:
          ((row['target_after'] ?? row['source_after']) as num?)?.toDouble() ??
          0,
      occurredAt: DateTime.parse(row['occurred_at']! as String),
      warehouseName: row['warehouse_name'] as String?,
      description: row['description'] as String?,
    );
  }
}

class DashboardSummary {
  const DashboardSummary({
    required this.productCount,
    required this.totalStock,
    required this.criticalProductCount,
    required this.outOfStockCount,
    required this.assetCount,
    required this.activeAssignmentCount,
  });

  final int productCount;
  final double totalStock;
  final int criticalProductCount;
  final int outOfStockCount;
  final int assetCount;
  final int activeAssignmentCount;

  factory DashboardSummary.fromMap(Map<String, Object?> row) {
    return DashboardSummary(
      productCount: row['product_count']! as int,
      totalStock: (row['total_stock'] as num).toDouble(),
      criticalProductCount: row['critical_count']! as int,
      outOfStockCount: row['out_of_stock_count']! as int,
      assetCount: row['asset_count']! as int,
      activeAssignmentCount: row['active_assignment_count']! as int,
    );
  }
}

class TrackedAsset {
  const TrackedAsset({
    required this.id,
    required this.code,
    required this.name,
    required this.status,
    required this.purchasePriceMinor,
    this.serialNumber,
    this.warrantyEndDate,
    this.warehouseName,
  });

  final String id;
  final String code;
  final String name;
  final String status;
  final int purchasePriceMinor;
  final String? serialNumber;
  final String? warrantyEndDate;
  final String? warehouseName;

  factory TrackedAsset.fromMap(Map<String, Object?> row) {
    return TrackedAsset(
      id: row['id']! as String,
      code: row['code']! as String,
      name: row['name']! as String,
      status: row['status']! as String,
      purchasePriceMinor: row['purchase_price_minor']! as int,
      serialNumber: row['serial_number'] as String?,
      warrantyEndDate: row['warranty_end_date'] as String?,
      warehouseName: row['warehouse_name'] as String?,
    );
  }
}
