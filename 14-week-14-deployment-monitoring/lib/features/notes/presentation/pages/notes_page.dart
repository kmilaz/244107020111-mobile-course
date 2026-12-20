import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/providers.dart';
import '../../domain/note_search.dart';
import '../providers/notes_providers.dart';
import '../widgets/notes_list.dart';

/// Halaman daftar catatan.
///
/// Halaman ini sengaja **tidak** menjadi `ConsumerWidget`. Setiap bagian yang
/// butuh state punya consumer sendiri, sehingga mengetik di kolom pencarian
/// hanya membangun ulang daftar, bukan app bar, sakelar, dan bagian bawah.
class NotesPage extends StatelessWidget {
  const NotesPage({super.key, this.footer});

  /// Widget tambahan di bawah daftar catatan.
  ///
  /// Dirakit oleh router sebagai *composition root*, bukan diimpor di sini:
  /// dengan begitu fitur notes tidak bergantung pada fitur posts, dan halaman
  /// ini tetap bisa dipakai tanpa bagian bawah sama sekali.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const _NotesAppBar(),
      floatingActionButton: const _AddNoteButton(),
      body: Column(
        children: [
          const _OfflineSwitch(),
          const Divider(height: 1),
          const _SearchField(),
          const Expanded(child: _NotesBody()),
          if (footer != null) ...[
            const Divider(height: 1),
            Expanded(child: footer!),
          ],
        ],
      ),
    );
  }
}

class _NotesAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const _NotesAppBar();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dirtyCount = ref.watch(dirtyCountProvider);

    return AppBar(
      title: const Text('Offline Notes'),
      actions: [
        Center(child: _DirtyChip(count: dirtyCount)),
        IconButton(
          tooltip: 'Asisten AI',
          icon: const Icon(Icons.auto_awesome),
          onPressed: () => context.push('/assistant'),
        ),
        IconButton(
          tooltip: 'Sync',
          icon: const Icon(Icons.sync),
          onPressed: () => _sync(context, ref),
        ),
        IconButton(
          tooltip: 'Pengaturan',
          icon: const Icon(Icons.settings),
          onPressed: () => context.push('/settings'),
        ),
      ],
    );
  }

  Future<void> _sync(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);

    if (ref.read(forceOfflineProvider)) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Mode offline aktif - sync dilewati')),
      );
      return;
    }

    final result = await ref.read(notesProvider.notifier).sync();
    final message =
        result.failure?.message ??
        (result.failed == 0
            ? '${result.synced} catatan tersinkron'
            : '${result.synced} tersinkron, ${result.failed} gagal');
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}

class _OfflineSwitch extends ConsumerWidget {
  const _OfflineSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final forceOffline = ref.watch(forceOfflineProvider);

    return SwitchListTile(
      dense: true,
      title: const Text('Force offline'),
      value: forceOffline,
      onChanged: (value) => ref.read(forceOfflineProvider.notifier).set(value),
    );
  }
}

class _SearchField extends ConsumerWidget {
  const _SearchField();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: TextField(
        onChanged: (value) => ref.read(noteQueryProvider.notifier).set(value),
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          hintText: 'Cari judul catatan',
          border: OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }
}

class _NotesBody extends ConsumerWidget {
  const _NotesBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(notesProvider);
    final query = ref.watch(noteQueryProvider);

    return notes.when(
      data: (items) => NotesList(
        notes: filterNotesByTitle(items, query),
        query: query,
        onOpen: (note) {
          final id = note.id;
          if (id != null) context.push('/note/$id');
        },
        onDelete: (note) async {
          final id = note.id;
          if (id == null) return;
          final messenger = ScaffoldMessenger.of(context);
          final failure = await ref.read(notesProvider.notifier).remove(id);
          if (failure != null) {
            messenger.showSnackBar(SnackBar(content: Text(failure.message)));
          }
        },
      ),
      loading: () => const Center(child: CircularProgressIndicator()),
      // Pesannya sudah ramah: layer data mengubah exception menjadi Failure,
      // dan Failure.toString() = pesannya.
      error: (error, _) => Center(child: Text('$error')),
    );
  }
}

class _AddNoteButton extends ConsumerWidget {
  const _AddNoteButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FloatingActionButton.extended(
      onPressed: () => _addNote(context, ref),
      icon: const Icon(Icons.add),
      label: const Text('Tambah'),
    );
  }

  Future<void> _addNote(BuildContext context, WidgetRef ref) async {
    // Diambil SEBELUM await: setelah dialog ditutup, context bisa sudah tidak
    // valid untuk membaca ScaffoldMessenger.
    final messenger = ScaffoldMessenger.of(context);

    // `title` hidup di scope METHOD, bukan di dalam build(): kalau ditaruh di
    // dalam, keyboard yang muncul akan me-rebuild dialog dan mengosongkannya.
    var title = '';

    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Catatan baru'),
        content: TextField(
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Judul catatan'),
          onChanged: (value) => title = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, title),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (result == null) return; // dialog dibatalkan pengguna

    // Aturan judul hanya ada di domain. UI tidak memeriksa `trim().isEmpty`
    // lagi, sehingga pesan penolakan selalu berasal dari satu tempat.
    final failure = await ref.read(notesProvider.notifier).add(title: result);
    if (failure != null) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }
}

/// Ringkasan antrean sync untuk seluruh daftar.
/// (Berbeda dari NoteTile, yang hanya menampilkan status SATU baris.)
class _DirtyChip extends StatelessWidget {
  const _DirtyChip({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(count == 0 ? 'semua tersinkron' : '$count belum sync'),
      backgroundColor: count == 0
          ? Colors.green.shade100
          : Colors.orange.shade200,
    );
  }
}
