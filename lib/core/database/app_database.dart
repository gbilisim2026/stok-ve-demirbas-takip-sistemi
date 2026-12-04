import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase({DatabaseFactory? factory, this.databasePath})
    : _factory = factory ?? databaseFactory;

  static const databaseName = 'stok_demirbas.db';
  static const databaseVersion = 1;
  static final instance = AppDatabase();

  final DatabaseFactory _factory;
  final String? databasePath;
  Future<Database>? _database;

  Future<Database> get database => _database ??= _open();

  Future<String> get filePath async =>
      databasePath ?? path.join(await getDatabasesPath(), databaseName);

  Future<Database> _open() async {
    final dbPath = await filePath;
    return _factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: databaseVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _createSchema,
        onUpgrade: _upgrade,
      ),
    );
  }

  Future<void> _createSchema(DatabaseExecutor db, int version) async {
    final schema = await rootBundle.loadString('database/schema.sql');
    for (final statement in schema.split(';')) {
      final sql = statement.trim();
      if (sql.isNotEmpty) {
        await db.execute(sql);
      }
    }

    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('warehouses', {
      'id': 'warehouse-default',
      'code': 'MAIN',
      'name': 'Ana Depo',
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    });
    await db.insert('categories', {
      'id': 'category-general',
      'name': 'Genel',
      'entity_type': 'both',
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    });
    await db.insert('app_settings', {
      'key': 'currency',
      'value': 'TRY',
      'updated_at': now,
    });
  }

  Future<void> _upgrade(Database db, int oldVersion, int newVersion) async {
    for (var version = oldVersion + 1; version <= newVersion; version++) {
      final migration = _migrations[version];
      if (migration == null) {
        throw StateError('Database migration $version is not defined.');
      }
      await migration(db);
    }
  }

  static const Map<int, Future<void> Function(Database)> _migrations = {};

  Future<void> close() async {
    final opened = _database;
    _database = null;
    if (opened != null) {
      await (await opened).close();
    }
  }
}
