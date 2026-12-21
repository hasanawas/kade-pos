import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'db.dart';
import 'models.dart';
import 'repo.dart';

/// One business on this phone. Each business has its own database file, so
/// products, bills and staff never mix between businesses.
class BusinessEntry {
  final String id, name, file, createdAt;
  final BusinessType type;
  BusinessEntry({required this.id, required this.name, required this.type, required this.file, required this.createdAt});
  factory BusinessEntry.fromMap(Map<String, Object?> m) => BusinessEntry(
        id: m['id'] as String,
        name: m['name'] as String,
        type: BusinessType.values.asNameMap()[m['type'] as String] ?? BusinessType.retail,
        file: m['file'] as String,
        createdAt: m['created_at'] as String,
      );
}

/// The list of businesses on this phone, kept in a small database of its own.
class BusinessRegistry {
  final DatabaseFactory factory;
  final String dir;
  final Database db;
  BusinessRegistry._(this.factory, this.dir, this.db);

  static const legacyFile = 'kade_pos.db';

  static Future<BusinessRegistry> open({DatabaseFactory? factory, String? dir}) async {
    final f = factory ?? databaseFactory;
    final d = dir ?? await f.getDatabasesPath();
    final db = await f.openDatabase(
      p.join(d, 'kade_businesses.db'),
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => db.execute('''CREATE TABLE businesses (
          id TEXT PRIMARY KEY, name TEXT NOT NULL, type TEXT NOT NULL, file TEXT NOT NULL,
          created_at TEXT NOT NULL, last_opened TEXT)'''),
      ),
    );
    final r = BusinessRegistry._(f, d, db);
    await r._adoptLegacy();
    return r;
  }

  /// The first version kept one shop in kade_pos.db. Register it as a business.
  Future<void> _adoptLegacy() async {
    final n = (await db.rawQuery('SELECT COUNT(*) c FROM businesses')).first['c'] as int;
    final path = p.join(dir, legacyFile);
    if (n > 0 || !await factory.databaseExists(path)) return;
    final old = await AppDb.open(factory: factory, path: path);
    final cfg = await Repo(old).config();
    await old.close();
    if (cfg == null) return;
    await db.insert('businesses', {
      'id': newId(), 'name': cfg.shopName, 'type': cfg.type.name, 'file': legacyFile, 'created_at': nowIso(), 'last_opened': nowIso(),
    });
  }

  Future<List<BusinessEntry>> list() async =>
      (await db.query('businesses', orderBy: 'name COLLATE NOCASE')).map(BusinessEntry.fromMap).toList();

  Future<BusinessEntry?> lastOpened() async =>
      (await db.query('businesses', orderBy: 'last_opened DESC', limit: 1)).map(BusinessEntry.fromMap).firstOrNull;

  Future<BusinessEntry> add(String name, BusinessType type) async {
    final id = newId();
    final m = {'id': id, 'name': name, 'type': type.name, 'file': 'biz_$id.db', 'created_at': nowIso(), 'last_opened': null};
    await db.insert('businesses', m);
    return BusinessEntry.fromMap(m);
  }

  Future<void> update(String id, {required String name, required BusinessType type}) =>
      db.update('businesses', {'name': name, 'type': type.name}, where: 'id = ?', whereArgs: [id]);

  Future<void> touch(String id) => db.update('businesses', {'last_opened': nowIso()}, where: 'id = ?', whereArgs: [id]);

  Future<Database> openDb(BusinessEntry b) => AppDb.open(factory: factory, path: p.join(dir, b.file));

  /// Removes the business and deletes its database file for good.
  Future<void> remove(BusinessEntry b) async {
    await db.delete('businesses', where: 'id = ?', whereArgs: [b.id]);
    await factory.deleteDatabase(p.join(dir, b.file));
  }
}
