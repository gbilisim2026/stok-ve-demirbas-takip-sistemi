import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../application/inventory_providers.dart';
import '../../../core/preferences/preferences_providers.dart';
import '../../../domain/entities/inventory_product.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  var _selectedIndex = 0;

  static const _titles = [
    'Ana Sayfa',
    'Ürünler',
    'Demirbaşlar',
    'Zimmetler',
    'Diğer',
  ];

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final pages = [
      _DashboardHome(onSeeMovements: () => setState(() => _selectedIndex = 4)),
      const _ProductsPage(),
      const _AssetsPage(),
      const _AssignmentsPage(),
      const _MorePage(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
        actions: [
          PopupMenuButton<ThemeMode>(
            tooltip: 'Görünüm',
            initialValue: themeMode,
            onSelected: ref.read(themeModeProvider.notifier).setThemeMode,
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: ThemeMode.system,
                child: Text('Sistem görünümü'),
              ),
              PopupMenuItem(value: ThemeMode.light, child: Text('Açık tema')),
              PopupMenuItem(value: ThemeMode.dark, child: Text('Koyu tema')),
            ],
            icon: const Icon(Icons.brightness_6_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(child: pages[_selectedIndex]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Ana Sayfa',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Ürünler',
          ),
          NavigationDestination(
            icon: Icon(Icons.devices_other_outlined),
            selectedIcon: Icon(Icons.devices_other),
            label: 'Demirbaş',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_ind_outlined),
            label: 'Zimmet',
          ),
          NavigationDestination(icon: Icon(Icons.more_horiz), label: 'Diğer'),
        ],
      ),
    );
  }
}

class _DashboardHome extends ConsumerWidget {
  const _DashboardHome({required this.onSeeMovements});

  final VoidCallback onSeeMovements;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(dashboardSummaryProvider);
    final movements = ref.watch(recentMovementsProvider);
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(dashboardSummaryProvider);
        ref.invalidate(recentMovementsProvider);
        ref.invalidate(productsProvider(''));
        await Future.wait([
          ref.read(dashboardSummaryProvider.future),
          ref.read(recentMovementsProvider.future),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          Text(
            'Envanteriniz, kontrolünüzde.',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Çevrimdışı çalışır. Kayıtlarınız bu cihazda saklanır.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          summary.when(
            loading: () => const LinearProgressIndicator(),
            error: (error, stack) => _ErrorPanel(
              message: 'Özet bilgileri yüklenemedi: $error',
              onRetry: () => ref.invalidate(dashboardSummaryProvider),
            ),
            data: (value) => GridView.count(
              crossAxisCount: MediaQuery.sizeOf(context).width > 650 ? 4 : 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.45,
              children: [
                _MetricCard(
                  label: 'Ürün çeşidi',
                  value: '${value.productCount}',
                  icon: Icons.inventory_2_outlined,
                  color: theme.colorScheme.primary,
                ),
                _MetricCard(
                  label: 'Toplam stok',
                  value: _formatQuantity(value.totalStock),
                  icon: Icons.stacked_bar_chart,
                  color: const Color(0xFF25866D),
                ),
                _MetricCard(
                  label: 'Kritik stok',
                  value: '${value.criticalProductCount}',
                  icon: Icons.warning_amber_rounded,
                  color: const Color(0xFFE7952D),
                ),
                _MetricCard(
                  label: 'Stokta yok',
                  value: '${value.outOfStockCount}',
                  icon: Icons.remove_shopping_cart_outlined,
                  color: const Color(0xFFCC5C5C),
                ),
                _MetricCard(
                  label: 'Demirbaş',
                  value: '${value.assetCount}',
                  icon: Icons.devices_other_outlined,
                  color: theme.colorScheme.tertiary,
                ),
                _MetricCard(
                  label: 'Aktif zimmet',
                  value: '${value.activeAssignmentCount}',
                  icon: Icons.assignment_ind_outlined,
                  color: const Color(0xFF7861B2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Sıfır stoklu ürünler de kritik sayılır; “Stokta yok” ayrıca gösterilir.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Hızlı işlemler',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _QuickAction(
                icon: Icons.add_box_outlined,
                label: 'Stoklu ürün ekle',
                onTap: () => _openProductEditor(context, ref),
              ),
              _QuickAction(
                icon: Icons.south_west,
                label: 'Stok girişi',
                onTap: () => _showProductPicker(context, ref, incoming: true),
              ),
              _QuickAction(
                icon: Icons.north_east,
                label: 'Stok çıkışı',
                onTap: () => _showProductPicker(context, ref, incoming: false),
              ),
              _QuickAction(
                icon: Icons.compare_arrows,
                label: 'Depo transferi',
                onTap: () => _showProductPicker(
                  context,
                  ref,
                  incoming: false,
                  transfer: true,
                ),
              ),
              _QuickAction(
                icon: Icons.add_business_outlined,
                label: 'Tekil demirbaş ekle',
                onTap: () => _openAssetEditor(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Son stok hareketleri',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: onSeeMovements,
                child: const Text('Tümünü gör'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          movements.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (error, stack) => _ErrorPanel(
              message: 'Hareket geçmişi yüklenemedi: $error',
              onRetry: () => ref.invalidate(recentMovementsProvider),
            ),
            data: (items) => items.isEmpty
                ? const _EmptyPanel(
                    icon: Icons.swap_vert_circle_outlined,
                    title: 'Henüz stok hareketi yok',
                    message: 'Ürün oluşturup ilk stok girişinizi kaydedin.',
                  )
                : Column(
                    children: items
                        .map((item) => _MovementTile(movement: item))
                        .toList(),
                  ),
          ),
          const SizedBox(height: 24),
          const _DatabaseInfoCard(),
        ],
      ),
    );
  }
}

class _ProductsPage extends ConsumerStatefulWidget {
  const _ProductsPage();

  @override
  ConsumerState<_ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends ConsumerState<_ProductsPage> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  String _search = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider(_search));
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: _ModuleInfoCard(
            icon: Icons.inventory_2_outlined,
            title: 'Stoklu ürün',
            description:
                'Miktarı depolarda izlenen, giriş ve çıkışı yapılan sarf veya '
                'ticari kalemlerdir. Örnek: toner, kablo, temizlik malzemesi.',
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    _debounce?.cancel();
                    _debounce = Timer(const Duration(milliseconds: 300), () {
                      if (mounted) setState(() => _search = value.trim());
                    });
                  },
                  decoration: const InputDecoration(
                    hintText: 'Ürün adı, kodu veya barkodu ara',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                tooltip: 'Ürün ekle',
                onPressed: () => _openProductEditor(context, ref),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        Expanded(
          child: products.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) => _ErrorPanel(
              message: 'Ürünler yüklenemedi: $error',
              onRetry: () => ref.invalidate(productsProvider(_search)),
            ),
            data: (items) => items.isEmpty
                ? const _EmptyPanel(
                    icon: Icons.inventory_2_outlined,
                    title: 'Ürün bulunamadı',
                    message: 'Aramanızı değiştirin veya yeni ürün ekleyin.',
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(productsProvider(_search));
                      await ref.read(productsProvider(_search).future);
                    },
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) =>
                          _ProductCard(product: items[index]),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _ProductCard extends ConsumerWidget {
  const _ProductCard({required this.product});

  final InventoryProduct product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final color = product.isOutOfStock
        ? theme.colorScheme.error
        : product.isCritical
        ? const Color(0xFFE7952D)
        : theme.colorScheme.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.1),
                  foregroundColor: color,
                  child: const Icon(Icons.inventory_2_outlined),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${product.code}  ·  ${product.categoryName ?? 'Kategorisiz'}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (action) async {
                    if (action == 'edit') {
                      await _openProductEditor(context, ref, product: product);
                    } else if (action == 'delete') {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Ürün pasife alınsın mı?'),
                          content: Text(
                            '${product.name} listeden gizlenir. Hareket geçmişi korunur.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Vazgeç'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Pasife al'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        await ref
                            .read(inventoryRepositoryProvider)
                            .softDeleteProduct(product.id);
                        _refreshInventory(ref);
                      }
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('Düzenle')),
                    PopupMenuItem(value: 'delete', child: Text('Pasife al')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  '${_formatQuantity(product.quantity)} ${product.unit}',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const Spacer(),
                if (product.isCritical)
                  Chip(
                    avatar: Icon(
                      product.isOutOfStock
                          ? Icons.error_outline
                          : Icons.warning_amber_rounded,
                      size: 16,
                    ),
                    label: Text(
                      product.isOutOfStock ? 'Stokta yok' : 'Kritik seviye',
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            Text(
              'Minimum stok: ${_formatQuantity(product.minStock)} ${product.unit}'
              '${product.barcode == null ? '' : '  ·  Barkod: ${product.barcode}'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _showStockDialog(
                    context,
                    ref,
                    product: product,
                    incoming: true,
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Giriş'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _showStockDialog(
                    context,
                    ref,
                    product: product,
                    incoming: false,
                  ),
                  icon: const Icon(Icons.remove, size: 18),
                  label: const Text('Çıkış'),
                ),
                OutlinedButton.icon(
                  onPressed: () =>
                      _showTransferDialog(context, ref, product: product),
                  icon: const Icon(Icons.compare_arrows, size: 18),
                  label: const Text('Transfer'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AssetsPage extends ConsumerWidget {
  const _AssetsPage();

  static const _statusLabels = {
    'in_stock': 'Depoda',
    'in_use': 'Kullanımda',
    'assigned': 'Zimmetli',
    'maintenance': 'Bakımda',
    'broken': 'Arızalı',
    'scrapped': 'Hurdaya ayrılmış',
    'inactive': 'Pasif',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assets = ref.watch(assetsProvider);
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: _ModuleInfoCard(
            icon: Icons.devices_other_outlined,
            title: 'Tekil demirbaş',
            description:
                'Her varlık adet stoğu gibi değil; kendi kodu/seri numarası, '
                'durumu, lokasyonu ve zimmet geçmişiyle takip edilir. Örnek: '
                'bilgisayar, yazıcı, masa.',
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Demirbaş envanteri',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton.filled(
                tooltip: 'Demirbaş ekle',
                onPressed: () => _openAssetEditor(context, ref),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        Expanded(
          child: assets.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) => _ErrorPanel(
              message: 'Demirbaşlar yüklenemedi: $error',
              onRetry: () => ref.invalidate(assetsProvider),
            ),
            data: (items) => items.isEmpty
                ? const _EmptyPanel(
                    icon: Icons.devices_other_outlined,
                    title: 'Henüz demirbaş eklenmedi',
                    message:
                        'Makine, cihaz ve varlıklarınızı burada takip edin.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final asset = items[index];
                      return Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(14),
                          leading: const CircleAvatar(
                            child: Icon(Icons.devices_other_outlined),
                          ),
                          title: Text(
                            asset.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(
                              '${asset.code} · ${_statusLabels[asset.status] ?? asset.status}'
                              '${asset.serialNumber == null ? '' : '\nSeri: ${asset.serialNumber}'}'
                              '${asset.warrantyEndDate == null ? '' : '\nGaranti bitişi: ${asset.warrantyEndDate}'}',
                            ),
                          ),
                          isThreeLine:
                              asset.serialNumber != null ||
                              asset.warrantyEndDate != null,
                          trailing: PopupMenuButton<String>(
                            tooltip: 'Durumu değiştir',
                            onSelected: (status) async {
                              await ref
                                  .read(inventoryRepositoryProvider)
                                  .updateAssetStatus(asset.id, status);
                              ref.invalidate(assetsProvider);
                            },
                            itemBuilder: (context) => _statusLabels.entries
                                .map(
                                  (entry) => PopupMenuItem(
                                    value: entry.key,
                                    child: Text(entry.value),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

class _MovementsPage extends ConsumerWidget {
  const _MovementsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movements = ref.watch(recentMovementsProvider);
    return movements.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => _ErrorPanel(
        message: 'Hareket geçmişi yüklenemedi: $error',
        onRetry: () => ref.invalidate(recentMovementsProvider),
      ),
      data: (items) => items.isEmpty
          ? const _EmptyPanel(
              icon: Icons.history,
              title: 'Hareket yok',
              message:
                  'Kaydedilen stok giriş ve çıkışları burada görüntülenir.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) =>
                  _MovementTile(movement: items[index]),
            ),
    );
  }
}

class _AssignmentsPage extends ConsumerWidget {
  const _AssignmentsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assignments = ref.watch(assignmentsProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Personel zimmetleri',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Personel ekle',
                onPressed: () async {
                  final saved = await showDialog<bool>(
                    context: context,
                    builder: (_) => const _EmployeeEditor(),
                  );
                  if (saved == true) ref.invalidate(employeesProvider);
                },
                icon: const Icon(Icons.person_add_alt_1_outlined),
              ),
              IconButton.filled(
                tooltip: 'Zimmet oluştur',
                onPressed: () async {
                  final saved = await showDialog<bool>(
                    context: context,
                    builder: (_) => const _AssignmentEditor(),
                  );
                  if (saved == true) {
                    ref.invalidate(assignmentsProvider);
                    ref.invalidate(employeesProvider);
                    _refreshInventory(ref);
                  }
                },
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        Expanded(
          child: assignments.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) => _ErrorPanel(
              message: 'Zimmetler yüklenemedi: $error',
              onRetry: () => ref.invalidate(assignmentsProvider),
            ),
            data: (items) => items.isEmpty
                ? const _EmptyPanel(
                    icon: Icons.assignment_ind_outlined,
                    title: 'Aktif zimmet yok',
                    message: 'Personel ekleyin ve ürün veya demirbaş zimmeti oluşturun.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final assignment = items[index];
                      final status = assignment['status']! as String;
                      final itemId = assignment['item_id'] as String?;
                      final remaining =
                          (assignment['remaining_quantity'] as num).toDouble();
                      final statusLabel = switch (status) {
                        'active' => 'Aktif',
                        'partial' => 'Kısmi iade',
                        'returned' => 'İade edildi',
                        'lost' => 'Kayıp',
                        'damaged' => 'Hasarlı',
                        _ => status,
                      };
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: ListTile(
                            title: Text(
                              '${assignment['first_name']} ${assignment['last_name']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${assignment['assignment_number']} · ${assignment['item_names'] ?? 'Kalem yok'}\n'
                              '$statusLabel · ${_formatDate(DateTime.parse(assignment['assigned_at']! as String).toLocal())}'
                              '${assignment['planned_return_at'] == null ? '' : '\nİade planı: ${assignment['planned_return_at']}'}',
                            ),
                            isThreeLine: true,
                            trailing:
                                status == 'returned' ||
                                    itemId == null ||
                                    remaining <= 0
                                ? null
                                : IconButton(
                                    tooltip: 'İade al',
                                    onPressed: () => _returnAssignment(
                                      context,
                                      ref,
                                      itemId: itemId,
                                      remaining: remaining,
                                    ),
                                    icon: const Icon(Icons.assignment_return),
                                  ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

class _EmployeeEditor extends ConsumerStatefulWidget {
  const _EmployeeEditor();

  @override
  ConsumerState<_EmployeeEditor> createState() => _EmployeeEditorState();
}

class _EmployeeEditorState extends ConsumerState<_EmployeeEditor> {
  final _formKey = GlobalKey<FormState>();
  final _registration = TextEditingController();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _department = TextEditingController();
  final _title = TextEditingController();
  var _saving = false;

  @override
  void dispose() {
    _registration.dispose();
    _firstName.dispose();
    _lastName.dispose();
    _department.dispose();
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Personel ekle'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _employeeField(
                  _registration,
                  'Sicil numarası',
                  requiredField: true,
                ),
                _employeeField(_firstName, 'Ad', requiredField: true),
                _employeeField(_lastName, 'Soyad', requiredField: true),
                _employeeField(_department, 'Departman'),
                _employeeField(_title, 'Unvan'),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('İptal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Kaydet'),
        ),
      ],
    );
  }

  Widget _employeeField(
    TextEditingController controller,
    String label, {
    bool requiredField = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(labelText: label),
        validator: requiredField ? _requiredValidator : null,
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(inventoryRepositoryProvider)
          .createEmployee(
            registrationNumber: _registration.text,
            firstName: _firstName.text,
            lastName: _lastName.text,
            department: _department.text,
            title: _title.text,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Personel kaydedilemedi: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _AssignmentEditor extends ConsumerStatefulWidget {
  const _AssignmentEditor();

  @override
  ConsumerState<_AssignmentEditor> createState() => _AssignmentEditorState();
}

class _AssignmentEditorState extends ConsumerState<_AssignmentEditor> {
  final _formKey = GlobalKey<FormState>();
  final _quantity = TextEditingController(text: '1');
  final _returnDate = TextEditingController();
  final _description = TextEditingController();
  String? _employeeId;
  String? _itemId;
  var _isAsset = false;
  var _saving = false;

  @override
  void dispose() {
    _quantity.dispose();
    _returnDate.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final employees = ref.watch(employeesProvider);
    final products = ref.watch(productsProvider(''));
    final assets = ref.watch(assetsProvider);
    return AlertDialog(
      title: const Text('Yeni zimmet'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                employees.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (error, stack) =>
                      Text('Personel listesi açılamadı: $error'),
                  data: (items) => items.isEmpty
                      ? const Text('Önce personel ekleyin.')
                      : DropdownButtonFormField<String>(
                          initialValue:
                              items.any((item) => item['id'] == _employeeId)
                              ? _employeeId
                              : items.first['id']! as String,
                          decoration: const InputDecoration(
                            labelText: 'Personel',
                          ),
                          items: items
                              .map(
                                (item) => DropdownMenuItem(
                                  value: item['id']! as String,
                                  child: Text(
                                    '${item['first_name']} ${item['last_name']} · ${item['registration_number']}',
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _employeeId = value),
                        ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Ürün')),
                    ButtonSegment(value: true, label: Text('Demirbaş')),
                  ],
                  selected: {_isAsset},
                  onSelectionChanged: (selection) {
                    setState(() {
                      _isAsset = selection.first;
                      _itemId = null;
                    });
                  },
                ),
                const SizedBox(height: 12),
                if (_isAsset)
                  assets.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (error, stack) =>
                        Text('Demirbaşlar yüklenemedi: $error'),
                    data: (items) {
                      final available = items
                          .where((asset) => asset.status == 'in_stock')
                          .toList();
                      if (available.isEmpty) {
                        return const Text(
                          'Zimmete verilebilir demirbaş bulunamadı.',
                        );
                      }
                      final selected =
                          available.any((asset) => asset.id == _itemId)
                          ? _itemId
                          : available.first.id;
                      return DropdownButtonFormField<String>(
                        initialValue: selected,
                        decoration: const InputDecoration(
                          labelText: 'Demirbaş',
                        ),
                        items: available
                            .map(
                              (asset) => DropdownMenuItem(
                                value: asset.id,
                                child: Text('${asset.name} · ${asset.code}'),
                              ),
                            )
                            .toList(),
                        onChanged: (value) => setState(() => _itemId = value),
                      );
                    },
                  )
                else
                  products.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (error, stack) =>
                        Text('Ürünler yüklenemedi: $error'),
                    data: (items) => items.isEmpty
                        ? const Text('Önce ürün ekleyin.')
                        : DropdownButtonFormField<String>(
                            initialValue:
                                items.any((item) => item.id == _itemId)
                                ? _itemId
                                : items.first.id,
                            decoration: const InputDecoration(
                              labelText: 'Ürün',
                            ),
                            items: items
                                .map(
                                  (item) => DropdownMenuItem(
                                    value: item.id,
                                    child: Text(
                                      '${item.name} · Stok ${_formatQuantity(item.quantity)} ${item.unit}',
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) =>
                                setState(() => _itemId = value),
                          ),
                  ),
                if (!_isAsset) ...[
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _quantity,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Miktar'),
                    validator: (value) {
                      final amount = value == null ? null : _parseNumber(value);
                      return amount == null || amount <= 0
                          ? 'Sıfırdan büyük miktar girin.'
                          : null;
                    },
                  ),
                ],
                const SizedBox(height: 10),
                TextFormField(
                  controller: _returnDate,
                  decoration: const InputDecoration(
                    labelText: 'Planlanan iade (YYYY-MM-DD)',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return null;
                    return DateTime.tryParse(value.trim()) == null
                        ? 'YYYY-MM-DD biçiminde tarih girin.'
                        : null;
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _description,
                  decoration: const InputDecoration(labelText: 'Açıklama'),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('İptal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Zimmetle'),
        ),
      ],
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final employees = await ref.read(employeesProvider.future);
      final employeeId =
          _employeeId ??
          (employees.isEmpty ? null : employees.first['id']! as String);
      final products = _isAsset
          ? null
          : await ref.read(productsProvider('').future);
      final assets = _isAsset ? await ref.read(assetsProvider.future) : null;
      final availableAssets = assets
          ?.where((asset) => asset.status == 'in_stock')
          .toList();
      final itemId =
          _itemId ??
          (_isAsset
              ? availableAssets == null || availableAssets.isEmpty
                    ? null
                    : availableAssets.first.id
              : products == null || products.isEmpty
              ? null
              : products.first.id);
      if (employeeId == null || itemId == null) {
        throw StateError('Personel ve uygun ürün/demirbaş seçin.');
      }
      await ref
          .read(inventoryRepositoryProvider)
          .createAssignment(
            employeeId: employeeId,
            productId: _isAsset ? null : itemId,
            assetId: _isAsset ? itemId : null,
            quantity: _isAsset ? 1 : _parseNumber(_quantity.text)!,
            plannedReturnAt: _returnDate.text.trim().isEmpty
                ? null
                : DateTime.parse(_returnDate.text.trim()).toIso8601String(),
            description: _description.text,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Zimmet oluşturulamadı: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

Future<void> _returnAssignment(
  BuildContext context,
  WidgetRef ref, {
  required String itemId,
  required double remaining,
}) async {
  final quantity = TextEditingController(text: _formatQuantity(remaining));
  final formKey = GlobalKey<FormState>();
  try {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Zimmet iadesi'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: quantity,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'İade miktarı (kalan ${_formatQuantity(remaining)})',
            ),
            validator: (value) {
              final amount = value == null ? null : _parseNumber(value);
              return amount == null || amount <= 0 || amount > remaining
                  ? 'Geçerli bir miktar girin.'
                  : null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(context, true);
              }
            },
            child: const Text('İade al'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref
        .read(inventoryRepositoryProvider)
        .returnAssignmentItem(
          itemId: itemId,
          quantity: _parseNumber(quantity.text)!,
        );
    ref.invalidate(assignmentsProvider);
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(productsProvider(''));
    ref.invalidate(recentMovementsProvider);
    ref.invalidate(assetsProvider);
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('İade kaydedilemedi: $error')));
    }
  } finally {
    quantity.dispose();
  }
}

class _MorePage extends StatefulWidget {
  const _MorePage();

  @override
  State<_MorePage> createState() => _MorePageState();
}

class _MorePageState extends State<_MorePage> {
  var _showWarehouses = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: false,
                icon: Icon(Icons.history),
                label: Text('Hareketler'),
              ),
              ButtonSegment(
                value: true,
                icon: Icon(Icons.warehouse_outlined),
                label: Text('Depolar'),
              ),
            ],
            selected: {_showWarehouses},
            onSelectionChanged: (selection) {
              setState(() => _showWarehouses = selection.first);
            },
          ),
        ),
        Expanded(
          child: _showWarehouses
              ? const _WarehousesPage()
              : const _MovementsPage(),
        ),
      ],
    );
  }
}

class _WarehousesPage extends ConsumerWidget {
  const _WarehousesPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warehouses = ref.watch(warehousesProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Depo ve lokasyonlar',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton.filled(
                tooltip: 'Depo ekle',
                onPressed: () async {
                  final saved = await showDialog<bool>(
                    context: context,
                    builder: (_) => const _WarehouseEditor(),
                  );
                  if (saved == true) ref.invalidate(warehousesProvider);
                },
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        Expanded(
          child: warehouses.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) => _ErrorPanel(
              message: 'Depolar yüklenemedi: $error',
              onRetry: () => ref.invalidate(warehousesProvider),
            ),
            data: (items) => items.isEmpty
                ? const _EmptyPanel(
                    icon: Icons.warehouse_outlined,
                    title: 'Depo bulunamadı',
                    message: 'Stoklarınızı farklı lokasyonlarda yönetmek için depo ekleyin.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final warehouse = items[index];
                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.warehouse_outlined),
                          ),
                          title: Text(
                            warehouse['name']! as String,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(warehouse['code']! as String),
                          trailing: Text(
                            '${_formatQuantity((warehouse['total_quantity'] as num).toDouble())} birim',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

class _WarehouseEditor extends ConsumerStatefulWidget {
  const _WarehouseEditor();

  @override
  ConsumerState<_WarehouseEditor> createState() => _WarehouseEditorState();
}

class _WarehouseEditorState extends ConsumerState<_WarehouseEditor> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _address = TextEditingController();
  var _saving = false;

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Yeni depo'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _code,
              decoration: const InputDecoration(labelText: 'Depo kodu'),
              validator: _requiredValidator,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Depo adı'),
              validator: _requiredValidator,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _address,
              decoration: const InputDecoration(labelText: 'Adres'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('İptal'),
        ),
        FilledButton(
          onPressed: _saving
              ? null
              : () async {
                  if (!_formKey.currentState!.validate()) return;
                  setState(() => _saving = true);
                  try {
                    await ref
                        .read(inventoryRepositoryProvider)
                        .createWarehouse(
                          code: _code.text,
                          name: _name.text,
                          address: _address.text,
                        );
                    if (context.mounted) Navigator.pop(context, true);
                  } catch (error) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Depo kaydedilemedi: $error')),
                      );
                    }
                  } finally {
                    if (mounted) setState(() => _saving = false);
                  }
                },
          child: _saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Kaydet'),
        ),
      ],
    );
  }
}

class _DatabaseInfoCard extends ConsumerWidget {
  const _DatabaseInfoCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = ref.watch(inventoryRepositoryProvider).databasePath;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FutureBuilder<String>(
          future: path,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text('Veritabanı konumu alınamadı: ${snapshot.error}');
            }
            if (!snapshot.hasData) {
              return const LinearProgressIndicator();
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.storage_outlined),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Cihaz içi SQLite',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Veritabanı yolunu kopyala',
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: snapshot.data!),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Veritabanı yolu kopyalandı.'),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_outlined),
                    ),
                  ],
                ),
                SelectableText(
                  snapshot.data!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Mobil uygulama veritabanı uygulamanın özel cihaz deposundadır. '
                  'Emülatörden kopyalanan .db dosyası VS Code SQLite eklentisinde açılabilir.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: color),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      onPressed: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
    );
  }
}

class _MovementTile extends StatelessWidget {
  const _MovementTile({required this.movement});

  final StockMovement movement;

  @override
  Widget build(BuildContext context) {
    final isIncoming = movement.isIncoming;
    final color = isIncoming
        ? const Color(0xFF25866D)
        : const Color(0xFFCC5C5C);
    final label = switch (movement.type) {
      'initial_in' => 'İlk stok girişi',
      'purchase_in' => 'Satın alma girişi',
      'return_in' => 'İade girişi',
      'issue_out' => 'Sarf çıkışı',
      'sale_out' => 'Satış çıkışı',
      'damage_out' => 'Hasar/fire çıkışı',
      'transfer' => 'Depo transferi',
      _ => movement.type,
    };
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.1),
          foregroundColor: color,
          child: Icon(isIncoming ? Icons.south_west : Icons.north_east),
        ),
        title: Text(
          movement.productName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '$label${movement.warehouseName == null ? '' : ' · ${movement.warehouseName}'}\n'
          '${_formatDate(movement.occurredAt)}${movement.description == null ? '' : ' · ${movement.description}'}',
        ),
        isThreeLine: true,
        trailing: Text(
          '${isIncoming ? '+' : '-'}${_formatQuantity(movement.quantity)}',
          style: TextStyle(color: color, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: theme.colorScheme.primary),
            const SizedBox(height: 14),
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(message),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Yeniden dene'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModuleInfoCard extends StatelessWidget {
  const _ModuleInfoCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _openProductEditor(
  BuildContext context,
  WidgetRef ref, {
  InventoryProduct? product,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _ProductEditor(product: product),
  );
  if (saved == true) _refreshInventory(ref);
}

class _ProductEditor extends ConsumerStatefulWidget {
  const _ProductEditor({this.product});

  final InventoryProduct? product;

  @override
  ConsumerState<_ProductEditor> createState() => _ProductEditorState();
}

class _ProductEditorState extends ConsumerState<_ProductEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _codeController;
  late final TextEditingController _nameController;
  late final TextEditingController _unitController;
  late final TextEditingController _minimumController;
  late final TextEditingController _priceController;
  late final TextEditingController _quantityController;
  late final TextEditingController _barcodeController;
  String? _categoryId;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _codeController = TextEditingController(text: product?.code ?? '');
    _nameController = TextEditingController(text: product?.name ?? '');
    _unitController = TextEditingController(text: product?.unit ?? 'Adet');
    _minimumController = TextEditingController(
      text: product == null ? '0' : _inputNumber(product.minStock),
    );
    _priceController = TextEditingController(
      text: product == null
          ? '0'
          : (product.purchasePriceMinor / 100).toStringAsFixed(2),
    );
    _quantityController = TextEditingController();
    _barcodeController = TextEditingController(text: product?.barcode ?? '');
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _unitController.dispose();
    _minimumController.dispose();
    _priceController.dispose();
    _quantityController.dispose();
    _barcodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider);
    return AlertDialog(
      title: Text(
        widget.product == null ? 'Yeni stoklu ürün' : 'Stoklu ürünü düzenle',
      ),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _ModuleInfoCard(
                  icon: Icons.inventory_2_outlined,
                  title: 'Stoklu ürün',
                  description:
                      'Adet ve depo bazında giriş-çıkışı izlenen kalemlerdir '
                      '(toner, kablo, temizlik malzemesi). Tekil varlıklar '
                      'için Demirbaş bölümünü kullanın.',
                ),
                _textField(
                  _codeController,
                  'Ürün kodu',
                  requiredField: true,
                  allowTurkishCharacters: true,
                ),
                _textField(
                  _nameController,
                  'Ürün adı',
                  requiredField: true,
                  textCapitalization: TextCapitalization.sentences,
                  helperText:
                      'Türkçe harf eklemek için sağdaki simgeyi kullanın.',
                  allowTurkishCharacters: true,
                ),
                _textField(_unitController, 'Birim'),
                _textField(_minimumController, 'Minimum stok', numeric: true),
                _textField(
                  _priceController,
                  'Birim alış fiyatı (₺)',
                  numeric: true,
                ),
                if (widget.product == null)
                  _textField(
                    _quantityController,
                    'Başlangıç miktarı',
                    numeric: true,
                  ),
                _textField(_barcodeController, 'Barkod (isteğe bağlı)'),
                const SizedBox(height: 10),
                categories.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (error, stack) =>
                      Text('Kategoriler yüklenemedi: $error'),
                  data: (items) => Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String?>(
                          initialValue: _categoryId,
                          decoration: const InputDecoration(
                            labelText: 'Kategori',
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Kategorisiz'),
                            ),
                            ...items.map(
                              (item) => DropdownMenuItem<String?>(
                                value: item.id,
                                child: Text(item.name),
                              ),
                            ),
                          ],
                          onChanged: (value) =>
                              setState(() => _categoryId = value),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Kategori ekle',
                        onPressed: _addCategory,
                        icon: const Icon(Icons.create_new_folder_outlined),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('İptal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Kaydet'),
        ),
      ],
    );
  }

  Future<void> _addCategory() async {
    final controller = TextEditingController();
    try {
      final name = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Kategori ekle'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Kategori adı'),
            onSubmitted: (value) => Navigator.pop(context, value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: const Text('Ekle'),
            ),
          ],
        ),
      );
      if (name == null || name.trim().isEmpty) return;
      final id = await ref
          .read(inventoryRepositoryProvider)
          .createCategory(name);
      if (!mounted) return;
      setState(() => _categoryId = id);
      ref.invalidate(categoriesProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Kategori eklenemedi: $error')));
      }
    } finally {
      controller.dispose();
    }
  }

  Widget _textField(
    TextEditingController controller,
    String label, {
    bool requiredField = false,
    bool numeric = false,
    bool allowTurkishCharacters = false,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    String? helperText,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: TextFormField(
        controller: controller,
        keyboardType: numeric
            ? const TextInputType.numberWithOptions(decimal: true)
            : keyboardType ?? TextInputType.text,
        textCapitalization: textCapitalization,
        decoration: InputDecoration(
          labelText: label,
          helperText: helperText,
          suffixIcon: allowTurkishCharacters
              ? _TurkishCharacterMenu(controller: controller)
              : null,
        ),
        validator: (value) {
          if (requiredField && (value == null || value.trim().isEmpty)) {
            return 'Bu alan zorunludur.';
          }
          if (numeric &&
              value != null &&
              value.trim().isNotEmpty &&
              _parseNumber(value) == null) {
            return 'Geçerli bir sayı girin.';
          }
          return null;
        },
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final repository = ref.read(inventoryRepositoryProvider);
      final price = ((_parseNumber(_priceController.text) ?? 0) * 100).round();
      if (widget.product == null) {
        await repository.createProduct(
          code: _codeController.text,
          name: _nameController.text,
          unit: _unitController.text,
          minStock: _parseNumber(_minimumController.text) ?? 0,
          purchasePriceMinor: price,
          initialQuantity: _parseNumber(_quantityController.text) ?? 0,
          categoryId: _categoryId,
          barcode: _barcodeController.text,
        );
      } else {
        await repository.updateProduct(
          id: widget.product!.id,
          code: _codeController.text,
          name: _nameController.text,
          unit: _unitController.text,
          minStock: _parseNumber(_minimumController.text) ?? 0,
          purchasePriceMinor: price,
          categoryId: _categoryId,
          barcode: _barcodeController.text,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Ürün kaydedilemedi: $error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

Future<void> _openAssetEditor(BuildContext context, WidgetRef ref) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => const _AssetEditor(),
  );
  if (saved == true) {
    ref.invalidate(assetsProvider);
    ref.invalidate(dashboardSummaryProvider);
  }
}

class _AssetEditor extends ConsumerStatefulWidget {
  const _AssetEditor();

  @override
  ConsumerState<_AssetEditor> createState() => _AssetEditorState();
}

class _AssetEditorState extends ConsumerState<_AssetEditor> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _name = TextEditingController();
  final _serial = TextEditingController();
  final _price = TextEditingController(text: '0');
  final _warranty = TextEditingController();
  final _notes = TextEditingController();
  var _saving = false;

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _serial.dispose();
    _price.dispose();
    _warranty.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Yeni tekil demirbaş'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _ModuleInfoCard(
                  icon: Icons.devices_other_outlined,
                  title: 'Tekil demirbaş',
                  description:
                      'Her varlık ayrı izlenir; adet stoğu tutulmaz. Kod, '
                      'seri numarası, durum, konum ve zimmet geçmişi kaydedilir '
                      '(bilgisayar, yazıcı, masa).',
                ),
                _field(
                  _code,
                  'Demirbaş kodu',
                  requiredField: true,
                  allowTurkishCharacters: true,
                ),
                _field(
                  _name,
                  'Demirbaş adı',
                  requiredField: true,
                  textCapitalization: TextCapitalization.sentences,
                  helperText:
                      'Türkçe harf eklemek için sağdaki simgeyi kullanın.',
                  allowTurkishCharacters: true,
                ),
                _field(_serial, 'Seri numarası', allowTurkishCharacters: true),
                _field(_price, 'Alış fiyatı (₺)', numeric: true),
                _field(_warranty, 'Garanti bitişi (YYYY-MM-DD)'),
                _field(_notes, 'Açıklama'),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('İptal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Kaydet'),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool requiredField = false,
    bool numeric = false,
    bool allowTurkishCharacters = false,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    String? helperText,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: TextFormField(
        controller: controller,
        keyboardType: numeric
            ? const TextInputType.numberWithOptions(decimal: true)
            : keyboardType ?? TextInputType.text,
        textCapitalization: textCapitalization,
        decoration: InputDecoration(
          labelText: label,
          helperText: helperText,
          suffixIcon: allowTurkishCharacters
              ? _TurkishCharacterMenu(controller: controller)
              : null,
        ),
        validator: (value) {
          if (requiredField && (value == null || value.trim().isEmpty)) {
            return 'Bu alan zorunludur.';
          }
          if (numeric &&
              value != null &&
              value.trim().isNotEmpty &&
              _parseNumber(value) == null) {
            return 'Geçerli bir sayı girin.';
          }
          if (label.contains('YYYY') &&
              value != null &&
              value.trim().isNotEmpty &&
              DateTime.tryParse(value.trim()) == null) {
            return 'Tarihi YYYY-MM-DD biçiminde girin.';
          }
          return null;
        },
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(inventoryRepositoryProvider)
          .createAsset(
            code: _code.text,
            name: _name.text,
            serialNumber: _serial.text,
            purchasePriceMinor: ((_parseNumber(_price.text) ?? 0) * 100)
                .round(),
            warrantyEndDate: _warranty.text.trim().isEmpty
                ? null
                : DateTime.parse(_warranty.text.trim()).toIso8601String(),
            notes: _notes.text,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Demirbaş kaydedilemedi: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _TurkishCharacterMenu extends StatelessWidget {
  const _TurkishCharacterMenu({required this.controller});

  final TextEditingController controller;

  static const _characters = [
    'ç',
    'ğ',
    'ı',
    'ö',
    'ş',
    'ü',
    'Ç',
    'Ğ',
    'İ',
    'Ö',
    'Ş',
    'Ü',
  ];

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Türkçe karakter ekle',
      icon: const Icon(Icons.language),
      onSelected: (character) => _insertAtSelection(controller, character),
      itemBuilder: (context) => [
        for (final character in _characters)
          PopupMenuItem(value: character, child: Text(character)),
      ],
    );
  }
}

void _insertAtSelection(TextEditingController controller, String insertion) {
  final currentText = controller.text;
  final selection = controller.selection;
  final start = selection.isValid
      ? selection.start.clamp(0, currentText.length).toInt()
      : currentText.length;
  final end = selection.isValid
      ? selection.end.clamp(start, currentText.length).toInt()
      : currentText.length;
  final updatedText = currentText.replaceRange(start, end, insertion);
  controller.value = TextEditingValue(
    text: updatedText,
    selection: TextSelection.collapsed(offset: start + insertion.length),
    composing: TextRange.empty,
  );
}

Future<void> _showProductPicker(
  BuildContext context,
  WidgetRef ref, {
  required bool incoming,
  bool transfer = false,
}) async {
  final products = await ref.read(productsProvider('').future);
  if (!context.mounted) return;
  if (products.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Önce ürün eklemeniz gerekiyor.')),
    );
    return;
  }
  final product = await showModalBottomSheet<InventoryProduct>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Text(
              incoming
                  ? 'Stok girişi yapılacak ürün'
                  : 'Stok çıkışı yapılacak ürün',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          ...products.map(
            (item) => ListTile(
              title: Text(item.name),
              subtitle: Text(
                '${item.code} · Mevcut: ${_formatQuantity(item.quantity)} ${item.unit}',
              ),
              onTap: () => Navigator.pop(context, item),
            ),
          ),
        ],
      ),
    ),
  );
  if (product == null || !context.mounted) return;
  if (transfer) {
    await _showTransferDialog(context, ref, product: product);
    return;
  }
  await _showStockDialog(context, ref, product: product, incoming: incoming);
}

Future<void> _showTransferDialog(
  BuildContext context,
  WidgetRef ref, {
  required InventoryProduct product,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _TransferDialog(product: product),
  );
  if (saved == true) {
    _refreshInventory(ref);
    ref.invalidate(warehousesProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Depo transferi kaydedildi.')),
      );
    }
  }
}

class _TransferDialog extends ConsumerStatefulWidget {
  const _TransferDialog({required this.product});

  final InventoryProduct product;

  @override
  ConsumerState<_TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends ConsumerState<_TransferDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  final _description = TextEditingController();
  String? _sourceId;
  String? _targetId;
  var _saving = false;

  @override
  void dispose() {
    _quantity.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final warehouses = ref.watch(warehousesProvider);
    return AlertDialog(
      title: const Text('Depolar arası transfer'),
      content: SizedBox(
        width: 420,
        child: warehouses.when(
          loading: () => const SizedBox(
            height: 100,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, stack) => Text('Depolar yüklenemedi: $error'),
          data: (items) {
            if (items.length < 2) {
              return const Text('Transfer için önce en az iki depo ekleyin.');
            }
            final ids = items.map((item) => item['id']! as String).toSet();
            final sourceId = ids.contains(_sourceId)
                ? _sourceId!
                : items.first['id']! as String;
            final targetId = ids.contains(_targetId) && _targetId != sourceId
                ? _targetId!
                : (items.firstWhere((item) => item['id'] != sourceId)['id']!
                      as String);
            return Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${widget.product.name} · Toplam stok ${_formatQuantity(widget.product.quantity)} ${widget.product.unit}',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: sourceId,
                    decoration: const InputDecoration(labelText: 'Kaynak depo'),
                    items: items
                        .map(
                          (item) => DropdownMenuItem(
                            value: item['id']! as String,
                            child: Text(item['name']! as String),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setState(() => _sourceId = value),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: targetId,
                    decoration: const InputDecoration(labelText: 'Hedef depo'),
                    items: items
                        .where((item) => item['id'] != sourceId)
                        .map(
                          (item) => DropdownMenuItem(
                            value: item['id']! as String,
                            child: Text(item['name']! as String),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setState(() => _targetId = value),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _quantity,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Miktar (${widget.product.unit})',
                    ),
                    validator: (value) {
                      final amount = value == null ? null : _parseNumber(value);
                      return amount == null || amount <= 0
                          ? 'Sıfırdan büyük bir miktar girin.'
                          : null;
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _description,
                    decoration: const InputDecoration(labelText: 'Açıklama'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('İptal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Transfer et'),
        ),
      ],
    );
  }

  Future<void> _save() async {
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) return;
    final warehouses = await ref.read(warehousesProvider.future);
    if (!mounted) return;
    if (warehouses.length < 2) return;
    final sourceId = _sourceId ?? warehouses.first['id']! as String;
    final targetId =
        _targetId ??
        (warehouses.firstWhere((item) => item['id'] != sourceId)['id']!
            as String);
    if (sourceId == targetId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kaynak ve hedef depoyu farklı seçin.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(inventoryRepositoryProvider)
          .transferStock(
            productId: widget.product.id,
            sourceWarehouseId: sourceId,
            targetWarehouseId: targetId,
            quantity: _parseNumber(_quantity.text)!,
            description: _description.text,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Transfer yapılamadı: $error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

Future<void> _showStockDialog(
  BuildContext context,
  WidgetRef ref, {
  required InventoryProduct product,
  required bool incoming,
}) async {
  final quantityController = TextEditingController();
  final noteController = TextEditingController();
  final formKey = GlobalKey<FormState>();
  try {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(incoming ? 'Stok girişi' : 'Stok çıkışı'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${product.name} · Mevcut ${_formatQuantity(product.quantity)} ${product.unit}',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: quantityController,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Miktar (${product.unit})',
                ),
                validator: (value) {
                  final amount = value == null ? null : _parseNumber(value);
                  if (amount == null || amount <= 0) {
                    return 'Sıfırdan büyük bir miktar girin.';
                  }
                  if (!incoming && amount > product.quantity) {
                    return 'Mevcut stoktan fazla çıkış yapılamaz.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteController,
                decoration: const InputDecoration(labelText: 'Açıklama'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(context, true);
              }
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref
        .read(inventoryRepositoryProvider)
        .changeStock(
          productId: product.id,
          type: incoming ? 'purchase_in' : 'issue_out',
          quantity: _parseNumber(quantityController.text)!,
          unitPriceMinor: product.purchasePriceMinor,
          description: noteController.text,
        );
    _refreshInventory(ref);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            incoming ? 'Stok girişi kaydedildi.' : 'Stok çıkışı kaydedildi.',
          ),
        ),
      );
    }
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Stok hareketi kaydedilemedi: $error')),
      );
    }
  } finally {
    quantityController.dispose();
    noteController.dispose();
  }
}

void _refreshInventory(WidgetRef ref) {
  ref.invalidate(productsProvider(''));
  ref.invalidate(dashboardSummaryProvider);
  ref.invalidate(recentMovementsProvider);
  ref.invalidate(assetsProvider);
}

String? _requiredValidator(String? value) =>
    value == null || value.trim().isEmpty ? 'Bu alan zorunludur.' : null;

double? _parseNumber(String value) {
  return double.tryParse(value.trim().replaceAll(',', '.'));
}

String _inputNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toString();

String _formatQuantity(double value) {
  final text = _inputNumber(value);
  return text.replaceAll('.', ',');
}

String _formatDate(DateTime value) {
  final local = value.toLocal();
  return '${local.day.toString().padLeft(2, '0')}.'
      '${local.month.toString().padLeft(2, '0')}.${local.year} '
      '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}
