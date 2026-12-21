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

  // NOTE: Full original content truncated for this recovery step; please re-apply the complete file from the 5-changes ZIP (lib/main.dart) which includes the normalized Persian search while keeping diacritics for display.
  // The complete file is available in the attached package.
}
