// ============================================================================
// شاهنامه فردوسی — نسخه ۴.۰
// اپلیکیشن آفلاین شاهنامه با خط داستانی، معنی بیت‌به‌بیت گنجور، خوانش صوتی،
// واژه‌نامه جامع، سه حالت مطالعه، ادامه مطالعه و پیشرفت خواندن.
// منبع داده: گنجور (ganjoor.net) — فرهنگ معین آزاد — فونت وزیرمتن (OFL)
// ============================================================================
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, rootBundle;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ShahnamehApp());
}

const String kAppVersion = '4.0.0';
const String kUpdatesUrl =
    'https://raw.githubusercontent.com/animemovie629-design/Shahnameh/main/updates.json';
const String kReleasesUrl =
    'https://github.com/animemovie629-design/Shahnameh/releases/latest';
const String kVajehyabUrl = 'https://vajehyab.com/?q=';
const String kGanjoorSite = 'https://ganjoor.net';

// ---------------------------------------------------------------------------
// مدل داده — هماهنگ با assets/shahnameh.json نسخه ۴
// ---------------------------------------------------------------------------
class Verse {
  final int coupletIndex;
  final String firstHemistich;
  final String secondHemistich;
  final String summary; // معنی بیت از گنجور (می‌تواند خالی باشد)

  Verse({
    required this.coupletIndex,
    required this.firstHemistich,
    required this.secondHemistich,
    required this.summary,
  });

  factory Verse.fromJson(Map<String, dynamic> json) {
    final ci = json['ci'];
    return Verse(
      coupletIndex: ci is int ? ci : int.tryParse('$ci') ?? 0,
      firstHemistich: json['m1'] ?? '',
      secondHemistich: json['m2'] ?? '',
      summary: json['sum'] ?? '',
    );
  }

  String get fullText => '$firstHemistich $secondHemistich'.trim();
}

class AudioTrack {
  final String title;
  final String url;

  AudioTrack({required this.title, required this.url});

  factory AudioTrack.fromJson(Map<String, dynamic> json) =>
      AudioTrack(title: json['title'] ?? 'خوانش گنجور', url: json['url'] ?? '');
}

class StoryEpisode {
  final int id;
  final String title;
  final String intro;
  final String ganjoorUrl;
  final List<AudioTrack> audio;
  final List<Verse> verses;

  StoryEpisode({
    required this.id,
    required this.title,
    required this.intro,
    required this.ganjoorUrl,
    required this.audio,
    required this.verses,
  });

  factory StoryEpisode.fromJson(Map<String, dynamic> json) {
    final audioList = (json['audio'] as List?) ?? [];
    final verseList = (json['verses'] as List?) ?? [];
    return StoryEpisode(
      id: json['id'] ?? 0,
      title: json['title'] ?? 'بخش داستان',
      intro: json['intro'] ?? '',
      ganjoorUrl: json['ganjoorUrl'] ?? kGanjoorSite,
      audio: audioList.map((a) => AudioTrack.fromJson(a)).toList(),
      verses: verseList.map((v) => Verse.fromJson(v)).toList(),
    );
  }
}

class StorySection {
  final int catId;
  final String title;
  final String era;
  final String intro;
  final String scholarEnd;
  final String ganjoorUrl;
  final List<StoryEpisode> episodes;

  StorySection({
    required this.catId,
    required this.title,
    required this.era,
    required this.intro,
    required this.scholarEnd,
    required this.ganjoorUrl,
    required this.episodes,
  });

  factory StorySection.fromJson(Map<String, dynamic> json) {
    final epList = (json['episodes'] as List?) ?? [];
    return StorySection(
      catId: json['catId'] ?? 0,
      title: json['title'] ?? '',
      era: json['era'] ?? 'شاهنامه',
      intro: json['intro'] ?? '',
      scholarEnd: json['scholarEnd'] ?? '',
      ganjoorUrl: json['ganjoorUrl'] ?? kGanjoorSite,
      episodes: epList.map((e) => StoryEpisode.fromJson(e)).toList(),
    );
  }
}

// ---------------------------------------------------------------------------
// ابزارها
// ---------------------------------------------------------------------------
const Map<String, String> _faDigits = {
  '0': '۰',
  '1': '۱',
  '2': '۲',
  '3': '۳',
  '4': '۴',
  '5': '۵',
  '6': '۶',
  '7': '۷',
  '8': '۸',
  '9': '۹',
};

/// تبدیل ارقام لاتین به فارسی برای نمایش.
String toFa(Object value) {
  return '$value'.replaceAllMapped(
    RegExp(r'[0-9]'),
    (m) => _faDigits[m.group(0)] ?? m.group(0)!,
  );
}

/// حذف اعراب و علائم برای جستجوی واژه.
String stripDiacritics(String input) {
  return input
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640\u200c]'), '')
      .replaceAll(RegExp(r'[،؛.؟!«»:()\[\]]'), '')
      .trim();
}

enum ReadingMode { light, sepia, dark }

ReadingMode modeFromString(String? s) {
  switch (s) {
    case 'sepia':
      return ReadingMode.sepia;
    case 'dark':
      return ReadingMode.dark;
    default:
      return ReadingMode.light;
  }
}

String modeToString(ReadingMode m) {
  switch (m) {
    case ReadingMode.sepia:
      return 'sepia';
    case ReadingMode.dark:
      return 'dark';
    case ReadingMode.light:
      return 'light';
  }
}

// ---------------------------------------------------------------------------
// اپلیکیشن
// ---------------------------------------------------------------------------
class ShahnamehApp extends StatefulWidget {
  const ShahnamehApp({super.key});

  @override
  State<ShahnamehApp> createState() => _ShahnamehAppState();
}

class _ShahnamehAppState extends State<ShahnamehApp> {
  ReadingMode _mode = ReadingMode.light;
  double _fontSize = 18.0;
  bool _settingsLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _mode = modeFromString(prefs.getString('readingMode'));
      _fontSize = prefs.getDouble('fontSize') ?? 18.0;
      _settingsLoaded = true;
    });
  }

  Future<void> _changeMode(ReadingMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('readingMode', modeToString(mode));
    if (!mounted) return;
    setState(() => _mode = mode);
  }

  Future<void> _changeFontSize(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('fontSize', value);
    if (!mounted) return;
    setState(() => _fontSize = value);
  }

  ThemeData _buildTheme(ReadingMode mode) {
    final ColorScheme scheme;
    final Color scaffold;
    final Color card;
    final AppBarTheme appBar;

    switch (mode) {
      case ReadingMode.sepia:
        scaffold = const Color(0xFFF6ECD9);
        card = const Color(0xFFFDF6E5);
        scheme = const ColorScheme.light(
          primary: Color(0xFF6D4C2F),
          onPrimary: Color(0xFFF8ECD9),
          secondary: Color(0xFF9C6B2F),
          surface: Color(0xFFFDF6E5),
          onSurface: Color(0xFF3E2F1C),
        );
        appBar = AppBarTheme(
          backgroundColor: const Color(0xFF5B4426),
          foregroundColor: const Color(0xFFF5E6C4),
          centerTitle: true,
          elevation: 2,
        );
        break;
      case ReadingMode.dark:
        scaffold = const Color(0xFF12151C);
        card = const Color(0xFF1C212B);
        scheme = const ColorScheme.dark(
          primary: Color(0xFFD4AF37),
          onPrimary: Colors.black,
          secondary: Color(0xFFC9A227),
          surface: Color(0xFF1C212B),
          onSurface: Color(0xFFE8E3D5),
        );
        appBar = AppBarTheme(
          backgroundColor: const Color(0xFF181D26),
          foregroundColor: const Color(0xFFD4AF37),
          centerTitle: true,
          elevation: 2,
        );
        break;
      case ReadingMode.light:
        scaffold = const Color(0xFFFBF8F1);
        card = Colors.white;
        scheme = const ColorScheme.light(
          primary: Color(0xFF1B365D),
          onPrimary: Colors.white,
          secondary: Color(0xFFB8860B),
          surface: Colors.white,
          onSurface: Color(0xFF212121),
        );
        appBar = AppBarTheme(
          backgroundColor: const Color(0xFF1B365D),
          foregroundColor: Color(0xFFF9E79F),
          centerTitle: true,
          elevation: 2,
        );
        break;
    }

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Vazirmatn',
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffold,
      cardColor: card,
      appBarTheme: appBar,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'شاهنامه فردوسی',
      debugShowCheckedModeBanner: false,
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: _buildTheme(ReadingMode.light),
      darkTheme: _buildTheme(ReadingMode.dark),
      themeMode: _mode == ReadingMode.dark ? ThemeMode.dark : ThemeMode.light,
      home: _settingsLoaded
          ? StoryLineScreen(
              mode: _mode,
              fontSize: _fontSize,
              onModeChanged: _changeMode,
              onFontSizeChanged: _changeFontSize,
            )
          : const Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }
}

// ---------------------------------------------------------------------------
// صفحه اصلی: خط داستانی
// ---------------------------------------------------------------------------
class StoryLineScreen extends StatefulWidget {
  final ReadingMode mode;
  final double fontSize;
  final Function(ReadingMode) onModeChanged;
  final Function(double) onFontSizeChanged;

  const StoryLineScreen({
    super.key,
    required this.mode,
    required this.fontSize,
    required this.onModeChanged,
    required this.onFontSizeChanged,
  });

  @override
  State<StoryLineScreen> createState() => _StoryLineScreenState();
}

class _StoryLineScreenState extends State<StoryLineScreen> {
  List<StorySection> allStories = [];
  List<StorySection> filteredStories = [];
  Map<String, String> dictionary = {};
  Map<String, String> onlineScholarNotes = {};
  Set<String> bookmarkedTitles = {};
  Set<String> visitedIds = {};
  bool isLoading = true;
  bool loadFailed = false;
  bool showOnlyBookmarks = false;
  String searchQuery = '';
  Timer? _debounce;

  String? updateVersionName;
  String? updateVersionUrl;

  int? lastReadCatId;
  int? lastReadPoemId;
  final Map<int, int> _storyPositions = {};

  final Map<int, String> _storyHaystackCache = {};

  @override
  void initState() {
    super.initState();
    _initData();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _initData() async {
    setState(() {
      isLoading = true;
      loadFailed = false;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      bookmarkedTitles = (prefs.getStringList('bookmarks') ?? []).toSet();
      visitedIds = (prefs.getStringList('visited') ?? []).toSet();
      lastReadCatId = prefs.getInt('lastReadCatId');
      lastReadPoemId = prefs.getInt('lastReadPoemId');
      for (final k in prefs.getKeys()) {
        if (k.startsWith('storyPos_')) {
          final cid = int.tryParse(k.substring('storyPos_'.length));
          final eid = prefs.getInt(k);
          if (cid != null && eid != null) _storyPositions[cid] = eid;
        }
      }

      final String shahnamehStr =
          await rootBundle.loadString('assets/shahnameh.json');
      final List<dynamic> shahnamehJson = json.decode(shahnamehStr);
      final loadedStories =
          shahnamehJson.map((e) => StorySection.fromJson(e)).toList();

      final String dictStr =
          await rootBundle.loadString('assets/dictionary.json');
      final Map<String, dynamic> dictJson = json.decode(dictStr);
      final loadedDict = dictJson.map((k, v) => MapEntry(k, v.toString()));

      if (!mounted) return;
      setState(() {
        allStories = loadedStories;
        filteredStories = loadedStories;
        dictionary = loadedDict;
        isLoading = false;
      });
      _fetchOnlineUpdates();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        loadFailed = true;
      });
    }
  }

  Future<void> _fetchOnlineUpdates() async {
    try {
      final response = await http
          .get(Uri.parse(kUpdatesUrl))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        if (!mounted) return;
        setState(() {
          final Map<String, dynamic> newWords = data['dictionary'] ?? {};
          newWords.forEach((k, v) => dictionary[k] = v.toString());
          final Map<String, dynamic> newNotes = data['scholarNotes'] ?? {};
          newNotes.forEach((k, v) => onlineScholarNotes[k] = v.toString());
          final latest = data['latestVersion'];
          if (latest is Map && latest['name'] != null) {
            final name = latest['name'].toString();
            if (name != kAppVersion) {
              updateVersionName = name;
              updateVersionUrl = (latest['url'] ?? kReleasesUrl).toString();
            }
          }
        });
      }
    } catch (_) {
      // آفلاین؟ مشکلی نیست — همه چیز از حافظه دستگاه می‌آید.
    }
  }

  // ---- ادامه مطالعه ----
  StorySection? get _continueStory {
    if (lastReadCatId == null) return null;
    for (final s in allStories) {
      if (s.catId == lastReadCatId) return s;
    }
    return null;
  }

  int? get _continueEpisodeIndex {
    final story = _continueStory;
    if (story == null || lastReadPoemId == null) return null;
    final idx = story.episodes.indexWhere((e) => e.id == lastReadPoemId);
    return idx >= 0 ? idx : null;
  }

  int? _episodeIndexById(StorySection story, int? episodeId) {
    if (episodeId == null) return null;
    final idx = story.episodes.indexWhere((e) => e.id == episodeId);
    return idx >= 0 ? idx : null;
  }

  double get _progress {
    final total = allStories.fold<int>(0, (sum, s) => sum + s.episodes.length);
    if (total == 0) return 0;
    return (visitedIds.length / total).clamp(0.0, 1.0);
  }

  Future<void> _saveLastRead(StorySection story, StoryEpisode episode) async {
    lastReadCatId = story.catId;
    lastReadPoemId = episode.id;
    _storyPositions[story.catId] = episode.id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('lastReadCatId', story.catId);
    await prefs.setInt('lastReadPoemId', episode.id);
    await prefs.setInt('storyPos_${story.catId}', episode.id);
  }

  Future<void> _markVisited(int poemId) async {
    visitedIds.add('$poemId');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('visited', visitedIds.toList());
    if (mounted) setState(() {});
  }

  Future<void> _toggleBookmark(String title) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      if (bookmarkedTitles.contains(title)) {
        bookmarkedTitles.remove(title);
      } else {
        bookmarkedTitles.add(title);
      }
    });
    await prefs.setStringList('bookmarks', bookmarkedTitles.toList());
    _applyFilters();
  }

  String _haystackFor(StorySection s) {
    final cached = _storyHaystackCache[s.catId];
    if (cached != null) return cached;
    final buf = StringBuffer(s.title);
    for (final ep in s.episodes) {
      buf.write(' ');
      buf.write(ep.title);
      for (final v in ep.verses) {
        buf.write(' ');
        buf.write(v.fullText);
        if (v.summary.isNotEmpty) buf.write(' ${v.summary}');
      }
    }
    final h = buf.toString();
    _storyHaystackCache[s.catId] = h;
    return h;
  }

  void _applyFilters() {
    setState(() {
      final q = searchQuery.trim();
      filteredStories = allStories.where((s) {
        final matchesBookmark =
            !showOnlyBookmarks || bookmarkedTitles.contains(s.title);
        if (!matchesBookmark) return false;
        if (q.isEmpty) return true;
        return s.title.contains(q) || _haystackFor(s).contains(q);
      }).toList();
    });
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      searchQuery = value;
      _applyFilters();
    });
  }

  void _openSettingsSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('تنظیمات نمایش و مطالعه',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const Divider(height: 24),
                  const Text('حالت مطالعه:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  SegmentedButton<ReadingMode>(
                    segments: const [
                      ButtonSegment(
                          value: ReadingMode.light,
                          label: Text('روشن'),
                          icon: Icon(Icons.light_mode)),
                      ButtonSegment(
                          value: ReadingMode.sepia,
                          label: Text('سپیا'),
                          icon: Icon(Icons.wallpaper)),
                      ButtonSegment(
                          value: ReadingMode.dark,
                          label: Text('شب'),
                          icon: Icon(Icons.dark_mode)),
                    ],
                    selected: {widget.mode},
                    onSelectionChanged: (selection) {
                      widget.onModeChanged(selection.first);
                      setModalState(() {});
                    },
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Icon(Icons.format_size),
                      const SizedBox(width: 12),
                      const Text('اندازه قلم ابیات:'),
                      Expanded(
                        child: Slider(
                          min: 14.0,
                          max: 28.0,
                          divisions: 7,
                          label: toFa(widget.fontSize.round()),
                          value: widget.fontSize,
                          onChanged: (val) {
                            widget.onFontSizeChanged(val);
                            setModalState(() {});
                          },
                        ),
                      ),
                      Text(toFa(widget.fontSize.round())),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openEpisode(StorySection story, int episodeIndex) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EpisodeDetailScreen(
          story: story,
          initialIndex: episodeIndex,
          dictionary: dictionary,
          fontSize: widget.fontSize,
          onFontSizeChanged: widget.onFontSizeChanged,
          onEpisodeOpened: (story, episode) => _saveLastRead(story, episode),
          onEpisodeVisited: _markVisited,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final totalEpisodes =
        allStories.fold<int>(0, (sum, s) => sum + s.episodes.length);
    final continueStory = _continueStory;
    final continueIdx = _continueEpisodeIndex;

    return Scaffold(
      appBar: AppBar(
        title: const Text('شاهنامه فردوسی',
            style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'درباره و منابع',
            icon: const Icon(Icons.info_outline),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (context) => const AboutScreen())),
          ),
          IconButton(
            tooltip: 'نشان‌شده‌ها',
            icon: Icon(
                showOnlyBookmarks ? Icons.bookmark : Icons.bookmark_border),
            onPressed: () {
              setState(() => showOnlyBookmarks = !showOnlyBookmarks);
              _applyFilters();
            },
          ),
          IconButton(
            tooltip: 'تنظیمات',
            icon: const Icon(Icons.settings),
            onPressed: _openSettingsSheet,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : loadFailed
              ? _buildErrorState()
              : Column(
                  children: [
                    // --- کارت ادامه مطالعه ---
                    if (continueStory != null && continueIdx != null)
                      _buildContinueCard(continueStory, continueIdx),

                    // --- بنر نسخه جدید ---
                    if (updateVersionName != null) _buildUpdateBanner(),

                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: 'جستجو در متن ابیات، معنی‌ها و عنوان‌ها...',
                          prefixIcon: const Icon(Icons.search),
                          filled: true,
                          fillColor: theme.cardColor,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                                color: accent.withValues(alpha: 0.3)),
                          ),
                        ),
                        onChanged: _onSearchChanged,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 4),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                  '${toFa(filteredStories.length)} داستان از ${toFa(allStories.length)}',
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.grey)),
                              Text('واژه‌نامه: ${toFa(dictionary.length)} لغت',
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.grey)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Text('پیشرفت مطالعه:',
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.grey)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: LinearProgressIndicator(
                                  value: _progress,
                                  backgroundColor:
                                      accent.withValues(alpha: 0.12),
                                  valueColor:
                                      AlwaysStoppedAnimation<Color>(accent),
                                  minHeight: 6,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                  '${toFa(visitedIds.length)}/${toFa(totalEpisodes)} بخش (${toFa((_progress * 100).round())}٪)',
                                  style: const TextStyle(
                                      fontSize: 11, color: Colors.grey)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: filteredStories.isEmpty
                          ? Center(
                              child: Text(
                                  searchQuery.isEmpty
                                      ? 'چیزی یافت نشد'
                                      : 'نتیجه‌ای برای «${searchQuery.trim()}» یافت نشد',
                                  style: const TextStyle(color: Colors.grey)),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(14),
                              itemCount: filteredStories.length,
                              itemBuilder: (context, index) {
                                final story = filteredStories[index];
                                final isBookmarked =
                                    bookmarkedTitles.contains(story.title);
                                final totalVerses = story.episodes.fold<int>(
                                    0, (sum, ep) => sum + ep.verses.length);

                                return Card(
                                  elevation: 2,
                                  margin: const EdgeInsets.only(bottom: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: BorderSide(
                                        color: accent.withValues(alpha: 0.2)),
                                  ),
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 10),
                                    leading: CircleAvatar(
                                      backgroundColor: accent,
                                      foregroundColor:
                                          theme.colorScheme.onPrimary,
                                      child: Text(toFa(index + 1),
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13)),
                                    ),
                                    title: Text(story.title,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16)),
                                    subtitle: Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                          '${toFa(story.episodes.length)} بخش داستانی  •  ${toFa(totalVerses)} بیت',
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey)),
                                    ),
                                    trailing: IconButton(
                                      icon: Icon(
                                        isBookmarked
                                            ? Icons.bookmark
                                            : Icons.bookmark_border,
                                        color: isBookmarked
                                            ? Colors.amber[700]
                                            : Colors.grey,
                                      ),
                                      onPressed: () =>
                                          _toggleBookmark(story.title),
                                    ),
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              StoryEpisodesScreen(
                                            story: story,
                                            onlineNote:
                                                onlineScholarNotes[story.title],
                                            savedEpisodeIndex: _episodeIndexById(
                                                story,
                                                _storyPositions[story.catId]),
                                            onOpenEpisode: (idx) =>
                                                _openEpisode(story, idx),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off,
                size: 56, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            const Text(
              'داده‌های شاهنامه بارگذاری نشد.\nاحتمالاً فایل‌های داده در دسترس نیستند.',
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.6),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _initData,
              icon: const Icon(Icons.refresh),
              label: const Text('تلاش دوباره'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContinueCard(StorySection story, int episodeIndex) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final ep = story.episodes[episodeIndex];
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: Card(
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        color: accent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _openEpisode(story, episodeIndex),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(Icons.play_circle_fill,
                    color: theme.colorScheme.onPrimary, size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ادامه مطالعه',
                          style: TextStyle(
                              color: theme.colorScheme.onPrimary
                                  .withValues(alpha: 0.85),
                              fontSize: 12)),
                      Text(
                        '${story.title} — ${ep.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: theme.colorScheme.onPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 14),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_back_ios_new,
                    size: 16, color: theme.colorScheme.onPrimary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUpdateBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
      child: Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: Colors.amber.shade100,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.system_update, color: Colors.brown),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                    'نسخه جدید ${toFa(updateVersionName ?? '')} منتشر شده است',
                    style: const TextStyle(color: Colors.brown, fontSize: 13)),
              ),
              TextButton(
                onPressed: () async {
                  final url = Uri.parse(updateVersionUrl ?? kReleasesUrl);
                  try {
                    await launchUrl(url, mode: LaunchMode.externalApplication);
                  } catch (_) {}
                },
                child: const Text('دانلود'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// صفحه میانی: فهرست قسمت‌های هر داستان + تحلیل پایانی شاهنامه‌پژوهان
// ---------------------------------------------------------------------------
class StoryEpisodesScreen extends StatelessWidget {
  final StorySection story;
  final String? onlineNote;
  final int? savedEpisodeIndex;
  final void Function(int episodeIndex) onOpenEpisode;

  const StoryEpisodesScreen({
    super.key,
    required this.story,
    this.onlineNote,
    this.savedEpisodeIndex,
    required this.onOpenEpisode,
  });

  Future<void> _openGanjoor(BuildContext context) async {
    final url = Uri.parse(story.ganjoorUrl);
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('گشودن پیوند ممکن نشد')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: Text(story.title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.auto_stories, color: accent, size: 20),
                    const SizedBox(width: 8),
                    Text('معرفی و پیشینه داستان',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: accent)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(story.intro,
                    style: const TextStyle(fontSize: 14, height: 1.7)),
              ],
            ),
          ),
          if (savedEpisodeIndex != null &&
              savedEpisodeIndex! > 0 &&
              savedEpisodeIndex! < story.episodes.length)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                elevation: 3,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                color: accent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onOpenEpisode(savedEpisodeIndex!),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        Icon(Icons.bookmark,
                            color: theme.colorScheme.onPrimary, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('ادامهٔ خواندن',
                                  style: TextStyle(
                                      color: theme.colorScheme.onPrimary
                                          .withValues(alpha: 0.85),
                                      fontSize: 11)),
                              Text(
                                  '${story.episodes[savedEpisodeIndex!].title} (بخش ${toFa(savedEpisodeIndex! + 1)})',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: theme.colorScheme.onPrimary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14)),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_back_ios_new,
                            size: 15, color: theme.colorScheme.onPrimary),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          TextButton.icon(
            onPressed: () => _openGanjoor(context),
            icon: const Icon(Icons.open_in_new, size: 18),
            label: const Text('مشاهده همین داستان در گنجور'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Text(
                'بخش‌های این داستان (${toFa(story.episodes.length)} قسمت):',
                style: TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 15, color: accent)),
          ),
          ...List.generate(story.episodes.length, (idx) {
            final ep = story.episodes[idx];
            return Card(
              elevation: 2,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: accent.withValues(alpha: 0.2)),
              ),
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: accent.withValues(alpha: 0.15),
                  child: Text(toFa(idx + 1),
                      style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.bold,
                          fontSize: 13)),
                ),
                title: Text(ep.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15)),
                subtitle: Text(
                    '${toFa(ep.verses.length)} بیت'
                    '${ep.audio.isNotEmpty ? "  •  ${toFa(ep.audio.length)} خوانش صوتی" : ""}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey)),
                trailing:
                    Icon(Icons.arrow_forward_ios, size: 16, color: accent),
                onTap: () => onOpenEpisode(idx),
              ),
            );
          }),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 24),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E7).withValues(
                  alpha: theme.brightness == Brightness.dark ? 0.06 : 1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: Colors.amber.shade700.withValues(alpha: 0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.history_edu,
                        color: Colors.amber.shade800, size: 22),
                    const SizedBox(width: 8),
                    Text('بررسی و روایت شاهنامه‌پژوهان',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: Colors.amber.shade900)),
                  ],
                ),
                const SizedBox(height: 10),
                Text(onlineNote ?? story.scholarEnd,
                    style: const TextStyle(fontSize: 14, height: 1.75)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// صفحه مطالعه ابیات + معنی بیت‌به‌بیت + خوانش صوتی
// ---------------------------------------------------------------------------
class EpisodeDetailScreen extends StatefulWidget {
  final StorySection story;
  final int initialIndex;
  final Map<String, String> dictionary;
  final double fontSize;
  final Function(double) onFontSizeChanged;
  final void Function(StorySection story, StoryEpisode episode) onEpisodeOpened;
  final void Function(int poemId) onEpisodeVisited;

  const EpisodeDetailScreen({
    super.key,
    required this.story,
    required this.initialIndex,
    required this.dictionary,
    required this.fontSize,
    required this.onFontSizeChanged,
    required this.onEpisodeOpened,
    required this.onEpisodeVisited,
  });

  @override
  State<EpisodeDetailScreen> createState() => _EpisodeDetailScreenState();
}

class _EpisodeDetailScreenState extends State<EpisodeDetailScreen> {
  late int currentIndex;
  late double currentFontSize;
  bool showAutoWordHints = true;
  bool showVerseMeanings = true;
  final Set<int> _expandedSummaries = {};

  final ScrollController _scrollController = ScrollController();
  final Map<String, String?> _lookupCache = {};
  final Map<String, List<String>> _hintsCache = {};

  @override
  void initState() {
    super.initState();
    currentIndex = widget.initialIndex;
    currentFontSize = widget.fontSize;
    final episode = widget.story.episodes[currentIndex];
    widget.onEpisodeOpened(widget.story, episode);
    widget.onEpisodeVisited(episode.id);
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        showVerseMeanings = p.getBool('showVerseMeanings') ?? true;
      });
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  String? _lookupWord(String rawWord) {
    final clean = stripDiacritics(rawWord);
    if (_lookupCache.containsKey(clean)) return _lookupCache[clean];
    String? result;
    if (clean.length >= 2) {
      final dict = widget.dictionary;
      if (dict.containsKey(clean)) {
        result = dict[clean];
      } else if (clean.startsWith('ب') && clean.length > 3) {
        result = dict[clean.substring(1)];
      } else if (clean.startsWith('ن') && clean.length > 3) {
        result = dict[clean.substring(1)];
      } else {
        const suffixes = [
          'ها',
          'ان',
          'را',
          'ای',
          'یم',
          'ید',
          'ند',
          'اش',
          'ات',
          'ام'
        ];
        for (final s in suffixes) {
          if (clean.endsWith(s) && clean.length > s.length + 2) {
            final stem = clean.substring(0, clean.length - s.length);
            if (dict.containsKey(stem)) {
              result = dict[stem];
              break;
            }
          }
        }
      }
    }
    _lookupCache[clean] = result;
    return result;
  }

  List<String> _hintsFor(String episodeKey, Verse v) {
    final key = '$episodeKey-${v.coupletIndex}';
    final cached = _hintsCache[key];
    if (cached != null) return cached;
    final List<String> hints = [];
    final Set<String> seen = {};
    for (final w in v.fullText.split(' ')) {
      final clean = stripDiacritics(w);
      if (clean.length >= 2 && !seen.contains(clean)) {
        final def = _lookupWord(w);
        if (def != null) {
          seen.add(clean);
          hints.add('$clean: $def');
        }
      }
    }
    _hintsCache[key] = hints;
    return hints;
  }

  void _showWordDefinition(String rawWord) {
    final cleanWord = stripDiacritics(rawWord);
    final definition = _lookupWord(rawWord);
    final accent = Theme.of(context).colorScheme.primary;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.menu_book, color: accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('واژه: $rawWord',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: accent)),
                  ),
                ],
              ),
              const Divider(height: 24),
              Text(
                definition ??
                    'معنی «$cleanWord» در واژه‌نامه آفلاین ثبت نشده است.',
                style: const TextStyle(fontSize: 16, height: 1.7),
              ),
              const SizedBox(height: 16),
              if (definition == null)
                Center(
                  child: FilledButton.tonal(
                    onPressed: () async {
                      final url = Uri.parse(
                          '$kVajehyabUrl${Uri.encodeComponent(cleanWord)}');
                      try {
                        await launchUrl(url,
                            mode: LaunchMode.externalApplication);
                      } catch (_) {}
                    },
                    child: const Text('جستجوی آنلاین معنی واژه'),
                  ),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _nextFontSize() {
    final next = currentFontSize >= 28 ? 16.0 : currentFontSize + 2.0;
    setState(() => currentFontSize = next);
    widget.onFontSizeChanged(next);
  }

  void _goToEpisode(int newIndex) {
    if (newIndex < 0 || newIndex >= widget.story.episodes.length) return;
    setState(() => currentIndex = newIndex);
    final episode = widget.story.episodes[currentIndex];
    widget.onEpisodeOpened(widget.story, episode);
    widget.onEpisodeVisited(episode.id);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void _copyVerse(Verse verse, int number) {
    final episode = widget.story.episodes[currentIndex];
    final text = '${verse.firstHemistich}\n${verse.secondHemistich}\n'
        '— شاهنامه فردوسی، ${widget.story.title}، ${episode.title} (بیت ${toFa(number)})';
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('بیت در حافظه کپی شد'), duration: Duration(seconds: 1)));
  }

  void _shareVerse(Verse verse, int number) {
    final episode = widget.story.episodes[currentIndex];
    final buf = StringBuffer()
      ..writeln(verse.firstHemistich)
      ..writeln(verse.secondHemistich);
    if (verse.summary.isNotEmpty) {
      buf
        ..writeln()
        ..writeln('معنی: ${verse.summary}');
    }
    buf.writeln();
    buf.write(
        '— شاهنامه فردوسی، ${widget.story.title}، ${episode.title} (بیت ${toFa(number)})');
    try {
      Share.share(buf.toString(), subject: 'بیت ${toFa(number)} از شاهنامه');
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final episode = widget.story.episodes[currentIndex];
    final episodeKey = '${widget.story.catId}-${episode.id}';

    final bool hasAudio = episode.audio.isNotEmpty;
    final int headerCount = 2 + (hasAudio ? 1 : 0);
    final int itemCount = headerCount + episode.verses.length + 1;

    return Scaffold(
      appBar: AppBar(
        title: Text(episode.title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'نمایش/مخفی معنی بیت‌ها',
            icon: Icon(
                showVerseMeanings ? Icons.article : Icons.article_outlined),
            onPressed: () async {
              final v = !showVerseMeanings;
              setState(() {
                showVerseMeanings = v;
                _expandedSummaries.clear();
              });
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('showVerseMeanings', v);
            },
          ),
          IconButton(
            tooltip: 'نمایش/مخفی راهنمای واژگان',
            icon:
                Icon(showAutoWordHints ? Icons.subtitles : Icons.subtitles_off),
            onPressed: () =>
                setState(() => showAutoWordHints = !showAutoWordHints),
          ),
          IconButton(
            tooltip: 'تغییر اندازه قلم',
            icon: const Icon(Icons.format_size),
            onPressed: _nextFontSize,
          ),
        ],
      ),
      body: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          // --- سربرگ‌ها ---
          if (index == 0) {
            return Container(
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      'شرح بخش (${toFa(currentIndex + 1)} از ${toFa(widget.story.episodes.length)}):',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: accent)),
                  const SizedBox(height: 6),
                  Text(episode.intro,
                      style: const TextStyle(fontSize: 13.5, height: 1.65)),
                ],
              ),
            );
          }
          if (index == 1 && hasAudio) {
            return _AudioBar(tracks: episode.audio);
          }
          if (index == (hasAudio ? 2 : 1)) {
            return const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text(
                'روی هر واژه ضربه بزنید تا معنی آن نمایش داده شود',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            );
          }

          // --- ابیات ---
          final verseIndex = index - headerCount;
          if (verseIndex < episode.verses.length) {
            final verse = episode.verses[verseIndex];
            final hints =
                showAutoWordHints ? _hintsFor(episodeKey, verse) : <String>[];
            return VerseCard(
              verse: verse,
              number: verseIndex + 1,
              hints: hints,
              fontSize: currentFontSize,
              lookupWord: _lookupWord,
              onWordTap: _showWordDefinition,
              showSummary: showVerseMeanings,
              summaryExpanded: _expandedSummaries.contains(verse.coupletIndex),
              onToggleSummary: () {
                setState(() {
                  final ci = verse.coupletIndex;
                  if (_expandedSummaries.contains(ci)) {
                    _expandedSummaries.remove(ci);
                  } else {
                    _expandedSummaries.add(ci);
                  }
                });
              },
              onCopy: () => _copyVerse(verse, verseIndex + 1),
              onShare: () => _shareVerse(verse, verseIndex + 1),
            );
          }

          // --- دکمه‌های بخش قبلی و بعدی ---
          return Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ElevatedButton.icon(
                  onPressed: currentIndex > 0
                      ? () => _goToEpisode(currentIndex - 1)
                      : null,
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('بخش قبلی'),
                ),
                ElevatedButton.icon(
                  onPressed: currentIndex < widget.story.episodes.length - 1
                      ? () => _goToEpisode(currentIndex + 1)
                      : null,
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('بخش بعدی'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// کارت بیت: شماره بیت + مصرع‌های لمس‌پذیر + معنی بیت + راهنمای واژگان + کپی/اشتراک
// ---------------------------------------------------------------------------
class VerseCard extends StatelessWidget {
  final Verse verse;
  final int number;
  final List<String> hints;
  final double fontSize;
  final String? Function(String) lookupWord;
  final void Function(String) onWordTap;
  final bool showSummary;
  final bool summaryExpanded;
  final VoidCallback? onToggleSummary;
  final VoidCallback onCopy;
  final VoidCallback onShare;

  const VerseCard({
    super.key,
    required this.verse,
    required this.number,
    required this.hints,
    required this.fontSize,
    required this.lookupWord,
    required this.onWordTap,
    required this.showSummary,
    required this.summaryExpanded,
    this.onToggleSummary,
    required this.onCopy,
    required this.onShare,
  });

  Widget _hemistich(String text, BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final words = text.split(' ');
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 4,
      children: words.map((word) {
        final hasDef = lookupWord(word) != null;
        return GestureDetector(
          onTap: () => onWordTap(word),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: hasDef
                      ? accent.withValues(alpha: 0.45)
                      : Colors.transparent,
                  width: 1.3,
                ),
              ),
            ),
            child: Text(
              word,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.bold,
                height: 1.6,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final hasMeaning = verse.summary.isNotEmpty;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 1.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: accent.withValues(alpha: 0.15)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('بیت ${toFa(number)}',
                      style: TextStyle(
                          fontSize: 11,
                          color: accent,
                          fontWeight: FontWeight.bold)),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'کپی بیت',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.copy, size: 18),
                      onPressed: onCopy,
                    ),
                    IconButton(
                      tooltip: 'اشتراک‌گذاری بیت',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.share, size: 18),
                      onPressed: onShare,
                    ),
                  ],
                ),
              ],
            ),
            _hemistich(verse.firstHemistich, context),
            const SizedBox(height: 8),
            if (verse.secondHemistich.isNotEmpty)
              _hemistich(verse.secondHemistich, context),
            if (hasMeaning && (showSummary || summaryExpanded)) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: 0.25)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('معنی بیت (گنجور)',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: accent)),
                    const SizedBox(height: 4),
                    Text(verse.summary,
                        style: const TextStyle(fontSize: 13.5, height: 1.7)),
                  ],
                ),
              ),
            ],
            if (hasMeaning && !showSummary) ...[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: onToggleSummary,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                      summaryExpanded
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 15),
                  label: Text(
                      summaryExpanded ? 'پنهان کردن معنی بیت' : 'نمایش معنی بیت',
                      style: const TextStyle(fontSize: 12)),
                ),
              ),
            ],
            if (hints.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                hints.join('  •  '),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.6,
                  color: theme.brightness == Brightness.dark
                      ? Colors.amber[200]
                      : Colors.brown[800],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// پخش‌کننده خوانش صوتی گنجور
// ---------------------------------------------------------------------------
class _AudioBar extends StatefulWidget {
  final List<AudioTrack> tracks;

  const _AudioBar({required this.tracks});

  @override
  State<_AudioBar> createState() => _AudioBarState();
}

class _AudioBarState extends State<_AudioBar> {
  AudioPlayer? _player;
  StreamSubscription? _stateSub;
  int _selected = 0;
  bool _playing = false;
  bool _loading = false;
  String _loadedUrl = '';

  @override
  void dispose() {
    _stateSub?.cancel();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _player?.pause();
      if (mounted) setState(() => _playing = false);
      return;
    }
    final track = widget.tracks[_selected];
    try {
      setState(() => _loading = true);
      _player ??= AudioPlayer();
      _stateSub ??= _player!.playerStateStream.listen((state) {
        if (!mounted) return;
        setState(() => _playing = state.playing);
      });
      if (_loadedUrl != track.url) {
        await _player!.setUrl(track.url);
        _loadedUrl = track.url;
      }
      await _player!.play();
      if (mounted) setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('پخش خوانش ممکن نشد — اتصال اینترنت را بررسی کنید'),
          duration: Duration(seconds: 2)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final track = widget.tracks[_selected];

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 1.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: accent.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          children: [
            IconButton(
              tooltip: _playing ? 'توقف خوانش' : 'پخش خوانش',
              iconSize: 34,
              color: accent,
              icon: _loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4))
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
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() {
                        _selected = v;
                        _playing = false;
                      });
                      _player?.pause();
                      _loadedUrl = '';
                    },
                  ),
                ],
              ),
            ),
            Icon(Icons.music_note,
                size: 18, color: track.url.isEmpty ? Colors.grey : accent),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// صفحه درباره و منابع
// ---------------------------------------------------------------------------
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  Future<void> _openLink(BuildContext context, String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('درباره و منابع'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 8),
          Center(
            child: Text('شاهنامه فردوسی',
                style: TextStyle(
                    fontSize: 24, fontWeight: FontWeight.bold, color: accent)),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text('نسخه ${toFa(kAppVersion)}',
                style: const TextStyle(color: Colors.grey, fontSize: 13)),
          ),
          const SizedBox(height: 20),
          const Text(
            '«به نام خداوند جان و خرد / کز این برتر اندیشه بر نگذرد»',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, height: 1.9),
          ),
          const SizedBox(height: 24),
          const Text(
            'این اپلیکیشن با هدف خوانش آسان و آفلاین شاهنامه ساخته شده است: '
            'مرور خط داستانی از آغاز تا پایان، معنی هر بیت، واژه‌نامه جامع، '
            'خوانش صوتی و یادداشت‌های شاهنامه‌پژوهان.',
            style: TextStyle(fontSize: 14, height: 1.9),
          ),
          const SizedBox(height: 20),
          const Text('منابع داده',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.menu_book),
            title: const Text('گنجور (ganjoor.net)'),
            subtitle: const Text(
                'متن ابیات، شرح بیت‌ها، خلاصه بخش‌ها و خوانش‌های صوتی — با مجوز CC BY-SA'),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () => _openLink(context, kGanjoorSite),
          ),
          ListTile(
            leading: const Icon(Icons.menu_book),
            title: const Text('لغت‌نامه دهخدا'),
            subtitle: const Text(
                'معانی واژه‌ها بر پایه لغت‌نامه دهخدا — دیتاست آزاد SQLite در گیت‌هاب'),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () => _openLink(context,
                'https://github.com/M-Rajabi-dev/persian-dictionaries-sqlite'),
          ),
          ListTile(
            leading: const Icon(Icons.auto_stories),
            title: const Text('فرهنگ معین (نسخه آزاد)'),
            subtitle: const Text(
                'پشتیبان واژه‌نامه برای واژه‌هایی که در دهخدا نیامده است — moein-dictionary-free'),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () => _openLink(
                context, 'https://github.com/ham3da/moein-dictionary-free'),
          ),
          ListTile(
            leading: const Icon(Icons.font_download),
            title: const Text('فونت وزیرمتن'),
            subtitle: const Text('قلم نمایش متن — با مجوز آزاد OFL'),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () =>
                _openLink(context, 'https://github.com/rastikerdar/vazirmatn'),
          ),
          const SizedBox(height: 12),
          const Text(
            'یادداشت شفافیت: بخشی از شرح بیت‌ها در گنجور به‌کمک هوش مصنوعی تولید و '
            'با برچسب «هوش مصنوعی» منتشر شده است؛ این شرح‌ها مرجع قطعی نیستند و '
            'برای مطالعه عمیق‌تر به شرح‌های چاپی شاهنامه (تصحیح خالقی مطلق) رجوع کنید.',
            style: TextStyle(fontSize: 12.5, height: 1.8, color: Colors.grey),
          ),
          const SizedBox(height: 20),
          const Text(
            'ساخته‌شده با عشق به زبان پارسی و یاد حکیم ابوالقاسم فردوسی.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.grey),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
