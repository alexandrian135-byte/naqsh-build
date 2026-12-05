import 'dart:async';

import 'package:flutter/material.dart';

import 'native.dart';
import 'naqsh_theme.dart';
import 'screen_batch.dart';
import 'screen_editor.dart';
import 'screen_prepared.dart';
import 'screen_presets.dart';
import 'screen_remover.dart';
import 'session.dart';
import 'widgets.dart';

/// جلسة واحدة مشتركة بين الشاشات.
final EditorSession appSession = EditorSession();

/// دخول التطبيق: خط ذهبي يقطع الشاشة ثم تظهر الكلمة. حركتان بسيطتان فقط.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: NM.entrance);

  @override
  void initState() {
    super.initState();
    appSession.init();
    _c.forward().then((_) async {
      await Future<void>.delayed(NM.entranceHold);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(nRoute(const HomeScreen()));
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: NC.ink,
      body: Center(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final line = const Interval(0.0, 0.45, curve: NM.curve).transform(_c.value);
            final word = const Interval(0.35, 0.85, curve: NM.curve).transform(_c.value);
            final sub = const Interval(0.7, 1.0, curve: NM.curve).transform(_c.value);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Opacity(
                  opacity: word,
                  child: Transform.scale(
                    scale: 0.9 + 0.1 * word,
                    child: Text(S.appName, style: ntext(NT.display * 1.7, color: NC.gold, w: FontWeight.w900, engraved: true)),
                  ),
                ),
                const SizedBox(height: NS.sm),
                SizedBox(
                  width: 180,
                  height: 6,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      width: 180 * line,
                      height: 4,
                      decoration: BoxDecoration(
                        color: NC.gold,
                        borderRadius: BorderRadius.circular(2),
                        boxShadow: const [BoxShadow(color: NC.goldDeep, blurRadius: 8)],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: NS.md),
                Opacity(opacity: sub, child: Text(S.appNameLatin, style: ntext(NT.body, color: NC.textDim))),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// حالة النموذج كما هي، مع زر التحميل. تُحدَّث وحدها أثناء التحميل.
class ModelBanner extends StatefulWidget {
  const ModelBanner({super.key});
  @override
  State<ModelBanner> createState() => _ModelBannerState();
}

class _ModelBannerState extends State<ModelBanner> {
  ModelState _s = ModelState.unknown;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final s = await Native.modelStatus();
    if (!mounted) return;
    setState(() => _s = s == ModelState.missing && _s == ModelState.downloading ? ModelState.downloading : s);
    _t?.cancel();
    if (_s == ModelState.downloading) {
      _t = Timer(const Duration(seconds: 4), _check);
    }
  }

  Future<void> _download() async {
    setState(() => _s = ModelState.downloading);
    final r = await Native.installModel();
    if (!mounted) return;
    setState(() => _s = r);
    if (r == ModelState.downloading) {
      _t?.cancel();
      _t = Timer(const Duration(seconds: 4), _check);
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String text;
    Color color;
    IconData icon;
    switch (_s) {
      case ModelState.ready:
        text = S.modelReady;
        color = NC.good;
        icon = Icons.check_circle_outline_rounded;
        break;
      case ModelState.missing:
        text = S.modelMissing;
        color = NC.warn;
        icon = Icons.download_for_offline_outlined;
        break;
      case ModelState.downloading:
        text = S.modelDownloading;
        color = NC.warn;
        icon = Icons.downloading_rounded;
        break;
      case ModelState.unavailable:
        text = S.modelUnavailable;
        color = NC.bad;
        icon = Icons.error_outline_rounded;
        break;
      case ModelState.unknown:
        text = S.working;
        color = NC.textDim;
        icon = Icons.hourglass_empty_rounded;
        break;
    }
    return NTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatusLine(text: text, color: color, icon: icon),
          if (_s == ModelState.missing) ...[
            const SizedBox(height: NS.sm),
            NButton(label: S.modelDownload, icon: Icons.download_rounded, onTap: _download),
          ],
          if (_s == ModelState.downloading || _s == ModelState.unavailable) ...[
            const SizedBox(height: NS.sm),
            NButton(label: S.modelRecheck, dim: true, icon: Icons.refresh_rounded, onTap: _check),
          ],
        ],
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = <(String, String, IconData, Widget Function())>[
      (S.homeNew, S.homeNewSub, Icons.add_photo_alternate_outlined, () => EditorScreen(session: appSession)),
      (S.homePrepared, S.homePreparedSub, Icons.layers_outlined, () => PreparedScreen(session: appSession)),
      (S.homeBatch, S.homeBatchSub, Icons.collections_outlined, () => BatchScreen(session: appSession)),
      (S.homeRemover, S.homeRemoverSub, Icons.content_cut_rounded, () => RemoverScreen(session: appSession)),
      (S.homePresets, S.homePresetsSub, Icons.bookmarks_outlined, () => PresetsScreen(session: appSession)),
    ];
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(NS.page),
          children: [
            const SizedBox(height: NS.md),
            Reveal(
              index: 0,
              child: Row(
                children: [
                  Text(S.appName, style: ntext(NT.display, color: NC.gold, w: FontWeight.w900, engraved: true)),
                  const SizedBox(width: NS.md),
                  Text(S.appNameLatin, style: ntext(NT.body, color: NC.textDim)),
                ],
              ),
            ),
            const SizedBox(height: NS.xs),
            Reveal(index: 1, child: Text(S.tagline, style: ntext(NT.body, color: NC.textDim, w: FontWeight.w500))),
            const SizedBox(height: NS.lg),
            Reveal(index: 2, child: const ModelBanner()),
            const SizedBox(height: NS.md),
            for (var i = 0; i < items.length; i++)
              Reveal(
                index: 3 + i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: NS.md),
                  child: NTile(
                    onTap: () => Navigator.of(context).push(nRoute(items[i].$4())),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(color: NC.gold, borderRadius: BorderRadius.circular(NR.chip)),
                          child: Icon(items[i].$3, color: NC.goldInk, size: 30),
                        ),
                        const SizedBox(width: NS.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(items[i].$1, style: ntext(NT.title, engraved: true, w: FontWeight.w800)),
                              const SizedBox(height: 2),
                              Text(items[i].$2, style: ntext(NT.small, color: NC.textDim, w: FontWeight.w500)),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_left_rounded, color: NC.gold, size: 30),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: NS.sm),
            Reveal(index: 8, child: Text(S.offlineNote, style: ntext(NT.tiny, color: NC.textDim, w: FontWeight.w500))),
          ],
        ),
      ),
    );
  }
}
