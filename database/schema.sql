CREATE TABLE categories (
  id TEXT PRIMARY KEY NOT NULL,
  name TEXT NOT NULL,
  parent_id TEXT REFERENCES categories(id) ON DELETE RESTRICT,
  entity_type TEXT NOT NULL DEFAULT 'product'
    CHECK (entity_type IN ('product', 'asset', 'both')),
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  deleted_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE UNIQUE INDEX categories_name_active
  ON categories(name COLLATE NOCASE) WHERE deleted_at IS NULL;

CREATE TABLE suppliers (
  id TEXT PRIMARY KEY NOT NULL,
  name TEXT NOT NULL,
  contact_name TEXT,
  phone TEXT,
  email TEXT,
  address TEXT,
  tax_number TEXT,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  deleted_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE employees (
  id TEXT PRIMARY KEY NOT NULL,
  registration_number TEXT NOT NULL UNIQUE,
  first_name TEXT NOT NULL,
  last_name TEXT NOT NULL,
  department TEXT,
  title TEXT,
  phone TEXT,
  email TEXT,
  hire_date TEXT,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  deleted_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE warehouses (
  id TEXT PRIMARY KEY NOT NULL,
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  description TEXT,
  manager_employee_id TEXT REFERENCES employees(id) ON DELETE RESTRICT,
  address TEXT,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  deleted_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE products (
  id TEXT PRIMARY KEY NOT NULL,
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  barcode TEXT UNIQUE,
  qr_token TEXT UNIQUE,
  category_id TEXT REFERENCES categories(id) ON DELETE RESTRICT,
  brand TEXT,
  model TEXT,
  description TEXT,
  unit TEXT NOT NULL DEFAULT 'Adet',
  min_stock REAL NOT NULL DEFAULT 0 CHECK (min_stock >= 0),
  max_stock REAL CHECK (max_stock IS NULL OR max_stock >= min_stock),
  purchase_price_minor INTEGER NOT NULL DEFAULT 0 CHECK (purchase_price_minor >= 0),
  sale_price_minor INTEGER CHECK (sale_price_minor IS NULL OR sale_price_minor >= 0),
  supplier_id TEXT REFERENCES suppliers(id) ON DELETE RESTRICT,
  shelf_location TEXT,
  image_path TEXT,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  deleted_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE INDEX products_category_active ON products(category_id, is_active);
CREATE INDEX products_name ON products(name COLLATE NOCASE);

CREATE TABLE warehouse_stock (
  product_id TEXT NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
  warehouse_id TEXT NOT NULL REFERENCES warehouses(id) ON DELETE RESTRICT,
  quantity REAL NOT NULL DEFAULT 0 CHECK (quantity >= 0),
  updated_at TEXT NOT NULL,
  PRIMARY KEY (product_id, warehouse_id)
);

CREATE INDEX warehouse_stock_warehouse ON warehouse_stock(warehouse_id);

CREATE TABLE stock_movements (
  id TEXT PRIMARY KEY NOT NULL,
  product_id TEXT NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
  movement_type TEXT NOT NULL CHECK (movement_type IN (
    'initial_in', 'purchase_in', 'return_in', 'count_surplus',
    'correction_in', 'issue_out', 'sale_out', 'damage_out',
    'count_shortage', 'correction_out', 'transfer'
  )),
  quantity REAL NOT NULL CHECK (quantity > 0),
  unit_price_minor INTEGER NOT NULL DEFAULT 0 CHECK (unit_price_minor >= 0),
  total_minor INTEGER NOT NULL DEFAULT 0 CHECK (total_minor >= 0),
  source_warehouse_id TEXT REFERENCES warehouses(id) ON DELETE RESTRICT,
  target_warehouse_id TEXT REFERENCES warehouses(id) ON DELETE RESTRICT,
  source_before REAL,
  source_after REAL,
  target_before REAL,
  target_after REAL,
  description TEXT,
  related_person TEXT,
  occurred_at TEXT NOT NULL,
  reversal_of_id TEXT REFERENCES stock_movements(id) ON DELETE RESTRICT,
  created_by TEXT REFERENCES local_users(id) ON DELETE RESTRICT
);

CREATE INDEX stock_movements_product_date
  ON stock_movements(product_id, occurred_at DESC);
CREATE INDEX stock_movements_type_date
  ON stock_movements(movement_type, occurred_at DESC);

CREATE TABLE assets (
  id TEXT PRIMARY KEY NOT NULL,
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  serial_number TEXT UNIQUE,
  barcode TEXT UNIQUE,
  qr_token TEXT UNIQUE,
  category_id TEXT REFERENCES categories(id) ON DELETE RESTRICT,
  brand TEXT,
  model TEXT,
  description TEXT,
  image_path TEXT,
  purchase_date TEXT,
  purchase_price_minor INTEGER NOT NULL DEFAULT 0 CHECK (purchase_price_minor >= 0),
  supplier_id TEXT REFERENCES suppliers(id) ON DELETE RESTRICT,
  warranty_start_date TEXT,
  warranty_end_date TEXT,
  warehouse_id TEXT REFERENCES warehouses(id) ON DELETE RESTRICT,
  location TEXT,
  status TEXT NOT NULL DEFAULT 'in_stock' CHECK (status IN (
    'in_stock', 'in_use', 'assigned', 'maintenance', 'broken', 'scrapped', 'inactive'
  )),
  responsible_employee_id TEXT REFERENCES employees(id) ON DELETE RESTRICT,
  depreciation_months INTEGER CHECK (depreciation_months IS NULL OR depreciation_months > 0),
  notes TEXT,
  deleted_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE INDEX assets_status ON assets(status);
CREATE INDEX assets_warranty_end ON assets(warranty_end_date);

CREATE TABLE asset_movements (
  id TEXT PRIMARY KEY NOT NULL,
  asset_id TEXT NOT NULL REFERENCES assets(id) ON DELETE RESTRICT,
  movement_type TEXT NOT NULL,
  from_warehouse_id TEXT REFERENCES warehouses(id) ON DELETE RESTRICT,
  to_warehouse_id TEXT REFERENCES warehouses(id) ON DELETE RESTRICT,
  from_location TEXT,
  to_location TEXT,
  employee_id TEXT REFERENCES employees(id) ON DELETE RESTRICT,
  description TEXT,
  occurred_at TEXT NOT NULL,
  created_by TEXT REFERENCES local_users(id) ON DELETE RESTRICT
);

CREATE TABLE assignments (
  id TEXT PRIMARY KEY NOT NULL,
  assignment_number TEXT NOT NULL UNIQUE,
  employee_id TEXT NOT NULL REFERENCES employees(id) ON DELETE RESTRICT,
  assigned_at TEXT NOT NULL,
  delivered_by TEXT,
  received_by TEXT,
  description TEXT,
  planned_return_at TEXT,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN (
    'active', 'returned', 'partial', 'lost', 'damaged'
  )),
  created_by TEXT REFERENCES local_users(id) ON DELETE RESTRICT
);

CREATE INDEX assignments_employee_status ON assignments(employee_id, status);

CREATE TABLE assignment_items (
  id TEXT PRIMARY KEY NOT NULL,
  assignment_id TEXT NOT NULL REFERENCES assignments(id) ON DELETE RESTRICT,
  product_id TEXT REFERENCES products(id) ON DELETE RESTRICT,
  asset_id TEXT REFERENCES assets(id) ON DELETE RESTRICT,
  quantity REAL NOT NULL CHECK (quantity > 0),
  returned_quantity REAL NOT NULL DEFAULT 0
    CHECK (returned_quantity >= 0 AND returned_quantity <= quantity),
  returned_at TEXT,
  item_status TEXT NOT NULL DEFAULT 'active',
  description TEXT,
  CHECK ((product_id IS NOT NULL AND asset_id IS NULL)
      OR (product_id IS NULL AND asset_id IS NOT NULL)),
  CHECK (asset_id IS NULL OR quantity = 1)
);

CREATE INDEX assignment_items_product ON assignment_items(product_id);
CREATE INDEX assignment_items_asset ON assignment_items(asset_id);

CREATE TABLE maintenance_records (
  id TEXT PRIMARY KEY NOT NULL,
  asset_id TEXT NOT NULL REFERENCES assets(id) ON DELETE RESTRICT,
  maintenance_type TEXT NOT NULL,
  scheduled_at TEXT,
  completed_at TEXT,
  cost_minor INTEGER NOT NULL DEFAULT 0 CHECK (cost_minor >= 0),
  description TEXT,
  status TEXT NOT NULL DEFAULT 'scheduled',
  created_by TEXT REFERENCES local_users(id) ON DELETE RESTRICT
);

CREATE TABLE inventory_counts (
  id TEXT PRIMARY KEY NOT NULL,
  count_number TEXT NOT NULL UNIQUE,
  warehouse_id TEXT NOT NULL REFERENCES warehouses(id) ON DELETE RESTRICT,
  status TEXT NOT NULL DEFAULT 'in_progress'
    CHECK (status IN ('in_progress', 'pending_approval', 'approved', 'cancelled')),
  started_at TEXT NOT NULL,
  completed_at TEXT,
  approved_at TEXT,
  approved_by TEXT REFERENCES local_users(id) ON DELETE RESTRICT,
  notes TEXT
);

CREATE INDEX inventory_counts_warehouse_status
  ON inventory_counts(warehouse_id, status);

CREATE TABLE inventory_count_items (
  id TEXT PRIMARY KEY NOT NULL,
  inventory_count_id TEXT NOT NULL REFERENCES inventory_counts(id) ON DELETE RESTRICT,
  product_id TEXT NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
  system_quantity REAL NOT NULL CHECK (system_quantity >= 0),
  counted_quantity REAL CHECK (counted_quantity IS NULL OR counted_quantity >= 0),
  difference REAL,
  scanned_at TEXT,
  UNIQUE (inventory_count_id, product_id)
);

CREATE TABLE notifications (
  id TEXT PRIMARY KEY NOT NULL,
  type TEXT NOT NULL,
  title TEXT NOT NULL,
  message TEXT NOT NULL,
  related_entity_type TEXT,
  related_entity_id TEXT,
  scheduled_at TEXT,
  read_at TEXT,
  created_at TEXT NOT NULL
);

CREATE INDEX notifications_read_date ON notifications(read_at, scheduled_at);

CREATE TABLE app_settings (
  key TEXT PRIMARY KEY NOT NULL,
  value TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE local_users (
  id TEXT PRIMARY KEY NOT NULL,
  username TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  password_salt TEXT NOT NULL,
  password_algorithm TEXT NOT NULL,
  role TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE audit_logs (
  id TEXT PRIMARY KEY NOT NULL,
  user_id TEXT REFERENCES local_users(id) ON DELETE RESTRICT,
  action TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id TEXT NOT NULL,
  summary TEXT NOT NULL,
  occurred_at TEXT NOT NULL
);

CREATE INDEX audit_logs_entity_date ON audit_logs(entity_type, entity_id, occurred_at);
