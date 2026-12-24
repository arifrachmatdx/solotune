import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import 'lrc.dart';
import 'player.dart';
import 'widgets.dart';

const _artHero = 'now-playing-art';

String _clock(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// Buka halaman pemutar dengan geser dari bawah.
void openPlayer(BuildContext context) => Navigator.push(
  context,
  PageRouteBuilder(
    transitionDuration: motion(context, 420),
    reverseTransitionDuration: motion(context, 320),
    pageBuilder: (_, _, _) => const PlayerPage(),
    transitionsBuilder: (_, anim, _, child) => SlideTransition(
      position: Tween(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
      child: child,
    ),
  ),
);

/// Kartu kecil di atas navigasi bawah: lagu yang sedang diputar + progres.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder(
      stream: audio.mediaItem,
      builder: (context, snap) {
        final item = snap.data;
        return AnimatedSize(
          duration: motion(context, 300),
          curve: Curves.easeOutCubic,
          child: item == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: Material(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(20),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => openPlayer(context),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 8, 4, 6),
                            child: Row(
                              children: [
                                Hero(tag: _artHero, child: Artwork(item.artUri?.toString(), size: 46, radius: 12)),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: scheme.onSecondaryContainer,
                                        ),
                                      ),
                                      Text(
                                        item.artist ?? '',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: scheme.onSecondaryContainer.withValues(alpha: 0.75),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const PlayPauseButton(),
                                IconButton(
                                  tooltip: 'Berikutnya',
                                  icon: const Icon(Icons.skip_next_rounded),
                                  onPressed: audio.skipToNext,
                                ),
                              ],
                            ),
                          ),
                          StreamBuilder(
                            stream: audio.player.positionStream,
                            builder: (_, pos) {
                              final total = item.duration?.inMilliseconds ?? 0;
                              return LinearProgressIndicator(
                                value: total <= 0 ? 0 : ((pos.data?.inMilliseconds ?? 0) / total).clamp(0, 1),
                                minHeight: 3,
                                backgroundColor: Colors.transparent,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class ShuffleButton extends StatelessWidget {
  const ShuffleButton({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: audio.playbackState.map((s) => s.shuffleMode).distinct(),
    builder: (context, snap) {
      final on = (snap.data ?? AudioServiceShuffleMode.none) != AudioServiceShuffleMode.none;
      return IconButton(
        tooltip: on ? 'Matikan acak' : 'Putar acak',
        isSelected: on,
        icon: const Icon(Icons.shuffle_rounded),
        color: on ? Theme.of(context).colorScheme.primary : null,
        onPressed: () => audio.setShuffleMode(on ? AudioServiceShuffleMode.none : AudioServiceShuffleMode.all),
      );
    },
  );
}

class RepeatButton extends StatelessWidget {
  const RepeatButton({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: audio.playbackState.map((s) => s.repeatMode).distinct(),
    builder: (context, snap) {
      final mode = snap.data ?? AudioServiceRepeatMode.none;
      final tip = switch (mode) {
        AudioServiceRepeatMode.none => 'Ulangi: mati',
        AudioServiceRepeatMode.one => 'Ulangi: satu lagu',
        _ => 'Ulangi: semua',
      };
      return IconButton(
        tooltip: tip,
        isSelected: mode != AudioServiceRepeatMode.none,
        icon: Icon(mode == AudioServiceRepeatMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded),
        color: mode == AudioServiceRepeatMode.none ? null : Theme.of(context).colorScheme.primary,
        onPressed: () => audio.setRepeatMode(nextRepeat(mode)),
      );
    },
  );
}

class PlayerPage extends StatelessWidget {
  const PlayerPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      // Gradasi dari warna tema; ikut berubah halus saat ganti terang/gelap.
      body: AnimatedContainer(
        duration: motion(context, 500),
        curve: Curves.easeInOutCubic,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [scheme.primaryContainer, scheme.surface, scheme.surface],
          ),
        ),
        child: SafeArea(
          child: StreamBuilder(
            stream: audio.mediaItem,
            builder: (context, snap) {
              final item = snap.data;
              if (item == null) return const SizedBox.shrink();
              final header = Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Tutup',
                      icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            'SEDANG DIPUTAR',
                            style: text.labelSmall?.copyWith(letterSpacing: 1.5, color: scheme.onSurfaceVariant),
                          ),
                          Text(
                            item.album ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              );
              final controls = _Controls(item);
              return LayoutBuilder(
                builder: (context, box) {
                  // Layar lebar (HP dimiringkan / tablet): kontrol di kiri, lirik di kanan.
                  if (box.maxWidth > box.maxHeight) {
                    return Column(
                      children: [
                        header,
                        Expanded(
                          child: Row(
                            children: [
                              Expanded(child: SingleChildScrollView(child: controls)),
                              const Expanded(child: LyricsView()),
                            ],
                          ),
                        ),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      header,
                      controls,
                      const Expanded(child: LyricsView()),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  final MediaItem item;
  const _Controls(this.item);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final screen = MediaQuery.sizeOf(context);
    // Cover menyesuaikan layar: tidak terlalu besar di HP pendek, tidak kebesaran di tablet.
    final artSize = [screen.shortestSide * 0.62, screen.height * 0.32, 300.0].reduce((a, b) => a < b ? a : b);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          _AlbumArt(item.id, item.artUri, artSize),
          const SizedBox(height: 20),
          AnimatedSwitcher(
            duration: motion(context, 300),
            child: Column(
              key: ValueKey(item.id),
              children: [
                Text(
                  item.title,
                  style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(item.artist ?? '', style: text.titleMedium?.copyWith(color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          StreamBuilder(
            stream: audio.player.positionStream,
            builder: (_, pos) {
              final total = item.duration ?? Duration.zero;
              final now = pos.data ?? Duration.zero;
              final max = total.inMilliseconds.toDouble();
              return Column(
                children: [
                  Slider(
                    max: max <= 0 ? 1 : max,
                    value: max <= 0 ? 0 : now.inMilliseconds.clamp(0, max).toDouble(),
                    onChanged: (v) => audio.seek(Duration(milliseconds: v.round())),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_clock(now), style: text.labelMedium),
                        Text(_clock(total), style: text.labelMedium),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              const ShuffleButton(),
              IconButton(
                iconSize: 40,
                tooltip: 'Sebelumnya',
                icon: const Icon(Icons.skip_previous_rounded),
                onPressed: audio.skipToPrevious,
              ),
              const PlayPauseButton(large: true),
              IconButton(
                iconSize: 40,
                tooltip: 'Berikutnya',
                icon: const Icon(Icons.skip_next_rounded),
                onPressed: audio.skipToNext,
              ),
              const RepeatButton(),
            ],
          ),
        ],
      ),
    );
  }
}

/// Cover album: berganti dengan fade+zoom, dan sedikit mengecil saat lagu dijeda.
class _AlbumArt extends StatelessWidget {
  final String id;
  final Uri? art;
  final double size;
  const _AlbumArt(this.id, this.art, this.size);

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: audio.player.playingStream,
    builder: (context, snap) => AnimatedScale(
      scale: (snap.data ?? false) ? 1.0 : 0.9,
      duration: motion(context, 350),
      curve: Curves.easeOutBack,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.25),
              blurRadius: 32,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Hero(
          tag: _artHero,
          child: AnimatedSwitcher(
            duration: motion(context, 400),
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(anim), child: child),
            ),
            child: Artwork(art?.toString(), key: ValueKey(id), size: size, radius: 28),
          ),
        ),
      ),
    ),
  );
}

class LyricsView extends StatefulWidget {
  const LyricsView({super.key});
  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> {
  static const lineHeight = 44.0;
  final scroll = ScrollController();
  late final StreamSubscription<Duration> sub;
  int index = -1;

  @override
  void initState() {
    super.initState();
    lyricsNow.addListener(_onLyrics);
    sub = audio.player.positionStream.listen((pos) {
      final i = currentLine(lyricsNow.value, pos);
      if (i == index || !mounted) return;
      setState(() => index = i);
      if (scroll.hasClients && i >= 0) {
        scroll.animateTo(i * lineHeight, duration: motion(context, 450), curve: Curves.easeOutCubic);
      }
    });
  }

  // Lagu berganti: lirik baru, kembali ke atas.
  void _onLyrics() {
    setState(() => index = -1);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  void dispose() {
    lyricsNow.removeListener(_onLyrics);
    sub.cancel();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lines = lyricsNow.value;
    if (lines.isEmpty) {
      return Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lyrics_outlined, color: scheme.onSurfaceVariant),
            const SizedBox(width: 8),
            Text('Lirik tidak tersedia', style: TextStyle(color: scheme.onSurfaceVariant)),
          ],
        ),
      );
    }
    // Tepi atas/bawah memudar agar lirik terlihat mengalir.
    return ShaderMask(
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, Colors.black, Colors.black, Colors.transparent],
        stops: [0, 0.15, 0.85, 1],
      ).createShader(r),
      blendMode: BlendMode.dstIn,
      child: LayoutBuilder(
        // Padding setengah tinggi agar baris aktif selalu di tengah.
        builder: (_, box) => ListView.builder(
          controller: scroll,
          itemExtent: lineHeight,
          padding: EdgeInsets.symmetric(vertical: box.maxHeight / 2 - lineHeight / 2, horizontal: 16),
          itemCount: lines.length,
          // Ketuk baris lirik untuk lompat ke bagian itu.
          itemBuilder: (context, i) => InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => audio.seek(lines[i].time),
            child: Center(
              child: AnimatedDefaultTextStyle(
                duration: motion(context, 300),
                curve: Curves.easeOut,
                style: TextStyle(
                  fontSize: i == index ? 20 : 16,
                  fontWeight: i == index ? FontWeight.w800 : FontWeight.w500,
                  // Baris yang sudah lewat lebih redup dari yang akan datang.
                  color: i == index ? scheme.primary : scheme.onSurface.withValues(alpha: i < index ? 0.3 : 0.55),
                ),
                child: Text(lines[i].text, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
