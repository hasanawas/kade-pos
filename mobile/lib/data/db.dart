import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// The whole shop lives in one SQLite file on the phone. No server is needed.
class AppDb {
  static const version = 6;

  /// Opens (and creates on first run) the database. Tests pass an in-memory factory.
  static Future<Database> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), 'kade_pos.db');
    return f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: version,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          final batch = db.batch();
          for (final s in [...schema, ...customerColumns, ...schemaV2, ...schemaV3, ...schemaV4, ...schemaV5, ...schemaV6]) {
            batch.execute(s);
          }
          await batch.commit(noResult: true);
        },
        onUpgrade: (db, from, to) async {
          if (from < 2) {
            for (final s in [...customerColumns, ...schemaV2]) {
              await db.execute(s);
            }
          }
          if (from < 3) {
            for (final s in schemaV3) {
              await db.execute(s);
            }
          }
          if (from < 4) {
            for (final s in schemaV4) {
              await db.execute(s);
            }
          }
          if (from < 5) {
            for (final s in schemaV5) {
              await db.execute(s);
            }
          }
          if (from < 6) {
            for (final s in schemaV6) {
              await db.execute(s);
            }
          }
        },
      ),
    );
  }

  /// Every table, in the order a backup is restored.
  static const tables = [
    'settings', 'staff', 'categories', 'products', 'customers', 'suppliers', 'shifts',
    'sales', 'sale_items', 'payments', 'stock_movements', 'customer_ledger', 'open_orders', 'audit_log',
    'expenses', 'invoices', 'invoice_items', 'invoice_payments',
    'purchases', 'purchase_items', 'purchase_payments', 'cheques', 'recipe_items', 'production_runs', 'product_photos',
  ];

  /// Added in version 6: what each kind of business writes down about its products and on its bills.
  static const schemaV6 = [
    "ALTER TABLE products ADD COLUMN details TEXT NOT NULL DEFAULT ''",
    "ALTER TABLE invoices ADD COLUMN details TEXT NOT NULL DEFAULT ''",
  ];

  /// Added in version 5: fuller customer details (for suppliers' shop customers and for invoices).
  static const schemaV5 = [
    "ALTER TABLE customers ADD COLUMN contact_person TEXT NOT NULL DEFAULT ''",
    "ALTER TABLE customers ADD COLUMN tax_no TEXT NOT NULL DEFAULT ''",
    'ALTER TABLE customers ADD COLUMN pay_days INTEGER NOT NULL DEFAULT 0',
    "ALTER TABLE customers ADD COLUMN note TEXT NOT NULL DEFAULT ''",
  ];

  /// Added in version 4: manufacturers and suppliers (wholesale prices, raw materials, recipes, production).
  static const schemaV4 = [
    'ALTER TABLE products ADD COLUMN wholesale_cents INTEGER NOT NULL DEFAULT 0',
    'ALTER TABLE products ADD COLUMN is_material INTEGER NOT NULL DEFAULT 0',
    "ALTER TABLE customers ADD COLUMN price_tier TEXT NOT NULL DEFAULT 'retail'",
    "ALTER TABLE customers ADD COLUMN route TEXT NOT NULL DEFAULT ''",
    '''CREATE TABLE recipe_items (
      product_id TEXT NOT NULL, material_id TEXT NOT NULL, qty REAL NOT NULL, PRIMARY KEY (product_id, material_id))''',
    '''CREATE TABLE production_runs (
      id TEXT PRIMARY KEY, number TEXT NOT NULL, product_id TEXT NOT NULL, qty REAL NOT NULL,
      material_cost_cents INTEGER NOT NULL, extra_cost_cents INTEGER NOT NULL DEFAULT 0, unit_cost_cents INTEGER NOT NULL,
      note TEXT NOT NULL DEFAULT '', staff_id TEXT NOT NULL, created_at TEXT NOT NULL)''',
    'CREATE TABLE product_photos (product_id TEXT PRIMARY KEY, data TEXT NOT NULL)',
  ];

  /// Added in version 3: purchases from suppliers and the cheque register.
  static const schemaV3 = [
    '''CREATE TABLE purchases (
      id TEXT PRIMARY KEY, number TEXT NOT NULL UNIQUE, supplier_id TEXT, supplier_name TEXT NOT NULL,
      bill_ref TEXT NOT NULL DEFAULT '', purchase_date TEXT NOT NULL, subtotal_cents INTEGER NOT NULL,
      discount_cents INTEGER NOT NULL DEFAULT 0, total_cents INTEGER NOT NULL, notes TEXT NOT NULL DEFAULT '',
      status TEXT NOT NULL DEFAULT 'open', staff_id TEXT NOT NULL, created_at TEXT NOT NULL)''',
    'CREATE INDEX purchases_date ON purchases (purchase_date)',
    '''CREATE TABLE purchase_items (
      id TEXT PRIMARY KEY, purchase_id TEXT NOT NULL REFERENCES purchases (id), line_no INTEGER NOT NULL,
      product_id TEXT, description TEXT NOT NULL, qty REAL NOT NULL, unit TEXT NOT NULL DEFAULT 'each',
      unit_cost_cents INTEGER NOT NULL, line_total_cents INTEGER NOT NULL)''',
    'CREATE INDEX purchase_items_purchase ON purchase_items (purchase_id)',
    '''CREATE TABLE purchase_payments (
      id TEXT PRIMARY KEY, purchase_id TEXT NOT NULL REFERENCES purchases (id), method TEXT NOT NULL,
      amount_cents INTEGER NOT NULL, reference TEXT NOT NULL DEFAULT '', shift_id TEXT, staff_id TEXT NOT NULL, created_at TEXT NOT NULL)''',
    'CREATE INDEX purchase_payments_purchase ON purchase_payments (purchase_id)',
    '''CREATE TABLE cheques (
      payment_id TEXT PRIMARY KEY, status TEXT NOT NULL, note TEXT NOT NULL DEFAULT '', updated_at TEXT NOT NULL)''',
    "ALTER TABLE customer_ledger ADD COLUMN method TEXT NOT NULL DEFAULT ''",
  ];

  /// Added in version 2: contact details used on invoices.
  static const customerColumns = [
    "ALTER TABLE customers ADD COLUMN email TEXT NOT NULL DEFAULT ''",
    "ALTER TABLE customers ADD COLUMN address TEXT NOT NULL DEFAULT ''",
    "ALTER TABLE suppliers ADD COLUMN email TEXT NOT NULL DEFAULT ''",
    "ALTER TABLE suppliers ADD COLUMN address TEXT NOT NULL DEFAULT ''",
    "ALTER TABLE suppliers ADD COLUMN note TEXT NOT NULL DEFAULT ''",
    'ALTER TABLE suppliers ADD COLUMN deleted INTEGER NOT NULL DEFAULT 0',
  ];

  /// Added in version 2: expenses, invoices and quotations.
  static const schemaV2 = [
    '''CREATE TABLE expenses (
      id TEXT PRIMARY KEY, created_at TEXT NOT NULL, category TEXT NOT NULL, description TEXT NOT NULL DEFAULT '',
      amount_cents INTEGER NOT NULL, method TEXT NOT NULL DEFAULT 'cash', shift_id TEXT, supplier_id TEXT, staff_id TEXT NOT NULL)''',
    'CREATE INDEX expenses_created ON expenses (created_at)',
    '''CREATE TABLE invoices (
      id TEXT PRIMARY KEY, kind TEXT NOT NULL, number TEXT NOT NULL UNIQUE, status TEXT NOT NULL DEFAULT 'open',
      customer_id TEXT, customer_name TEXT NOT NULL, customer_phone TEXT NOT NULL DEFAULT '',
      customer_email TEXT NOT NULL DEFAULT '', customer_address TEXT NOT NULL DEFAULT '',
      issue_date TEXT NOT NULL, due_date TEXT, subtotal_cents INTEGER NOT NULL, discount_cents INTEGER NOT NULL DEFAULT 0,
      tax_pct REAL NOT NULL DEFAULT 0, tax_cents INTEGER NOT NULL DEFAULT 0, total_cents INTEGER NOT NULL,
      notes TEXT NOT NULL DEFAULT '', converted_to TEXT, from_quote TEXT, staff_id TEXT NOT NULL,
      created_at TEXT NOT NULL, updated_at TEXT NOT NULL)''',
    'CREATE INDEX invoices_issue ON invoices (issue_date)',
    '''CREATE TABLE invoice_items (
      id TEXT PRIMARY KEY, invoice_id TEXT NOT NULL REFERENCES invoices (id), line_no INTEGER NOT NULL,
      product_id TEXT, description TEXT NOT NULL, qty REAL NOT NULL, unit TEXT NOT NULL DEFAULT 'each',
      unit_price_cents INTEGER NOT NULL, cost_cents INTEGER NOT NULL DEFAULT 0, discount_cents INTEGER NOT NULL DEFAULT 0,
      line_total_cents INTEGER NOT NULL)''',
    'CREATE INDEX invoice_items_invoice ON invoice_items (invoice_id)',
    '''CREATE TABLE invoice_payments (
      id TEXT PRIMARY KEY, invoice_id TEXT NOT NULL REFERENCES invoices (id), method TEXT NOT NULL,
      amount_cents INTEGER NOT NULL, note TEXT NOT NULL DEFAULT '', shift_id TEXT, staff_id TEXT NOT NULL, created_at TEXT NOT NULL)''',
    'CREATE INDEX invoice_payments_invoice ON invoice_payments (invoice_id)',
  ];

  static const schema = [
    'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
    '''CREATE TABLE staff (
      id TEXT PRIMARY KEY, name TEXT NOT NULL, role TEXT NOT NULL, pin_hash TEXT NOT NULL,
      active INTEGER NOT NULL DEFAULT 1, max_discount_pct REAL NOT NULL DEFAULT 0, created_at TEXT NOT NULL)''',
    '''CREATE TABLE categories (
      id TEXT PRIMARY KEY, name TEXT NOT NULL, sort INTEGER NOT NULL DEFAULT 0, color INTEGER NOT NULL DEFAULT 0)''',
    '''CREATE TABLE products (
      id TEXT PRIMARY KEY, name TEXT NOT NULL, name_local TEXT NOT NULL DEFAULT '', barcode TEXT NOT NULL DEFAULT '',
      category_id TEXT, unit TEXT NOT NULL DEFAULT 'each', sold_by_weight INTEGER NOT NULL DEFAULT 0,
      cost_cents INTEGER NOT NULL DEFAULT 0, price_cents INTEGER NOT NULL DEFAULT 0,
      track_stock INTEGER NOT NULL DEFAULT 1, reorder_level REAL NOT NULL DEFAULT 0,
      active INTEGER NOT NULL DEFAULT 1, deleted INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL, updated_at TEXT NOT NULL)''',
    'CREATE INDEX products_barcode ON products (barcode)',
    '''CREATE TABLE customers (
      id TEXT PRIMARY KEY, name TEXT NOT NULL, phone TEXT NOT NULL DEFAULT '',
      credit_limit_cents INTEGER NOT NULL DEFAULT 0, deleted INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL)''',
    'CREATE TABLE suppliers (id TEXT PRIMARY KEY, name TEXT NOT NULL, phone TEXT NOT NULL DEFAULT \'\')',
    '''CREATE TABLE shifts (
      id TEXT PRIMARY KEY, staff_id TEXT NOT NULL, opened_at TEXT NOT NULL, closed_at TEXT,
      opening_float_cents INTEGER NOT NULL, expected_cash_cents INTEGER, counted_cash_cents INTEGER, difference_cents INTEGER)''',
    '''CREATE TABLE sales (
      id TEXT PRIMARY KEY, bill_no TEXT NOT NULL UNIQUE, created_at TEXT NOT NULL, staff_id TEXT NOT NULL,
      shift_id TEXT, customer_id TEXT, table_name TEXT NOT NULL DEFAULT '', order_type TEXT NOT NULL DEFAULT '',
      subtotal_cents INTEGER NOT NULL, discount_cents INTEGER NOT NULL DEFAULT 0, service_cents INTEGER NOT NULL DEFAULT 0,
      total_cents INTEGER NOT NULL, status TEXT NOT NULL, original_sale_id TEXT, void_reason TEXT,
      approved_by TEXT, note TEXT NOT NULL DEFAULT '')''',
    'CREATE INDEX sales_created ON sales (created_at)',
    '''CREATE TABLE sale_items (
      id TEXT PRIMARY KEY, sale_id TEXT NOT NULL REFERENCES sales (id), line_no INTEGER NOT NULL,
      product_id TEXT NOT NULL, name TEXT NOT NULL, name_local TEXT NOT NULL DEFAULT '', qty REAL NOT NULL,
      unit TEXT NOT NULL, unit_price_cents INTEGER NOT NULL, cost_cents INTEGER NOT NULL DEFAULT 0,
      discount_cents INTEGER NOT NULL DEFAULT 0, line_total_cents INTEGER NOT NULL, note TEXT NOT NULL DEFAULT '')''',
    'CREATE INDEX sale_items_sale ON sale_items (sale_id)',
    '''CREATE TABLE payments (
      id TEXT PRIMARY KEY, sale_id TEXT NOT NULL REFERENCES sales (id), method TEXT NOT NULL,
      amount_cents INTEGER NOT NULL, tendered_cents INTEGER NOT NULL DEFAULT 0, change_cents INTEGER NOT NULL DEFAULT 0,
      reference TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL)''',
    'CREATE INDEX payments_sale ON payments (sale_id)',
    '''CREATE TABLE stock_movements (
      id TEXT PRIMARY KEY, product_id TEXT NOT NULL, qty REAL NOT NULL, reason TEXT NOT NULL,
      source_id TEXT, note TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL)''',
    'CREATE INDEX stock_product ON stock_movements (product_id)',
    '''CREATE TABLE customer_ledger (
      id TEXT PRIMARY KEY, customer_id TEXT NOT NULL, amount_cents INTEGER NOT NULL, sale_id TEXT,
      note TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL)''',
    'CREATE INDEX ledger_customer ON customer_ledger (customer_id)',
    '''CREATE TABLE open_orders (
      id TEXT PRIMARY KEY, label TEXT NOT NULL, table_name TEXT NOT NULL DEFAULT '', cart_json TEXT NOT NULL,
      created_at TEXT NOT NULL, updated_at TEXT NOT NULL)''',
    '''CREATE TABLE audit_log (
      id TEXT PRIMARY KEY, created_at TEXT NOT NULL, staff_id TEXT NOT NULL, approved_by TEXT,
      action TEXT NOT NULL, detail TEXT NOT NULL DEFAULT '')''',
  ];
}
