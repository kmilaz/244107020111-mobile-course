import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_week_12/core/failures.dart';
import 'package:mobile_week_12/features/assistant/domain/repositories/ai_repository.dart';
import 'package:mobile_week_12/features/assistant/presentation/providers/assistant_providers.dart';
import 'package:mobile_week_12/features/notes/domain/entities/note.dart';
import 'package:mobile_week_12/features/notes/presentation/providers/notes_providers.dart';
import 'package:mobile_week_12/features/posts/domain/entities/post.dart';
import 'package:mobile_week_12/features/posts/domain/repositories/post_repository.dart';
import 'package:mobile_week_12/features/posts/domain/repositories/posts_cache.dart';
import 'package:mobile_week_12/features/posts/presentation/providers/posts_providers.dart';
import 'package:mobile_week_12/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_note_repository.dart';

class _FakePostRepository implements PostRepository {
  @override
  Future<({List<Post> posts, Failure? failure})> fetchPosts() async => (
    posts: const [Post(id: 1, title: 'Post satu', body: 'isi')],
    failure: null,
  );
}

class _FakePostsCache implements PostsCache {
  @override
  Future<({List<Post> posts, Failure? failure})> read() async =>
      (posts: const <Post>[], failure: null);

  @override
  Future<({DateTime? cachedAt, Failure? failure})> lastCachedAt() async =>
      (cachedAt: null, failure: null);

  @override
  Future<({bool ok, Failure? failure})> replaceAll(List<Post> posts) async =>
      (ok: true, failure: null);
}

class _FakeAiRepository implements AiRepository {
  @override
  Future<({String? answer, Failure? failure})> ask({
    required String systemPrompt,
    required String question,
  }) async => (answer: 'jawaban', failure: null);

  @override
  Future<({bool hasKey, Failure? failure})> hasApiKey() async =>
      (hasKey: true, failure: null);

  @override
  Future<({bool ok, Failure? failure})> saveApiKey(String key) async =>
      (ok: true, failure: null);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget app({List<Note> notes = const []}) => ProviderScope(
    overrides: [
      noteRepositoryProvider.overrideWithValue(
        FakeNoteRepository(items: notes),
      ),
      postRepositoryProvider.overrideWithValue(_FakePostRepository()),
      postsCacheProvider.overrideWithValue(_FakePostsCache()),
      aiRepositoryProvider.overrideWithValue(_FakeAiRepository()),
    ],
    child: const MainApp(),
  );

  Note note(int id, String title) => Note(
    id: id,
    title: title,
    updatedAt: DateTime(2026, 12, 14),
    dirty: true,
  );

  testWidgets('aplikasi membuka halaman daftar dengan catatan dan posts', (
    tester,
  ) async {
    await tester.pumpWidget(app(notes: [note(1, 'Belanja')]));
    await tester.pumpAndSettle();

    expect(find.text('Offline Notes'), findsOneWidget);
    expect(find.text('Belanja'), findsOneWidget);
    expect(find.text('1 belum sync'), findsOneWidget);
    expect(find.text('Posts (cache-first)'), findsOneWidget);
    expect(find.text('Post satu'), findsOneWidget);
  });

  testWidgets('menekan catatan membuka halaman detail lewat router', (
    tester,
  ) async {
    await tester.pumpWidget(app(notes: [note(1, 'Belanja')]));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Belanja'));
    await tester.pumpAndSettle();

    expect(find.text('Detail catatan'), findsOneWidget);
    expect(find.text('belum tersinkron'), findsOneWidget);
  });

  testWidgets('ikon asisten membuka layar asisten dan bisa kembali', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Asisten AI'));
    await tester.pumpAndSettle();
    expect(find.text('Asisten catatan'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Offline Notes'), findsOneWidget);
  });

  testWidgets('ikon pengaturan membuka halaman pengaturan', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Pengaturan'));
    await tester.pumpAndSettle();

    expect(find.text('Tema gelap'), findsOneWidget);
    expect(find.text('Terakhir dibuka'), findsOneWidget);
  });
}
