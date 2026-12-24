import 'package:flutter/material.dart';

import 'api.dart';
import 'db.dart';
import 'widgets.dart';

String greeting([DateTime? now]) {
  final h = (now ?? DateTime.now()).hour;
  if (h < 11) return 'Selamat pagi';
  if (h < 15) return 'Selamat siang';
  if (h < 18) return 'Selamat sore';
  return 'Selamat malam';
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final query = TextEditingController();
  List<Track>? results;
  List<Track> recent = [];
  bool searching = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    libraryVersion.addListener(_loadHistory);
  }

  @override
  void dispose() {
    libraryVersion.removeListener(_loadHistory);
    query.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final h = await history();
    if (mounted) setState(() => recent = h);
  }

  Future<void> _search(String q) async {
    if (q.trim().isEmpty) return _clear();
    setState(() => searching = true);
    try {
      final r = await searchTracks(q.trim());
      if (mounted) setState(() => results = r);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Pencarian gagal. Periksa koneksi internet lalu coba lagi.')));
      }
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  void _clear() {
    query.clear();
    setState(() => results = null);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final list = results ?? recent;
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(greeting(), style: text.titleSmall?.copyWith(color: scheme.primary)),
                        Text(
                          'Mau dengar apa hari ini?',
                          style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                  const ThemeToggleButton(),
                ],
              ),
            ),
          ),
          // Kolom cari tetap terlihat saat daftar digulir.
          SliverAppBar(
            pinned: true,
            automaticallyImplyLeading: false,
            toolbarHeight: 76,
            titleSpacing: 16,
            title: ValueListenableBuilder(
              valueListenable: query,
              builder: (context, value, _) => SearchBar(
                controller: query,
                hintText: 'Cari lagu atau artis',
                leading: const Icon(Icons.search_rounded),
                trailing: [
                  if (value.text.isNotEmpty)
                    IconButton(tooltip: 'Hapus pencarian', icon: const Icon(Icons.close_rounded), onPressed: _clear),
                ],
                textInputAction: TextInputAction.search,
                onSubmitted: _search,
              ),
            ),
          ),
          if (list.isNotEmpty && !searching)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                child: Text(
                  results == null ? 'Terakhir diputar' : 'Hasil pencarian',
                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          if (searching)
            const SliverFillRemaining(hasScrollBody: false, child: Center(child: StopMotionLoader(size: 120)))
          else if (list.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: results == null
                  ? const EmptyState(
                      Icons.headphones_rounded,
                      'Belum ada lagu yang diputar',
                      'Cari lagu favoritmu lewat kolom di atas 💗',
                    )
                  : const EmptyState(
                      Icons.search_off_rounded,
                      'Lagu tidak ditemukan',
                      'Coba kata kunci lain, misalnya judul dan nama artisnya',
                    ),
            )
          else
            SliverList.builder(itemCount: list.length, itemBuilder: (_, i) => TrackTile(list, i)),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
        ],
      ),
    );
  }
}
