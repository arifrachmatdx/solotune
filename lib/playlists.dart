import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'db.dart';
import 'player.dart';
import 'player_page.dart';
import 'widgets.dart';

Future<bool> _confirmDelete(BuildContext context, String name) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.delete_outline_rounded),
        title: Text('Hapus playlist "$name"?'),
        content: const Text('Lagu yang sudah tersimpan di HP tidak ikut terhapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    ) ??
    false;

class PlaylistsPage extends StatefulWidget {
  const PlaylistsPage({super.key});
  @override
  State<PlaylistsPage> createState() => _PlaylistsPageState();
}

class _PlaylistsPageState extends State<PlaylistsPage> {
  List<Map<String, Object?>> lists = [];

  @override
  void initState() {
    super.initState();
    _load();
    libraryVersion.addListener(_load);
  }

  @override
  void dispose() {
    libraryVersion.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final l = await playlists();
    if (mounted) setState(() => lists = l);
  }

  Future<void> _create() async {
    final name = await askName(context);
    if (name != null) await createPlaylist(name);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Playlist baru'),
      ),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Playlist', style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                    Text(
                      lists.isEmpty ? 'Kumpulkan lagu favoritmu di sini' : '${lists.length} playlist tersimpan',
                      style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
            if (lists.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  Icons.library_music_rounded,
                  'Belum ada playlist',
                  'Buat playlist baru, lalu tambahkan lagu lewat menu ⋮ di setiap lagu',
                ),
              )
            else
              SliverPadding(
                // Ruang bawah agar kartu terakhir tidak tertutup tombol "Playlist baru".
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 0.78,
                  ),
                  itemCount: lists.length,
                  itemBuilder: (context, i) => _PlaylistCard(lists[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistCard extends StatelessWidget {
  final Map<String, Object?> p;
  const _PlaylistCard(this.p);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final name = p['name'] as String;
    final art = p['art'] as String?;
    return Card(
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlaylistPage(p['id'] as int, name))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (art != null)
                    Image.network(art, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox())
                  else
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [scheme.primaryContainer, scheme.tertiaryContainer],
                        ),
                      ),
                      child: Icon(Icons.queue_music_rounded, size: 56, color: scheme.onPrimaryContainer),
                    ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: PopupMenuButton<String>(
                      tooltip: 'Menu playlist',
                      icon: CircleAvatar(
                        radius: 16,
                        backgroundColor: scheme.surface.withValues(alpha: 0.85),
                        child: Icon(Icons.more_vert_rounded, size: 18, color: scheme.onSurface),
                      ),
                      onSelected: (v) async {
                        if (v == 'rename') {
                          final n = await askName(context, initial: name);
                          if (n != null) await renamePlaylist(p['id'] as int, n);
                        } else if (await _confirmDelete(context, name)) {
                          await deletePlaylist(p['id'] as int);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'rename',
                          child: ListTile(
                            leading: Icon(Icons.edit_outlined),
                            title: Text('Ganti nama'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: ListTile(
                            leading: Icon(Icons.delete_outline_rounded),
                            title: Text('Hapus playlist'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text('${p['n']} lagu', style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PlaylistPage extends StatefulWidget {
  final int id;
  final String name;
  const PlaylistPage(this.id, this.name, {super.key});
  @override
  State<PlaylistPage> createState() => _PlaylistPageState();
}

class _PlaylistPageState extends State<PlaylistPage> {
  List<Track> tracks = [];
  late String name = widget.name;

  Future<void> _rename() async {
    final n = await askName(context, initial: name);
    if (n == null) return;
    await renamePlaylist(widget.id, n);
    if (mounted) setState(() => name = n);
  }

  @override
  void initState() {
    super.initState();
    _load();
    libraryVersion.addListener(_load);
  }

  @override
  void dispose() {
    libraryVersion.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final t = await playlistTracks(widget.id);
    if (mounted) setState(() => tracks = t);
  }

  Future<void> _shufflePlay() async {
    await audio.setShuffleMode(AudioServiceShuffleMode.all);
    await audio.playQueue(tracks, Random().nextInt(tracks.length));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      bottomNavigationBar: const SafeArea(top: false, child: MiniPlayer()),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 280,
            actions: [
              IconButton(tooltip: 'Ganti nama', icon: const Icon(Icons.edit_outlined), onPressed: _rename),
            ],
            flexibleSpace: FlexibleSpaceBar(
              title: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
              background: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [scheme.primaryContainer, scheme.surface],
                  ),
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Artwork(tracks.firstOrNull?.art, size: 150, radius: 24),
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${tracks.length} lagu',
                      style: text.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  if (tracks.isNotEmpty) ...[
                    OutlinedButton.icon(
                      onPressed: _shufflePlay,
                      icon: const Icon(Icons.shuffle_rounded),
                      label: const Text('Acak'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: () => audio.playQueue(tracks, 0),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Putar'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (tracks.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                Icons.playlist_add_rounded,
                'Playlist masih kosong',
                'Tambahkan lagu lewat menu ⋮ di hasil pencarian',
              ),
            )
          else
            SliverList.builder(
              itemCount: tracks.length,
              itemBuilder: (context, i) => Dismissible(
                key: ValueKey(tracks[i].id),
                direction: DismissDirection.endToStart,
                background: Container(
                  color: scheme.errorContainer,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  child: Icon(Icons.remove_circle_outline_rounded, color: scheme.onErrorContainer),
                ),
                onDismissed: (_) {
                  final t = tracks[i];
                  setState(() => tracks = List.of(tracks)..removeAt(i));
                  removeFromPlaylist(widget.id, t.id);
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text('"${t.title}" dikeluarkan dari playlist')));
                },
                child: TrackTile(tracks, i),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
        ],
      ),
    );
  }
}
