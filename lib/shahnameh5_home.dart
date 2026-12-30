// ============================================================================
// شاهنامه نسخه ۵ — پوستهٔ برنامه: داشبورد خانه + نوار ناوبری پایین +
// انتخاب دوره + دستیارهای دسته‌بندی دانشنامه
// ============================================================================
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'main.dart';
import 'shahnameh5_data.dart';
import 'shahnameh5_kids.dart';
import 'shahnameh5_map.dart';

// ---------------------------------------------------------------------------
// پوستهٔ برنامه: داشبورد + نوار ناوبری پایین (خانه/دانشنامه/کودکان/نقشه)
// داده‌ها یک‌بار در همین‌جا بار می‌شوند و به همهٔ برگه‌ها می‌رسند.
// ---------------------------------------------------------------------------
class AppShell extends StatefulWidget {
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onSettingsChanged;

  const AppShell({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  List<StorySection>? _stories;

  /// واژه‌نامه تنبل: فقط وقتی «معنی واژه‌ها» روشن باشد بار می‌شود.
  /// تا آن موقع null است — این یعنی کاربری که معنی واژه نمی‌خواهد،
  /// ~۶MB دانلود بیخود ندارد (به‌ویژه در لود اولیهٔ وب).
  Map<String, String>? _dictionary;
  bool _dictionaryLoading = false;
  Map<String, String> _onlineScholarNotes = {};
  bool _failed = false;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    // کاربر «معنی واژه‌ها» را روشن کرد → واژه‌نامه پس‌زمینه‌ای راه بیفتد
    if (!oldWidget.settings.showWordMeaning &&
        widget.settings.showWordMeaning) {
      _maybeLoadDictionary();
    }
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      // در مسیر بحرانی استارتاپ فقط شاهنامه بار می‌شود؛ داشبورد با همین
      // بالا می‌آید. واژه‌نامه (۶MB) پس‌زمینه‌ای و فقط در صورت نیاز بار
      // می‌شود — لود اولیهٔ وب سبک می‌ماند.
      final String shahnamehStr =
          await rootBundle.loadString('assets/shahnameh.json');
      final List<dynamic> shahnamehJson = json.decode(shahnamehStr);
      final stories =
          shahnamehJson.map((e) => StorySection.fromJson(e)).toList();

      if (!mounted) return;
      setState(() {
        _stories = stories;
      });
      _fetchOnlineNotes();
      _maybeLoadDictionary();
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  /// بارگذاری واژه‌نامه — پس‌زمینه‌ای و بدون بلاک‌کردن رابط:
  /// ۱) اگر «معنی واژه‌ها» روشن باشد، بعد از بالا آمدن داشبورد خودکار.
  /// ۲) اگر خاموش باشد، لحظه‌ای که کاربر سوییچ را روشن می‌کند (didUpdateWidget).
  Future<void> _maybeLoadDictionary() async {
    if (_dictionary != null || _dictionaryLoading) return;
    if (!widget.settings.showWordMeaning) return;
    setState(() {
      _dictionaryLoading = true;
    });
    try {
      final String dictStr =
          await rootBundle.loadString('assets/dictionary.json');
      final Map<String, dynamic> dictJson = json.decode(dictStr);
      final dictionary =
          dictJson.map((k, v) => MapEntry(k, v.toString()));
      if (!mounted) return;
      setState(() => _dictionary = dictionary);
    } catch (_) {
      // خطا؟ با خاموش/روشن‌کردن دوبارهٔ سوییچ، تلاش مجدد می‌شود.
      if (!mounted) return;
    } finally {
      if (mounted) setState(() => _dictionaryLoading = false);
    }
  }

  Future<void> _fetchOnlineNotes() async {
    // کش مشترک: داشبورد/خط داستانی اگر قبلاً گرفته‌اند، درخواست تکراری نمی‌رود.
    final data = await OnlineUpdatesCache.fetch();
    if (data == null || !mounted) return;
    final Map<String, dynamic> newNotes = data['scholarNotes'] ?? {};
    if (newNotes.isEmpty) return;
    setState(() {
      newNotes.forEach((k, v) => _onlineScholarNotes[k] = v.toString());
    });
  }

  // ---- ناوبری مشترک ----
  void _openEpisode(StorySection story, int episodeIndex,
      {int? initialVerseIndex}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EpisodeDetailScreen(
          story: story,
          initialIndex: episodeIndex,
          initialVerseIndex: initialVerseIndex,
          dictionary: _dictionary ?? const {},
          settings: widget.settings,
          onSettingsChanged: widget.onSettingsChanged,
          onEpisodeOpened: (story, episode) async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setInt('lastReadCatId', story.catId);
            await prefs.setInt('lastReadPoemId', episode.id);
          },
          onEpisodeVisited: (poemId) async {
            final prefs = await SharedPreferences.getInstance();
            final visited = (prefs.getStringList('visited') ?? []).toSet()
              ..add('$poemId');
            await prefs.setStringList('visited', visited.toList());
          },
        ),
      ),
    );
  }

  void _openStory(StorySection story) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => StoryEpisodesScreen(
          story: story,
          onlineNote: _onlineScholarNotes[story.title],
          onOpenEpisode: (idx) => _openEpisode(story, idx),
        ),
      ),
    );
  }

  /// گشایش دقیق یک بیت (از کتابخانهٔ من یا نقشه/دانشنامه).
  void _openRef(int catId, int epId, int ci) {
    final stories = _stories;
    if (stories == null) return;
    StorySection? story;
    for (final s in stories) {
      if (s.catId == catId) {
        story = s;
        break;
      }
    }
    if (story == null) return;
    int epIdx = story.episodes.indexWhere((e) => e.id == epId);
    if (epIdx < 0) epIdx = 0;
    int? vi;
    final i = story.episodes[epIdx]
        .verses
        .indexWhere((v) => v.coupletIndex == ci);
    if (i >= 0) vi = i;
    _openEpisode(story, epIdx, initialVerseIndex: vi);
  }

  void _goToTab(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    final stories = _stories;
    if (stories == null) {
      return Scaffold(
        body: _failed
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.cloud_off,
                          size: 56,
                          color: Theme.of(context).colorScheme.primary),
                      const SizedBox(height: 16),
                      const Text(
                        'داده‌های شاهنامه بارگذاری نشد.\nاحتمالاً فایل‌های داده در دسترس نیستند.',
                        textAlign: TextAlign.center,
                        style: TextStyle(height: 1.6),
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh),
                        label: const Text('تلاش دوباره'),
                      ),
                    ],
                  ),
                ),
              )
            : const Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          DashboardScreen(
            stories: stories,
            dictionary: _dictionary ?? const {},
            settings: widget.settings,
            onSettingsChanged: widget.onSettingsChanged,
            onGoTab: _goToTab,
            onOpenRef: _openRef,
            onOpenStory: _openStory,
          ),
          EncyclopediaScreen(
            stories: stories,
            onOpenStory: _openStory,
            onOpenVerse: (story, epIdx, verseIdx) =>
                _openEpisode(story, epIdx, initialVerseIndex: verseIdx),
          ),
          KidsScreen(
            appStories: stories,
            onOpenStory: _openStory,
          ),
          MapScreen(
            stories: stories,
            onOpenStory: _openStory,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'خانه',
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups),
            label: 'دانشنامه',
          ),
          NavigationDestination(
            icon: Icon(Icons.child_care_outlined),
            selectedIcon: Icon(Icons.child_care),
            label: 'کودکان',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'نقشه',
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// داشبورد خانه — ویترینی خلوت و خوانا
// ---------------------------------------------------------------------------
class DashboardScreen extends StatefulWidget {
  final List<StorySection> stories;
  final Map<String, String> dictionary;
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onSettingsChanged;
  final void Function(int tab) onGoTab;
  final void Function(int catId, int epId, int ci) onOpenRef;
  final void Function(StorySection story) onOpenStory;

  const DashboardScreen({
    super.key,
    required this.stories,
    required this.dictionary,
    required this.settings,
    required this.onSettingsChanged,
    required this.onGoTab,
    required this.onOpenRef,
    required this.onOpenStory,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String? updateVersionName;
  String? updateVersionUrl;
  int? lastReadCatId;
  int? lastReadPoemId;
  int visitedCount = 0;
  Map<int, Map<String, dynamic>> positions = {};

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    _fetchOnlineUpdates();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      lastReadCatId = prefs.getInt('lastReadCatId');
      lastReadPoemId = prefs.getInt('lastReadPoemId');
      visitedCount = (prefs.getStringList('visited') ?? []).length;
      // (موقعیت دقیق فقط برای نمایش ادامهٔ مطالعه لازم است)
    });
    final posRaw = await ReadingStore.positions();
    if (!mounted) return;
    final posMap = <int, Map<String, dynamic>>{};
    posRaw.forEach((k, v) {
      final cid = int.tryParse(k);
      if (cid != null && v is Map) {
        posMap[cid] = Map<String, dynamic>.from(v);
      }
    });
    setState(() => positions = posMap);
  }

  Future<void> _fetchOnlineUpdates() async {
    // کش مشترک: یک درخواست برای کل برنامه؛ AppShell همین را می‌خواند.
    final data = await OnlineUpdatesCache.fetch();
    if (data == null || !mounted) return;
    final latest = data['latestVersion'];
    if (latest is Map && latest['name'] != null) {
      final name = latest['name'].toString();
      if (name != kAppVersion) {
        setState(() {
          updateVersionName = name;
          updateVersionUrl = (latest['url'] ?? kReleasesUrl).toString();
        });
      }
    }
  }

  StorySection? get _continueStory {
    if (lastReadCatId == null) return null;
    for (final s in widget.stories) {
      if (s.catId == lastReadCatId) return s;
    }
    return null;
  }

  int get _totalEpisodes => widget.stories
      .fold<int>(0, (sum, s) => sum + s.episodes.length);

  void _openContinue() {
    final story = _continueStory;
    final catId = lastReadCatId;
    if (story == null || catId == null) return;
    if (story.episodes.isEmpty) return;
    // مستقیم به همان اپیزود و بیت ذخیره‌شده — بدون واسطهٔ StoryLineScreen
    // (مسیر قدیمی با autoContinue یک لمس اضافه و بازسازی کامل صفحه داشت).
    final pos = positions[story.catId];
    int epId = story.episodes.first.id;
    int ci = 0;
    if (pos != null) {
      final savedEp = pos['epId'];
      if (savedEp != null) epId = int.tryParse('$savedEp') ?? epId;
      final savedCi = pos['ci'];
      if (savedCi != null) ci = int.tryParse('$savedCi') ?? 0;
    }
    widget.onOpenRef(story.catId, epId, ci);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final continueStory = _continueStory;
    final progress =
        _totalEpisodes == 0 ? 0.0 : visitedCount / _totalEpisodes;

    return Scaffold(
      appBar: AppBar(
        title: const Text('شاهنامه فردوسی',
            style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'تنظیمات مطالعه',
            icon: const Icon(Icons.settings),
            onPressed: () => showReaderSettingsSheet(
                context, widget.settings, widget.onSettingsChanged),
          ),
          IconButton(
            tooltip: 'درباره و منابع',
            icon: const Icon(Icons.info_outline),
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const AboutScreen())),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (updateVersionName != null) _buildUpdateBanner(),
          if (continueStory != null)
            _buildContinueCard(continueStory),

          // --- خوش‌آمد ---
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [accent.withValues(alpha: 0.10), accent.withValues(alpha: 0.03)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: accent.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('«به نام خداوند جان و خرد»',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: accent)),
                const SizedBox(height: 6),
                Text(
                  'کجا برویم امروز؟ خطِ داستان را از سه دوره بخوان، در دانشنامه بگرد، '
                  'برای بچه‌ها قصه بگو یا سرزمین‌های شاهنامه را روی نقشه ببین.',
                  style: TextStyle(fontSize: 12.5, height: 1.8, color: theme.colorScheme.onSurface.withValues(alpha: 0.75)),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text('پیشرفت مطالعه:',
                        style: TextStyle(
                            fontSize: 11.5,
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.6))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: progress,
                        backgroundColor: accent.withValues(alpha: 0.12),
                        valueColor: AlwaysStoppedAnimation<Color>(accent),
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('${toFa((progress * 100).round())}٪',
                        style: TextStyle(
                            fontSize: 11.5,
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.6))),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // --- کارت‌های بزرگ ---
          LayoutBuilder(builder: (context, constraints) {
            final w = constraints.maxWidth;
            const gap = 12.0;
            final cardW = (w - gap) / 2;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                _buildBigCard(
                  width: cardW,
                  icon: Icons.auto_stories,
                  color: kPeriods[1].color,
                  title: 'شاهنامه',
                  subtitle: 'خواندن بر پایهٔ سه دوره',
                  badge: '${toFa(widget.stories.length)} داستان در ۳ دوره',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PeriodPickerScreen(
                        stories: widget.stories,
                        dictionary: widget.dictionary,
                        settings: widget.settings,
                        onSettingsChanged: widget.onSettingsChanged,
                      ),
                    ),
                  ),
                ),
                _buildBigCard(
                  width: cardW,
                  icon: Icons.groups,
                  color: const Color(0xFF1B5E9E),
                  title: 'دانشنامه و شخصیت‌ها',
                  subtitle:
                      '۱۱ دسته: پهلوانان، ایزدان، دیوان، بانوان، مقدسات، شجره و مکان‌ها',
                  badge: 'شخصیت‌ها • مکان‌ها • واژه‌نامه',
                  onTap: () => widget.onGoTab(1),
                ),
                _buildBigCard(
                  width: cardW,
                  icon: Icons.child_care,
                  color: const Color(0xFFC2447A),
                  title: 'شاهنامه برای کودکان',
                  subtitle: 'قصه‌های شب با نثر روان',
                  badge: 'با زمان مطالعه و پیام اخلاقی',
                  onTap: () => widget.onGoTab(2),
                ),
                _buildBigCard(
                  width: cardW,
                  icon: Icons.map,
                  color: const Color(0xFF2E7D6B),
                  title: 'نقشهٔ جغرافیایی',
                  subtitle: 'سرزمین‌های اساطیری و تاریخی',
                  badge: 'با دیدگاه شاهنامه‌پژوهان',
                  onTap: () => widget.onGoTab(3),
                ),
                _buildBigCard(
                  width: cardW,
                  icon: Icons.collections_bookmark,
                  color: const Color(0xFF7A5230),
                  title: 'کتابخانهٔ من',
                  subtitle: 'نشان‌ها، یادداشت‌ها، برجسته‌ها',
                  badge: 'ادامهٔ دقیق مطالعه',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => MyLibraryScreen(
                        stories: widget.stories,
                        onOpenRef: widget.onOpenRef,
                      ),
                    ),
                  ),
                ),
                _buildBigCard(
                  width: cardW,
                  icon: Icons.menu_book,
                  color: const Color(0xFF546E7A),
                  title: 'درباره و منابع',
                  subtitle: 'گنجور، دهخدا، معین، وزیرمتن',
                  badge: 'نسخهٔ ${toFa(kAppVersion)}',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const AboutScreen()),
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 8),
          Center(
            child: Text(
              // واژه‌نامه تنبل است: تا «معنی واژه‌ها» روشن نشود بار نمی‌شود
              widget.dictionary.isEmpty
                  ? 'واژه‌نامه: با روشن‌کردن «معنی واژه‌ها» در تنظیمات مطالعه بار می‌شود'
                  : 'واژه‌نامه: ${toFa(widget.dictionary.length)} مدخل • حکیم ابوالقاسم فردوسی',
              style: TextStyle(
                  fontSize: 11.5,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBigCard({
    required double width,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required String badge,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: width,
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(height: 10),
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 4),
                Text(subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: Colors.grey.shade700)),
                const SizedBox(height: 8),
                Text(badge,
                    style: TextStyle(
                        fontSize: 10.5,
                        color: color,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContinueCard(StorySection story) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final pos = positions[story.catId];
    int epIdx = story.episodes.indexWhere(
        (e) => '${e.id}' == '${pos != null ? pos['epId'] : lastReadPoemId}');
    if (epIdx < 0) epIdx = 0;
    final ep = story.episodes[epIdx];
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Card(
        elevation: 3,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        color: accent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _openContinue,
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
      padding: const EdgeInsets.only(bottom: 14),
      child: Card(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
                    style:
                        const TextStyle(color: Colors.brown, fontSize: 13)),
              ),
              TextButton(
                onPressed: () async {
                  final url = Uri.parse(updateVersionUrl ?? kReleasesUrl);
                  try {
                    await launchUrl(url,
                        mode: LaunchMode.externalApplication);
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
// انتخاب دورهٔ شاهنامه (سه دوره)
// ---------------------------------------------------------------------------
class PeriodPickerScreen extends StatelessWidget {
  final List<StorySection> stories;
  final Map<String, String> dictionary;
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onSettingsChanged;

  const PeriodPickerScreen({
    super.key,
    required this.stories,
    required this.dictionary,
    required this.settings,
    required this.onSettingsChanged,
  });

  int _countOf(ShahnamehPeriod p) => stories
      .where((s) => periodOfCatId(s.catId) == p)
      .length;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('شاهنامه — سه دوره'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'شاهنامه را کدام دوره بخوانیم؟',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: Colors.grey, height: 1.6),
          ),
          const SizedBox(height: 14),
          for (final info in kPeriods) ...[
            _buildPeriodCard(context, info),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }

  Widget _buildPeriodCard(BuildContext context, PeriodInfo info) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => StoryLineScreen(
              settings: settings,
              onSettingsChanged: onSettingsChanged,
              period: info.period,
              initialStories: stories,
              initialDictionary: dictionary,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: info.color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(info.icon, color: info.color, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(info.title,
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: info.color)),
                    Text(info.span,
                        style: const TextStyle(
                            fontSize: 12.5, color: Colors.grey)),
                    const SizedBox(height: 6),
                    Text(info.desc,
                        style: const TextStyle(fontSize: 12.5, height: 1.7)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                children: [
                  Text(toFa(_countOf(info.period)),
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: info.color)),
                  const Text('داستان',
                      style: TextStyle(fontSize: 10.5, color: Colors.grey)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// دستیارهای دسته‌بندی دانشنامه (کل دسته‌های kCharacterCategories + «همه»)
// ---------------------------------------------------------------------------
const String kAllCategoriesLabel = 'همه';

/// مقادیر فیلتر دسته: «همه» + کلیدهای لاتین دسته‌ها (۱۱ دستهٔ دانشنامه).
/// هشدار مهم: مقدار چیپ باید «کلید» باشد تا با categoryKeyِ شخصیت‌ها مقایسه شود؛
/// برچسب فارسی فقط برای نمایش است. باگ پیشین همین بود: چیپ برچسب فارسی
/// («پهلوانان و شهریاران») را به فیلتر می‌فرستاد و مقایسه با «heroes» هرگز
/// برابر نمی‌شد → به‌محض انتخاب دسته، لیست خالی می‌شد.
List<String> get categoryFilterValues =>
    [kAllCategoriesLabel, ...kCharacterCategories.keys];

List<Widget> categoryFilterChips({
  required BuildContext context,
  required String selected,
  required void Function(String) onSelect,
}) {
  IconData iconFor(String key) {
    switch (key) {
      case 'heroes':
        return Icons.shield;
      case 'gods':
        return Icons.auto_awesome;
      case 'demons':
        return Icons.whatshot;
      case 'beasts':
        return Icons.pets;
      case 'enemies':
        return Icons.flag;
      case 'women':
        return Icons.female;
      case 'wise':
        return Icons.psychology;
      case 'mythical':
        return Icons.castle;
      case 'yazatas':
        return Icons.calendar_month; // امشاسپندان و ایزدان گاهشماری
      case 'houses':
        return Icons.account_balance; // خاندان‌های بزرگ تاریخی
      case 'concepts':
        return Icons.extension; // مفاهیم و نشان‌ها
      default:
        return Icons.category;
    }
  }

  // چیپ انتخاب‌شده: پس‌زمینهٔ کم‌رنگِ هم‌خانوادهٔ رنگ اصلی + متنِ رنگ اصلی
  // (خوانا در هر سه حالت روشن/سپیا/تاریک — مانند نسخهٔ وب)
  final accent = Theme.of(context).colorScheme.primary;
  final onSurface = Theme.of(context).colorScheme.onSurface;
  return categoryFilterValues
      .map((r) {
        final isSelected = selected == r;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: ChoiceChip(
            avatar: r == kAllCategoriesLabel
                ? null
                : Icon(
                    iconFor(r),
                    size: 14,
                    color: isSelected ? accent : onSurface.withValues(alpha: 0.55),
                  ),
            label: Text(
              // برچسب نمایشی فارسی؛ مقدار منطقی r کلید لاتین می‌ماند.
              kCharacterCategories[r] ?? r,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected
                    ? accent
                    : onSurface.withValues(alpha: 0.72),
              ),
            ),
            selected: isSelected,
            showCheckmark: false,
            selectedColor: accent.withValues(alpha: 0.14),
            backgroundColor: onSurface.withValues(alpha: 0.04),
            side: BorderSide(
              color: isSelected
                  ? accent.withValues(alpha: 0.55)
                  : onSurface.withValues(alpha: 0.16),
            ),
            onSelected: (sel) => onSelect(sel ? r : kAllCategoriesLabel),
          ),
        );
      })
      .toList();
}

List<CharacterInfo> sortCharactersByCategory(List<CharacterInfo> list) {
  int orderOf(CharacterInfo c) {
    // ترتیب کامل ۱۱ دسته — با افزودهٔ yazatas/houses/concepts
    switch (c.categoryKey) {
      case 'heroes':
        return 0;
      case 'gods':
        return 1;
      case 'demons':
        return 2;
      case 'beasts':
        return 3;
      case 'enemies':
        return 4;
      case 'women':
        return 5;
      case 'wise':
        return 6;
      case 'mythical':
        return 7;
      case 'yazatas':
        return 8;
      case 'houses':
        return 9;
      case 'concepts':
        return 10;
      default:
        return 11;
    }
  }

  final sorted = List<CharacterInfo>.from(list);
  sorted.sort((a, b) => orderOf(a).compareTo(orderOf(b)));
  return sorted;
}
