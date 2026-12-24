import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'shell.dart';
import 'widgets.dart';

/// Loading screen 5 detik: animasi stop motion dari 6 gambar, progress bar, dan kredit pembuat.
/// Aplikasi disiapkan di belakang ([ready]); pindah ke beranda setelah keduanya selesai.
class SplashScreen extends StatefulWidget {
  final Future<void> ready;
  const SplashScreen(this.ready, {super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  static const duration = Duration(seconds: 5);
  static const frames = 6, frameMs = 130; // ±6 kali putaran dalam 5 detik: cepat, seperti stop motion
  late final c = AnimationController(vsync: this, duration: duration)..forward();
  bool loaded = false;
  Object? error;

  @override
  void initState() {
    super.initState();
    widget.ready.then(
      (_) {
        if (mounted) setState(() => loaded = true);
      },
      onError: (Object e) {
        if (mounted) setState(() => error = e);
      },
    );
    Future.wait([widget.ready, Future.delayed(duration)]).then((_) => _go(), onError: (_) {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Muat semua frame lebih dulu supaya tidak berkedip di putaran pertama.
    for (var i = 1; i <= frames; i++) {
      precacheImage(AssetImage('assets/loading/$i.webp'), context);
    }
  }

  void _go() {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: motion(context, 700),
        pageBuilder: (_, _, _) => const AppShell(),
        transitionsBuilder: (_, anim, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
          child: ScaleTransition(
            scale: Tween(begin: 1.04, end: 1.0).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Animation<double> _phase(double from, double to, {Curve curve = Curves.easeOutCubic}) =>
      MediaQuery.disableAnimationsOf(context)
      ? kAlwaysCompleteAnimation
      : CurvedAnimation(
          parent: c,
          curve: Interval(from, to, curve: curve),
        );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final still = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      body: Container(
        // Penuhi seluruh layar; tanpa ini lebar mengikuti isi (progress bar).
        constraints: const BoxConstraints.expand(),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [scheme.primaryContainer, scheme.surface, scheme.surface],
            stops: const [0, 0.55, 1],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final landscape = box.maxWidth > box.maxHeight;
              final artSize = [
                box.maxWidth * (landscape ? 0.38 : 0.7),
                box.maxHeight * (landscape ? 0.7 : 0.42),
                360.0,
              ].reduce((a, b) => a < b ? a : b);

              final art = FadeTransition(
                opacity: _phase(0, 0.12),
                child: ScaleTransition(
                  scale: Tween(begin: 0.8, end: 1.0).animate(_phase(0, 0.16, curve: Curves.easeOutBack)),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: scheme.primary.withValues(alpha: 0.28), blurRadius: 70, spreadRadius: 6),
                      ],
                    ),
                    child: AnimatedBuilder(
                      animation: c,
                      builder: (_, _) {
                        final frame = still ? 0 : (c.value * duration.inMilliseconds ~/ frameMs) % frames;
                        return Image.asset(
                          'assets/loading/${frame + 1}.webp',
                          width: artSize,
                          height: artSize,
                          gaplessPlayback: true,
                          excludeFromSemantics: true,
                        );
                      },
                    ),
                  ),
                ),
              );

              final info = FadeTransition(
                opacity: _phase(0.06, 0.22),
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, 0.2), end: Offset.zero).animate(_phase(0.06, 0.24)),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'SoloTune',
                        style: text.displaySmall?.copyWith(
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tempat lagu-lagu kita, kapan pun kamu kangen',
                        style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 32),
                      SizedBox(
                        width: [box.maxWidth * 0.72, 320.0].reduce((a, b) => a < b ? a : b),
                        child: AnimatedBuilder(
                          animation: c,
                          builder: (_, _) {
                            final pct = (c.value * 100).round();
                            return Column(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: c.value,
                                    minHeight: 8,
                                    backgroundColor: scheme.surfaceContainerHighest,
                                    semanticsLabel: 'Memuat SoloTune',
                                    semanticsValue: '$pct%',
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: error != null
                                          ? Text(
                                              'Gagal memuat aplikasi',
                                              style: text.labelLarge?.copyWith(color: scheme.error),
                                            )
                                          : TypingText(
                                              loveLines,
                                              style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
                                            ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      '$pct%',
                                      style: text.labelLarge?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: scheme.primary,
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              );

              final credit = FadeTransition(
                opacity: _phase(0.15, 0.32),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Dibuat oleh', style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
                      const SizedBox(height: 2),
                      Text(
                        'Calon Suamimu Arif Rachmat Darmawan',
                        textAlign: TextAlign.center,
                        style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: scheme.primary),
                      ),
                    ],
                  ),
                ),
              );

              return landscape
                  ? Column(
                      children: [
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              art,
                              const SizedBox(width: 48),
                              Flexible(child: info),
                            ],
                          ),
                        ),
                        credit,
                      ],
                    )
                  : Column(
                      children: [
                        const Spacer(flex: 3),
                        art,
                        const SizedBox(height: 36),
                        info,
                        const Spacer(flex: 4),
                        credit,
                      ],
                    );
            },
          ),
        ),
      ),
    );
  }
}

/// Kalimat yang diketik bergantian selama loading.
const loveLines = [
  'Lagi nyiapin lagu buat kamu…',
  'Semoga harimu lagi baik, ya',
  'Ada lagu yang bikin aku inget kamu',
  'Dengerinnya santai aja, nggak usah buru-buru',
  'Makasih udah mau dengerin bareng',
  'Nanti kita nyanyi bareng, ya',
  'Kamu lagi senyum nggak sekarang?',
  'Sebentar, playlist-nya aku rapihin dulu',
];

/// Mengetik kalimat huruf demi huruf, diam sebentar, lalu ganti kalimat berikutnya.
class TypingText extends StatefulWidget {
  final List<String> lines;
  final TextStyle? style;
  const TypingText(this.lines, {this.style, super.key});
  @override
  State<TypingText> createState() => _TypingTextState();
}

class _TypingTextState extends State<TypingText> {
  static const tick = Duration(milliseconds: 40), holdTicks = 22; // ±0,9 detik diam setelah selesai mengetik
  late final order = [...widget.lines]..shuffle(Random());
  int line = 0, chars = 0, hold = 0;
  Timer? timer;

  void _step() {
    if (chars < order[line].length) {
      chars++;
    } else if (++hold >= holdTicks) {
      line = (line + 1) % order.length;
      chars = hold = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      chars = order[line].length; // tanpa animasi: tampilkan utuh
    } else {
      timer ??= Timer.periodic(tick, (_) => setState(_step));
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final full = order[line];
    final typing = chars < full.length;
    final cursorOn = typing || (hold ~/ 6).isEven; // kursor berkedip saat jeda
    return Semantics(
      label: full,
      excludeSemantics: true,
      child: Text(
        '${full.substring(0, chars)}${cursorOn ? '|' : ' '}',
        style: widget.style,
        maxLines: 2,
      ),
    );
  }
}
