import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/app_database.dart';
import '../data/repositories/inventory_repository.dart';
import '../domain/entities/inventory_product.dart';

final appDatabaseProvider = Provider<AppDatabase>(
  (ref) => AppDatabase.instance,
);

final inventoryRepositoryProvider = Provider<InventoryRepository>(
  (ref) => InventoryRepository(ref.watch(appDatabaseProvider)),
);

final productsProvider = FutureProvider.family<List<InventoryProduct>, String>((
  ref,
  search,
) {
  return ref.watch(inventoryRepositoryProvider).getProducts(search: search);
});

final categoriesProvider = FutureProvider<List<InventoryCategory>>((ref) {
  return ref.watch(inventoryRepositoryProvider).getCategories();
});

final dashboardSummaryProvider = FutureProvider<DashboardSummary>((ref) {
  return ref.watch(inventoryRepositoryProvider).getDashboardSummary();
});

final recentMovementsProvider = FutureProvider<List<StockMovement>>((ref) {
  return ref.watch(inventoryRepositoryProvider).getRecentMovements(limit: 8);
});

final assetsProvider = FutureProvider<List<TrackedAsset>>((ref) {
  return ref.watch(inventoryRepositoryProvider).getAssets();
});

final warehousesProvider = FutureProvider<List<Map<String, Object?>>>((ref) {
  return ref.watch(inventoryRepositoryProvider).getWarehouses();
});

final employeesProvider = FutureProvider<List<Map<String, Object?>>>((ref) {
  return ref.watch(inventoryRepositoryProvider).getEmployees();
});

final assignmentsProvider = FutureProvider<List<Map<String, Object?>>>((ref) {
  return ref.watch(inventoryRepositoryProvider).getAssignments();
});
