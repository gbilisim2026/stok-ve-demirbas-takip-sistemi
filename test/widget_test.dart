import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:stok_demirbas_takip/application/app.dart';
import 'package:stok_demirbas_takip/application/inventory_providers.dart';
import 'package:stok_demirbas_takip/core/database/app_database.dart';
import 'package:stok_demirbas_takip/core/preferences/preferences_providers.dart';
import 'package:stok_demirbas_takip/data/repositories/inventory_repository.dart';
import 'package:stok_demirbas_takip/domain/entities/inventory_product.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late Directory databaseDirectory;
  late AppDatabase database;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    databaseDirectory = await Directory.systemTemp.createTemp('stok-widget-');
    database = AppDatabase(
      factory: databaseFactoryFfi,
      databasePath: '${databaseDirectory.path}\\widget.db',
    );
  });

  tearDown(() async {
    await database.close();
    await databaseDirectory.delete(recursive: true);
  });

  testWidgets('dashboard displays real SQLite summary and theme controls', (
    tester,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final summary = await tester.runAsync(
      () => InventoryRepository(database).getDashboardSummary(),
    );
    expect(summary?.productCount, 0);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          appDatabaseProvider.overrideWithValue(database),
          dashboardSummaryProvider.overrideWith((ref) async => summary!),
          recentMovementsProvider.overrideWith((ref) async => const []),
        ],
        child: const StockAssetApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Envanteriniz, kontrolünüzde.'), findsOneWidget);
    expect(find.text('Ürün çeşidi'), findsOneWidget);

    await tester.tap(find.byTooltip('Görünüm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Koyu tema'));
    await tester.pumpAndSettle();

    expect(preferences.getString('theme_mode'), 'dark');
  });

  testWidgets('dashboard counts zero stock as critical', (tester) async {
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          appDatabaseProvider.overrideWithValue(database),
          dashboardSummaryProvider.overrideWith(
            (ref) async => const DashboardSummary(
              productCount: 1,
              totalStock: 0,
              criticalProductCount: 1,
              outOfStockCount: 1,
              assetCount: 0,
              activeAssignmentCount: 0,
            ),
          ),
          recentMovementsProvider.overrideWith(
            (ref) async => const <StockMovement>[],
          ),
        ],
        child: const StockAssetApp(),
      ),
    );
    await tester.pumpAndSettle();

    for (final label in ['Kritik stok', 'Stokta yok']) {
      final metricCard = find.ancestor(
        of: find.text(label),
        matching: find.byType(Card),
      );
      expect(
        find.descendant(of: metricCard, matching: find.text('1')),
        findsOneWidget,
      );
    }
    expect(
      find.text(
        'Sıfır stoklu ürünler de kritik sayılır; “Stokta yok” ayrıca gösterilir.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'product and asset forms explain their purpose and insert Turkish characters',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final preferences = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(preferences),
            appDatabaseProvider.overrideWithValue(database),
            dashboardSummaryProvider.overrideWith(
              (ref) async => const DashboardSummary(
                productCount: 0,
                totalStock: 0,
                criticalProductCount: 0,
                outOfStockCount: 0,
                assetCount: 0,
                activeAssignmentCount: 0,
              ),
            ),
            recentMovementsProvider.overrideWith(
              (ref) async => const <StockMovement>[],
            ),
            categoriesProvider.overrideWith(
              (ref) async => const <InventoryCategory>[],
            ),
            productsProvider('')
                .overrideWith((ref) async => const <InventoryProduct>[]),
            assetsProvider.overrideWith((ref) async => const <TrackedAsset>[]),
          ],
          child: const StockAssetApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ürünler').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ürün ekle'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Adet ve depo bazında'), findsOneWidget);

      await _insertTurkishCharacter(tester, 1, 'Sise', 'ş');
      await tester.tap(find.text('İptal'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Demirbaş'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Demirbaş ekle'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Her varlık ayrı izlenir'), findsOneWidget);

      await _insertTurkishCharacter(tester, 1, 'Yazici', 'ı');
    },
  );
}

Future<void> _insertTurkishCharacter(
  WidgetTester tester,
  int fieldIndex,
  String initialText,
  String character,
) async {
  final field = find.byType(TextFormField).at(fieldIndex);
  await tester.ensureVisible(field);
  await tester.tap(field);
  await tester.enterText(field, initialText);
  await tester.tap(
    find.descendant(
      of: field,
      matching: find.byTooltip('Türkçe karakter ekle'),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text(character).last);
  await tester.pumpAndSettle();
  expect(
    tester.widget<TextFormField>(field).controller!.text,
    '$initialText$character',
  );
}
