import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import 'config.dart';

class Track {
  final String id, title, artist, album, art;
  final int durationMs;
  const Track(this.id, this.title, this.artist, this.album, this.art, this.durationMs);

  factory Track.fromSpotify(Map<String, dynamic> j) => Track(
    j['id'],
    j['name'],
    (j['artists'] as List).map((a) => a['name']).join(', '),
    j['album']['name'],
    (j['album']['images'] as List).firstOrNull?['url'] ?? '',
    j['duration_ms'],
  );

  factory Track.fromMap(Map<String, Object?> m) => Track(
    m['id'] as String,
    m['title'] as String,
    m['artist'] as String,
    m['album'] as String,
    m['art'] as String,
    m['duration_ms'] as int,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'artist': artist,
    'album': album,
    'art': art,
    'duration_ms': durationMs,
  };
}

final _dio = Dio(BaseOptions(headers: {'User-Agent': 'SoloTune/1.0'}));
final _yt = YoutubeExplode();
// Client bawaan package (3.1.0) kena 403/PO token sejak pertengahan 2026; visionOS masih jalan tanpa JS solver.
// shortcut: disalin dari PR #389 youtube_explode_dart; hapus kalau versi package baru sudah memuatnya.
const _visionOs = YoutubeApiClient({
  'context': {
    'client': {
      'clientName': 'VISIONOS',
      'clientVersion': '1.02',
      'deviceMake': 'Apple',
      'deviceModel': 'RealityDevice17,1',
      'osName': 'visionOS',
      'osVersion': '26.5.23O471',
      'userAgent':
          'Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15',
      'hl': 'en',
      'timeZone': 'UTC',
      'utcOffsetMinutes': 0,
    },
  },
}, 'https://www.youtube.com/youtubei/v1/player?prettyPrint=false');
String? _token;
DateTime _tokenExpiry = DateTime(0);

Future<String> _spotifyToken() async {
  if (_token != null && DateTime.now().isBefore(_tokenExpiry)) return _token!;
  final res = await _dio.post(
    'https://accounts.spotify.com/api/token',
    data: {'grant_type': 'client_credentials'},
    options: Options(
      contentType: Headers.formUrlEncodedContentType,
      headers: {'Authorization': 'Basic ${base64.encode(utf8.encode('$spotifyClientId:$spotifyClientSecret'))}'},
    ),
  );
  _token = res.data['access_token'];
  _tokenExpiry = DateTime.now().add(Duration(seconds: res.data['expires_in'] - 60));
  return _token!;
}

Future<List<Track>> searchTracks(String q) async {
  final res = await _dio.get(
    'https://api.spotify.com/v1/search',
    queryParameters: {'q': q, 'type': 'track', 'limit': 10},
    options: Options(headers: {'Authorization': 'Bearer ${await _spotifyToken()}'}),
  );
  return (res.data['tracks']['items'] as List).map((j) => Track.fromSpotify(j)).toList();
}

final _wrongVersions = [
  'karaoke',
  'instrumental',
  'minus one',
  'cover',
  'remix',
  'live',
  'sped up',
  'slowed',
  'reverb',
  'nightcore',
  '8d',
  'acoustic',
  'piano',
  'lofi',
  'lo-fi',
  'mashup',
  'tiktok',
  'dj',
].map((w) => RegExp("\\b$w\\b")).toList();

/// Skor kecocokan video YouTube dengan lagu Spotify; makin kecil makin cocok.
/// Durasi saja tidak cukup: versi karaoke/cover sering durasinya sama persis tapi liriknya tidak pas.
int matchScore(Track t, String title, String author, Duration? duration) {
  final vt = title.toLowerCase(), want = t.title.toLowerCase(), channel = author.toLowerCase();
  var s = ((duration?.inMilliseconds ?? 0) - t.durationMs).abs() ~/ 1000; // 1 poin per detik selisih
  for (final w in _wrongVersions) {
    if (w.hasMatch(vt) && !w.hasMatch(want)) s += 100;
  }
  // Judul harus memuat judul lagu (tanpa embel-embel " - Remastered", "(feat. ...)"), agar tidak salah lagu.
  String norm(String x) => x.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  if (!norm(title).contains(norm(want.split(' - ').first.split(' (').first))) s += 50;
  if (channel.endsWith('- topic')) {
    s -= 10; // audio album resmi dari YouTube Music, paling pas dengan lirik
  } else if (t.artist
      .toLowerCase()
      .split(', ')
      .any((a) => channel.replaceAll(' ', '').contains(a.replaceAll(' ', '')))) {
    s -= 5; // channel resmi artis
  }
  if (vt.contains('official audio')) s -= 3;
  return s;
}

/// YouTube Music dulu (audio album resmi, timing sama dengan lirik LRCLIB), lalu YouTube biasa sebagai cadangan.
Future<VideoId> findVideo(Track t) async {
  try {
    final songs = await _ytMusicSongs('${t.artist} ${t.title}');
    int score(YtmSong s) => matchScore(t, s.title, '${s.artist} - Topic', s.duration);
    if (songs.isNotEmpty) {
      final best = songs.reduce((a, b) => score(a) <= score(b) ? a : b);
      // <= -7: judul cocok, selisih durasi maksimal 3 detik, bukan versi karaoke/cover.
      if (score(best) <= -7) return VideoId(best.id);
    }
  } catch (_) {
    // API YouTube Music tidak resmi; kalau gagal cukup pakai pencarian YouTube biasa.
  }
  final results = await _yt.search.search('${t.artist} - ${t.title}');
  if (results.isEmpty) throw Exception('Lagu tidak ditemukan di YouTube');
  int score(Video v) => matchScore(t, v.title, v.author, v.duration);
  return results.take(10).reduce((a, b) => score(a) <= score(b) ? a : b).id;
}

typedef YtmSong = ({String id, String title, String artist, Duration? duration});

// shortcut: API internal YouTube Music (tanpa dokumentasi), bisa berubah sewaktu-waktu; findVideo sudah punya cadangan.
Future<List<YtmSong>> _ytMusicSongs(String query) async {
  final res = await _dio.post(
    'https://music.youtube.com/youtubei/v1/search?prettyPrint=false',
    options: Options(headers: {'Origin': 'https://music.youtube.com'}),
    data: {
      'context': {
        'client': {'clientName': 'WEB_REMIX', 'clientVersion': '1.20251210.01.00', 'hl': 'en'},
      },
      'query': query,
      'params': 'EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D', // filter "Lagu"
    },
  );
  return parseYtMusicSongs(res.data);
}

/// Ambil daftar lagu dari respons pencarian YouTube Music (kolom 2: "Artis • Album • 3:55").
List<YtmSong> parseYtMusicSongs(Object? json) {
  final out = <YtmSong>[];
  void walk(Object? o) {
    if (o is Map) {
      final r = o['musicResponsiveListItemRenderer'];
      if (r is Map) {
        final id = r['playlistItemData']?['videoId'];
        final cols = [
          for (final c in (r['flexColumns'] as List? ?? []))
            [
              for (final run in (c['musicResponsiveListItemFlexColumnRenderer']?['text']?['runs'] as List? ?? []))
                run['text'],
            ].join(),
        ];
        if (id is String && cols.length >= 2) {
          final parts = cols[1].split(' • ');
          out.add((id: id, title: cols[0], artist: parts.first, duration: _parseClock(parts.last)));
        }
      }
      o.values.forEach(walk);
    } else if (o is List) {
      o.forEach(walk);
    }
  }

  walk(json);
  return out;
}

/// "3:55" atau "1:02:03" -> Duration; null kalau bukan format jam.
Duration? _parseClock(String s) {
  final parts = s.split(':').map(int.tryParse).toList();
  if (parts.length < 2 || parts.contains(null)) return null;
  return Duration(seconds: parts.fold(0, (a, b) => a * 60 + b!));
}

/// Cari video YouTube yang durasinya paling dekat dengan lagu Spotify, lalu unduh audionya ke HP.
/// ID lagu yang audionya sudah ada di HP; dipakai untuk penanda di daftar lagu.
final cachedIds = ValueNotifier<Set<String>>({});

Future<void> loadCachedIds() async {
  cachedIds.value = {
    await for (final f in (await _audioDir()).list())
      if (f.path.endsWith('.m4a')) f.uri.pathSegments.last.split('.').first,
  };
}

Future<Directory> _audioDir() async {
  final dir = Directory('${(await getApplicationSupportDirectory()).path}/audio');
  return dir.create(recursive: true);
}

/// Jumlah lagu dan total byte audio yang tersimpan di HP.
Future<(int, int)> cacheSize() async {
  var count = 0, bytes = 0;
  await for (final f in (await _audioDir()).list()) {
    if (f is File && f.path.endsWith('.m4a')) {
      count++;
      bytes += await f.length();
    }
  }
  return (count, bytes);
}

/// Hapus semua audio tersimpan kecuali lagu [keepIds] (yang sedang diputar/diunduh). Mengembalikan byte yang dibebaskan.
Future<int> clearCache(Set<String> keepIds) async {
  var freed = 0;
  await for (final f in (await _audioDir()).list()) {
    final id = f.uri.pathSegments.last.split('.').first;
    if (f is! File || keepIds.contains(id)) continue;
    freed += await f.length();
    await f.delete();
  }
  cachedIds.value = cachedIds.value.intersection(keepIds);
  return freed;
}

/// Hapus audio satu lagu. Mengembalikan byte yang dibebaskan (0 kalau belum tersimpan).
Future<int> deleteCached(String id) async {
  final f = File('${(await _audioDir()).path}/$id.m4a');
  if (!await f.exists()) return 0;
  final bytes = await f.length();
  await f.delete();
  cachedIds.value = {...cachedIds.value}..remove(id);
  return bytes;
}

String mb(int bytes) => '${(bytes / 1048576).toStringAsFixed(1)} MB';

Future<String> downloadAudio(Track t) async {
  final dir = await _audioDir();
  final file = File('${dir.path}/${t.id}.m4a');
  if (await file.exists()) return file.path;

  final manifest = await _yt.videos.streamsClient.getManifest(await findVideo(t), ytClients: [_visionOs]);
  // m4a (AAC) karena iOS tidak bisa memutar webm/opus.
  final stream = manifest.audioOnly.where((s) => s.container == StreamContainer.mp4).withHighestBitrate();

  // shortcut: lagu baru diputar setelah selesai diunduh (beberapa detik); ganti ke streaming bertahap kalau terasa lambat.
  final part = File('${file.path}.part');
  final sink = part.openWrite();
  try {
    await sink.addStream(_yt.videos.streamsClient.get(stream));
    await sink.close();
    await part.rename(file.path);
    cachedIds.value = {...cachedIds.value, t.id};
  } catch (_) {
    await sink.close();
    if (await part.exists()) await part.delete();
    rethrow;
  }
  return file.path;
}

/// Lirik sinkron (format LRC) dari LRCLIB, null kalau tidak ada.
Future<String?> fetchLyrics(Track t) async {
  final ok = Options(validateStatus: _anyStatus);
  final exact = await _dio.get(
    'https://lrclib.net/api/get',
    options: ok,
    queryParameters: {
      'track_name': t.title,
      'artist_name': t.artist.split(', ').first,
      'album_name': t.album,
      'duration': t.durationMs ~/ 1000,
    },
  );
  if (exact.statusCode == 200 && exact.data['syncedLyrics'] != null) return exact.data['syncedLyrics'];

  final search = await _dio.get(
    'https://lrclib.net/api/search',
    options: ok,
    queryParameters: {'track_name': t.title, 'artist_name': t.artist.split(', ').first},
  );
  if (search.statusCode != 200) return null;
  return (search.data as List).map((e) => e['syncedLyrics']).whereType<String>().firstOrNull;
}

bool _anyStatus(int? _) => true;
