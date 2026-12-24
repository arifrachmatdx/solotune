import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'api.dart';

late final Database db;

/// Naik setiap riwayat/playlist berubah; halaman yang menampilkannya memuat ulang.
final libraryVersion = ValueNotifier(0);

void _changed() => libraryVersion.value++;

Future<void> openDb() async {
  db = await openDatabase(
    join(await getDatabasesPath(), 'solotune.db'),
    version: 2,
    onCreate: (d, _) async {
      await d.execute(
        'CREATE TABLE tracks(id TEXT PRIMARY KEY, title TEXT, artist TEXT, album TEXT, art TEXT, '
        'duration_ms INTEGER, file TEXT, lyrics TEXT, played_at INTEGER)',
      );
      await d.execute('CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT)');
      await _createPlaylistTables(d);
    },
    onUpgrade: (d, from, _) async {
      if (from < 2) await _createPlaylistTables(d);
    },
  );
}

Future<void> _createPlaylistTables(Database d) async {
  await d.execute('CREATE TABLE playlists(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT)');
  await d.execute(
    'CREATE TABLE playlist_tracks(playlist_id INTEGER, track_id TEXT, added_at INTEGER, '
    'PRIMARY KEY(playlist_id, track_id))',
  );
}

Future<Map<String, Object?>?> cachedTrack(String id) async =>
    (await db.query('tracks', where: 'id = ?', whereArgs: [id])).firstOrNull;

Future<void> saveTrack(Track t, {required String file, String? lyrics}) async {
  await db.insert('tracks', {
    ...t.toMap(),
    'file': file,
    'lyrics': lyrics,
    'played_at': DateTime.now().millisecondsSinceEpoch,
  }, conflictAlgorithm: ConflictAlgorithm.replace);
  _changed();
}

Future<List<Track>> history() async => (await db.query(
  'tracks',
  where: 'played_at IS NOT NULL',
  orderBy: 'played_at DESC',
  limit: 50,
)).map(Track.fromMap).toList();

Future<String?> getSetting(String key) async =>
    (await db.query('settings', where: 'key = ?', whereArgs: [key])).firstOrNull?['value'] as String?;

Future<void> setSetting(String key, String value) =>
    db.insert('settings', {'key': key, 'value': value}, conflictAlgorithm: ConflictAlgorithm.replace);

/// Setiap baris: id, name, n (jumlah lagu), art (cover lagu pertama, untuk sampul playlist).
Future<List<Map<String, Object?>>> playlists() => db.rawQuery(
  'SELECT p.id, p.name, COUNT(pt.track_id) AS n, '
  '(SELECT t.art FROM playlist_tracks x JOIN tracks t ON t.id = x.track_id '
  'WHERE x.playlist_id = p.id ORDER BY x.added_at LIMIT 1) AS art FROM playlists p '
  'LEFT JOIN playlist_tracks pt ON pt.playlist_id = p.id GROUP BY p.id ORDER BY p.name COLLATE NOCASE',
);

Future<int> createPlaylist(String name) async {
  final id = await db.insert('playlists', {'name': name});
  _changed();
  return id;
}

Future<void> renamePlaylist(int id, String name) async {
  await db.update('playlists', {'name': name}, where: 'id = ?', whereArgs: [id]);
  _changed();
}

Future<void> deletePlaylist(int id) async {
  await db.transaction((tx) async {
    await tx.delete('playlist_tracks', where: 'playlist_id = ?', whereArgs: [id]);
    await tx.delete('playlists', where: 'id = ?', whereArgs: [id]);
  });
  _changed();
}

Future<void> addToPlaylist(int playlistId, Track t) async {
  // Lagu dari hasil cari belum ada di tabel tracks; simpan metadatanya saja (tanpa file, tanpa played_at).
  await db.insert('tracks', t.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
  await db.insert('playlist_tracks', {
    'playlist_id': playlistId,
    'track_id': t.id,
    'added_at': DateTime.now().millisecondsSinceEpoch,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  _changed();
}

Future<void> removeFromPlaylist(int playlistId, String trackId) async {
  await db.delete('playlist_tracks', where: 'playlist_id = ? AND track_id = ?', whereArgs: [playlistId, trackId]);
  _changed();
}

Future<List<Track>> playlistTracks(int playlistId) async => (await db.rawQuery(
  'SELECT t.* FROM playlist_tracks pt JOIN tracks t ON t.id = pt.track_id '
  'WHERE pt.playlist_id = ? ORDER BY pt.added_at',
  [playlistId],
)).map(Track.fromMap).toList();
