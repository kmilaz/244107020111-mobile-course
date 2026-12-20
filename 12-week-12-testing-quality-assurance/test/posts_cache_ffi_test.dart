import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_12/core/failures.dart';
import 'package:mobile_week_12/data/local/db.dart';
import 'package:mobile_week_12/features/posts/data/repositories/posts_cache_impl.dart';
import 'package:mobile_week_12/features/posts/domain/entities/post.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Cache posts di SQLite sungguhan (FFI), tanpa perangkat.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late PostsCacheImpl cache;
  late String dbPath;

  setUp(() {
    dbPath = p.join(
      Directory.systemTemp.path,
      'posts_cache_ffi_${pid}_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    cache = PostsCacheImpl(() => openNotesDbAt(dbPath));
  });

  tearDown(() async {
    if (await databaseExists(dbPath)) await deleteDatabase(dbPath);
  });

  test('cache kosong mengembalikan daftar kosong dan waktu null', () async {
    final read = await cache.read();
    final stamp = await cache.lastCachedAt();

    expect(read.failure, isNull);
    expect(read.posts, isEmpty);
    expect(stamp.cachedAt, isNull);
    expect(stamp.failure, isNull);
  });

  test(
    'replaceAll menyimpan posts dan read mengembalikannya berurutan',
    () async {
      final saved = await cache.replaceAll(const [
        Post(id: 2, title: 'Dua', body: 'isi dua'),
        Post(id: 1, title: 'Satu', body: 'isi satu'),
      ]);
      final read = await cache.read();
      final stamp = await cache.lastCachedAt();

      expect(saved.ok, isTrue);
      expect(read.posts.map((post) => post.id), [1, 2], reason: 'urut id');
      expect(read.posts.first.title, 'Satu');
      expect(read.posts.first.body, 'isi satu');
      expect(stamp.cachedAt, isNotNull);
    },
  );

  test('replaceAll dengan id yang sama menimpa payload lama', () async {
    await cache.replaceAll(const [
      Post(id: 1, title: 'Lama', body: 'isi lama'),
    ]);
    await cache.replaceAll(const [
      Post(id: 1, title: 'Baru', body: 'isi baru'),
    ]);

    final read = await cache.read();

    expect(read.posts, hasLength(1));
    expect(read.posts.single.title, 'Baru');
  });

  test(
    'payload rusak di database menjadi LocalFailure, bukan exception',
    () async {
      final db = await openNotesDbAt(dbPath);
      await db.insert('cached_posts', {
        'id': 1,
        'payload': 'bukan json',
        'cached_at': DateTime(2026, 12, 14).toIso8601String(),
      });

      final read = await cache.read();

      expect(read.failure, isA<LocalFailure>());
      expect(read.failure?.message, contains('Gagal membaca cache posts'));
    },
  );

  test('database gagal dibuka dikembalikan sebagai LocalFailure', () async {
    final broken = PostsCacheImpl(() async => throw Exception('db rusak'));

    expect((await broken.read()).failure, isA<LocalFailure>());
    expect((await broken.lastCachedAt()).failure, isA<LocalFailure>());
    expect(
      (await broken.replaceAll(const [Post(id: 1, title: 'a', body: 'b')]))
          .failure,
      isA<LocalFailure>(),
    );
  });
}
