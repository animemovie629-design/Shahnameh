#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
اتصال نسخهٔ ۵ (پوستهٔ AppShell) به نقطهٔ ورود اصلی برنامه + هماهنگی نسخه.

این اسکریپت یک‌بار در CI اجرا می‌شود و:
  ۱) main.dart را به AppShell وصل می‌کند (خانه/دانشنامه/کودکان/نقشه).
  ۲) امکانات «ادامهٔ دقیق مطالعه» و «دوره» را به StoryLineScreen اضافه می‌کند.
  ۳) موتور صوتی مشترک را جای پخش‌کنندهٔ شکننده می‌نشیند
     (خروج از صفحه، پخش را نابود نمی‌کند؛ سرعت و خوانش حفظ می‌شود).
  ۴) kAppVersion را از pubspec.yaml هماهنگ می‌کند (منبع واحد نسخه).
  ۵) latestVersion در updates.json را هماهنگ می‌کند.

اسکریپت «مطابق‌ساز» است: اگر پیش‌تر اعمال شده باشد، بدون تغییر عبور می‌کند.
هر لنگرِ (anchor) پیدا نشده یعنی ساختار فایل عوض شده و اسکریپت با خطا می‌ایستد
تا هیچ‌وقت خرابیِ بی‌صدا رخ ندهد.
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAIN = os.path.join(ROOT, "lib", "main.dart")
PUBSPEC = os.path.join(ROOT, "pubspec.yaml")
UPDATES = os.path.join(ROOT, "updates.json")


def read(path: str) -> str:
    with open(path, "r", encoding="utf-8") as f:
        return f.read()


def write(path: str, content: str) -> None:
    with open(path, "w", encoding="utf-8", newline="") as f:
        f.write(content)


def pubspec_version() -> str:
    src = read(PUBSPEC)
    m = re.search(r"^version:\s*([0-9]+\.[0-9]+\.[0-9]+)", src, re.M)
    if not m:
        raise SystemExit("FATAL: version not found in pubspec.yaml")
    return m.group(1)


def replace_once(src: str, old: str, new: str, label: str,
                 applied_marker: "str | None" = None) -> str:
    if applied_marker is not None and applied_marker in src:
        print(f"  [=] {label}: قبلاً اعمال شده — رد شد")
        return src
    if old not in src:
        raise SystemExit(
            f"FATAL: anchor not found for '{label}'.\n"
            "ساختار main.dart تغییر کرده؛ اسکریپت را با کد واقعی هماهنگ کنید."
        )
    src = src.replace(old, new, 1)
    print(f"  [+] {label}: اعمال شد")
    return src


# ---------------------------------------------------------------------------
# کد تازهٔ موتور صوتی مشترک + پخش‌کنندهٔ نو
# ---------------------------------------------------------------------------
AUDIO_ENGINE_CODE = '''/// موتور صوتی مشترک — یک‌بار ساخته می‌شود و با خروج از صفحهٔ مطالعه
/// نابود نمی‌شود؛ خوانش فعال، سرعت و تنظیمات آن در بازگشت حفظ می‌ماند.
class _AudioEngine {
  _AudioEngine._();

  static final _AudioEngine instance = _AudioEngine._();

  static const List<double> speeds = [0.75, 1.0, 1.25, 1.5, 2.0];
  static const List<String> speedLabels = ['۰٫۷۵', '۱', '۱٫۲۵', '۱٫۵', '۲'];

  AudioPlayer? _player;
  final List<VoidCallback> _listeners = <VoidCallback>[];

  String loadedUrl = '';
  String? _loadingUrl;
  int speedIdx = 1;
  bool playing = false;

  AudioPlayer? get player => _player;
  bool get isLoading => _loadingUrl != null;

  void addListener(VoidCallback l) {
    if (!_listeners.contains(l)) _listeners.add(l);
  }

  void removeListener(VoidCallback l) => _listeners.remove(l);

  void _notify() {
    for (final l in List<VoidCallback>.from(_listeners)) {
      l();
    }
  }

  Future<void> _ensurePlayer() async {
    if (_player != null) return;
    final p = AudioPlayer();
    _player = p;
    // اشتراک این جریان تا پایان عمر برنامه زنده می‌ماند — موتور هرگز نابود نمی‌شود.
    p.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed &&
          state.playing) {
        unawaited(p.pause());
        unawaited(p.seek(Duration.zero));
      }
      playing = state.playing;
      _notify();
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      speedIdx = (prefs.getInt('audioSpeedIdx') ?? 1)
          .clamp(0, speeds.length - 1);
    } catch (_) {
      // حافظه در دسترس نیست — سرعت پیش‌فرض.
    }
    _notify();
  }

  Future<void> pause() async {
    await _player?.pause();
  }

  Future<void> seekTo(double seconds) async {
    await _player?.seek(Duration(seconds: seconds.round()));
  }

  Future<void> setSpeedIdx(int idx) async {
    if (idx < 0 || idx >= speeds.length || idx == speedIdx) return;
    speedIdx = idx;
    await _player?.setSpeed(speeds[idx]);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('audioSpeedIdx', idx);
    } catch (_) {
      // ذخیرهٔ سرعت اختیاری است؛ نباید پخش را مزاحم کند.
    }
    _notify();
  }

  /// بارگذاری و پخش نشانی تازه؛ اگر خوانش بخش دیگری فعال باشد،
  /// خوانش تازه جای آن را می‌گیرد (به‌جای توقفِ بی‌دلیل).
  Future<void> loadAndPlay(String url) async {
    await _ensurePlayer();
    _loadingUrl = url;
    _notify();
    try {
      if (loadedUrl != url) {
        await _player!.setUrl(url);
        await _player!.setSpeed(speeds[speedIdx]);
        loadedUrl = url;
      }
      _loadingUrl = null;
      unawaited(_player!.play().catchError((Object _) {}));
    } catch (_) {
      _loadingUrl = null;
      _notify();
      rethrow;
    }
    _notify();
  }
}

class _AudioBar extends StatefulWidget {
  final List<AudioTrack> tracks;

  const _AudioBar({super.key, required this.tracks});

  @override
  State<_AudioBar> createState() => _AudioBarState();
}

class _AudioBarState extends State<_AudioBar>
    with AutomaticKeepAliveClientMixin {
  // با اسکرول کردن ابیات، صدا قطع نشود
  @override
  bool get wantKeepAlive => true;

  final _AudioEngine _engine = _AudioEngine.instance;
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    _engine.addListener(_onEngineChanged);
  }

  @override
  void dispose() {
    // فقط شنوندهٔ همین ویجت آزاد می‌شود؛ موتور صوتی زنده می‌ماند.
    _engine.removeListener(_onEngineChanged);
    super.dispose();
  }

  void _onEngineChanged() {
    if (mounted) setState(() {});
  }

  bool get _isCurrentTrackLoaded =>
      _engine.loadedUrl == widget.tracks[_selected].url &&
      widget.tracks[_selected].url.isNotEmpty;

  bool get _playing => _engine.playing && _isCurrentTrackLoaded;

  String _fmtDuration(Duration? d) {
    if (d == null || d.inSeconds <= 0) return '۰:۰۰';
    final ss = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return toFa('${d.inMinutes}:$ss');
  }

  Future<void> _toggle() async {
    final track = widget.tracks[_selected];
    // اگر خوانش فعال متعلق به بخش دیگری است، آن را متوقف نکن؛
    // خوانش همین بخش را جای آن بنشان.
    if (_engine.playing && _isCurrentTrackLoaded) {
      await _engine.pause();
      return;
    }
    if (track.url.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('خوانش صوتی این بخش در دسترس نیست'),
          duration: Duration(seconds: 2)));
      return;
    }
    try {
      await _engine.loadAndPlay(track.url);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('پخش خوانش ممکن نشد — اتصال اینترنت را بررسی کنید'),
          duration: Duration(seconds: 2)));
    }
  }

  Future<void> _setSpeed(int idx) async {
    await _engine.setSpeedIdx(idx);
  }

  Future<void> _seek(double seconds) async {
    await _engine.seekTo(seconds);
  }

  void _selectTrack(int? v) {
    if (v == null || v == _selected) return;
    setState(() => _selected = v);
    unawaited(_engine.pause());
  }

  void _prevNext(int delta) {
    final v = (_selected + delta).clamp(0, widget.tracks.length - 1);
    _selectTrack(v);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final track = widget.tracks[_selected];
    final player = _engine.player;
    final isCurrentLoading =
        _engine.isLoading && !_isCurrentTrackLoaded;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 1.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: accent.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: _playing ? 'توقف خوانش' : 'پخش خوانش',
                  iconSize: 34,
                  color: accent,
                  icon: isCurrentLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child:
                              CircularProgressIndicator(strokeWidth: 2.4))
                      : Icon(_playing
                          ? Icons.pause_circle_filled
                          : Icons.play_circle_fill),
                  onPressed: _toggle,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('خوانش صوتی (گنجور)',
                          style: TextStyle(
                              fontSize: 11,
                              color: accent,
                              fontWeight: FontWeight.bold)),
                      DropdownButton<int>(
                        value: _selected,
                        isExpanded: true,
                        isDense: true,
                        underline: const SizedBox.shrink(),
                        items: List.generate(widget.tracks.length, (i) {
                          final t = widget.tracks[i];
                          return DropdownMenuItem<int>(
                            value: i,
                            child: Text(
                              t.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          );
                        }),
                        onChanged: _selectTrack,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'خوانش قبلی',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.skip_previous, size: 22),
                  color: accent,
                  onPressed:
                      _selected > 0 ? () => _prevNext(-1) : null,
                ),
                IconButton(
                  tooltip: 'خوانش بعدی',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.skip_next, size: 22),
                  color: accent,
                  onPressed: _selected < widget.tracks.length - 1
                      ? () => _prevNext(1)
                      : null,
                ),
                Tooltip(
                  message: 'سرعت پخش',
                  child: TextButton(
                    onPressed: () => _setSpeed(
                        (_engine.speedIdx + 1) % _AudioEngine.speeds.length),
                    child: Text(
                      '${_AudioEngine.speedLabels[_engine.speedIdx]}×',
                      style: TextStyle(
                          color: accent,
                          fontSize: 13,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
            if (player != null)
              StreamBuilder<Duration>(
                stream: player.positionStream,
                builder: (context, snap) {
                  final pos = snap.data ?? Duration.zero;
                  final dur = player.duration ?? Duration.zero;
                  final maxS = dur.inSeconds > 0
                      ? dur.inSeconds.toDouble()
                      : 1.0;
                  final val = pos.inSeconds
                      .toDouble()
                      .clamp(0.0, maxS);
                  return Row(
                    children: [
                      Text(_fmtDuration(pos),
                          style: const TextStyle(
                              fontSize: 11, color: Colors.grey)),
                      Expanded(
                        child: Slider(
                          value: val,
                          max: maxS,
                          onChanged:
                              dur.inSeconds > 0 ? (v) => _seek(v) : null,
                        ),
                      ),
                      Text(_fmtDuration(dur),
                          style: const TextStyle(
                              fontSize: 11, color: Colors.grey)),
                    ],
                  );
                },
              )
            else
              SizedBox(
                height: 18,
                child: Row(
                  children: [
                    Icon(Icons.music_note,
                        size: 15,
                        color:
                            track.url.isEmpty ? Colors.grey : accent),
                    const SizedBox(width: 6),
                    Text(
                      'برای جابه‌جایی و سرعت پخش، نخست خوانش را پخش کنید',
                      style: TextStyle(
                          fontSize: 11,
                          color: track.url.isEmpty
                              ? Colors.grey
                              : Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

'''


def patch_main(src: str, version: str) -> str:
    print("— lib/main.dart —")

    # ۱) سرصفحه
    src = replace_once(
        src,
        "// شاهنامه فردوسی — نسخه ۴",
        "// شاهنامه فردوسی — نسخه ۵",
        "سرصفحهٔ نسخه",
        applied_marker="— نسخه ۵",
    )

    # ۲) واردکردن پوستهٔ نسخه ۵ و داده‌ها
    old_imports = "import 'package:url_launcher/url_launcher.dart';"
    new_imports = (
        "import 'package:url_launcher/url_launcher.dart';\n"
        "\n"
        "import 'shahnameh5_data.dart';\n"
        "import 'shahnameh5_home.dart';"
    )
    src = replace_once(
        src, old_imports, new_imports, "واردکردن shahnameh5_home",
        applied_marker="import 'shahnameh5_home.dart';",
    )

    # ۳) منبع واحد نسخه: kAppVersion از pubspec.yaml
    m = re.search(r"const String kAppVersion = '([^']*)';", src)
    if not m:
        raise SystemExit("FATAL: kAppVersion constant not found")
    if m.group(1) != version:
        src = (src[:m.start()] + "const String kAppVersion = '" + version +
               "';" + src[m.end():])
        print("  [+] kAppVersion → " + version)
    else:
        print("  [=] kAppVersion هماهنگ است")

    # ۴) اتصال AppShell به نقطهٔ ورود
    old_home = (
        "      home: _settingsLoaded\n"
        "          ? StoryLineScreen(\n"
        "              settings: _settings,\n"
        "              onSettingsChanged: _updateSettings,\n"
        "            )\n"
        "          : const Scaffold(body: Center(child: CircularProgressIndicator())),"
    )
    new_home = (
        "      home: _settingsLoaded\n"
        "          ? AppShell(\n"
        "              settings: _settings,\n"
        "              onSettingsChanged: _updateSettings,\n"
        "            )\n"
        "          : const Scaffold(body: Center(child: CircularProgressIndicator())),"
    )
    src = replace_once(src, old_home, new_home, "home → AppShell",
                       applied_marker="? AppShell(")

    # ۵) فیلدها و پارامترهای تازهٔ StoryLineScreen
    old_ctor = (
        "class StoryLineScreen extends StatefulWidget {\n"
        "  final ReaderSettings settings;\n"
        "  final ValueChanged<ReaderSettings> onSettingsChanged;\n"
        "\n"
        "  const StoryLineScreen({\n"
        "    super.key,\n"
        "    required this.settings,\n"
        "    required this.onSettingsChanged,\n"
        "  });"
    )
    new_ctor = (
        "class StoryLineScreen extends StatefulWidget {\n"
        "  final ReaderSettings settings;\n"
        "  final ValueChanged<ReaderSettings> onSettingsChanged;\n"
        "  final ShahnamehPeriod? period; // فیلتر دوره (از PeriodPickerScreen)\n"
        "  final List<StorySection>? initialStories; // دادهٔ ازپیش‌بارخوردهٔ AppShell\n"
        "  final Map<String, String>? initialDictionary;\n"
        "  final bool autoContinue; // بازگشت مستقیم به داستان/بخش/بیت ذخیره‌شده\n"
        "\n"
        "  const StoryLineScreen({\n"
        "    super.key,\n"
        "    required this.settings,\n"
        "    required this.onSettingsChanged,\n"
        "    this.period,\n"
        "    this.initialStories,\n"
        "    this.initialDictionary,\n"
        "    this.autoContinue = false,\n"
        "  });"
    )
    src = replace_once(src, old_ctor, new_ctor, "پارامترهای StoryLineScreen",
                       applied_marker="this.autoContinue = false,")

    # ۶) _initData — استفاده از دادهٔ ازپیش‌بارخورده + فیلتر دوره + ادامهٔ دقیق
    old_load = (
        "      final String shahnamehStr =\n"
        "          await rootBundle.loadString('assets/shahnameh.json');\n"
        "      final List<dynamic> shahnamehJson = json.decode(shahnamehStr);\n"
        "      final loadedStories =\n"
        "          shahnamehJson.map((e) => StorySection.fromJson(e)).toList();\n"
        "\n"
        "      final String dictStr =\n"
        "          await rootBundle.loadString('assets/dictionary.json');\n"
        "      final Map<String, dynamic> dictJson = json.decode(dictStr);\n"
        "      final loadedDict = dictJson.map((k, v) => MapEntry(k, v.toString()));\n"
        "\n"
        "      if (!mounted) return;\n"
        "      setState(() {\n"
        "        allStories = loadedStories;\n"
        "        filteredStories = loadedStories;\n"
        "        dictionary = loadedDict;\n"
        "        positions = posMap;\n"
        "        isLoading = false;\n"
        "      });\n"
        "      _fetchOnlineUpdates();"
    )
    new_load = (
        "      // داده‌ها ممکن است از AppShell ازپیش‌بارخورده باشند؛ در آن صورت\n"
        "      // خواندن دوبارهٔ فایل‌های حجیم لازم نیست.\n"
        "      List<StorySection> loadedStories;\n"
        "      Map<String, String> loadedDict;\n"
        "      if (widget.initialStories != null) {\n"
        "        loadedStories = widget.initialStories!;\n"
        "        loadedDict = Map<String, String>.from(\n"
        "            widget.initialDictionary ?? const {});\n"
        "      } else {\n"
        "        final String shahnamehStr =\n"
        "            await rootBundle.loadString('assets/shahnameh.json');\n"
        "        final List<dynamic> shahnamehJson = json.decode(shahnamehStr);\n"
        "        loadedStories =\n"
        "            shahnamehJson.map((e) => StorySection.fromJson(e)).toList();\n"
        "\n"
        "        final String dictStr =\n"
        "            await rootBundle.loadString('assets/dictionary.json');\n"
        "        final Map<String, dynamic> dictJson = json.decode(dictStr);\n"
        "        loadedDict = dictJson.map((k, v) => MapEntry(k, v.toString()));\n"
        "      }\n"
        "\n"
        "      if (!mounted) return;\n"
        "      setState(() {\n"
        "        allStories = loadedStories;\n"
        "        dictionary = loadedDict;\n"
        "        positions = posMap;\n"
        "        isLoading = false;\n"
        "      });\n"
        "      _applyFilters();\n"
        "      _fetchOnlineUpdates();\n"
        "      if (widget.autoContinue) _autoContinueToSavedVerse();"
    )
    src = replace_once(src, old_load, new_load, "_initData دادهٔ آماده",
                       applied_marker="if (widget.autoContinue)")

    # ۷) روش «ادامهٔ دقیق مطالعه»
    old_pos = (
        "    final vi = story.episodes[epIdx]\n"
        "        .verses\n"
        "        .indexWhere((v) => '${v.coupletIndex}' == '$ci');\n"
        "    return vi >= 0 ? vi : null;\n"
        "  }\n"
    )
    new_pos = (
        "    final vi = story.episodes[epIdx]\n"
        "        .verses\n"
        "        .indexWhere((v) => '${v.coupletIndex}' == '$ci');\n"
        "    return vi >= 0 ? vi : null;\n"
        "  }\n"
        "\n"
        "  /// «ادامه مطالعهٔ دقیق»: بازگشت مستقیم به داستان، بخش و بیت ذخیره‌شده.\n"
        "  void _autoContinueToSavedVerse() {\n"
        "    final story = _continueStory;\n"
        "    if (story == null || !mounted) return;\n"
        "    final epIdx = _continueEpisodeIndex ?? 0;\n"
        "    final pos = positions[story.catId];\n"
        "    final vi = _verseIndexFromPos(story, pos);\n"
        "    _openEpisode(story, epIdx, initialVerseIndex: vi);\n"
        "  }\n"
    )
    src = replace_once(src, old_pos, new_pos, "متد ادامهٔ دقیق مطالعه",
                       applied_marker="void _autoContinueToSavedVerse() {")

    # ۸) فیلتر دوره در _applyFilters
    old_filter = "      filteredStories = allStories.where((s) {\n"
    new_filter = (
        "      final base = widget.period == null\n"
        "          ? allStories\n"
        "          : allStories\n"
        "              .where((s) => periodOfCatId(s.catId) == widget.period)\n"
        "              .toList();\n"
        "      filteredStories = base.where((s) {\n"
    )
    src = replace_once(src, old_filter, new_filter, "فیلتر دورهٔ مطالعه",
                       applied_marker="periodOfCatId(s.catId) == widget.period")

    # ۹) موتور صوتی مشترک
    if "_AudioEngine" in src:
        print("  [=] موتور صوتی مشترک: قبلاً اعمال شده — رد شد")
    else:
        start = src.find("class _AudioBar extends StatefulWidget {")
        end_anchor = ("// ---------------------------------------------------------"
                      "------------------\n// دانشنامه شخصیت‌ها و داستان‌ها")
        end = src.find(end_anchor)
        if start < 0:
            raise SystemExit("FATAL: _AudioBar widget class not found")
        if end < 0 or end <= start:
            raise SystemExit("FATAL: audio class end anchor not found")
        src = src[:start] + AUDIO_ENGINE_CODE + src[end:]
        print("  [+] موتور صوتی مشترک: اعمال شد")

    # ۱۰) چهار دستهٔ دانشنامه: فیلد categoryKey روی CharacterInfo
    src = replace_once(
        src,
        "  final String era; // اساطیری / کیانی / تاریخی\n",
        "  final String era; // اساطیری / کیانی / تاریخی\n"
        "  final String categoryKey; // دستهٔ دانشنامه: heroes / gods / demons / beasts\n",
        "فیلد categoryKey",
        applied_marker="final String categoryKey;",
    )
    src = replace_once(
        src,
        "    required this.era,\n    required this.desc,\n    this.father,",
        "    required this.era,\n    required this.desc,\n"
        "    this.categoryKey = 'heroes',\n    this.father,",
        "پارامتر categoryKey",
        applied_marker="this.categoryKey = 'heroes',",
    )
    src = replace_once(
        src,
        "      era: j['era']?.toString() ?? 'شاهنامه',",
        "      era: j['era']?.toString() ?? 'شاهنامه',\n"
        "      categoryKey: (j['categoryKey'] ?? 'heroes').toString(),",
        "خواندن categoryKey از داده",
        applied_marker="(j['categoryKey'] ?? 'heroes').toString(),",
    )

    # ۱۱) فیلتر چهار دسته در دانشنامه
    src = replace_once(
        src,
        "  String _roleFilter = 'همه';",
        "  String _roleFilter = 'همه';\n"
        "  String _catFilter = kAllCategoriesLabel; // دستهٔ فعال دانشنامه",
        "فیلد دستهٔ دانشنامه",
        applied_marker="String _catFilter = kAllCategoriesLabel;",
    )
    src = replace_once(
        src,
        "    return d.characters.where((c) {\n"
        "      if (_roleFilter != 'همه' && c.role != _roleFilter) return false;",
        "    return d.characters.where((c) {\n"
        "      if (_catFilter != kAllCategoriesLabel &&\n"
        "          c.categoryKey != _catFilter) {\n"
        "        return false;\n"
        "      }\n"
        "      if (_roleFilter != 'همه' && c.role != _roleFilter) return false;",
        "اعمال فیلتر دسته",
        applied_marker="c.categoryKey != _catFilter",
    )

    # ۱۲) چیپ‌های چهار دسته بالای فیلتر نقش‌ها
    src = replace_once(
        src,
        "        SizedBox(\n"
        "          height: 46,\n"
        "          child: ListView(\n"
        "            scrollDirection: Axis.horizontal,\n"
        "            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),\n"
        "            children: _roles\n",
        "        SizedBox(\n"
        "          height: 46,\n"
        "          child: ListView(\n"
        "            scrollDirection: Axis.horizontal,\n"
        "            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),\n"
        "            children: categoryFilterChips(\n"
        "              context: context,\n"
        "              selected: _catFilter,\n"
        "              onSelect: (r) {\n"
        "                if (mounted) {\n"
        "                  setState(() => _catFilter = r);\n"
        "                }\n"
        "              },\n"
        "            ),\n"
        "          ),\n"
        "        ),\n"
        "        SizedBox(\n"
        "          height: 46,\n"
        "          child: ListView(\n"
        "            scrollDirection: Axis.horizontal,\n"
        "            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),\n"
        "            children: _roles\n",
        "چیپ‌های چهار دسته",
        applied_marker="children: categoryFilterChips(",
    )

    # ۱۳) عنوان دوره در نوار بالای صفحهٔ خط داستانی
    src = replace_once(
        src,
        "      appBar: AppBar(\n"
        "        title: const Text('شاهنامه فردوسی',\n"
        "            style: TextStyle(fontWeight: FontWeight.bold)),\n"
        "        actions: [\n"
        "          IconButton(\n"
        "            tooltip: 'کتابخانه من (نشان‌ها، یادداشت‌ها، تاریخچه)',",
        "      appBar: AppBar(\n"
        "        title: Text(\n"
        "            widget.period == null\n"
        "                ? 'شاهنامه فردوسی'\n"
        "                : periodTitle(widget.period!),\n"
        "            style: const TextStyle(fontWeight: FontWeight.bold)),\n"
        "        actions: [\n"
        "          IconButton(\n"
        "            tooltip: 'کتابخانه من (نشان‌ها، یادداشت‌ها، تاریخچه)',",
        "عنوان دوره در AppBar",
        applied_marker="periodTitle(widget.period!)",
    )

    return src


def patch_updates(version: str) -> None:
    if not os.path.exists(UPDATES):
        print("— updates.json یافت نشد؛ رد شد —")
        return
    with open(UPDATES, "r", encoding="utf-8") as f:
        data = json.load(f)
    latest = data.get("latestVersion")
    if not isinstance(latest, dict):
        latest = {}
        data["latestVersion"] = latest
    if latest.get("name") == version:
        print("— updates.json: نسخه هماهنگ است —")
        return
    latest["name"] = version
    latest.setdefault(
        "url", "https://github.com/animemovie629-design/Shahnameh/releases/latest")
    with open(UPDATES, "w", encoding="utf-8", newline="") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print("— updates.json: latestVersion.name → " + version + " —")


def sanity(src: str) -> None:
    opens = src.count("{")
    closes = src.count("}")
    if opens != closes:
        raise SystemExit(
            "FATAL: brace imbalance after patch: " + str(opens) +
            " vs " + str(closes))
    for marker in ("AppShell(", "_AudioEngine", "autoContinue",
                   "shahnameh5_home.dart", "_autoContinueToSavedVerse"):
        if marker not in src:
            raise SystemExit("FATAL: sanity marker missing: " + marker)
    print("— بررسی سلامت ساختار: درست —")


def main() -> None:
    version = pubspec_version()
    print("نسخهٔ منبع واحد (pubspec): " + version)
    src = read(MAIN)
    patched = patch_main(src, version)
    if patched != src:
        sanity(patched)
        write(MAIN, patched)
    else:
        print("— main.dart نیازی به تغییر نداشت —")
    patch_updates(version)
    print("اتصال نسخهٔ ۵ کامل شد.")


if __name__ == "__main__":
    main()
