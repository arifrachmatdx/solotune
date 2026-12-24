import 'dart:math';

import 'package:flutter/material.dart';

import 'api.dart';
import 'db.dart';
import 'player.dart';
import 'theme.dart';

/// Durasi animasi; nol kalau pengguna mematikan animasi di pengaturan aksesibilitas HP.
Duration motion(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: ms);

/// Indikator loading dari 6 gambar loading screen: diputar cepat seperti stop motion sambil sedikit memantul.
class StopMotionLoader extends StatefulWidget {
  final double size;
  const StopMotionLoader({this.size = 48, super.key});
  @override
  State<StopMotionLoader> createState() => _StopMotionLoaderState();
}

class _StopMotionLoaderState extends State<StopMotionLoader> with SingleTickerProviderStateMixin {
  static const frames = 6, frameMs = 130;
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: frames * frameMs))..repeat();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final px = (widget.size * MediaQuery.devicePixelRatioOf(context)).round();
    return Semantics(
      label: 'Memuat',
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: c,
          builder: (_, _) {
            final frame = still ? 0 : (c.value * frames).floor() % frames;
            final bob = still ? 0.0 : sin(c.value * 2 * pi) * widget.size * 0.06;
            return Transform.translate(
              offset: Offset(0, bob),
              child: Image.asset(
                'assets/loading/${frame + 1}.webp',
                cacheWidth: px,
                gaplessPlayback: true,
                excludeFromSemantics: true,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Cover album bersudut bulat; ikon not musik kalau tidak ada gambar atau gagal dimuat.
class Artwork extends StatelessWidget {
  final String? url;
  final double size;
  final double radius;
  const Artwork(this.url, {super.key, this.size = 52, this.radius = 12});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = Container(
      width: size,
      height: size,
      color: scheme.primaryContainer,
      child: Icon(Icons.music_note_rounded, size: size * 0.45, color: scheme.onPrimaryContainer),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url == null || url!.isEmpty
          ? fallback
          : Image.network(
              url!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}

/// Tampilan kosong yang ramah: ikon dalam lingkaran, judul, dan petunjuk.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title, hint;
  const EmptyState(this.icon, this.title, this.hint, {super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 40,
              backgroundColor: scheme.primaryContainer,
              child: Icon(icon, size: 40, color: scheme.onPrimaryContainer),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              hint,
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: themeMode,
    builder: (context, mode, _) => IconButton(
      tooltip: mode == ThemeMode.dark ? 'Tema terang' : 'Tema gelap',
      onPressed: toggleTheme,
      icon: AnimatedSwitcher(
        duration: motion(context, 400),
        transitionBuilder: (child, anim) => RotationTransition(
          turns: Tween(begin: 0.5, end: 1.0).animate(anim),
          child: FadeTransition(opacity: anim, child: child),
        ),
        child: Icon(mode == ThemeMode.dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, key: ValueKey(mode)),
      ),
    ),
  );
}

class PlayPauseButton extends StatelessWidget {
  final bool large;
  const PlayPauseButton({super.key, this.large = false});

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: audio.player.playingStream,
    builder: (context, snap) {
      final playing = snap.data ?? false;
      final icon = AnimatedSwitcher(
        duration: motion(context, 200),
        transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
        child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(playing)),
      );
      final tooltip = playing ? 'Jeda' : 'Putar';
      final onPressed = playing ? audio.pause : audio.play;
      return large
          ? IconButton.filled(
              iconSize: 40,
              style: IconButton.styleFrom(fixedSize: const Size.square(76)),
              tooltip: tooltip,
              icon: icon,
              onPressed: onPressed,
            )
          : IconButton(iconSize: 30, tooltip: tooltip, icon: icon, onPressed: onPressed);
    },
  );
}

/// Satu baris lagu: ketuk untuk memutar [queue] mulai dari lagu ini, menu ⋮ untuk playlist dan cache.
class TrackTile extends StatelessWidget {
  final List<Track> queue;
  final int index;
  const TrackTile(this.queue, this.index, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = queue[index];
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([loadingId, cachedIds]),
      builder: (context, _) => StreamBuilder(
        stream: audio.mediaItem,
        builder: (context, snap) {
          final current = snap.data?.id == t.id;
          final saved = cachedIds.value.contains(t.id);
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            leading: Artwork(t.art),
            title: Text(
              t.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w600, color: current ? scheme.primary : null),
            ),
            subtitle: Row(
              children: [
                if (current) ...[
                  Icon(Icons.graphic_eq_rounded, size: 16, color: scheme.primary, semanticLabel: 'Sedang diputar'),
                  const SizedBox(width: 4),
                ],
                if (saved) ...[
                  Icon(Icons.offline_pin_rounded, size: 16, color: scheme.primary, semanticLabel: 'Tersimpan di HP'),
                  const SizedBox(width: 4),
                ],
                Expanded(child: Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
            ),
            trailing: loadingId.value == t.id
                ? const StopMotionLoader(size: 48)
                : PopupMenuButton<String>(
                    tooltip: 'Menu lagu',
                    icon: const Icon(Icons.more_vert_rounded),
                    onSelected: (v) => v == 'playlist' ? showAddToPlaylist(context, t) : _deleteCache(context, t),
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'playlist',
                        child: ListTile(
                          leading: Icon(Icons.playlist_add_rounded),
                          title: Text('Tambah ke playlist'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      if (saved)
                        const PopupMenuItem(
                          value: 'cache',
                          child: ListTile(
                            leading: Icon(Icons.delete_outline_rounded),
                            title: Text('Hapus cache lagu ini'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                    ],
                  ),
            onTap: () => audio.playQueue(queue, index),
          );
        },
      ),
    );
  }
}

Future<void> _deleteCache(BuildContext context, Track t) async {
  final messenger = ScaffoldMessenger.of(context);
  // File yang sedang diputar jangan dihapus di tengah lagu.
  if (audio.mediaItem.value?.id == t.id) {
    messenger.showSnackBar(const SnackBar(content: Text('Lagu ini sedang diputar')));
    return;
  }
  final freed = await deleteCached(t.id);
  messenger.showSnackBar(
    SnackBar(content: Text(freed == 0 ? 'Lagu ini belum tersimpan di HP' : '${mb(freed)} dibebaskan')),
  );
}

Future<String?> askName(BuildContext context, {String? initial}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.queue_music_rounded),
      title: Text(initial == null ? 'Playlist baru' : 'Ganti nama playlist'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Nama playlist', border: OutlineInputBorder()),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: Text(initial == null ? 'Buat' : 'Simpan')),
      ],
    ),
  ).then((v) => v?.trim().isEmpty ?? true ? null : v!.trim());
}

Future<void> showAddToPlaylist(BuildContext context, Track t) async {
  final lists = await playlists();
  if (!context.mounted) return;
  final picked = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.7),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          children: [
            ListTile(
              leading: Artwork(t.art, size: 44, radius: 10),
              title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: const Text('Tambahkan ke playlist'),
            ),
            const Divider(indent: 16, endIndent: 16),
            ListTile(
              leading: const Icon(Icons.add_rounded),
              title: const Text('Playlist baru'),
              onTap: () async {
                final name = await askName(ctx);
                if (name == null) return;
                final id = await createPlaylist(name);
                if (ctx.mounted) Navigator.pop(ctx, id);
              },
            ),
            for (final p in lists)
              ListTile(
                leading: Artwork(p['art'] as String?, size: 44, radius: 10),
                title: Text(p['name'] as String),
                subtitle: Text('${p['n']} lagu'),
                onTap: () => Navigator.pop(ctx, p['id'] as int),
              ),
          ],
        ),
      ),
    ),
  );
  if (picked == null) return;
  await addToPlaylist(picked, t);
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ditambahkan ke playlist 💗')));
  }
}
