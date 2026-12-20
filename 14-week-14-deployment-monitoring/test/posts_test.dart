import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_14/core/failures.dart';
import 'package:mobile_week_14/features/posts/data/api_client.dart';
import 'package:mobile_week_14/features/posts/data/repositories/post_repository_impl.dart';
import 'package:mobile_week_14/features/posts/data/repositories/posts_cache_impl.dart';
import 'package:mobile_week_14/features/posts/domain/entities/post.dart';
import 'package:mobile_week_14/features/posts/domain/repositories/post_repository.dart';
import 'package:mobile_week_14/features/posts/domain/repositories/posts_cache.dart';
import 'package:mobile_week_14/features/posts/domain/usecases/load_posts_cache_first.dart';
import 'package:mobile_week_14/features/posts/presentation/providers/posts_providers.dart';
import 'package:mobile_week_14/features/posts/presentation/widgets/posts_section.dart';
import 'package:mobile_week_14/shared/providers.dart';

const _post = Post(id: 1, title: 'Judul satu', body: 'Isi satu');

class _FakePostRepository implements PostRepository {
  _FakePostRepository({this.posts = const [_post], this.failure});

  final List<Post> posts;
  Failure? failure;
  int calls = 0;

  @override
  Future<({List<Post> posts, Failure? failure})> fetchPosts() async {
    calls++;
    if (failure != null) return (posts: const <Post>[], failure: failure);
    return (posts: posts, failure: null);
  }
}

class _FakePostsCache implements PostsCache {
  _FakePostsCache({List<Post> posts = const <Post>[], DateTime? cachedAt})
    : posts = [...posts],
      cachedAt = cachedAt ?? _stamp;

  static final DateTime _stamp = DateTime(2026, 12, 14, 7);

  final List<Post> posts;
  final DateTime? cachedAt;
  Failure? readFailure;
  int replacedWith = 0;

  @override
  Future<({List<Post> posts, Failure? failure})> read() async {
    if (readFailure != null) {
      return (posts: const <Post>[], failure: readFailure);
    }
    return (posts: List.of(posts), failure: null);
  }

  @override
  Future<({DateTime? cachedAt, Failure? failure})> lastCachedAt() async =>
      (cachedAt: cachedAt, failure: null);

  @override
  Future<({bool ok, Failure? failure})> replaceAll(List<Post> posts) async {
    replacedWith = posts.length;
    this.posts
      ..clear()
      ..addAll(posts);
    return (ok: true, failure: null);
  }
}

/// Adapter Dio palsu: menjawab tanpa soket.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

Dio _dioWith(_FakeAdapter adapter) =>
    Dio(BaseOptions(baseUrl: 'https://contoh.test'))
      ..httpClientAdapter = adapter;

/// Dio yang melempar error non-Dio saat `get`, untuk menguji catch cadangan.
class _ThrowingDio implements Dio {
  @override
  Future<Response<T>> get<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onReceiveProgress,
  }) async {
    throw StateError('get rusak');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<ResponseBody> _json(Object data, [int status = 200]) async =>
    ResponseBody.fromString(
      jsonEncode(data),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

void main() {
  group('createPostDio', () {
    test('mengatur base URL, header, dan timeout', () {
      final dio = createPostDio();

      expect(dio.options.baseUrl, 'https://jsonplaceholder.typicode.com');
      expect(dio.options.headers['Accept'], 'application/json');
      expect(dio.options.connectTimeout, const Duration(seconds: 10));
      expect(dio.options.receiveTimeout, const Duration(seconds: 10));
      expect(dio.interceptors.whereType<LogInterceptor>(), isNotEmpty);
    });
  });

  group('LoadPostsCacheFirst', () {
    test('fromCache mengembalikan posts cache beserta waktunya', () async {
      final cache = _FakePostsCache(posts: [_post]);
      final useCase = LoadPostsCacheFirst(_FakePostRepository(), cache);

      final result = await useCase.fromCache();

      expect(result.failure, isNull);
      expect(result.posts, [_post]);
      expect(result.cachedAt, _FakePostsCache._stamp);
    });

    test('fromCache meneruskan kegagalan baca cache', () async {
      final cache = _FakePostsCache()
        ..readFailure = const LocalFailure('cache rusak');
      final useCase = LoadPostsCacheFirst(_FakePostRepository(), cache);

      final result = await useCase.fromCache();

      expect(result.failure?.message, 'cache rusak');
      expect(result.posts, isEmpty);
      expect(result.cachedAt, isNull);
    });

    test('refresh menimpa cache dengan data jaringan', () async {
      final cache = _FakePostsCache();
      final useCase = LoadPostsCacheFirst(
        _FakePostRepository(
          posts: const [Post(id: 5, title: 'Segar', body: 'baru')],
        ),
        cache,
      );

      final result = await useCase.refresh();

      expect(result.failure, isNull);
      expect(result.posts.single.title, 'Segar');
      expect(cache.posts.single.title, 'Segar');
      expect(cache.replacedWith, 1);
    });

    test('refresh gagal tidak menghapus cache yang sudah tampil', () async {
      final cache = _FakePostsCache(posts: [_post]);
      final useCase = LoadPostsCacheFirst(
        _FakePostRepository(failure: const NetworkFailure('putus')),
        cache,
      );

      final result = await useCase.refresh();

      expect(result.failure?.message, 'putus');
      expect(cache.posts, [_post], reason: 'cache lama harus tetap ada');
      expect(cache.replacedWith, 0);
    });
  });

  group('PostRepositoryImpl', () {
    test('mengurai daftar posts dari respons sukses', () async {
      final dio = _dioWith(
        _FakeAdapter(
          (_) => _json([
            {'id': 1, 'title': 'Satu', 'body': 'a'},
            {'id': 2.0, 'title': 'Dua', 'body': 'b'},
            'bukan map diabaikan',
          ]),
        ),
      );
      final repo = PostRepositoryImpl(dio);

      final result = await repo.fetchPosts();

      expect(result.failure, isNull);
      expect(result.posts.map((post) => post.title), ['Satu', 'Dua']);
    });

    test('status 500 menjadi pesan server menolak', () async {
      final dio = _dioWith(_FakeAdapter((_) => _json({'error': 'rusak'}, 500)));

      final result = await PostRepositoryImpl(dio).fetchPosts();

      expect(result.posts, isEmpty);
      expect(result.failure, isA<NetworkFailure>());
      expect(result.failure?.message, 'Server menolak permintaan (500).');
    });

    test('koneksi gagal menjadi pesan tanpa internet', () async {
      final dio = _dioWith(
        _FakeAdapter(
          (options) async => throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          ),
        ),
      );

      final result = await PostRepositoryImpl(dio).fetchPosts();

      expect(result.failure?.message, 'Tidak ada koneksi internet.');
    });

    test('timeout menjadi pesan koneksi terlalu lama', () async {
      final dio = _dioWith(
        _FakeAdapter(
          (options) async => throw DioException(
            requestOptions: options,
            type: DioExceptionType.receiveTimeout,
          ),
        ),
      );

      final result = await PostRepositoryImpl(dio).fetchPosts();

      expect(
        result.failure?.message,
        'Koneksi terlalu lama. Periksa jaringanmu.',
      );
    });

    test('error lain dari adapter menjadi kegagalan jaringan', () async {
      final dio = _dioWith(
        _FakeAdapter((_) async => throw const FormatException('aneh')),
      );

      final result = await PostRepositoryImpl(dio).fetchPosts();

      expect(result.failure, isA<NetworkFailure>());
      expect(result.failure?.message, 'Gagal menghubungi server.');
    });

    test(
      'error non-Dio dari Dio.get ditangkap sebagai NetworkFailure',
      () async {
        final result = await PostRepositoryImpl(_ThrowingDio()).fetchPosts();

        expect(result.posts, isEmpty);
        expect(result.failure, isA<NetworkFailure>());
        expect(result.failure?.message, contains('Gagal memuat posts'));
      },
    );
  });

  group('provider bawaan posts', () {
    test('memasang implementasi konkret tanpa memanggil jaringan', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(postRepositoryProvider), isA<PostRepositoryImpl>());
      expect(container.read(postsCacheProvider), isA<PostsCacheImpl>());
    });

    test('PostsState.copyWith mempertahankan nilai yang tidak diubah', () {
      const original = PostsState(
        posts: [_post],
        isLoading: true,
        source: PostsSource.cache,
        error: 'lama',
      );

      final next = original.copyWith(source: PostsSource.network);
      final cleared = original.copyWith(isLoading: false);

      expect(next.posts, original.posts);
      expect(next.isLoading, isTrue, reason: 'isLoading tidak diubah');
      expect(next.source, PostsSource.network);
      expect(next.error, 'lama');
      expect(cleared.isLoading, isFalse);
    });
  });

  group('PostsNotifier', () {
    ProviderContainer containerWith(
      _FakePostRepository remote,
      _FakePostsCache cache,
    ) {
      final container = ProviderContainer(
        overrides: [
          postRepositoryProvider.overrideWithValue(remote),
          postsCacheProvider.overrideWithValue(cache),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('memuat cache dulu lalu network', () async {
      final remote = _FakePostRepository(
        posts: const [Post(id: 2, title: 'Jaringan', body: 'isi')],
      );
      final cache = _FakePostsCache(posts: [_post]);
      final container = containerWith(remote, cache);

      await container.read(postsProvider.notifier).load();

      final state = container.read(postsProvider);
      expect(state.source, PostsSource.network);
      expect(state.posts.single.title, 'Jaringan');
      expect(cache.posts.single.title, 'Jaringan');
      expect(state.error, isNull);
    });

    test('mode offline berhenti di cache tanpa memanggil jaringan', () async {
      final remote = _FakePostRepository();
      final cache = _FakePostsCache(posts: [_post]);
      final container = containerWith(remote, cache);
      container.read(forceOfflineProvider.notifier).set(true);

      await container.read(postsProvider.notifier).load();

      final state = container.read(postsProvider);
      expect(state.source, PostsSource.cache);
      expect(state.posts, [_post]);
      expect(state.isLoading, isFalse);
      expect(remote.calls, 0);
    });

    test('refresh gagal mempertahankan cache dan menyimpan pesan', () async {
      final remote = _FakePostRepository(
        failure: const NetworkFailure('putus'),
      );
      final cache = _FakePostsCache(posts: [_post]);
      final container = containerWith(remote, cache);

      await container.read(postsProvider.notifier).load();

      final state = container.read(postsProvider);
      expect(state.posts, [_post]);
      expect(state.error, 'putus');
      expect(state.isLoading, isFalse);
    });
  });

  group('PostsSection', () {
    Widget section(_FakePostRepository remote, _FakePostsCache cache) =>
        ProviderScope(
          overrides: [
            postRepositoryProvider.overrideWithValue(remote),
            postsCacheProvider.overrideWithValue(cache),
          ],
          child: const MaterialApp(home: Scaffold(body: PostsSection())),
        );

    testWidgets('menampilkan posts dari jaringan', (tester) async {
      await tester.pumpWidget(
        section(_FakePostRepository(), _FakePostsCache()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Posts (cache-first)'), findsOneWidget);
      expect(find.textContaining('dari jaringan'), findsOneWidget);
      expect(find.text('Judul satu'), findsOneWidget);
      expect(find.text('Isi satu'), findsOneWidget);
    });

    testWidgets('kegagalan refresh menampilkan label gagal', (tester) async {
      await tester.pumpWidget(
        section(
          _FakePostRepository(failure: const NetworkFailure('putus')),
          _FakePostsCache(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('gagal refresh'), findsOneWidget);
      expect(find.text('Belum ada posts. Tekan muat ulang.'), findsOneWidget);
    });

    testWidgets('tombol muat ulang memanggil jaringan lagi', (tester) async {
      final remote = _FakePostRepository();
      await tester.pumpWidget(section(remote, _FakePostsCache()));
      await tester.pumpAndSettle();
      final firstCalls = remote.calls;

      await tester.tap(find.byTooltip('Muat ulang'));
      await tester.pumpAndSettle();

      expect(remote.calls, firstCalls + 1);
    });
  });
}
