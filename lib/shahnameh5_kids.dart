// ============================================================================
// شاهنامه نسخه ۵ — شاهنامه برای کودکان: فهرست قصه‌ها و قصه‌خوان شب
// ============================================================================
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'main.dart';
import 'shahnameh5_data.dart';

// ---------------------------------------------------------------------------
// شاهنامه برای کودکان — فهرست قصه‌ها
// ---------------------------------------------------------------------------
class KidsScreen extends StatefulWidget {
  /// متن کامل شاهنامهٔ برنامه؛ اگر فراهم شود، دکمهٔ «متن کامل این داستان»
  /// هر قصه را مستقیم به بخش مربوطهٔ خود برنامه وصل می‌کند (بدون گنجور).
  final List<StorySection>? appStories;
  final void Function(StorySection story)? onOpenStory;

  const KidsScreen({super.key, this.appStories, this.onOpenStory});

  @override
  State<KidsScreen> createState() => _KidsScreenState();
}

class _KidsScreenState extends State<KidsScreen> {
  List<KidStory>? _stories;
  double _fontSize = 20;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final stories = await loadKidStories();
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _stories = stories;
        _fontSize = prefs.getDouble('kidsFontSize') ?? 20;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  Future<void> _setFontSize(double v) async {
    setState(() => _fontSize = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('kidsFontSize', v);
  }

  /// نزدیک‌ترین گزینهٔ سگمنت برای نمایش مقدار ذخیره‌شده (مثلاً ۲۸).
  double get _segmentValue {
    if (_fontSize >= 22) return 24;
    if (_fontSize >= 18.5) return 20;
    return 17;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stories = _stories;
    return Scaffold(
      appBar: AppBar(
        title: const Text('شاهنامه برای کودکان'),
      ),
      body: stories == null
          ? _failed
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('قصه‌ها بارگذاری نشد.',
                          style: TextStyle(color: Colors.grey)),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh),
                        label: const Text('تلاش دوباره'),
                      ),
                    ],
                  ),
                )
              : const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFC2447A).withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color:
                            const Color(0xFFC2447A).withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.bedtime,
                              color: Color(0xFFC2447A), size: 22),
                          const SizedBox(width: 8),
                          const Text('قصه‌های شب برای پدر و مادرها',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: Color(0xFFC2447A))),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'این بخش بازنویسی ساده‌شده و کودکانهٔ روایت‌های شاهنامه است؛ '
                        'نثر آن نقلِ لفظ‌به‌لفظ فردوسی نیست. هر قصه زمان مطالعه و پیام اخلاقی دارد.',
                        style: TextStyle(
                            fontSize: 12.5,
                            height: 1.8,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.75)),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(Icons.text_increase,
                              size: 18, color: Colors.grey),
                          const SizedBox(width: 6),
                          const Text('اندازهٔ قلم:',
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SegmentedButton<double>(
                              segments: const [
                                ButtonSegment(
                                    value: 17, label: Text('معمولی')),
                                ButtonSegment(
                                    value: 20, label: Text('بزرگ')),
                                ButtonSegment(
                                    value: 24, label: Text('خیلی بزرگ')),
                              ],
                              selected: {_segmentValue},
                              onSelectionChanged: (sel) =>
                                  _setFontSize(sel.first),
                              style: const ButtonStyle(
                                  visualDensity:
                                      VisualDensity.compact),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                for (final story in stories)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        leading: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: story.color
                                .withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(story.iconData,
                              color: story.color, size: 24),
                        ),
                        title: Text(story.title,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15)),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.schedule,
                                      size: 13, color: Colors.grey),
                                  const SizedBox(width: 3),
                                  Text('${toFa(story.minutes)} دقیقه',
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey)),
                                  if (story.age.isNotEmpty) ...[
                                    const SizedBox(width: 10),
                                    Text(story.age,
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey)),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text('پیام: ${story.moral}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      color: Colors.grey.shade600)),
                            ],
                          ),
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios,
                            size: 14, color: Colors.grey),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => KidStoryScreen(
                                stories: stories,
                                initialIndex: stories.indexOf(story),
                                fontSize: _fontSize,
                                onFontSizeChanged: _setFontSize,
                                appStories: widget.appStories,
                                onOpenStory: widget.onOpenStory,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// قصه‌خوان کودکان — قلم درشت، پیام اخلاقی، قصهٔ بعدی
// ---------------------------------------------------------------------------
class KidStoryScreen extends StatefulWidget {
  final List<KidStory> stories;
  final int initialIndex;
  final double fontSize;
  final ValueChanged<double> onFontSizeChanged;
  final List<StorySection>? appStories;
  final void Function(StorySection story)? onOpenStory;

  const KidStoryScreen({
    super.key,
    required this.stories,
    required this.initialIndex,
    required this.fontSize,
    required this.onFontSizeChanged,
    this.appStories,
    this.onOpenStory,
  });

  @override
  State<KidStoryScreen> createState() => _KidStoryScreenState();
}

class _KidStoryScreenState extends State<KidStoryScreen> {
  late int _index = widget.initialIndex;
  late double _fontSize = widget.fontSize;

  KidStory get _story => widget.stories[_index];

  bool get _hasNext => _index + 1 < widget.stories.length;

  /// بخش کامل این قصه در شاهنامهٔ خود برنامه (بر پایهٔ شناسهٔ گنجور).
  StorySection? get _fullSection {
    final app = widget.appStories;
    if (app == null || _story.cats.isEmpty) return null;
    for (final catId in _story.cats) {
      for (final s in app) {
        if (s.catId == catId) return s;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final story = _story;
    return Scaffold(
      appBar: AppBar(
        title: Text(story.title),
        actions: [
          PopupMenuButton<double>(
            tooltip: 'اندازهٔ قلم',
            icon: const Icon(Icons.text_increase),
            onSelected: (v) {
              setState(() => _fontSize = v);
              widget.onFontSizeChanged(v);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 17, child: Text('معمولی')),
              PopupMenuItem(value: 20, child: Text('بزرگ')),
              PopupMenuItem(value: 24, child: Text('خیلی بزرگ')),
              PopupMenuItem(value: 28, child: Text('برای شب‌های تاریک')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: story.color.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(story.iconData,
                  color: story.color, size: 34),
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.schedule, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Text(
                    '${toFa(story.minutes)} دقیقه مطالعه'
                    '${story.age.isNotEmpty ? ' • ${story.age}' : ''}',
                    style:
                        const TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),
          const SizedBox(height: 18),
          for (final p in story.paragraphs) ...[
            Text(p,
                style: TextStyle(
                    fontSize: _fontSize,
                    height: 1.9,
                    color: Theme.of(context).colorScheme.onSurface)),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 6),
          if (story.verses.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: story.color.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: story.color.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome,
                          size: 16, color: story.color),
                      const SizedBox(width: 6),
                      Text('بیت پایانی از شاهنامه فردوسی',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: story.color)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final v in story.verses) ...[
                    Text(v.m1,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: _fontSize * 0.85,
                            height: 1.7,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface)),
                    Text(v.m2,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: _fontSize * 0.85,
                            height: 1.7,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.85))),
                    if (v != story.verses.last)
                      Padding(
                        padding:
                            const EdgeInsets.symmetric(vertical: 4),
                        child: Icon(Icons.more_horiz,
                            size: 14, color: story.color),
                      ),
                  ],
                ],
              ),
            ),
          if (story.verses.isNotEmpty) const SizedBox(height: 12),
          if (story.moral.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.emoji_objects,
                          size: 18, color: Colors.brown.shade700),
                      const SizedBox(width: 6),
                      Text('پیام قصه',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              color: Colors.brown.shade700)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(story.moral,
                      style: TextStyle(
                          fontSize: _fontSize * 0.85,
                          height: 1.8,
                          color: Colors.brown.shade900)),
                ],
              ),
            ),
          const SizedBox(height: 18),
          if (_fullSection != null && widget.onOpenStory != null)
            Center(
              child: OutlinedButton.icon(
                onPressed: () =>
                    widget.onOpenStory!(_fullSection!),
                icon: const Icon(Icons.menu_book),
                label: const Text(
                    'متن کامل این داستان در خود برنامه'),
              ),
            ),
          if (_fullSection != null && widget.onOpenStory != null)
            const SizedBox(height: 14),
          if (_hasNext)
            Center(
              child: FilledButton.icon(
                onPressed: () =>
                    setState(() => _index = _index + 1),
                icon: const Icon(Icons.auto_stories),
                label: Text('قصهٔ بعدی: ${widget.stories[_index + 1].title}'),
              ),
            )
          else
            const Center(
              child: Text('امشب همهٔ قصه‌ها را گفتیم؛ شب بخیر!',
                  style: TextStyle(color: Colors.grey, fontSize: 13)),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
