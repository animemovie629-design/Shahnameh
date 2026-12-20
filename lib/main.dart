import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ShahnamehApp());
}

class ShahnamehApp extends StatefulWidget {
  const ShahnamehApp({super.key});

  @override
  State<ShahnamehApp> createState() => _ShahnamehAppState();
}

class _ShahnamehAppState extends State<ShahnamehApp> {
  bool isDarkMode = false;
  double fontSize = 18.0;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      isDarkMode = prefs.getBool('isDarkMode') ?? false;
      fontSize = prefs.getDouble('fontSize') ?? 18.0;
    });
  }

  Future<void> _toggleTheme(bool val) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkMode', val);
    setState(() {
      isDarkMode = val;
    });
  }

  Future<void> _changeFontSize(double val) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('fontSize', val);
    setState(() {
      fontSize = val;
    });
  }

  @override
  Widget build(BuildContext context) {
    // تم سنتی کاغذی و فیروزه‌ای شاهانه (روز)
    final lightTheme = ThemeData(
      brightness: Brightness.light,
      primaryColor: const Color(0xFF1B4F72), // لاجوردی ایرانی
      scaffoldBackgroundColor: const Color(0xFFFAF6EE), // کاغذ کاهی اصیل
      cardColor: Colors.white,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF1B4F72),
        foregroundColor: Color(0xFFFCF3CF),
        centerTitle: true,
        elevation: 2,
      ),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF1B4F72),
        secondary: const Color(0xFFB7950B), // طلایی تذهیب
        brightness: Brightness.light,
      ),
      useMaterial3: true,
    );

    // تم شب (تاریک و چشم‌نواز برای مطالعه شبانه)
    final darkTheme = ThemeData(
      brightness: Brightness.dark,
      primaryColor: const Color(0xFF154360),
      scaffoldBackgroundColor: const Color(0xFF121417),
      cardColor: const Color(0xFF1E2229),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF1A2530),
        foregroundColor: Color(0xFFF9E79F),
        centerTitle: true,
        elevation: 2,
      ),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF2E86C1),
        secondary: const Color(0xFFD4AC0D),
        brightness: Brightness.dark,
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
      theme: isDarkMode ? darkTheme : lightTheme,
      home: StoryLineScreen(
        isDarkMode: isDarkMode,
        fontSize: fontSize,
        onToggleTheme: _toggleTheme,
        onChangeFontSize: _changeFontSize,
      ),
    );
  }
}

class Verse {
  final String firstHemistich;
  final String secondHemistich;
  final String meaning;

  Verse({
    required this.firstHemistich,
    required this.secondHemistich,
    required this.meaning,
  });

  factory Verse.fromJson(Map<String, dynamic> json) {
    return Verse(
      firstHemistich: json['m1'] ?? '',
      secondHemistich: json['m2'] ?? '',
      meaning: json['meaning'] ?? '',
    );
  }
}

class StorySection {
  final String title;
  final String era;
  final String scholarNote;
  final List<Verse> verses;

  StorySection({
    required this.title,
    required this.era,
    required this.scholarNote,
    required this.verses,
  });

  factory StorySection.fromJson(Map<String, dynamic> json) {
    var list = json['verses'] as List? ?? [];
    List<Verse> verseList = list.map((i) => Verse.fromJson(i)).toList();
    return StorySection(
      title: json['title'] ?? '',
      era: json['era'] ?? '',
      scholarNote: json['scholarNote'] ?? '',
      verses: verseList,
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
  List<String> bookmarkedTitles = [];
  bool isLoading = true;
  bool showOnlyBookmarks = false;
  String searchQuery = '';

  // لینک فایل آپدیت آنلاین در مخزن گیت‌هاب شما (اختیاری برای افزودن یادداشت‌های جدید در آینده)
  final String onlineUpdateUrl =
      'https://raw.githubusercontent.com/animemovie629-design/Shahnameh/main/updates.json';

  @override
  void initState() {
    super.initState();
    _initAllData();
  }

  Future<void> _initAllData() async {
    final prefs = await SharedPreferences.getInstance();
    bookmarkedTitles = prefs.getStringList('bookmarks') ?? [];

    try {
      // ۱. بارگذاری لغت‌نامه آفلاین
      final String dictString = await rootBundle.loadString('assets/dictionary.json');
      final Map<String, dynamic> dictJson = json.decode(dictString);
      dictionary = dictJson.map((key, value) => MapEntry(key, value.toString()));

      // ۲. بارگذاری متن کامل شاهنامه آفلاین
      final String jsonString = await rootBundle.loadString('assets/shahnameh.json');
      final List<dynamic> jsonList = json.decode(jsonString);
      final loaded = jsonList.map((e) => StorySection.fromJson(e)).toList();

      setState(() {
        allStories = loaded;
        filteredStories = loaded;
        isLoading = false;
      });

      // ۳. بررسی آپدیت آنلاین در پس‌زمینه (اگر اینترنت وصل باشد)
      _checkOnlineUpdates();
    } catch (e) {
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _checkOnlineUpdates() async {
    try {
      final response = await http.get(Uri.parse(onlineUpdateUrl)).timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        if (data['dictionary'] != null) {
          Map<String, dynamic> newWords = data['dictionary'];
          setState(() {
            newWords.forEach((k, v) => dictionary[k] = v.toString());
          });
        }
        if (data['scholarNotes'] != null) {
          Map<String, dynamic> notes = data['scholarNotes'];
          setState(() {
            notes.forEach((k, v) => onlineScholarNotes[k] = v.toString());
          });
        }
      }
    } catch (_) {
      // در صورت نبود اینترنت یا نبود فایل آپدیت، برنامه کاملاً آفلاین ادامه می‌دهد
    }
  }

  void _applyFilters() {
    setState(() {
      filteredStories = allStories.where((story) {
        final matchesSearch = searchQuery.isEmpty ||
            story.title.contains(searchQuery) ||
            story.era.contains(searchQuery);
        final matchesBookmark = !showOnlyBookmarks || bookmarkedTitles.contains(story.title);
        return matchesSearch && matchesBookmark;
      }).toList();
    });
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
    await prefs.setStringList('bookmarks', bookmarkedTitles);
    _applyFilters();
  }

  void _openSettingsSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'تنظیمات نمایش و مطالعه',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const Divider(height: 24),
                  SwitchListTile(
                    title: const Text('حالت شب (Dark Mode)'),
                    subtitle: const Text('مناسب برای مطالعه در نور کم'),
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
                      const Text('اندازه قلم اشعار:'),
                      Expanded(
                        child: Slider(
                          min: 14.0,
                          max: 28.0,
                          divisions: 7,
                          label: '${widget.fontSize.round()}',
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
                  const SizedBox(height: 8),
                  Text(
                    'تعداد واژگان موجود در لغت‌نامه آفلاین: ${dictionary.length} واژه',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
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
    final isDark = widget.isDarkMode;
    return Scaffold(
      appBar: AppBar(
        title: const Text('شاهنامه فردوسی'),
        actions: [
          IconButton(
            tooltip: 'نشان‌شده‌ها (علاقه‌مندی‌ها)',
            icon: Icon(showOnlyBookmarks ? Icons.bookmark : Icons.bookmark_border),
            onPressed: () {
              showOnlyBookmarks = !showOnlyBookmarks;
              _applyFilters();
            },
          ),
          IconButton(
            tooltip: 'تنظیمات فونت و حالت شب',
            icon: const Icon(Icons.tune),
            onPressed: _openSettingsSheet,
          ),
        ],
      ),
      body: Column(
        children: [
          // نوار جستجو
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: TextField(
              onChanged: (val) {
                searchQuery = val;
                _applyFilters();
              },
              decoration: InputDecoration(
                hintText: 'جستجو در داستان‌ها (مثلاً: رستم، سیاوش، ضحاک...)',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: isDark ? const Color(0xFF1E2229) : Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: isDark ? Colors.grey.shade800 : Colors.amber.shade700),
                ),
              ),
            ),
          ),
          Expanded(
            child: isLoading
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text('در حال گشودن گنجینه شاهنامه...'),
                      ],
                    ),
                  )
                : filteredStories.isEmpty
                    ? const Center(child: Text('داستانی با این مشخصات یافت نشد.'))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        itemCount: filteredStories.length,
                        itemBuilder: (context, index) {
                          final story = filteredStories[index];
                          final isBookmarked = bookmarkedTitles.contains(story.title);
                          return Card(
                            elevation: 2,
                            margin: const EdgeInsets.only(bottom: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: isDark ? Colors.white10 : const Color(0xFFD4AC0D).withValues(alpha: 0.3),
                              ),
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              leading: CircleAvatar(
                                backgroundColor: isDark ? const Color(0xFF2E86C1) : const Color(0xFF1B4F72),
                                foregroundColor: const Color(0xFFFCF3CF),
                                child: Text('${index + 1}', style: const TextStyle(fontSize: 12)),
                              ),
                              title: Text(
                                story.title,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '${story.verses.length} بیت',
                                  style: TextStyle(
                                    color: isDark ? Colors.amber.shade200 : Colors.brown.shade700,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: Icon(
                                      isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                                      color: isBookmarked ? Colors.amber.shade700 : Colors.grey,
                                      size: 20,
                                    ),
                                    onPressed: () => _toggleBookmark(story.title),
                                  ),
                                  const Icon(Icons.arrow_forward_ios, size: 15),
                                ],
                              ),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => StoryDetailScreen(
                                      story: story,
                                      dictionary: dictionary,
                                      customNote: onlineScholarNotes[story.title],
                                      isDarkMode: widget.isDarkMode,
                                      fontSize: widget.fontSize,
                                      onToggleTheme: widget.onToggleTheme,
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

class StoryDetailScreen extends StatefulWidget {
  final StorySection story;
  final Map<String, String> dictionary;
  final String? customNote;
  final bool isDarkMode;
  final double fontSize;
  final Function(bool) onToggleTheme;
  final Function(double) onChangeFontSize;

  const StoryDetailScreen({
    super.key,
    required this.story,
    required this.dictionary,
    this.customNote,
    required this.isDarkMode,
    required this.fontSize,
    required this.onToggleTheme,
    required this.onChangeFontSize,
  });

  @override
  State<StoryDetailScreen> createState() => _StoryDetailScreenState();
}

class _StoryDetailScreenState extends State<StoryDetailScreen> {
  bool showMeanings = true;
  late double currentFontSize;
  late bool currentDarkMode;

  @override
  void initState() {
    super.initState();
    currentFontSize = widget.fontSize;
    currentDarkMode = widget.isDarkMode;
  }

  // جستجوی هوشمند ریشه کلمه در لغت‌نامه (حذف پیشوندها و پسوندهای رایج فارسی مثل می، ب، ی، ها، را)
  String? _lookupWord(String rawWord) {
    String clean = rawWord.replaceAll(RegExp(r'[،؛.؟!«»:()ـ]'), '').trim();
    if (clean.isEmpty) return null;

    if (widget.dictionary.containsKey(clean)) return widget.dictionary[clean];

    // حذف پسوندهای جمع و نکره و مفعولی
    final suffixes = ['ها', 'ان', 'را', 'اش', 'ام', 'ات', 'ی', 'تر', 'ترین'];
    for (var suf in suffixes) {
      if (clean.endsWith(suf) && clean.length > suf.length + 2) {
        String stem = clean.substring(0, clean.length - suf.length);
        if (widget.dictionary.containsKey(stem)) return widget.dictionary[stem];
      }
    }

    // حذف پیشوندهای فعلی و صفتی
    final prefixes = ['نمی', 'می', 'بی', 'نا', 'ب', 'ن'];
    for (var pre in prefixes) {
      if (clean.startsWith(pre) && clean.length > pre.length + 2) {
        String stem = clean.substring(pre.length);
        if (widget.dictionary.containsKey(stem)) return widget.dictionary[stem];
      }
    }

    return null;
  }

  void _showWordDefinition(String rawWord) {
    final cleanWord = rawWord.replaceAll(RegExp(r'[،؛.؟!«»:()ـ]'), '').trim();
    final definition = _lookupWord(cleanWord);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.menu_book, color: Color(0xFFB7950B)),
                  const SizedBox(width: 8),
                  Text(
                    'واژه: $cleanWord',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const Divider(height: 24),
              Text(
                definition ?? 'معنی این واژه در فرهنگ لغت آفلاین یافت نشد.',
                style: const TextStyle(fontSize: 16, height: 1.7),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInteractiveHemistich(String text) {
    final words = text.split(' ');
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 4,
      children: words.map((word) {
        final hasDef = _lookupWord(word) != null;
        return GestureDetector(
          onTap: () => _showWordDefinition(word),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: hasDef
                      ? const Color(0xFFB7950B).withValues(alpha: 0.65)
                      : Colors.transparent,
                  width: 1.5,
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

  String _getMeaningForVerse(Verse v) {
    if (v.meaning.isNotEmpty) return v.meaning;
    final allWords = '${v.firstHemistich} ${v.secondHemistich}'.split(' ');
    List<String> hints = [];
    // کلمات بسیار رایج که نیازی به نمایش در راهنمای زیر بیت ندارند
    const stopWords = {'به', 'از', 'در', 'با', 'که', 'را', 'این', 'آن', 'بر', 'تا', 'شد', 'بود', 'کرد', 'گفت', 'همه', 'هر', 'یک', 'دو'};

    for (var w in allWords) {
      final clean = w.replaceAll(RegExp(r'[،؛.؟!«»:()ـ]'), '').trim();
      if (clean.length > 2 && !stopWords.contains(clean)) {
        final def = _lookupWord(clean);
        if (def != null && !hints.any((h) => h.startsWith('$clean:'))) {
          // کوتاه کردن معنی برای نمایش تمیز زیر بیت
          final shortDef = def.split('،').take(2).join('،');
          hints.add('$clean: $shortDef');
        }
      }
    }
    if (hints.isNotEmpty) {
      return hints.take(3).join('  •  ');
    }
    return '';
  }

  void _openQuickReaderSettings() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('تنظیمات صفحه مطالعه', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  const Divider(height: 20),
                  SwitchListTile(
                    title: const Text('حالت شب'),
                    value: currentDarkMode,
                    onChanged: (val) {
                      setState(() => currentDarkMode = val);
                      setModalState(() {});
                      widget.onToggleTheme(val);
                    },
                  ),
                  Row(
                    children: [
                      const Text('اندازه خط:'),
                      Expanded(
                        child: Slider(
                          min: 14.0,
                          max: 28.0,
                          divisions: 7,
                          value: currentFontSize,
                          onChanged: (val) {
                            setState(() => currentFontSize = val);
                            setModalState(() {});
                            widget.onChangeFontSize(val);
                          },
                        ),
                      ),
                      Text('${currentFontSize.round()}'),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final noteText = widget.customNote ?? widget.story.scholarNote;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.story.title, style: const TextStyle(fontSize: 15)),
        actions: [
          IconButton(
            tooltip: 'نمایش/مخفی کردن معنی واژگان زیر بیت',
            icon: Icon(showMeanings ? Icons.subtitles : Icons.subtitles_off),
            onPressed: () {
              setState(() {
                showMeanings = !showMeanings;
              });
            },
          ),
          IconButton(
            tooltip: 'تنظیمات فونت و نور',
            icon: const Icon(Icons.format_size),
            onPressed: _openQuickReaderSettings,
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: widget.story.verses.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              children: [
                // کادر تذهیب شده نگاه شاهنامه‌پژوهان
                Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1A2530) : const Color(0xFFEBF5FB),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark ? Colors.amber.shade700 : const Color(0xFF1B4F72),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.history_edu,
                            color: isDark ? Colors.amber.shade300 : const Color(0xFF1B4F72),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'نگاه شاهنامه‌پژوهان و پیشینه داستان',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: isDark ? Colors.amber.shade300 : const Color(0xFF1B4F72),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        noteText,
                        style: const TextStyle(fontSize: 14, height: 1.7),
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text(
                    '✨ روی هر واژه ضربه بزنید تا معنی کامل آن نمایش داده شود',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),
              ],
            );
          }

          final verse = widget.story.verses[index - 1];
          final verseMeaning = _getMeaningForVerse(verse);

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: isDark ? Colors.white10 : const Color(0xFFD4AC0D).withValues(alpha: 0.35),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              child: Column(
                children: [
                  _buildInteractiveHemistich(verse.firstHemistich),
                  const SizedBox(height: 8),
                  _buildInteractiveHemistich(verse.secondHemistich),
                  if (showMeanings && verseMeaning.isNotEmpty) ...[
                    const Divider(height: 22, thickness: 0.8),
                    Text(
                      verseMeaning,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: (currentFontSize - 4.5).clamp(12.0, 20.0),
                        height: 1.6,
                        color: isDark ? Colors.amber.shade200 : const Color(0xFF7E5109),
                      ),
                    ),
                  ]
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
