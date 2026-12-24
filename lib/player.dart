import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'api.dart';
import 'db.dart';
import 'lrc.dart';

late final SoloHandler audio;
final lyricsNow = ValueNotifier<List<LyricLine>>([]);
final loadingId = ValueNotifier<String?>(null);
final playErrors = StreamController<String>.broadcast();

Future<void> initAudio() async {
  audio = await AudioService.init(
    builder: SoloHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.arif.solotune.audio',
      androidNotificationChannelName: 'SoloTune',
      androidNotificationOngoing: true,
      androidNotificationIcon: 'drawable/ic_stat_music',
    ),
  );
  final shuffle = await getSetting('shuffle'), repeat = await getSetting('repeat');
  if (shuffle != null) await audio.setShuffleMode(AudioServiceShuffleMode.values.byName(shuffle));
  if (repeat != null) await audio.setRepeatMode(AudioServiceRepeatMode.values.byName(repeat));
}

/// Menghubungkan just_audio ke audio_service (notifikasi, layar kunci, tombol headset) dan mengatur antrean.
class SoloHandler extends BaseAudioHandler with SeekHandler {
  final player = AudioPlayer();
  List<Track> original = []; // urutan asli antrean, untuk kembali saat shuffle dimatikan
  List<Track> tracks = []; // urutan yang diputar (teracak kalau shuffle aktif)
  int index = -1;

  SoloHandler() {
    player.playbackEventStream.listen((_) => playbackState.add(_state()));
    player.playingStream.listen((_) => playbackState.add(_state()));
    player.processingStateStream.where((s) => s == ProcessingState.completed).listen((_) => skipToNext());
  }

  bool get _shuffleOn => playbackState.value.shuffleMode != AudioServiceShuffleMode.none;

  /// Antrean = daftar tempat lagu diketuk (hasil cari, riwayat, atau playlist).
  Future<void> playQueue(List<Track> list, int i) async {
    if (loadingId.value != null) return;
    original = List.of(list);
    tracks = arrangeQueue(original, list[i], _shuffleOn);
    await _playAt(tracks.indexWhere((t) => t.id == list[i].id));
  }

  Future<void> _playAt(int i) async {
    if (i < 0 || i >= tracks.length || loadingId.value != null) return;
    final t = tracks[i];
    loadingId.value = t.id;
    try {
      final cached = await cachedTrack(t.id);
      final [file as String, lyrics] = await Future.wait<String?>([
        downloadAudio(t),
        // Lagu yang pernah diputar sudah dicari liriknya; jangan buang kuota mencari lagi.
        cached?['played_at'] != null
            ? Future.value(cached!['lyrics'] as String?)
            : fetchLyrics(t).catchError((_) => null),
      ]);
      await saveTrack(t, file: file, lyrics: lyrics);
      index = i;
      lyricsNow.value = parseLrc(lyrics);
      final d = await player.setFilePath(file);
      mediaItem.add(
        MediaItem(
          id: t.id,
          title: t.title,
          artist: t.artist,
          album: t.album,
          artUri: t.art.isEmpty ? null : Uri.parse(t.art),
          duration: d ?? Duration(milliseconds: t.durationMs),
        ),
      );
      // Jangan di-await: Future play() baru selesai saat lagu berhenti, jadi loading akan tertahan.
      player.play();
    } catch (e) {
      playErrors.add('Gagal memutar ${t.title}: $e');
    } finally {
      loadingId.value = null;
    }
  }

  @override
  Future<void> skipToNext() {
    final last = index + 1 >= tracks.length;
    return _playAt(last && playbackState.value.repeatMode == AudioServiceRepeatMode.all ? 0 : index + 1);
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    playbackState.add(_withControls(playbackState.value.copyWith(shuffleMode: shuffleMode)));
    setSetting('shuffle', shuffleMode.name);
    if (index < 0) return;
    final current = tracks[index];
    tracks = arrangeQueue(original, current, _shuffleOn);
    index = tracks.indexWhere((t) => t.id == current.id);
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    playbackState.add(_withControls(playbackState.value.copyWith(repeatMode: repeatMode)));
    setSetting('repeat', repeatMode.name);
    // Repeat one ditangani just_audio sendiri, jadi event "completed" tidak muncul dan antrean tidak maju.
    await player.setLoopMode(repeatMode == AudioServiceRepeatMode.one ? LoopMode.one : LoopMode.off);
  }

  /// Tombol shuffle/repeat di notifikasi.
  @override
  Future<dynamic> customAction(String name, [Map<String, dynamic>? extras]) => switch (name) {
    'shuffle' => setShuffleMode(_shuffleOn ? AudioServiceShuffleMode.none : AudioServiceShuffleMode.all),
    'repeat' => setRepeatMode(nextRepeat(playbackState.value.repeatMode)),
    _ => super.customAction(name, extras),
  };

  @override
  Future<void> skipToPrevious() async {
    // Seperti pemutar musik umumnya: setelah 3 detik, "previous" mengulang lagu ini dulu.
    if (index <= 0 || player.position > const Duration(seconds: 3)) return player.seek(Duration.zero);
    await _playAt(index - 1);
  }

  @override
  Future<void> play() => player.play();
  @override
  Future<void> pause() => player.pause();
  @override
  Future<void> seek(Duration position) => player.seek(position);
  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }

  // Ikon *_off = versi redup (lihat res/drawable); notifikasi tidak bisa mewarnai ikon sesuai status.
  PlaybackState _withControls(PlaybackState s) => s.copyWith(
    controls: [
      MediaControl.custom(
        androidIcon: s.shuffleMode == AudioServiceShuffleMode.none ? 'drawable/ic_shuffle_off' : 'drawable/ic_shuffle',
        label: 'Acak',
        name: 'shuffle',
      ),
      MediaControl.skipToPrevious,
      player.playing ? MediaControl.pause : MediaControl.play,
      MediaControl.skipToNext,
      MediaControl.custom(
        androidIcon: switch (s.repeatMode) {
          AudioServiceRepeatMode.none => 'drawable/ic_repeat_off',
          AudioServiceRepeatMode.one => 'drawable/ic_repeat_one',
          _ => 'drawable/ic_repeat',
        },
        label: 'Ulangi',
        name: 'repeat',
      ),
    ],
    androidCompactActionIndices: const [1, 2, 3],
  );

  PlaybackState _state() => _withControls(playbackState.value).copyWith(
    systemActions: const {MediaAction.seek},
    processingState: const {
      ProcessingState.idle: AudioProcessingState.idle,
      ProcessingState.loading: AudioProcessingState.loading,
      ProcessingState.buffering: AudioProcessingState.buffering,
      ProcessingState.ready: AudioProcessingState.ready,
      ProcessingState.completed: AudioProcessingState.completed,
    }[player.processingState]!,
    playing: player.playing,
    updatePosition: player.position,
    bufferedPosition: player.bufferedPosition,
    speed: player.speed,
  );
}

/// Shuffle: [current] di depan, sisanya diacak. Tanpa shuffle: urutan asli.
List<Track> arrangeQueue(List<Track> original, Track current, bool shuffle) =>
    shuffle ? [current, ...original.where((t) => t.id != current.id).toList()..shuffle()] : List.of(original);

/// Urutan ketukan tombol repeat: mati -> ulangi semua -> ulangi satu lagu -> mati.
AudioServiceRepeatMode nextRepeat(AudioServiceRepeatMode m) => switch (m) {
  AudioServiceRepeatMode.none => AudioServiceRepeatMode.all,
  AudioServiceRepeatMode.one => AudioServiceRepeatMode.none,
  _ => AudioServiceRepeatMode.one,
};
