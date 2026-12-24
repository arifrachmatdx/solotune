import 'package:flutter_test/flutter_test.dart';
import 'package:solotune/api.dart';
import 'package:solotune/lrc.dart';
import 'package:solotune/player.dart';

void main() {
  test('parseLrc mengurutkan baris dan menangani beberapa tag waktu', () {
    final lines = parseLrc('[ar: x]\n[00:12.50]Dua\n[00:01.00][00:30.00]Satu\nbukan lirik');
    expect(lines.map((l) => l.text), ['Satu', 'Dua', 'Satu']);
    expect(lines[1].time, const Duration(milliseconds: 12500));
    expect(currentLine(lines, Duration.zero), -1);
    expect(currentLine(lines, const Duration(seconds: 13)), 1);
    expect(parseLrc(null), isEmpty);
  });

  test('arrangeQueue: shuffle menaruh lagu aktif di depan tanpa kehilangan lagu', () {
    final list = [for (var i = 0; i < 20; i++) Track('$i', 't$i', 'a', 'b', '', 1000)];
    final mixed = arrangeQueue(list, list[7], true);
    expect(mixed.first.id, '7');
    expect(mixed.map((t) => t.id).toSet(), list.map((t) => t.id).toSet());
    expect(mixed.length, list.length);
    expect(arrangeQueue(list, list[7], false).map((t) => t.id), list.map((t) => t.id));
  });

  test('matchScore menghindari karaoke dan mengutamakan channel resmi', () {
    const t = Track('x', 'Jatuh Suka', 'Tulus', 'Manusia', '', 235000);
    const d = Duration(seconds: 235);
    final karaoke = matchScore(t, 'Tulus - Jatuh Suka (Karaoke) | GMusic', 'GMusic Entertainment', d);
    final fan = matchScore(t, 'Tulus - Jatuh Suka (Lyrics)', 'Funka Troll', const Duration(seconds: 236));
    final official = matchScore(t, 'TULUS - Jatuh Suka (Official Lyric Video)', 'Tulus', const Duration(seconds: 238));
    final topic = matchScore(t, 'Jatuh Suka', 'Tulus - Topic', d);
    expect(topic, lessThan(official));
    expect(official, lessThan(fan));
    expect(fan, lessThan(karaoke));
    // Kata di dalam kata lain tidak dihitung ("deliver" bukan "live").
    expect(matchScore(t, 'Jatuh Suka - deliverance edit', 'x', d), lessThan(100));
    // Judul lagu yang memang "Live" tidak dihukum.
    const live = Track('y', 'Bohemian Rhapsody - Live Aid', 'Queen', 'Live Aid', '', 360000);
    expect(matchScore(live, 'Queen - Bohemian Rhapsody (Live Aid 1985)', 'Queen Official', const Duration(seconds: 360)), lessThan(0));
  });

  test('matchScore menolak judul lagu lain walau durasinya sama', () {
    const t = Track('x', 'Hati-Hati di Jalan', 'Tulus', 'Manusia', '', 242000);
    expect(matchScore(t, 'Hati Hati Di Jalan', 'Tulus - Topic', const Duration(seconds: 242)), lessThanOrEqualTo(-7));
    expect(matchScore(t, 'Rahasia Hati', 'NIDJI - Topic', const Duration(seconds: 242)), greaterThan(-7));
  });

  test('parseYtMusicSongs membaca judul, artis, dan durasi', () {
    Map col(String text) => {
          'musicResponsiveListItemFlexColumnRenderer': {
            'text': {
              'runs': [for (final p in text.split('|')) {'text': p}]
            }
          }
        };
    final json = {
      'contents': [
        {
          'musicResponsiveListItemRenderer': {
            'playlistItemData': {'videoId': 'qrnJL6P-QqQ'},
            'flexColumns': [col('Jatuh Suka'), col('Tulus| • |Manusia| • |3:55'), col('179M plays')],
          }
        },
        {'somethingElse': true},
      ]
    };
    final songs = parseYtMusicSongs(json);
    expect(songs.length, 1);
    expect(songs.first.id, 'qrnJL6P-QqQ');
    expect(songs.first.artist, 'Tulus');
    expect(songs.first.duration, const Duration(minutes: 3, seconds: 55));
  });
}
