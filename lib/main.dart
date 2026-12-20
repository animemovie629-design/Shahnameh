import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_localizations/flutter_localizations.dart';

void main() {
  runApp(const ShahnamehApp());
}

class ShahnamehApp extends StatelessWidget {
  const ShahnamehApp({super.key});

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
      theme: ThemeData(
        primarySwatch: Colors.brown,
        scaffoldBackgroundColor: const Color(0xFFFBF8F1),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF4E342E),
          foregroundColor: Colors.white,
          centerTitle: true,
        ),
        useMaterial3: true,
      ),
      home: const StoryLineScreen(),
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

// لغت‌نامه واژگان کلیدی شاهنامه
final Map<String, String> dictionary = {
  'خداوند': 'صاحب، مالک، آفریننده',
  'خرد': 'عقل، دانش، اندیشه',
  'برتر': 'بالاتر، والاتر',
  'اندیشه': 'فکر، خیال، گمان',
  'نگارنده': 'نقاش، آفریننده جهان',
  'گیتی': 'جهان، دنیا',
  'پهلوان': 'دلاور، قهرمان، جنگجو',
  'غمگین': 'اندوهگین، دلتنگ',
  'خردمند': 'عاقل، دانا',
  'سپهر': 'آسمان، فلک',
  'کیوان': 'سیاره زحل',
  'ناهید': 'سیاره زهره',
  'مهر': 'خورشید، محبت، پیمان',
  'تندباد': 'باد شدید و طوفانی',
  'ترنج': 'میوه‌ای خوشبو شبیه بالنگ (کنایه از جوانی)',
  'ستمکاره': 'ظالم، ستمگر',
  'دادگر': 'عادل، انصاف‌دهنده',
  'هنرمند': 'باکمال، دانا، بافضیلت',
  'یل': 'پهلوان، دلاور، شجاع',
  'خفتان': 'جامه جنگی، زره',
  'گبر': 'زره جنگی، خفتان',
  'تیغ': 'شمشیر',
  'سنان': 'سرنیزه',
  'کمان': 'تیرانداز، قوس',
  'رخش': 'نام اسب وفادار رستم',
  'سیمرغ': 'پرنده افسانه‌ای و دانا در البرزکوه',
  'زال': 'پدر رستم و پسر سام',
  'کیخسرو': 'پادشاه دادگر و آرمانی کیانی',
  'فریدون': 'پادشاه دادگر که ضحاک را شکست داد',
  'ضحاک': 'پادشاه ستمگر ماردوش',
  'کاوه': 'آهنگر دادخواهی که علیه ضحاک قیام کرد',
  'درفش': 'پرچم، علم',
  'موبد': 'دانشمند و روحانی زرتشتی، وزیر دانا',
  'شهریار': 'پادشاه بزرگ',
  'تاج': 'افسر پادشاهی',
  'تخت': 'اورنگ پادشاهی',
  'سپاه': 'لشکر، ارتش',
  'رزم': 'جنگ، نبرد',
  'بزم': 'مهمانی، جشن و شادی',
  'نژاد': 'اصل و نسب، تبار',
  'گوهر': 'اصل و ذات، سنگ قیمتی',
  'فر': 'شکوه و جلال ایزدی',
  'ایزد': 'خداوند، فرشته',
  'اهریمن': 'شیطان، نماد بدی و تاریکی',
};

// معانی اختصاصی برای ابیات مشهور
final Map<String, String> famousMeanings = {
  'به نام خداوند جان و خرد': 'آغاز می‌کنم به نام آفریننده جان و عقل، که فکر و اندیشه انسان از او بالاتر نمی‌رود.',
  'خداوند نام و خداوند جای': 'او صاحب نام و مکان است و روزی‌دهنده و راهنمای همه موجودات است.',
  'خداوند کیوان و گردان سپهر': 'آفریننده سیاره زحل و آسمان چرخان، و روشن‌کننده ماه و زهره و خورشید است.',
  'اگر تندبادی برآید ز کنج': 'اگر باد تندی از گوشه‌ای بوزد، میوه ترنج نارس را پیش از رسیدن به زمین می‌اندازد.',
};

class StoryLineScreen extends StatefulWidget {
  const StoryLineScreen({super.key});

  @override
  State<StoryLineScreen> createState() => _StoryLineScreenState();
}

class _StoryLineScreenState extends State<StoryLineScreen> {
  List<StorySection> allStories = [];
  List<StorySection> filteredStories = [];
  bool isLoading = true;
  String searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadShahnamehData();
  }

  Future<void> _loadShahnamehData() async {
    try {
      final String jsonString = await rootBundle.loadString('assets/shahnameh.json');
      final List<dynamic> jsonList = json.decode(jsonString);
      final loaded = jsonList.map((e) => StorySection.fromJson(e)).toList();
      setState(() {
        allStories = loaded;
        filteredStories = loaded;
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        isLoading = false;
      });
    }
  }

  void _filterStories(String query) {
    setState(() {
      searchQuery = query;
      if (query.isEmpty) {
        filteredStories = allStories;
      } else {
        filteredStories = allStories
            .where((story) =>
                story.title.contains(query) ||
                story.era.contains(query))
            .toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('شاهنامه فردوسی (${allStories.length} بخش)'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              onChanged: _filterStories,
              decoration: InputDecoration(
                hintText: 'جستجوی داستان (مثلاً: رستم، سهراب، سیاوش، ضحاک...)',
                prefixIcon: const Icon(Icons.search, color: Colors.brown),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.brown.shade200),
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
                        CircularProgressIndicator(color: Colors.brown),
                        SizedBox(height: 16),
                        Text('در حال بارگذاری گنجینه شاهنامه...'),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: filteredStories.length,
                    itemBuilder: (context, index) {
                      final story = filteredStories[index];
                      return Card(
                        elevation: 2,
                        margin: const EdgeInsets.only(bottom: 12),
                        color: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(14),
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFF8D6E63),
                            foregroundColor: Colors.white,
                            child: Text('${index + 1}', style: const TextStyle(fontSize: 12)),
                          ),
                          title: Text(
                            story.title,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              'تعداد ابیات: ${story.verses.length} بیت',
                              style: TextStyle(color: Colors.brown[700], fontSize: 13),
                            ),
                          ),
                          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => StoryDetailScreen(story: story),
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
  const StoryDetailScreen({super.key, required this.story});

  @override
  State<StoryDetailScreen> createState() => _StoryDetailScreenState();
}

class _StoryDetailScreenState extends State<StoryDetailScreen> {
  bool showMeanings = true;

  void _showWordDefinition(String rawWord) {
    final cleanWord = rawWord.replaceAll(RegExp(r'[،؛.؟!«»:]'), '').trim();
    final definition = dictionary[cleanWord];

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
                  const Icon(Icons.menu_book, color: Colors.brown),
                  const SizedBox(width: 8),
                  Text(
                    'واژه: $cleanWord',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.brown),
                  ),
                ],
              ),
              const Divider(height: 24),
              Text(
                definition ?? 'این واژه در فرهنگ لغت پایه ثبت نشده است. می‌توانید معنی آن را در فرهنگ دهخدا یا معین بررسی کنید.',
                style: const TextStyle(fontSize: 16, height: 1.6),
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
      children: words.map((word) {
        final cleanWord = word.replaceAll(RegExp(r'[،؛.؟!«»:]'), '');
        final hasDef = dictionary.containsKey(cleanWord);
        return GestureDetector(
          onTap: () => _showWordDefinition(word),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: hasDef ? Colors.brown.withValues(alpha: 0.5) : Colors.transparent,
                  width: 1.5,
                ),
              ),
            ),
            child: Text(
              word,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2C1E16),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  String _getMeaningForVerse(Verse v) {
    if (v.meaning.isNotEmpty) return v.meaning;
    if (famousMeanings.containsKey(v.firstHemistich)) {
      return famousMeanings[v.firstHemistich]!;
    }
    // استخراج خودکار واژگان دشوار موجود در بیت برای کمک به درک سریع بیت
    final allWords = '${v.firstHemistich} ${v.secondHemistich}'.split(' ');
    List<String> hints = [];
    for (var w in allWords) {
      final clean = w.replaceAll(RegExp(r'[،؛.؟!«»:]'), '').trim();
      if (dictionary.containsKey(clean) && !hints.any((h) => h.startsWith('$clean:'))) {
        hints.add('$clean: ${dictionary[clean]}');
      }
    }
    if (hints.isNotEmpty) {
      return 'راهنمای واژگان بیت ← ${hints.join(' | ')}';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.story.title, style: const TextStyle(fontSize: 15)),
        actions: [
          IconButton(
            tooltip: 'نمایش/مخفی کردن معنی و راهنما',
            icon: Icon(showMeanings ? Icons.visibility : Icons.visibility_off),
            onPressed: () {
              setState(() {
                showMeanings = !showMeanings;
              });
            },
          )
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: widget.story.verses.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFEBE9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBCAAA4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.history_edu, color: Color(0xFF4E342E)),
                          SizedBox(width: 8),
                          Text(
                            'نگاه شاهنامه‌پژوهان به این بخش',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF4E342E)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.story.scholarNote,
                        style: const TextStyle(fontSize: 14, height: 1.7, color: Colors.black87),
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    '💡 روی کلمات خط‌دار ضربه بزنید تا معنی لغت باز شود:',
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
            margin: const EdgeInsets.only(bottom: 14),
            elevation: 2,
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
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
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.6,
                        color: Colors.brown,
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
