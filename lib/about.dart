import 'package:flutter/material.dart';

import 'api.dart';
import 'player.dart';
import 'theme.dart';

Future<void> confirmClearCache(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final (count, bytes) = await cacheSize();
  if (!context.mounted) return;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.cleaning_services_rounded),
      title: const Text('Hapus cache lagu?'),
      content: Text(
        '$count lagu tersimpan (${mb(bytes)}).\n\n'
        'Riwayat dan playlist tetap ada, tapi lagu harus diunduh lagi (pakai kuota) saat diputar.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
      ],
    ),
  );
  if (ok != true) return;
  // Lagu yang sedang diputar atau sedang diunduh tidak ikut dihapus.
  final freed = await clearCache({?audio.mediaItem.value?.id, ?loadingId.value});
  messenger.showSnackBar(SnackBar(content: Text('${mb(freed)} dibebaskan')));
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
      child: Text(
        title,
        style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: scheme.primary),
      ),
    );

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          // Tetap enak dibaca di tablet / layar lebar.
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              Text('Tentang', style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              Card(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [scheme.primaryContainer, scheme.surfaceContainerLow],
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(colors: [scheme.primary, scheme.tertiary]),
                        ),
                        child: CircleAvatar(
                          radius: 60,
                          backgroundColor: scheme.surface,
                          backgroundImage: const AssetImage('assets/logo.webp'),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Arif Rachmat Darmawan',
                        style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text('Yang bikin SoloTune buat kamu', style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
              ),
              section('Buat kamu'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.favorite_rounded, color: scheme.primary),
                      const SizedBox(height: 12),
                      Text(
                        'Aplikasi ini aku bikin sendiri, khusus buat kamu. Biar kalau lagi kangen, '
                        'kamu tinggal putar lagu kita dan ikut nyanyi liriknya.\n\n'
                        'Kalau ada yang error, bilang aja ya. Nanti aku benerin, asal kamu yang nemenin.',
                        style: text.bodyLarge?.copyWith(height: 1.5),
                      ),
                    ],
                  ),
                ),
              ),
              section('Pengaturan'),
              Card(
                child: Column(
                  children: [
                    ValueListenableBuilder(
                      valueListenable: themeMode,
                      builder: (_, mode, _) => SwitchListTile(
                        secondary: const Icon(Icons.dark_mode_rounded),
                        title: const Text('Tema gelap'),
                        value: mode == ThemeMode.dark,
                        onChanged: (_) => toggleTheme(),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.cleaning_services_rounded),
                      title: const Text('Hapus cache lagu'),
                      subtitle: const Text('Kosongkan ruang penyimpanan HP'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => confirmClearCache(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Center(
                child: Text(
                  '© 2026 Arif Rachmat Darmawan',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
