import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

Future<Database> openNotesDb() async {
  final dir = await getDatabasesPath();
  return openNotesDbAt(p.join(dir, 'offline_notes.db'));
}

/// Membuka database catatan di [path] dengan skema yang sama.
///
/// Dipisah supaya test bisa memakai berkas sementara sendiri tanpa bertabrakan
/// dengan test lain yang berjalan paralel.
Future<Database> openNotesDbAt(String path) {
  return openDatabase(path, version: 1, onCreate: _createSchema);
}

Future<void> _createSchema(Database db, int version) async {
  await db.execute('''
    CREATE TABLE notes(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL,
      body TEXT NOT NULL DEFAULT '',
      updated_at TEXT NOT NULL,
      dirty INTEGER NOT NULL DEFAULT 0
    )
  ''');
  await db.execute('''
    CREATE TABLE cached_posts(
      id INTEGER PRIMARY KEY,
      payload TEXT NOT NULL,
      cached_at TEXT NOT NULL
    )
  ''');
}
