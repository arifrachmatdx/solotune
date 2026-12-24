class LyricLine {
  final Duration time;
  final String text;
  const LyricLine(this.time, this.text);
}

final _tag = RegExp(r'\[(\d+):(\d+(?:\.\d+)?)\]');

/// Mengubah teks LRC ("[01:23.45] lirik") menjadi baris berurutan waktu.
List<LyricLine> parseLrc(String? lrc) {
  if (lrc == null) return [];
  final lines = <LyricLine>[];
  for (final raw in lrc.split('\n')) {
    final tags = _tag.allMatches(raw).toList();
    if (tags.isEmpty) continue;
    final text = raw.substring(tags.last.end).trim();
    for (final m in tags) {
      final ms = (int.parse(m[1]!) * 60000 + double.parse(m[2]!) * 1000).round();
      lines.add(LyricLine(Duration(milliseconds: ms), text));
    }
  }
  return lines..sort((a, b) => a.time.compareTo(b.time));
}

/// Index baris yang sedang dinyanyikan pada [pos], -1 bila belum mulai.
int currentLine(List<LyricLine> lines, Duration pos) => lines.lastIndexWhere((l) => l.time <= pos);
