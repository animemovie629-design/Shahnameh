// ============================================================================
// شاهنامه فردوسی نسخه ۵ — مدل‌های دادهٔ بخش‌های جدید
// سه دورهٔ شاهنامه + چهار دستهٔ دانشنامه + قصه‌های کودکان + مکان‌های نقشه
// این فایل مستقل است و به main.dart وابسته نیست.
// ============================================================================
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

// ---------------------------------------------------------------------------
// شاهنامه برای کودکان — مدل دادهٔ assets/kids_stories.json
// ---------------------------------------------------------------------------
/// یک بیت پایانی از شاهنامه (منبع: گنجور) که پایان قصه را نتیجه‌گیری می‌کند.
class KidVerse {
  final String m1;
  final String m2;

  const KidVerse({required this.m1, required this.m2});

  factory KidVerse.fromJson(Map<String, dynamic> j) => KidVerse(
        m1: (j['m1'] ?? j['v1'] ?? '')?.toString() ?? '',
        m2: (j['m2'] ?? j['v2'] ?? '')?.toString() ?? '',
      );
}

class KidStory {
  final String id;
  final String title;
  final String icon;
  final int minutes;
  final String age;
  final String moral;
  final List<String> paragraphs;
  /// شناسهٔ دسته‌های گنجور برای گشایش متن کامل قصه در خود برنامه.
  final List<int> cats;
  /// بیت‌های پایانی واقعی از شاهنامه فردوسی.
  final List<KidVerse> verses;
  /// رنگ اختصاصی قصه برای آیکون و شاخص‌های بصری.
  final int colorValue;

  const KidStory({
    required this.id,
    required this.title,
    this.icon = 'auto_stories',
    required this.minutes,
    this.age = '',
    required this.moral,
    required this.paragraphs,
    this.cats = const [],
    this.verses = const [],
    this.colorValue = 0xFFC2447A,
  });

  Color get color => Color(colorValue);

  factory KidStory.fromJson(Map<String, dynamic> j) {
    int colorOf() {
      final raw = j['color'];
      int? v;
      if (raw is int) {
        v = raw;
      } else if (raw != null) {
        final s = raw.toString().replaceAll('#', '').trim();
        v = int.tryParse(s, radix: 16);
      }
      if (v == null) return 0xFFC2447A;
      if (v <= 0xFFFFFF) v = 0xFF000000 | v;
      return v;
    }

    return KidStory(
      id: j['id']?.toString() ?? '',
      title: j['title']?.toString() ?? '',
      icon: j['icon']?.toString() ?? 'auto_stories',
      minutes: (j['minutes'] is int)
          ? j['minutes'] as int
          : int.tryParse('${j['minutes']}') ?? 3,
      age: j['age']?.toString() ?? '',
      moral: j['moral']?.toString() ?? '',
      paragraphs: ((j['paragraphs'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      cats: ((j['cats'] as List?) ?? (j['catIds'] as List?) ?? const [])
          .map((e) => int.tryParse('$e') ?? -1)
          .where((e) => e > 0)
          .toList(),
      verses: ((j['verses'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => KidVerse.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      colorValue: colorOf(),
    );
  }

  IconData get iconData {
    const map = <String, IconData>{
      'favorite': Icons.favorite,
      'local_fire_department': Icons.local_fire_department,
      'pets': Icons.pets,
      'flag': Icons.flag,
      'wb_sunny': Icons.wb_sunny,
      'shield': Icons.shield,
      'explore': Icons.explore,
      'whatshot': Icons.whatshot,
      'nightlight_round': Icons.nightlight_round,
      'psychology': Icons.psychology,
      'celebration': Icons.celebration,
      'lightbulb': Icons.lightbulb,
      'bedtime': Icons.bedtime,
      'auto_stories': Icons.auto_stories,
      'trending_down': Icons.trending_down,
      'fitness_center': Icons.fitness_center,
      'terrain': Icons.terrain,
      'visibility': Icons.visibility,
      'security': Icons.security,
      'location_city': Icons.location_city,
      'extension': Icons.extension,
      'handshake': Icons.handshake,
      'volunteer_activism': Icons.volunteer_activism,
      'vpn_key': Icons.vpn_key,
      'balance': Icons.balance,
      'waves': Icons.waves,
      'water_drop': Icons.water_drop,
      'groups': Icons.groups,
      'castle': Icons.castle,
      'architecture': Icons.architecture,
      'child_care': Icons.child_care,
      'track_changes': Icons.track_changes,
      'school': Icons.school,
      'menu_book': Icons.menu_book,
      'music_note': Icons.music_note,
      'auto_awesome': Icons.auto_awesome,
    };
    return map[icon] ?? Icons.auto_stories;
  }
}

Future<List<KidStory>> loadKidStories() async {
  final str = await rootBundle.loadString('assets/kids_stories.json');
  final raw = json.decode(str) as Map<String, dynamic>;
  return ((raw['stories'] as List?) ?? const [])
      .whereType<Map>()
      .map((e) => KidStory.fromJson(Map<String, dynamic>.from(e)))
      .toList();
}

// ---------------------------------------------------------------------------
// نقشهٔ جغرافیایی شاهنامه — مدل دادهٔ assets/map_places.json
// x و y مختصات نرمال‌شدهٔ ۰ تا ۱ روی نقشهٔ سبک‌نگاری‌شدهٔ ایران بزرگ است.
// ---------------------------------------------------------------------------
class MapPlace {
  final String id;
  final String name;
  final double x;
  final double y;
  final List<String> layers; // myth / heroic
  final String desc;
  final String scholar;
  final String modern;
  final List<int> storyCats;

  const MapPlace({
    required this.id,
    required this.name,
    required this.x,
    required this.y,
    this.layers = const [],
    required this.desc,
    this.scholar = '',
    this.modern = '',
    this.storyCats = const [],
  });

  factory MapPlace.fromJson(Map<String, dynamic> j) {
    // پشتیبانی از هر دو اسکیما: نسخهٔ لایه‌ای قدیمی و اطلس چندلایهٔ جدید
    // (era: mythological / heroic / historical با کلیدهای description و
    //  scholarNote و modernLocation) هم می‌خواند.
    final era = (j['era'] ?? j['category'] ?? '').toString();
    List<String> layersOf() {
      final raw = (j['layers'] as List?) ?? const [];
      if (raw.isNotEmpty) return raw.map((e) => e.toString()).toList();
      switch (era) {
        case 'mythological':
        case 'اساطیری':
          return const ['myth'];
        case 'heroic':
        case 'پهلوانی':
        case 'historical':
        case 'تاریخی':
          return const ['heroic'];
        default:
          return const ['heroic'];
      }
    }

    return MapPlace(
      id: j['id']?.toString() ?? '',
      name: (j['name'] ?? j['title'] ?? '').toString(),
      x: (j['x'] is num) ? (j['x'] as num).toDouble() : 0.5,
      y: (j['y'] is num) ? (j['y'] as num).toDouble() : 0.5,
      layers: layersOf(),
      desc: (j['desc'] ?? j['description'] ?? j['summary'] ?? '').toString(),
      scholar: (j['scholar'] ?? j['scholarNote'] ?? j['scholarAnalysis'] ?? '')
          .toString(),
      modern: (j['modern'] ?? j['modernLocation'] ?? '').toString(),
      storyCats: ((j['storyCats'] as List?) ?? const [])
          .map((e) => int.tryParse('$e') ?? -1)
          .where((e) => e > 0)
          .toList(),
    );
  }

  bool get isMythic => layers.contains('myth');
  bool get isHeroic => layers.contains('heroic');
}

Future<List<MapPlace>> loadMapPlaces() async {
  final str = await rootBundle.loadString('assets/map_places.json');
  final raw = json.decode(str) as Map<String, dynamic>;
  return ((raw['places'] as List?) ?? const [])
      .whereType<Map>()
      .map((e) => MapPlace.fromJson(Map<String, dynamic>.from(e)))
      .toList();
}

// ---------------------------------------------------------------------------
// سه دورهٔ شاهنامه — اساطیری، پهلوانی، تاریخی
// بازهٔ شناسه‌های دستهٔ گنجور (catId) مبنای تقسیم است:
//   ۳۴–۴۴ اساطیری | ۴۵–۶۲ پهلوانی (کیانی) | ۶۳–۹۶ تاریخی
// ---------------------------------------------------------------------------
enum ShahnamehPeriod { mythic, heroic, historical }

class PeriodInfo {
  final ShahnamehPeriod period;
  final String title;
  final String span;
  final String desc;
  final IconData icon;
  final int colorValue;

  const PeriodInfo({
    required this.period,
    required this.title,
    required this.span,
    required this.desc,
    required this.icon,
    required this.colorValue,
  });

  Color get color => Color(colorValue);
}

const List<PeriodInfo> kPeriods = [
  PeriodInfo(
    period: ShahnamehPeriod.mythic,
    title: 'دورهٔ اساطیری',
    span: 'از کیومرث تا گرشاسپ',
    desc: 'زادهٔ جهان و نبردِ نخستین نیکی و بدی؛ زمانهٔ ایزدان، دیوان، ضحاک و فریدون و کاوه.',
    icon: Icons.brightness_high,
    colorValue: 0xFF6A4C93,
  ),
  PeriodInfo(
    period: ShahnamehPeriod.heroic,
    title: 'دورهٔ پهلوانی',
    span: 'از کیقباد تا رستم و شغاد',
    desc: 'روزگار پهلوانان: رستم، سهراب، سیاوش، کیخسرو، بیژن و اسفندیار؛ دلِ حماسهٔ فردوسی.',
    icon: Icons.shield,
    colorValue: 0xFFB0722A,
  ),
  PeriodInfo(
    period: ShahnamehPeriod.historical,
    title: 'دورهٔ تاریخی',
    span: 'از بهمن تا یزدگرد',
    desc: 'تاریخ پادشاهان ایران: اسکندر، اردشیر بابکان، بهرام گور و انوشیروان تا پایان کار ساسانیان.',
    icon: Icons.account_balance,
    colorValue: 0xFF2E7D6B,
  ),
];

String periodTitle(ShahnamehPeriod p) {
  for (final info in kPeriods) {
    if (info.period == p) return info.title;
  }
  return 'شاهنامه';
}

ShahnamehPeriod? periodOfCatId(int catId) {
  if (catId >= 34 && catId <= 44) return ShahnamehPeriod.mythic;
  if (catId >= 45 && catId <= 62) return ShahnamehPeriod.heroic;
  if (catId >= 63 && catId <= 96) return ShahnamehPeriod.historical;
  return null;
}

// ---------------------------------------------------------------------------
// دسته‌های دانشنامه — ۴ دستهٔ پایه + ۴ دستهٔ افزودهٔ دانشنامهٔ پژوهشی
// (هر categoryKey موجود در characters.json باید اینجا کلید داشته باشد؛
// تست features_v5_test این هم‌پوشانی را الزامی می‌کند.)
// ---------------------------------------------------------------------------
const Map<String, String> kCharacterCategories = {
  'heroes': 'پهلوانان و شهریاران',
  'gods': 'ایزدان و نیروهای مینوی',
  'demons': 'دیوان، اژدهایان و دشمنان',
  'beasts': 'جانوران اساطیری',
  'enemies': 'دشمنان و تورانیان',
  'women': 'بانوان شاهنامه',
  'wise': 'دانایان و موبدان',
  'mythical': 'موجودات شگفت‌انگیز',
};
