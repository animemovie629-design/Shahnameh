import 'package:flutter/material.dart';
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
}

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
  'مهر': 'خورشید، محبت',
  'تندباد': 'باد شدید و طوفانی',
  'ترنج': 'میوه‌ای خوشبو شبیه بالنگ (کنایه از جوانی و زیبایی)',
  'ستمکاره': 'ظالم، ستمگر',
  'دادگر': 'عادل، انصاف‌دهنده',
  'هنرمند': 'باکمال، دانا، بافضیلت',
};

final List<StorySection> shahnamehStories = [
  StorySection(
    title: '۱. آغاز کتاب (ستایش خرد)',
    era: 'پیشگفتار',
    scholarNote:
        'شاهنامه‌پژوهان (مانند دکتر اسلامی ندوشن و خالقی مطلق) اشاره می‌کنند که فردوسی برخلاف سنت رایج که کتاب را با ستایش پادشاه آغاز می‌کردند، اثر خود را با نام خدا و بلافاصله پس از آن «ستایش خرد» شروع می‌کند که نشان‌دهنده جهان‌بینی خردگرایانه اوست.',
    verses: [
      Verse(
        firstHemistich: 'به نام خداوند جان و خرد',
        secondHemistich: 'کزین برتر اندیشه برنگذرد',
        meaning: 'آغاز می‌کنم به نام آفریننده جان و عقل، که فکر و اندیشه انسان از او بالاتر نمی‌تواند برود.',
      ),
      Verse(
        firstHemistich: 'خداوند نام و خداوند جای',
        secondHemistich: 'خداوند روزی‌ده رهنمای',
        meaning: 'او صاحب نام و مکان است و روزی‌دهنده و راهنمای همه موجودات است.',
      ),
      Verse(
        firstHemistich: 'خداوند کیوان و گردان سپهر',
        secondHemistich: 'فروزنده ماه و ناهید و مهر',
        meaning: 'آفریننده سیاره زحل و آسمان چرخان، و روشن‌کننده ماه و زهره و خورشید است.',
      ),
    ],
  ),
  StorySection(
    title: '۲. داستان رستم و سهراب (آغاز نبرد)',
    era: 'دوره پهلوانی',
    scholarNote:
        'تراژدی رستم و سهراب یکی از شاهکارهای ادبیات جهان است. پژوهشگران معتقدند این داستان نماد تقابل نسل قدیم (سنت و حفظ وضع موجود) و نسل جدید (آرمان‌گرایی و تغییر) است که به دلیل نشناختن یکدیگر به فاجعه ختم می‌شود.',
    verses: [
      Verse(
        firstHemistich: 'اگر تندبادی برآید ز کنج',
        secondHemistich: 'به خاک افکند نارسیده ترنج',
        meaning: 'اگر باد تندی از گوشه‌ای بوزد، میوه ترنج نارس را پیش از رسیدن به زمین می‌اندازد (کنایه از مرگ جوانان).',
      ),
      Verse(
        firstHemistich: 'ستمکاره خوانیمش ار دادگر',
        secondHemistich: 'هنرمند دانیمش ار بی‌هنر',
        meaning: 'آیا این سرنوشت را ظالم بدانیم یا عادل؟ باهوش بدانیم یا بی‌تدبیر؟',
      ),
    ],
  ),
];

class StoryLineScreen extends StatelessWidget {
  const StoryLineScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('شاهنامه فردوسی (خط داستانی)')),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: shahnamehStories.length,
        itemBuilder: (context, index) {
          final story = shahnamehStories[index];
          return Card(
            elevation: 3,
            margin: const EdgeInsets.only(bottom: 16),
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: CircleAvatar(
                backgroundColor: const Color(0xFF8D6E63),
                foregroundColor: Colors.white,
                child: Text('${index + 1}'),
              ),
              title: Text(
                story.title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('بخش: ${story.era}', style: TextStyle(color: Colors.brown[700])),
              ),
              trailing: const Icon(Icons.arrow_forward_ios, size: 18),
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
                definition ?? 'معنی این واژه در لغت‌نامه نمونه ثبت نشده است. (آماده اتصال به دیتابیس دهخدا/معین)',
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
        return GestureDetector(
          onTap: () => _showWordDefinition(word),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: dictionary.containsKey(cleanWord)
                      ? Colors.brown.withValues(alpha: 0.4)
                      : Colors.transparent,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.story.title, style: const TextStyle(fontSize: 16)),
        actions: [
          IconButton(
            tooltip: 'نمایش/مخفی کردن معنی ابیات',
            icon: Icon(showMeanings ? Icons.visibility : Icons.visibility_off),
            onPressed: () {
              setState(() {
                showMeanings = !showMeanings;
              });
            },
          )
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 20),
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
                      'نگاه شاهنامه‌پژوهان به این داستان',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF4E342E)),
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
              '💡 روی هر کلمه در ابیات ضربه بزنید تا معنی آن نمایش داده شود:',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
          ...widget.story.verses.map((verse) {
            return Card(
              margin: const EdgeInsets.only(bottom: 16),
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
                    if (showMeanings) ...[
                      const Divider(height: 24, thickness: 0.8),
                      Text(
                        verse.meaning,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.6,
                          color: Colors.brown,
                        ),
                      ),
                    ]
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
