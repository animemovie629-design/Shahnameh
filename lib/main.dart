import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const ShahnamehApp());
}

class ShahnamehApp extends StatefulWidget {
  const ShahnamehApp({super.key});

  @override
  State<ShahnamehApp> createState() => _ShahnamehAppState();
}

class _ShahnamehAppState extends State<ShahnamehApp> {
  bool _isDarkMode = false;
  double _fontSize = 18.0;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isDarkMode = prefs.getBool('isDarkMode') ?? false;
      _fontSize = prefs.getDouble('fontSize') ?? 18.0;
    });
  }

  Future<void> _toggleTheme(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkMode', value);
    setState(() => _isDarkMode = value);
  }

  Future<void> _changeFontSize(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('fontSize', value);
    setState(() => _fontSize = value);
  }

  @override
  Widget build(BuildContext context) {
    final lightTheme = ThemeData(
      brightness: Brightness.light,
      primaryColor: const Color(0xFF1B365D),
      scaffoldBackgroundColor: const Color(0xFFFBF8F1),
      cardColor: Colors.white,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF1B365D),
        foregroundColor: Color(0xFFF9E79F),
        centerTitle: true,
        elevation: 2,
      ),
      useMaterial3: true,
    );

    final darkTheme = ThemeData(
      brightness: Brightness.dark,
      primaryColor: const Color(0xFFD4AF37),
      scaffoldBackgroundColor: const Color(0xFF12151C),
      cardColor: const Color(0xFF1C212B),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF181D26),
        foregroundColor: Color(0xFFD4AF37),
        centerTitle: true,
        elevation: 2,
      ),
      useMaterial3: true,
    );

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
      theme: _isDarkMode ? darkTheme : lightTheme,
      home: StoryLineScreen(
        isDarkMode: _isDarkMode,
        fontSize: _fontSize,
        onToggleTheme: _toggleTheme,
        onChangeFontSize: _changeFontSize,
      ),
    );
  }
}

class Verse {
  final String firstHemistich;
  final String secondHemistich;

  Verse({required this.firstHemistich, required this.secondHemistich});

  factory Verse.fromJson(Map<String, dynamic> json) {
    return Verse(
      firstHemistich: json['m1'] ?? '',
      secondHemistich: json['m2'] ?? '',
    );
  }
}

class StoryEpisode {
  final int id;
  final String title;
  final String intro;
  final String scholarAnalysis;
  final List<Verse> verses;

  StoryEpisode({
    required this.id,
    required this.title,
    required this.intro,
    required this.scholarAnalysis,
    required this.verses,
  });

  factory StoryEpisode.fromJson(Map<String, dynamic> json) {
    var list = (json['verses'] as List?) ?? [];
    return StoryEpisode(
      id: json['id'] ?? 0,
      title: json['title'] ?? 'بخش داستان',
      intro: json['intro'] ?? '',
      scholarAnalysis: json['scholarAnalysis'] ?? '',
      verses: list.map((i) => Verse.fromJson(i)).toList(),
    );
  }
}

class StorySection {
  final String title;
  final String era;
  final String intro;
  final String scholarEnd;
  final List<StoryEpisode> episodes;

  StorySection({
    required this.title,
    required this.era,
    required this.intro,
    required this.scholarEnd,
    required this.episodes,
  });

  factory StorySection.fromJson(Map<String, dynamic> json) {
    var epList = (json['episodes'] as List?) ?? [];
    return StorySection(
      title: json['title'] ?? '',
      era: json['era'] ?? 'شاهنامه',
      intro: json['intro'] ?? '',
      scholarEnd: json['scholarEnd'] ?? '',
      episodes: epList.map((e) => StoryEpisode.fromJson(e)).toList(),
    );
  }
}

class StoryLineScreen extends StatefulWidget {
  final bool isDarkMode;
  final double fontSize;
  final Function(bool) onToggleTheme;
  final Function(double) onChangeFontSize;

  const StoryLineScreen({
    super.key,
    required this.isDarkMode,
    required this.fontSize,
    required this.onToggleTheme,
    required this.onChangeFontSize,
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
  bool isLoading = true;
  bool showOnlyBookmarks = false;
  String searchQuery = '';

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedBookmarks = prefs.getStringList('bookmarks') ?? [];
      bookmarkedTitles = savedBookmarks.toSet();

      final String shahnamehStr = await rootBundle.loadString('assets/shahnameh.json');
      final List<dynamic> shahnamehJson = json.decode(shahnamehStr);
      final loadedStories = shahnamehJson.map((e) => StorySection.fromJson(e)).toList();

      final String dictStr = await rootBundle.loadString('assets/dictionary.json');
      final Map<String, dynamic> dictJson = json.decode(dictStr);
      final loadedDict = dictJson.map((k, v) => MapEntry(k, v.toString()));

      setState(() {
        allStories = loadedStories;
        filteredStories = loadedStories;
        dictionary = loadedDict;
        isLoading = false;
      });

      _fetchOnlineUpdates();
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  Future<void> _fetchOnlineUpdates() async {
    try {
      const updateUrl = 'https://raw.githubusercontent.com/animeir65-cmyk/Shahnameh/main/updates.json';
      final response = await http.get(Uri.parse(updateUrl)).timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        if (data['dictionary'] != null) {
          final Map<String, dynamic> newWords = data['dictionary'];
          setState(() {
            newWords.forEach((k, v) => dictionary[k] = v.toString());
          });
        }
        if (data['scholarNotes'] != null) {
          final Map<String, dynamic> newNotes = data['scholarNotes'];
          setState(() {
            newNotes.forEach((k, v) => onlineScholarNotes[k] = v.toString());
          });
        }
      }
    } catch (_) {}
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

  void _applyFilters() {
    setState(() {
      filteredStories = allStories.where((s) {
        final matchesSearch = searchQuery.isEmpty || s.title.contains(searchQuery);
        final matchesBookmark = !showOnlyBookmarks || bookmarkedTitles.contains(s.title);
        return matchesSearch && matchesBookmark;
      }).toList();
    });
  }

  void _openSettingsSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('تنظیمات نمایش و مطالعه', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const Divider(height: 24),
                  SwitchListTile(
                    title: const Text('حالت شب (مطالعه در تاریکی)'),
                    secondary: Icon(widget.isDarkMode ? Icons.dark_mode : Icons.light_mode),
                    value: widget.isDarkMode,
                    onChanged: (val) {
                      widget.onToggleTheme(val);
                      setModalState(() {});
                    },
                  ),
                  const SizedBox(height: 12),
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
                          label: widget.fontSize.round().toString(),
                          value: widget.fontSize,
                          onChanged: (val) {
                            widget.onChangeFontSize(val);
                            setModalState(() {});
                          },
                        ),
                      ),
                      Text('${widget.fontSize.round()}'),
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

  @override
  Widget build(BuildContext context) {
    final goldColor = widget.isDarkMode ? const Color(0xFFD4AF37) : const Color(0xFF1B365D);

    return Scaffold(
      appBar: AppBar(
        title: const Text('شاهنامه فردوسی', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'نشان‌شده‌ها',
            icon: Icon(showOnlyBookmarks ? Icons.bookmark : Icons.bookmark_border),
            onPressed: () {
              showOnlyBookmarks = !showOnlyBookmarks;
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
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'جستجو در داستان‌های شاهنامه (مثلاً: رستم، سهراب، سیاوش)...',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: Theme.of(context).cardColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: goldColor.withOpacity(0.3)),
                      ),
                    ),
                    onChanged: (val) {
                      searchQuery = val;
                      _applyFilters();
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('تعداد داستان‌ها: ${filteredStories.length}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      Text('واژه‌نامه فارسی: ${dictionary.length} لغت', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: filteredStories.length,
                    itemBuilder: (context, index) {
                      final story = filteredStories[index];
                      final isBookmarked = bookmarkedTitles.contains(story.title);
                      final totalVerses = story.episodes.fold<int>(0, (sum, ep) => sum + ep.verses.length);

                      return Card(
                        elevation: 2,
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: goldColor.withOpacity(0.2)),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          leading: CircleAvatar(
                            backgroundColor: goldColor,
                            foregroundColor: widget.isDarkMode ? Colors.black : Colors.white,
                            child: Text('${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          ),
                          title: Text(story.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '${story.episodes.length} بخش داستانی  •  $totalVerses بیت',
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ),
                          trailing: IconButton(
                            icon: Icon(
                              isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                              color: isBookmarked ? Colors.amber[700] : Colors.grey,
                            ),
                            onPressed: () => _toggleBookmark(story.title),
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => StoryEpisodesScreen(
                                  story: story,
                                  dictionary: dictionary,
                                  onlineNote: onlineScholarNotes[story.title],
                                  isDarkMode: widget.isDarkMode,
                                  fontSize: widget.fontSize,
                                  onChangeFontSize: widget.onChangeFontSize,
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
}

// --- صفحه میانی: فهرست قسمت‌های هر داستان + معرفی آغازین + تحلیل پایانی شاهنامه‌پژوهان ---
class StoryEpisodesScreen extends StatelessWidget {
  final StorySection story;
  final Map<String, String> dictionary;
  final String? onlineNote;
  final bool isDarkMode;
  final double fontSize;
  final Function(double) onChangeFontSize;

  const StoryEpisodesScreen({
    super.key,
    required this.story,
    required this.dictionary,
    this.onlineNote,
    required this.isDarkMode,
    required this.fontSize,
    required this.onChangeFontSize,
  });

  @override
  Widget build(BuildContext context) {
    final accentColor = isDarkMode ? const Color(0xFFD4AF37) : const Color(0xFF1B365D);

    return Scaffold(
      appBar: AppBar(
        title: Text(story.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // --- کارت معرفی و پیش‌درآمد داستان ---
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: isDarkMode ? const Color(0xFF1F2633) : const Color(0xFFEEF2F7),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accentColor.withOpacity(0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.auto_stories, color: accentColor, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'معرفی و پیشینه داستان',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: accentColor),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  story.intro,
                  style: const TextStyle(fontSize: 14, height: 1.7),
                ),
              ],
            ),
          ),

          // --- تیتر بخش‌های داستان ---
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Text(
              'بخش‌های این داستان (${story.episodes.length} قسمت):',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: accentColor),
            ),
          ),

          // --- کارت‌های هر قسمت ---
          ...List.generate(story.episodes.length, (idx) {
            final ep = story.episodes[idx];
            return Card(
              elevation: 2,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: accentColor.withOpacity(0.2)),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: accentColor.withOpacity(0.15),
                  child: Text(
                    '${idx + 1}',
                    style: TextStyle(color: accentColor, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
                title: Text(ep.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                subtitle: Text('${ep.verses.length} بیت', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                trailing: Icon(Icons.arrow_forward_ios, size: 16, color: accentColor),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => EpisodeDetailScreen(
                        storyTitle: story.title,
                        episodes: story.episodes,
                        initialIndex: idx,
                        dictionary: dictionary,
                        isDarkMode: isDarkMode,
                        fontSize: fontSize,
                        onChangeFontSize: onChangeFontSize,
                      ),
                    ),
                  );
                },
              ),
            );
          }),

          const SizedBox(height: 12),

          // --- کارت پایانی: قصه کامل و تحلیل شاهنامه‌پژوهان ---
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 24),
            decoration: BoxDecoration(
              color: isDarkMode ? const Color(0xFF231F18) : const Color(0xFFFFF8E7),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.amber.shade700.withOpacity(0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.history_edu, color: Colors.amber.shade800, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      'بررسی و روایت شاهنامه‌پژوهان',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.amber.shade900),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  onlineNote ?? story.scholarEnd,
                  style: const TextStyle(fontSize: 14, height: 1.75),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// --- صفحه مطالعه ابیات هر قسمت + معرفی در بالا + تحلیل پژوهشگران در انتها ---
class EpisodeDetailScreen extends StatefulWidget {
  final String storyTitle;
  final List<StoryEpisode> episodes;
  final int initialIndex;
  final Map<String, String> dictionary;
  final bool isDarkMode;
  final double fontSize;
  final Function(double) onChangeFontSize;

  const EpisodeDetailScreen({
    super.key,
    required this.storyTitle,
    required this.episodes,
    required this.initialIndex,
    required this.dictionary,
    required this.isDarkMode,
    required this.fontSize,
    required this.onChangeFontSize,
  });

  @override
  State<EpisodeDetailScreen> createState() => _EpisodeDetailScreenState();
}

class _EpisodeDetailScreenState extends State<EpisodeDetailScreen> {
  late int currentIndex;
  late double currentFontSize;
  bool showAutoWordHints = true;

  @override
  void initState() {
    super.initState();
    currentIndex = widget.initialIndex;
    currentFontSize = widget.fontSize;
  }

  String _stripDiacritics(String input) {
    return input
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640\u200c]'), '')
        .replaceAll(RegExp(r'[،؛.؟!«»:()\[\]]'), '')
        .trim();
  }

  String? _lookupWord(String rawWord) {
    final clean = _stripDiacritics(rawWord);
    if (clean.length < 2) return null;

    if (widget.dictionary.containsKey(clean)) return widget.dictionary[clean];

    if (clean.startsWith('ب') && clean.length > 3) {
      final withoutBe = clean.substring(1);
      if (widget.dictionary.containsKey(withoutBe)) return widget.dictionary[withoutBe];
    }
    if (clean.startsWith('ن') && clean.length > 3) {
      final withoutNe = clean.substring(1);
      if (widget.dictionary.containsKey(withoutNe)) return widget.dictionary[withoutNe];
    }

    final suffixes = ['ها', 'ان', 'را', 'ای', 'یم', 'ید', 'ند', 'اش', 'ات', 'ام', 'ی', 'م', 'ت', 'ش'];
    for (final s in suffixes) {
      if (clean.endsWith(s) && clean.length > s.length + 2) {
        final stem = clean.substring(0, clean.length - s.length);
        if (widget.dictionary.containsKey(stem)) return widget.dictionary[stem];
      }
    }
    return null;
  }

  void _showWordDefinition(String rawWord) {
    final cleanWord = _stripDiacritics(rawWord);
    final definition = _lookupWord(rawWord);
    final accentColor = widget.isDarkMode ? const Color(0xFFD4AF37) : const Color(0xFF1B365D);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.menu_book, color: accentColor),
                  const SizedBox(width: 10),
                  Text(
                    'واژه: $rawWord',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: accentColor),
                  ),
                ],
              ),
              const Divider(height: 24),
              Text(
                definition ?? 'معنی اختصاصی برای «$cleanWord» در لغت‌نامه آفلاین ثبت نشده است.',
                style: const TextStyle(fontSize: 16, height: 1.7),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  List<String> _getVerseWordHints(Verse v) {
    final words = '${v.firstHemistich} ${v.secondHemistich}'.split(' ');
    final List<String> hints = [];
    final Set<String> seen = {};
    for (final w in words) {
      final clean = _stripDiacritics(w);
      if (clean.length >= 2 && !seen.contains(clean)) {
        final def = _lookupWord(w);
        if (def != null) {
          seen.add(clean);
          hints.add('$clean: $def');
        }
      }
    }
    return hints;
  }

  Widget _buildInteractiveHemistich(String text) {
    final words = text.split(' ');
    final accentColor = widget.isDarkMode ? const Color(0xFFD4AF37) : const Color(0xFF1B365D);

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 4,
      children: words.map((word) {
        final hasDef = _lookupWord(word) != null;
        return GestureDetector(
          onTap: () => _showWordDefinition(word),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: hasDef ? accentColor.withOpacity(0.45) : Colors.transparent,
                  width: 1.3,
                ),
              ),
            ),
            child: Text(
              word,
              style: TextStyle(
                fontSize: currentFontSize,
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
    final episode = widget.episodes[currentIndex];
    final accentColor = widget.isDarkMode ? const Color(0xFFD4AF37) : const Color(0xFF1B365D);

    return Scaffold(
      appBar: AppBar(
        title: Text(episode.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'نمایش/مخفی راهنمای واژگان',
            icon: Icon(showAutoWordHints ? Icons.subtitles : Icons.subtitles_off),
            onPressed: () => setState(() => showAutoWordHints = !showAutoWordHints),
          ),
          IconButton(
            tooltip: 'تغییر اندازه قلم',
            icon: const Icon(Icons.format_size),
            onPressed: () {
              final nextSize = currentFontSize >= 24 ? 16.0 : currentFontSize + 2.0;
              setState(() => currentFontSize = nextSize);
              widget.onChangeFontSize(nextSize);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // --- کارت معرفی آغاز بخش ---
          Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: widget.isDarkMode ? const Color(0xFF1F2633) : const Color(0xFFEEF2F7),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: accentColor.withOpacity(0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'آغاز بخش (${currentIndex + 1} از ${widget.episodes.length}):',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: accentColor),
                ),
                const SizedBox(height: 6),
                Text(episode.intro, style: const TextStyle(fontSize: 13.5, height: 1.65)),
              ],
            ),
          ),

          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text(
              '✨ روی هر واژه ضربه بزنید تا معنی فارسی آن نمایش داده شود',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),

          // --- کارت‌های ابیات ---
          ...episode.verses.map((verse) {
            final hints = showAutoWordHints ? _getVerseWordHints(verse) : <String>[];
            return Card(
              margin: const EdgeInsets.only(bottom: 14),
              elevation: 1.5,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: accentColor.withOpacity(0.15)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                child: Column(
                  children: [
                    _buildInteractiveHemistich(verse.firstHemistich),
                    const SizedBox(height: 8),
                    _buildInteractiveHemistich(verse.secondHemistich),
                    if (hints.isNotEmpty) ...[
                      const Divider(height: 22, thickness: 0.6),
                      Text(
                        hints.join('  •  '),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.6,
                          color: widget.isDarkMode ? Colors.amber[200] : Colors.brown[800],
                        ),
                      ),
                    ]
                  ],
                ),
              ),
            );
          }),

          // --- کارت پایانی بخش: داستان و تحلیل شاهنامه‌پژوهان ---
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(top: 8, bottom: 16),
            decoration: BoxDecoration(
              color: widget.isDarkMode ? const Color(0xFF231F18) : const Color(0xFFFFF8E7),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.amber.shade700.withOpacity(0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.history_edu, color: Colors.amber.shade800, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'شرح قصه و نگاه شاهنامه‌پژوهان به این بخش',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.amber.shade900),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  episode.scholarAnalysis,
                  style: const TextStyle(fontSize: 13.5, height: 1.7),
                ),
              ],
            ),
          ),

          // --- دکمه‌های بخش قبلی و بخش بعدی ---
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ElevatedButton.icon(
                onPressed: currentIndex > 0
                    ? () => setState(() => currentIndex--)
                    : null,
                icon: const Icon(Icons.arrow_back),
                label: const Text('بخش قبلی'),
              ),
              ElevatedButton.icon(
                onPressed: currentIndex < widget.episodes.length - 1
                    ? () => setState(() => currentIndex++)
                    : null,
                icon: const Icon(Icons.arrow_forward),
                label: const Text('بخش بعدی'),
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
