import 'package:flutter/material.dart';

import 'about.dart';
import 'home.dart';
import 'player_page.dart';
import 'playlists.dart';

/// Kerangka utama: tiga tab + mini player di atas navigasi bawah.
class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int tab = 0;

  @override
  Widget build(BuildContext context) => PopScope(
    // Tombol kembali di tab lain: pindah ke Beranda dulu, bukan langsung keluar.
    canPop: tab == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) setState(() => tab = 0);
    },
    child: Scaffold(
      // IndexedStack menjaga hasil pencarian & posisi gulir saat pindah tab.
      body: IndexedStack(index: tab, children: const [HomePage(), PlaylistsPage(), AboutPage()]),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Beranda',
              ),
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                selectedIcon: Icon(Icons.library_music_rounded),
                label: 'Playlist',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Tentang',
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
