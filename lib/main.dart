import 'package:flutter/material.dart';

import 'api.dart';
import 'db.dart';
import 'player.dart';
import 'splash.dart';
import 'theme.dart';

final messenger = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Database & tema dulu (cepat) supaya loading screen langsung tampil dengan tema yang benar.
  await openDb();
  if (await getSetting('theme') == 'dark') themeMode.value = ThemeMode.dark;
  // Sisanya disiapkan selama loading screen berjalan.
  final ready = () async {
    await loadCachedIds();
    await initAudio();
    playErrors.stream.listen((m) => messenger.currentState?.showSnackBar(SnackBar(content: Text(m))));
  }();
  ready.ignore(); // galatnya ditampilkan oleh SplashScreen, bukan dilempar sebagai error tak tertangani
  runApp(SoloTune(ready));
}

class SoloTune extends StatelessWidget {
  final Future<void> ready;
  const SoloTune(this.ready, {super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: themeMode,
    builder: (_, mode, _) => MaterialApp(
      title: 'SoloTune',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messenger,
      themeMode: mode,
      // Warna berpindah halus saat ganti terang/gelap.
      themeAnimationDuration: WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 500),
      themeAnimationCurve: Curves.easeInOutCubic,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: SplashScreen(ready),
    ),
  );
}
