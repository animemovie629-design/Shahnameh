// ============================================================================
// شاهنامه فردوسی — نسخه ۵
// اپلیکیشن آفلاین شاهنامه با خط داستانی، معنی بیت‌به‌بیت گنجور، خوانش صوتی،
// واژه‌نامه جامع، سه حالت مطالعه، تجربهٔ مطالعهٔ حرفه‌ای (نشان‌گذاری بیت،
// یادداشت شخصی، برجسته‌سازی، تاریخچه و بازگشت دقیق به آخرین بیت)،
// دانشنامهٔ شخصیت‌ها و مطالعهٔ تمام‌صفحه با تنظیمات پیشرفتهٔ قلم.
// منبع داده: گنجور (ganjoor.net) — لغت‌نامه دهخدا — فونت وزیرمتن (OFL)
// ============================================================================
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, rootBundle, SystemChrome, SystemUiMode;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'shahnameh5_data.dart';
import 'shahnameh5_home.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ShahnamehApp());
}

const String kAppVersion = '5.0.6';
const String kUpdatesUrl =
    'https://raw.githubusercontent.com/animemovie629-design/Shahnameh/main/updates.json';
const String kReleasesUrl =
    'https://github.com/animemovie629-design/Shahnameh/releases/latest';
const String kVajehyabUrl = 'https://vajehyab.com/?q=';
const String kGanjoorSite = 'https://ganjoor.net';

/// کش مشترک فایل updates.json — یک درخواست HTTP در کل عمر برنامه.
/// پیشتر سه جای مختلف (AppShell، داشبورد، خط داستانی) هرکدام جداگانه
/// همین URL را می‌خواندند و سه درخواست شبکه در هر راه‌اندازی می‌رفت.
class OnlineUpdatesCache {
  static Map<String, dynamic>? _cache;
  static Future<Map<String, dynamic>?> fetch() async {
    final cached = _cache;
    if (cached != null) return cached;
    try {
      final response = await http
          .get(Uri.parse(kUpdatesUrl))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        _cache = json.decode(utf8.decode(response.bodyBytes))
            as Map<String, dynamic>;
        return _cache;
      }
    } catch (_) {
      // آفلاین؟ مشکلی نیست — همه چیز از حافظهٔ دستگاه می‌آید.
    }
    return null;
  }
}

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

  String? _normalizedCache;

  /// متن نرمال‌شدهٔ بیت برای جست‌وجوی دانشنامه (با کش).
  String get normalizedText =>
      _normalizedCache ??= normalizePersianSearch(fullText);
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

  String? _searchCache;

  /// متن یکپارچهٔ همهٔ ابیات بخش برای جست‌وجوی دانشنامه (با کش).
  String get searchText {
    if (_searchCache != null) return _searchCache!;
    final buf = StringBuffer();
    for (final v in verses) {
      buf.write(' ');
      buf.write(v.normalizedText);
    }
    return _searchCache = buf.toString();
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
// دانشنامه — مدل دادهٔ assets/characters.json
// ---------------------------------------------------------------------------
class CharRel {
  final String id;
  final String rel;

  const CharRel({required this.id, required this.rel});

  factory CharRel.fromJson(Map<String, dynamic> j) => CharRel(
        id: j['id']?.toString() ?? '',
        rel: j['rel']?.toString() ?? '',
      );
}

class CharacterInfo {
  final String id;
  final String name;
  final String aka; // لقب‌ها
  final String role; // شاه / پهلوان / بانو / دشمن / اسطوره
  final String era; // اساطیری / کیانی / تاریخی
  final String categoryKey; // دستهٔ اصلی برای سازگاری با داده‌های قدیمی
  final List<String> categoryKeys; // عضویت چندگانه در دسته‌های دانشنامه
  final String desc;
  final String? father;
  final String? mother;
  final List<String> spouses;
  final List<String> children;
  final List<CharRel> rel;
  final List<String> aliases;
  final List<String> places;
  final List<int> storyCats;

  const CharacterInfo({
    required this.id,
    required this.name,
    this.aka = '',
    required this.role,
    required this.era,
    required this.desc,
    this.categoryKey = 'heroes',
    this.categoryKeys = const [],
    this.father,
    this.mother,
    this.spouses = const [],
    this.children = const [],
    this.rel = const [],
    this.aliases = const [],
    this.places = const [],
    this.storyCats = const [],
  });

  factory CharacterInfo.fromJson(Map<String, dynamic> j) {
    List<String> strList(String key) =>
        ((j[key] as List?) ?? const []).map((e) => e.toString()).toList();
    return CharacterInfo(
      id: j['id']?.toString() ?? '',
      name: j['name']?.toString() ?? '',
      aka: j['aka']?.toString() ?? '',
      role: j['role']?.toString() ?? 'اسطوره',
      era: j['era']?.toString() ?? 'شاهنامه',
      categoryKey: (j['categoryKey'] ?? 'heroes').toString(),
      categoryKeys: ((j['categoryKeys'] as List?) ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList(),
      desc: j['desc']?.toString() ?? '',
      father: j['father']?.toString(),
      mother: j['mother']?.toString(),
      spouses: strList('spouses'),
      children: strList('children'),
      rel: ((j['rel'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => CharRel.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      aliases: strList('aliases'),
      places: strList('places'),
      storyCats: ((j['storyCats'] as List?) ?? const [])
          .map((e) => int.tryParse('$e') ?? -1)
          .where((e) => e > 0)
          .toList(),
    );
  }

  bool matchesQuery(String q) {
    if (q.isEmpty) return true;
    // جست‌وجو در نام اصلی، لقب و همهٔ نام‌های مستعار — نه فقط نام و لقب.
    final surfaces = <String>[name, aka, ...aliases];
    return normalizePersianSearch(surfaces.join(' ')).contains(q);
  }
}

class PlaceInfo {
  final String id;
  final String name;
  final String desc;
  final List<String> charIds;

  const PlaceInfo({
    required this.id,
    required this.name,
    required this.desc,
    this.charIds = const [],
  });

  factory PlaceInfo.fromJson(Map<String, dynamic> j) {
    List<String> strList(String key) =>
        ((j[key] as List?) ?? const []).map((e) => e.toString()).toList();
    return PlaceInfo(
      id: j['id']?.toString() ?? '',
      name: j['name']?.toString() ?? '',
      desc: j['desc']?.toString() ?? '',
      charIds: strList('charIds'),
    );
  }
}

class FamilyInfo {
  final String id;
  final String name;
  final String desc;
  final List<String> members;

  const FamilyInfo({
    required this.id,
    required this.name,
    required this.desc,
    this.members = const [],
  });

  factory FamilyInfo.fromJson(Map<String, dynamic> j) {
    final members =
        ((j['members'] as List?) ?? const []).map((e) => e.toString()).toList();
    return FamilyInfo(
      id: j['id']?.toString() ?? '',
      name: j['name']?.toString() ?? '',
      desc: j['desc']?.toString() ?? '',
      members: members,
    );
  }
}

class TimelineEntry {
  final String title;
  final String desc;
  final List<int> catIds;
  final List<String> kings;

  const TimelineEntry({
    required this.title,
    required this.desc,
    this.catIds = const [],
    this.kings = const [],
  });

  factory TimelineEntry.fromJson(Map<String, dynamic> j) {
    final catIds = ((j['catIds'] as List?) ?? const [])
        .map((e) => int.tryParse('$e') ?? -1)
        .where((e) => e > 0)
        .toList();
    final kings =
        ((j['kings'] as List?) ?? const []).map((e) => e.toString()).toList();
    return TimelineEntry(
      title: j['title']?.toString() ?? '',
      desc: j['desc']?.toString() ?? '',
      catIds: catIds,
      kings: kings,
    );
  }
}

class EncyclopediaData {
  final List<CharacterInfo> characters;
  final List<FamilyInfo> families;
  final List<PlaceInfo> places;
  final List<TimelineEntry> timeline;

  const EncyclopediaData({
    required this.characters,
    required this.families,
    required this.places,
    required this.timeline,
  });

  CharacterInfo? byId(String id) {
    for (final c in characters) {
      if (c.id == id) return c;
    }
    return null;
  }

  factory EncyclopediaData.fromJsonMap(Map<String, dynamic> raw) {
    List<Map<String, dynamic>> listOfMaps(String key) => ((raw[key] as List?) ??
            const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    return EncyclopediaData(
      characters: listOfMaps('characters')
          .map((e) => CharacterInfo.fromJson(e))
          .toList(),
      families:
          listOfMaps('families').map((e) => FamilyInfo.fromJson(e)).toList(),
      places: listOfMaps('places').map((e) => PlaceInfo.fromJson(e)).toList(),
      timeline:
          listOfMaps('timeline').map((e) => TimelineEntry.fromJson(e)).toList(),
    );
  }

  static Future<EncyclopediaData> load() async {
    final str = await rootBundle.loadString('assets/characters.json');
    final raw = json.decode(str) as Map<String, dynamic>;
    final base = EncyclopediaData.fromJsonMap(raw);
    // باگ تب‌های خالی: characters.json فقط کلید «characters» دارد و کلیدهای
    // places/timeline در آن نیستند؛ اگر همان از base رد می‌شد، تب «مکان‌ها» و
    // تب «خط زمانی» همیشه پیام «ثبت نشده است» می‌نمودند.
    // مکان‌ها از assets/map_places.json (۸۲ مکان اطلس) و خط زمانی از
    // assets/timeline.json بار می‌شوند و در نبود فایل، تب پیام خالی می‌دهد.
    List<PlaceInfo> places = base.places;
    List<TimelineEntry> timeline = base.timeline;
    if (places.isEmpty) {
      try {
        final mapStr = await rootBundle.loadString('assets/map_places.json');
        final mapRaw = json.decode(mapStr) as Map<String, dynamic>;
        final rawPlaces = ((mapRaw['places'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        if (rawPlaces.isNotEmpty) {
          // نگاشت نام‌های فارسی شخصیت‌ها به شناسهٔ دانشنامه برای چیپ‌های
          // «شخصیت‌های مرتبط» هر مکان.
          final nameToId = <String, String>{};
          for (final c in base.characters) {
            nameToId[normalizePersianSearch(c.name)] = c.id;
            for (final a in c.aliases) {
              nameToId.putIfAbsent(normalizePersianSearch(a), () => c.id);
            }
          }
          String? resolve(String name) =>
              nameToId[normalizePersianSearch(name)];
          places = rawPlaces.map((j) {
            final desc =
                (j['description'] ?? j['desc'] ?? j['summary'] ?? '').toString();
            final charIds = ((j['characters'] as List?) ?? const [])
                .map((e) => resolve(e.toString()))
                .whereType<String>()
                .toSet()
                .toList();
            return PlaceInfo(
              id: j['id']?.toString() ?? '',
              name: (j['name'] ?? j['title'] ?? '').toString(),
              desc: desc,
              charIds: charIds,
            );
          }).toList();
        }
      } catch (_) {
        // نبود فایل نقشه فقط یعنی تب با پیام «مکانی ثبت نشده است» رندر می‌شود.
      }
    }
    if (timeline.isEmpty) {
      try {
        final tStr = await rootBundle.loadString('assets/timeline.json');
        final tRaw = json.decode(tStr) as Map<String, dynamic>;
        timeline = ((tRaw['timeline'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => TimelineEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {
        // نبود فایل خط زمانی هم نرم‌مدیریت می‌شود.
      }
    }
    return EncyclopediaData(
      characters: base.characters,
      families: base.families,
      places: places,
      timeline: timeline,
    );
  }
}

/// نتیجهٔ جست‌وجوی ابیات مرتبط با یک شخصیت.
class VerseMatch {
  final StorySection story;
  final StoryEpisode episode;
  final Verse verse;
  final int number; // شمارهٔ نمایشی بیت در بخش

  const VerseMatch({
    required this.story,
    required this.episode,
    required this.verse,
    required this.number,
  });
}

/// جست‌وجوی ابیاتِ هم‌نام با شخصیت — بر پایهٔ نام‌ها و لقب‌های ثبت‌شده.
class CharacterVerseSearch {
  static final Map<String, List<VerseMatch>> _cache = {};

  static Future<List<VerseMatch>> search({
    required CharacterInfo character,
    required List<StorySection> stories,
    int limit = 12,
  }) async {
    final cached = _cache[character.id];
    if (cached != null) return cached;
    // رویهٔ نام و لقب هم به سطوح جست‌وجو اضافه می‌شود؛ شخصیت‌هایی که فهرست
    // alias نحیفی دارند هم ابیات مرتبط می‌گیرند (تکمیل ارتباط شخصیت و داستان).
    final aliases = {
      normalizePersianSearch(character.name),
      if (character.aka.isNotEmpty) normalizePersianSearch(character.aka),
      ...character.aliases.map(normalizePersianSearch),
    }.where((a) => a.isNotEmpty).toSet().toList();
    if (aliases.isEmpty) return const <VerseMatch>[];
    final out = <VerseMatch>[];
    for (final s in stories) {
      for (final ep in s.episodes) {
        for (int i = 0; i < ep.verses.length; i++) {
          final v = ep.verses[i];
          final hay = ' ${v.normalizedText} ';
          bool hit = false;
          for (final a in aliases) {
            if (a.contains(' ')) {
              if (hay.contains(a)) {
                hit = true;
                break;
              }
            } else if (hay.contains(' $a ')) {
              hit = true;
              break;
            }
          }
          if (hit) {
            out.add(VerseMatch(story: s, episode: ep, verse: v, number: i + 1));
            if (out.length >= limit) {
              _cache[character.id] = out;
              return out;
            }
          }
        }
      }
      // فرصت تنفس به UI برای جلوگیری از لگ اولین جست‌وجو
      await Future<void>.delayed(Duration.zero);
    }
    _cache[character.id] = out;
    return out;
  }
}

// ---------------------------------------------------------------------------
// شجره‌نامهٔ درختی — دادهٔ assets/genealogy.json (دانشنامهٔ پژوهشی v1.2)
// ۷ دودمان، ۱۰۴ عضو با پیوند پدر/مادر/همسر/فرزند و شمار ذکرِ هر عضو.
// همهٔ شناسه‌ها از پیش به شناسه‌های characters.json نگاشت شده‌اند.
// ---------------------------------------------------------------------------
class GenealogyMember {
  final String id;
  final String name;
  final String roleCat; // شاه / پهلوان / بانو / دشمن / اسطوره — مبنای رنگ
  final String roleText; // نقش دقیق پژوهشی (مثل «نخستین پادشاه جهان»)
  final String? father;
  final String? mother;
  final List<String> spouses;
  final List<String> children;
  final String notes;
  final int mentionCount;
  final int poemCount;
  final Map<String, String> conf; // سطح اطمینان هر رابطه: father/mother/spouses/children

  const GenealogyMember({
    required this.id,
    required this.name,
    required this.roleCat,
    required this.roleText,
    this.father,
    this.mother,
    this.spouses = const [],
    this.children = const [],
    this.notes = '',
    this.mentionCount = 0,
    this.poemCount = 0,
    this.conf = const {},
  });

  factory GenealogyMember.fromJson(Map<String, dynamic> j) {
    List<String> strList(String key) =>
        ((j[key] as List?) ?? const []).map((e) => e.toString()).toList();
    return GenealogyMember(
      id: j['id']?.toString() ?? '',
      name: j['name']?.toString() ?? '',
      roleCat: j['roleCat']?.toString() ?? 'اسطوره',
      roleText: j['roleText']?.toString() ?? '',
      father: j['father']?.toString(),
      mother: j['mother']?.toString(),
      spouses: strList('spouses'),
      children: strList('children'),
      notes: j['notes']?.toString() ?? '',
      mentionCount: (j['mentionCount'] as num?)?.toInt() ?? 0,
      poemCount: (j['poemCount'] as num?)?.toInt() ?? 0,
      conf: ((j['conf'] as Map?) ?? const {})
          .map((k, v) => MapEntry(k.toString(), v.toString())),
    );
  }
}

class DynastyInfo {
  final String id;
  final String title;
  final String era;
  final String description;
  final List<GenealogyMember> members;

  const DynastyInfo({
    required this.id,
    required this.title,
    this.era = '',
    this.description = '',
    this.members = const [],
  });

  factory DynastyInfo.fromJson(Map<String, dynamic> j) =>
      DynastyInfo(
        id: j['id']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        era: j['era']?.toString() ?? '',
        description: j['description']?.toString() ?? '',
        members: ((j['members'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => GenealogyMember.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class GenealogyData {
  final List<DynastyInfo> dynasties;

  const GenealogyData({required this.dynasties});

  factory GenealogyData.fromJsonMap(Map<String, dynamic> raw) =>
      GenealogyData(
        dynasties: ((raw['dynasties'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => DynastyInfo.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );

  static Future<GenealogyData> load() async {
    final str = await rootBundle.loadString('assets/genealogy.json');
    final raw = json.decode(str) as Map<String, dynamic>;
    return GenealogyData.fromJsonMap(raw);
  }
}

/// رنگ هویتی هر نقش در شجره‌نامه — ثابت در هر سه تم تا خوانا بماند.
Color genealogyRoleColor(String roleCat) {
  switch (roleCat) {
    case 'شاه':
      return const Color(0xFFD97706); // کهربایی
    case 'پهلوان':
      return const Color(0xFF0E7490); // فیروزه‌ای
    case 'بانو':
      return const Color(0xFFDB2777); // سرخابی
    case 'دشمن':
      return const Color(0xFFDC2626); // سرخ
    default:
      return const Color(0xFF7C3AED); // بنفش — اسطوره و دیگران
  }
}

// ---------------------------------------------------------------------------
// ذکرِ نام — نمایهٔ پژوهشی تطبیق دقیق توکن روی متن کامل شاهنامه
// (assets/mentions_index.json — حاصل پژوهش ذکر روی ۴۹٬۶۱۰ بیت گنجور)
// این فایل سبک است (~۱۴۰ کیلوبایت) و فقط هنگام گشایش دانشنامه lazy-load
// می‌شود تا به لود اولیهٔ اپ وزن اضافه نکند.
// ---------------------------------------------------------------------------
class MentionRow {
  final int catId; // شناسهٔ دستهٔ گنجور = شناسهٔ StorySection
  final int poemId; // شناسهٔ شعر گنجور = شناسهٔ StoryEpisode
  final int count;

  const MentionRow({
    required this.catId,
    required this.poemId,
    required this.count,
  });

  factory MentionRow.fromJson(Map<String, dynamic> j) => MentionRow(
        catId: (j['c'] as num?)?.toInt() ?? 0,
        poemId: (j['p'] as num?)?.toInt() ?? 0,
        count: (j['n'] as num?)?.toInt() ?? 0,
      );
}

class MentionVariant {
  final String surface; // شکل نوشتاری نام در متن
  final int count;

  const MentionVariant({required this.surface, required this.count});

  factory MentionVariant.fromJson(Map<String, dynamic> j) => MentionVariant(
        surface: j['s']?.toString() ?? '',
        count: (j['n'] as num?)?.toInt() ?? 0,
      );
}

class MentionEntity {
  final String id;
  final String name;
  final String kind; // app = شخصیت دانشنامه، place = مکان نقشه، research = بی‌معادل
  final int total; // مجموع فراوانی ذکر
  final int poems; // شمار بیت‌هایی که نام در آن‌ها آمده
  final List<MentionRow> rows;
  final List<MentionVariant> variants;

  const MentionEntity({
    required this.id,
    required this.name,
    required this.kind,
    required this.total,
    required this.poems,
    this.rows = const [],
    this.variants = const [],
  });

  factory MentionEntity.fromJson(String id, Map<String, dynamic> j) =>
      MentionEntity(
        id: id,
        name: j['name']?.toString() ?? id,
        kind: j['kind']?.toString() ?? 'research',
        total: (j['total'] as num?)?.toInt() ?? 0,
        poems: (j['poems'] as num?)?.toInt() ?? 0,
        rows: ((j['rows'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => MentionRow.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        variants: ((j['variants'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => MentionVariant.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class MentionsIndex {
  final Map<String, MentionEntity> entities;
  final Map<int, String> cats; // شناسهٔ دستهٔ گنجور → عنوان

  /// نگاشت معکوسِ meta.idOverrides (شناسهٔ اپ → کلید نمایه)؛
  /// پژوهش کلیدهای قدیمیِ متفاوت را اینجا ثبت می‌کند تا آپدیت‌های آیندهٔ
  /// نمایه هم بی‌دردسر به شناسه‌های اپ وصل شوند.
  final Map<String, String> idOverrides;
  final int corpusCouplets;

  const MentionsIndex({
    required this.entities,
    required this.cats,
    this.idOverrides = const {},
    this.corpusCouplets = 49610,
  });

  MentionEntity? byId(String id) {
    final direct = entities[id];
    if (direct != null) return direct;
    final legacyKey = idOverrides[id];
    return legacyKey != null ? entities[legacyKey] : null;
  }

  /// بازیابی با نام نرمال‌شده — پشتیبانِ وقت‌هایی که کلید نمایه با شناسهٔ اپ
  /// یکی نیست (حفاظت داده‌ای؛ کلیدها در بستهٔ ۱+۲ هم‌راستا شده‌اند).
  MentionEntity? byName(String name) {
    final target = normalizePersianSearch(name);
    if (target.isEmpty) return null;
    for (final e in entities.values) {
      if (normalizePersianSearch(e.name) == target) return e;
    }
    return null;
  }

  factory MentionsIndex.fromJsonMap(Map<String, dynamic> raw) {
    final ent = raw['entities'] as Map<String, dynamic>? ?? const {};
    final catRaw = raw['cats'] as Map<String, dynamic>? ?? const {};
    final meta = raw['meta'] as Map<String, dynamic>? ?? const {};
    final overrides = (meta['idOverrides'] as Map<String, dynamic>? ?? const {})
        .map((k, v) => MapEntry(k.toString(), v.toString()));
    // معکوس‌سازی: کلید نمایه → شناسهٔ اپ، به شناسهٔ اپ → کلید نمایه
    final rev = <String, String>{};
    overrides.forEach((entityKey, appId) => rev[appId] = entityKey);
    return MentionsIndex(
      entities: ent.map((k, v) =>
          MapEntry(k, MentionEntity.fromJson(k, Map<String, dynamic>.from(v)))),
      cats: catRaw.map((k, v) => MapEntry(int.tryParse(k) ?? -1, v.toString())),
      idOverrides: rev,
    );
  }

  static MentionsIndex? _cache;

  /// بارگذاری یک‌بارمصرف با کش ایستا؛ در فراخوانی‌های بعدی بی‌هزینه است.
  static Future<MentionsIndex> load() async {
    final c = _cache;
    if (c != null) return c;
    final str = await rootBundle.loadString('assets/mentions_index.json');
    final raw = json.decode(str) as Map<String, dynamic>;
    final idx = MentionsIndex.fromJsonMap(raw);
    _cache = idx;
    return idx;
  }
}

// ---------------------------------------------------------------------------
// ابزارها
// ---------------------------------------------------------------------------
const Map<String, String> _faDigits = {
  '0': '۰', '1': '۱', '2': '۲', '3': '۳', '4': '۴',
  '5': '۵', '6': '۶', '7': '۷', '8': '۸', '9': '۹',
};

/// تبدیل ارقام لاتین به فارسی برای نمایش.
String toFa(Object value) {
  return '$value'.replaceAllMapped(
    RegExp(r'[0-9]'),
    (m) => _faDigits[m.group(0)] ?? m.group(0)!,
  );
}

/// یکسان‌سازی حروف و حذف اعراب برای جست‌وجوی واژه در فرهنگ.
String stripDiacritics(String input) {
  return input
      .replaceAll('ي', 'ی')
      .replaceAll('ى', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
      .replaceAll(RegExp(r'[،؛.؟!«»:()\[\]{},٫٬]'), '')
      .replaceAll(RegExp(r'[\u200c\u200d\ufeff]'), '')
      .trim();
}

/// نرمال‌سازی مخصوص جست‌وجوی متن؛ نیم‌فاصله و فاصله‌های متوالی معادل‌اند.
String normalizePersianSearch(String input) {
  return stripDiacritics(
    input.replaceAll(RegExp(r'[\u200c\u200d\ufeff]'), ' '),
  )
      .replaceAll(RegExp(r'[\s\u00a0]+'), ' ')
      .toLowerCase()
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
// فونت ابیات — وزیرمتن (پیش‌فرض) یا ایران‌نستعلیق (OFL، همراه بستهٔ برنامه)
// ---------------------------------------------------------------------------
const String kFontVazirmatn = 'Vazirmatn';
const String kFontNastaliq = 'IranNastaliq';

const List<String> kReaderFonts = [kFontVazirmatn, kFontNastaliq];

/// مقدار ذخیره‌شدهٔ فونت را پاکیزه می‌کند؛ مقدار ناشناخته → وزیرمتن.
String fontFamilyFromString(String? s) =>
    kReaderFonts.contains(s) ? s! : kFontVazirmatn;

// ---------------------------------------------------------------------------
// تنظیمات مطالعه — همه‌چیز پایدار (shared_preferences)
// ---------------------------------------------------------------------------
class ReaderSettings {
  final ReadingMode mode;
  final double fontSize; // اندازه قلم ابیات
  final int fontWeightIndex; // 0 = معمولی، 1 = نیم‌ضخیم، 2 = ضخیم
  final double lineHeight; // ارتفاع خط
  final double mesraSpacing; // فاصلهٔ دو مصراع
  final bool showMeaning; // نمایش معنی بیت‌ها
  final bool showHints; // نمایش راهنمای واژگان
  final bool immersive; // حالت تمام‌صفحهٔ بی‌شلوغی
  final bool bookMode; // حالت کتاب: ابیات پیوسته بدون قاب + شماره بیت در راست
  final bool showVerseNumbers; // شمارهٔ بیت در حالت کتاب
  final bool showWordMeaning; // معنی واژه با ضربه روی واژه
  final String fontFamily; // فونت نمایش ابیات (وزیرمتن یا ایران‌نستعلیق)

  const ReaderSettings({
    this.mode = ReadingMode.light,
    this.fontSize = 18.0,
    this.fontWeightIndex = 1,
    this.lineHeight = 1.7,
    this.mesraSpacing = 8.0,
    this.showMeaning = true,
    this.showHints = true,
    this.immersive = false,
    this.bookMode = false,
    this.showVerseNumbers = true,
    this.showWordMeaning = false,
    this.fontFamily = kFontVazirmatn,
  });

  bool get isNastaliq => fontFamily == kFontNastaliq;

  /// اندازهٔ مؤثر قلم ابیات — نستعلیق کشیده است و کمی بزرگ‌تر خواناتر می‌شود.
  double get verseFontSize => isNastaliq ? fontSize + 6 : fontSize;

  /// ارتفاع مؤثر خط ابیات — نستعلیق دست‌کم ۲.۲ می‌خواهد تا کشیدگی حروف
  /// بالا و پایین بریده نشود و خط‌ها روی هم نیفتند.
  double get verseLineHeight =>
      isNastaliq ? (lineHeight < 2.2 ? 2.2 : lineHeight) : lineHeight;

  /// وزن مؤثر — نستعلیق فقط وزن معمولی دارد؛ بولدِ ساختگی زشت می‌شود.
  FontWeight get verseFontWeight => isNastaliq
      ? FontWeight.w400
      : const [
          FontWeight.w400,
          FontWeight.w600,
          FontWeight.w700,
        ][fontWeightIndex.clamp(0, 2)];

  ReaderSettings copyWith({
    ReadingMode? mode,
    double? fontSize,
    int? fontWeightIndex,
    double? lineHeight,
    double? mesraSpacing,
    bool? showMeaning,
    bool? showHints,
    bool? immersive,
    bool? bookMode,
    bool? showVerseNumbers,
    bool? showWordMeaning,
    String? fontFamily,
  }) {
    return ReaderSettings(
      mode: mode ?? this.mode,
      fontSize: fontSize ?? this.fontSize,
      fontWeightIndex: fontWeightIndex ?? this.fontWeightIndex,
      lineHeight: lineHeight ?? this.lineHeight,
      mesraSpacing: mesraSpacing ?? this.mesraSpacing,
      showMeaning: showMeaning ?? this.showMeaning,
      showHints: showHints ?? this.showHints,
      immersive: immersive ?? this.immersive,
      bookMode: bookMode ?? this.bookMode,
      showVerseNumbers: showVerseNumbers ?? this.showVerseNumbers,
      showWordMeaning: showWordMeaning ?? this.showWordMeaning,
      fontFamily: fontFamily ?? this.fontFamily,
    );
  }

  static Future<ReaderSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ReaderSettings(
      mode: modeFromString(prefs.getString('readingMode')),
      fontSize: (prefs.getDouble('fontSize') ?? 18.0).clamp(14.0, 28.0),
      fontWeightIndex: (prefs.getInt('fontWeightIndex') ?? 1).clamp(0, 2),
      lineHeight: (prefs.getDouble('lineHeight') ?? 1.7).clamp(1.4, 2.4),
      mesraSpacing: (prefs.getDouble('mesraSpacing') ?? 8.0).clamp(2.0, 28.0),
      // پیش‌فرض‌های کاربر تازه: معنی بیت و معنی واژه خاموش — شعر خالص مثل کتاب
      showMeaning: prefs.getBool('showMeaning') ?? false,
      showHints: prefs.getBool('showHints') ?? true,
      immersive: prefs.getBool('immersive') ?? false,
      bookMode: prefs.getBool('bookMode') ?? false,
      showVerseNumbers: prefs.getBool('verseNumbers') ?? true,
      showWordMeaning: prefs.getBool('wordMeaning') ?? false,
      fontFamily: fontFamilyFromString(prefs.getString('fontFamily')),
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('readingMode', modeToString(mode));
    await prefs.setDouble('fontSize', fontSize);
    await prefs.setInt('fontWeightIndex', fontWeightIndex);
    await prefs.setDouble('lineHeight', lineHeight);
    await prefs.setDouble('mesraSpacing', mesraSpacing);
    await prefs.setBool('showMeaning', showMeaning);
    await prefs.setBool('showHints', showHints);
    await prefs.setBool('immersive', immersive);
    await prefs.setBool('bookMode', bookMode);
    await prefs.setBool('verseNumbers', showVerseNumbers);
    await prefs.setBool('wordMeaning', showWordMeaning);
    await prefs.setString('fontFamily', fontFamily);
  }
}

// ---------------------------------------------------------------------------
// حافظهٔ مطالعه: نشان‌گذاری بیت، یادداشت، برجسته‌سازی، تاریخچه و موقعیت دقیق
// ---------------------------------------------------------------------------
const List<Color> kHighlightColors = [
  Color(0xFFF2B705), // زرد کهربایی
  Color(0xFF4C9A2A), // سبز
  Color(0xFF3B82C4), // آبی
  Color(0xFFC46A9B), // سرخابی
];

class ReadingStore {
  static const String _kBookmarks = 'verseBookmarks';
  static const String _kHighlights = 'highlights';
  static const String _kNotes = 'notes';
  static const String _kHistory = 'readingHistory';
  static const String _kPositions = 'versePositions';

  static Future<List<Map<String, dynamic>>> _loadList(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return <Map<String, dynamic>>[];
    try {
      final decoded = json.decode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {
      // داده خراب؟ از نو شروع می‌کنیم.
    }
    return <Map<String, dynamic>>[];
  }

  static Future<void> _saveList(
      String key, List<Map<String, dynamic>> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, json.encode(list));
  }

  static Future<Map<String, dynamic>> _loadMap(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final decoded = json.decode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      // داده خراب؟ از نو شروع می‌کنیم.
    }
    return <String, dynamic>{};
  }

  static Future<void> _saveMap(String key, Map<String, dynamic> map) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, json.encode(map));
  }

  static String refKey(int catId, int epId, int ci) => '$catId-$epId-$ci';

  static Map<String, dynamic> entry({
    required int catId,
    required int epId,
    required int ci,
    required int n,
    required String t,
    required String s,
    required String e,
  }) {
    return {
      'k': refKey(catId, epId, ci),
      'catId': catId,
      'epId': epId,
      'ci': ci,
      'n': n,
      't': t,
      's': s,
      'e': e,
      'ts': DateTime.now().millisecondsSinceEpoch,
    };
  }

  // ---- نشان‌گذاری بیت ----
  static Future<List<Map<String, dynamic>>> verseBookmarks() =>
      _loadList(_kBookmarks);

  /// برگرداندن «added» یا «removed».
  static Future<String> toggleVerseBookmark({
    required int catId,
    required int epId,
    required int ci,
    required int n,
    required String t,
    required String s,
    required String e,
  }) async {
    final list = await verseBookmarks();
    final key = refKey(catId, epId, ci);
    final existed = list.any((x) => x['k'] == key);
    list.removeWhere((x) => x['k'] == key);
    if (!existed) {
      list.insert(
        0,
        entry(catId: catId, epId: epId, ci: ci, n: n, t: t, s: s, e: e),
      );
      if (list.length > 500) list.removeRange(500, list.length);
    }
    await _saveList(_kBookmarks, list);
    return existed ? 'removed' : 'added';
  }

  static Future<void> removeVerseBookmark(String key) async {
    final list = await verseBookmarks();
    list.removeWhere((x) => x['k'] == key);
    await _saveList(_kBookmarks, list);
  }

  // ---- برجسته‌سازی ----
  static Future<Map<String, int>> highlights() async {
    final raw = await _loadMap(_kHighlights);
    final out = <String, int>{};
    raw.forEach((k, v) {
      final i = v is int ? v : int.tryParse('$v');
      if (i != null && i >= 0 && i < kHighlightColors.length) out[k] = i;
    });
    return out;
  }

  static Future<void> setHighlight(String key, int? colorIndex) async {
    final raw = await _loadMap(_kHighlights);
    if (colorIndex == null || colorIndex < 0) {
      raw.remove(key);
    } else if (colorIndex < kHighlightColors.length) {
      // شمارهٔ رنگ خارج از بازه ثبت نمی‌شود؛ مقدار قبلی دست‌نخورده می‌ماند.
      raw[key] = colorIndex;
    }
    await _saveMap(_kHighlights, raw);
  }

  // ---- یادداشت شخصی ----
  static Future<Map<String, String>> notes() async {
    final raw = await _loadMap(_kNotes);
    return raw.map((k, v) => MapEntry(k, v.toString()));
  }

  static Future<void> setNote(String key, String? text) async {
    final raw = await _loadMap(_kNotes);
    final clean = text?.trim() ?? '';
    if (clean.isEmpty) {
      raw.remove(key);
    } else {
      raw[key] = clean;
    }
    await _saveMap(_kNotes, raw);
  }

  // ---- تاریخچهٔ مطالعه ----
  static Future<List<Map<String, dynamic>>> history() => _loadList(_kHistory);

  static Future<void> addHistory({
    required int catId,
    required int epId,
    required int ci,
    required int n,
    required String t,
    required String s,
    required String e,
  }) async {
    final list = await history();
    // برای هر بخش فقط یک ردیف: جدیدترین موقعیت همان بخش جایگزین می‌شود.
    list.removeWhere((x) => x['catId'] == catId && x['epId'] == epId);
    list.insert(
      0,
      entry(catId: catId, epId: epId, ci: ci, n: n, t: t, s: s, e: e),
    );
    if (list.length > 60) list.removeRange(60, list.length);
    await _saveList(_kHistory, list);
  }

  static Future<void> removeHistory(String key) async {
    final list = await history();
    list.removeWhere((x) => x['k'] == key);
    await _saveList(_kHistory, list);
  }

  // ---- موقعیت دقیق (بازگشت به آخرین بیت) ----
  static Future<Map<String, dynamic>> positions() => _loadMap(_kPositions);

  static Future<void> savePosition({
    required int catId,
    required int epId,
    required int ci,
    required int n,
    required String s,
    required String e,
  }) async {
    final raw = await positions();
    raw['$catId'] = {
      'epId': epId,
      'ci': ci,
      'n': n,
      's': s,
      'e': e,
      'ts': DateTime.now().millisecondsSinceEpoch,
    };
    await _saveMap(_kPositions, raw);
  }

  static Future<Map<String, dynamic>?> positionFor(int catId) async {
    final raw = await positions();
    final v = raw['$catId'];
    if (v is Map) return Map<String, dynamic>.from(v);
    return null;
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
  ReaderSettings _settings = const ReaderSettings();
  bool _settingsLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final s = await ReaderSettings.load();
    if (!mounted) return;
    setState(() {
      _settings = s;
      _settingsLoaded = true;
    });
  }

  Future<void> _updateSettings(ReaderSettings s) async {
    setState(() => _settings = s);
    await s.save();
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
      theme: _buildTheme(_settings.mode == ReadingMode.sepia
          ? ReadingMode.sepia
          : ReadingMode.light),
      darkTheme: _buildTheme(ReadingMode.dark),
      themeMode:
          _settings.mode == ReadingMode.dark ? ThemeMode.dark : ThemeMode.light,
      home: _settingsLoaded
          ? AppShell(
              settings: _settings,
              onSettingsChanged: _updateSettings,
            )
          : const Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }
}

// ---------------------------------------------------------------------------
// صفحه اصلی: خط داستانی
// ---------------------------------------------------------------------------
class StoryLineScreen extends StatefulWidget {
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onSettingsChanged;
  final ShahnamehPeriod? period; // فیلتر دوره (از PeriodPickerScreen)
  final List<StorySection>? initialStories; // دادهٔ ازپیش‌بارخوردهٔ AppShell
  final Map<String, String>? initialDictionary;
  final bool autoContinue; // بازگشت مستقیم به داستان/بخش/بیت ذخیره‌شده

  const StoryLineScreen({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
    this.period,
    this.initialStories,
    this.initialDictionary,
    this.autoContinue = false,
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
  Map<int, Map<String, dynamic>> positions = {};
  bool isLoading = true;
  bool loadFailed = false;
  bool showOnlyBookmarks = false;
  String searchQuery = '';
  Timer? _debounce;
  // این صفحه با Navigator.push باز می‌شود؛ تنظیماتش باید state محلی داشته باشد.
  late ReaderSettings _settings;

  String? updateVersionName;
  String? updateVersionUrl;

  int? lastReadCatId;
  int? lastReadPoemId;

  final Map<int, String> _storyHaystackCache = {};

  @override
  void initState() {
    super.initState();
    _settings = widget.settings;
    _initData();
  }

  @override
  void didUpdateWidget(covariant StoryLineScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.settings, widget.settings)) {
      _settings = widget.settings;
    }
  }

  void _applySettings(ReaderSettings next) {
    setState(() => _settings = next);
    widget.onSettingsChanged(next);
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

      final posRaw = await ReadingStore.positions();
      final posMap = <int, Map<String, dynamic>>{};
      posRaw.forEach((k, v) {
        final cid = int.tryParse(k);
        if (cid != null && v is Map) {
          posMap[cid] = Map<String, dynamic>.from(v);
        }
      });

      // داده‌ها ممکن است از AppShell ازپیش‌بارخورده باشند؛ در آن صورت
      // خواندن دوبارهٔ فایل‌های حجیم لازم نیست.
      List<StorySection> loadedStories;
      Map<String, String> loadedDict;
      if (widget.initialStories != null) {
        loadedStories = widget.initialStories!;
        loadedDict = Map<String, String>.from(
            widget.initialDictionary ?? const {});
      } else {
        final String shahnamehStr =
            await rootBundle.loadString('assets/shahnameh.json');
        final List<dynamic> shahnamehJson = json.decode(shahnamehStr);
        loadedStories =
            shahnamehJson.map((e) => StorySection.fromJson(e)).toList();

        final String dictStr =
            await rootBundle.loadString('assets/dictionary.json');
        final Map<String, dynamic> dictJson = json.decode(dictStr);
        loadedDict = dictJson.map((k, v) => MapEntry(k, v.toString()));
      }

      if (!mounted) return;
      setState(() {
        allStories = loadedStories;
        dictionary = loadedDict;
        positions = posMap;
        isLoading = false;
      });
      _applyFilters();
      _fetchOnlineUpdates();
      if (widget.autoContinue) _autoContinueToSavedVerse();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        loadFailed = true;
      });
    }
  }

  Future<void> _fetchOnlineUpdates() async {
    // کش مشترک: اگر AppShell یا داشبورد قبلاً updates.json را گرفته،
    // درخواست تکراری نمی‌رود؛ وگرنه همین‌جا یک‌بار می‌رود.
    final data = await OnlineUpdatesCache.fetch();
    if (data == null) return;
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

  double get _progress {
    final total = allStories.fold<int>(0, (sum, s) => sum + s.episodes.length);
    if (total == 0) return 0;
    return (visitedIds.length / total).clamp(0.0, 1.0);
  }

  int? _verseIndexFromPos(StorySection story, Map<String, dynamic>? pos) {
    if (pos == null) return null;
    final epId = pos['epId'];
    final ci = pos['ci'];
    if (epId == null || ci == null) return null;
    final epIdx =
        story.episodes.indexWhere((e) => '${e.id}' == '${epId}');
    if (epIdx < 0) return null;
    final vi = story.episodes[epIdx]
        .verses
        .indexWhere((v) => '${v.coupletIndex}' == '$ci');
    return vi >= 0 ? vi : null;
  }

  /// «ادامه مطالعهٔ دقیق»: بازگشت مستقیم به داستان، بخش و بیت ذخیره‌شده.
  void _autoContinueToSavedVerse() {
    final story = _continueStory;
    if (story == null || !mounted) return;
    final epIdx = _continueEpisodeIndex ?? 0;
    final pos = positions[story.catId];
    final vi = _verseIndexFromPos(story, pos);
    _openEpisode(story, epIdx, initialVerseIndex: vi);
  }

  Future<void> _saveLastRead(StorySection story, StoryEpisode episode) async {
    lastReadCatId = story.catId;
    lastReadPoemId = episode.id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('lastReadCatId', story.catId);
    await prefs.setInt('lastReadPoemId', episode.id);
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
    final normalized = normalizePersianSearch(buf.toString());
    _storyHaystackCache[s.catId] = normalized;
    return normalized;
  }

  void _applyFilters() {
    setState(() {
      final q = normalizePersianSearch(searchQuery);
      final base = widget.period == null
          ? allStories
          : allStories
              .where((s) => periodOfCatId(s.catId) == widget.period)
              .toList();
      filteredStories = base.where((s) {
        final matchesBookmark =
            !showOnlyBookmarks || bookmarkedTitles.contains(s.title);
        if (!matchesBookmark) return false;
        if (q.isEmpty) return true;
        return normalizePersianSearch(s.title).contains(q) ||
            _haystackFor(s).contains(q);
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

  // ---- گشایش صفحه‌ها ----
  void _openEpisode(StorySection story, int episodeIndex,
      {int? initialVerseIndex}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EpisodeDetailScreen(
          story: story,
          initialIndex: episodeIndex,
          initialVerseIndex: initialVerseIndex,
          dictionary: dictionary,
          settings: _settings,
          onSettingsChanged: _applySettings,
          onEpisodeOpened: (story, episode) => _saveLastRead(story, episode),
          onEpisodeVisited: _markVisited,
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
          onlineNote: onlineScholarNotes[story.title],
          onOpenEpisode: (idx) => _openEpisode(story, idx),
        ),
      ),
    );
  }

  /// گشایش دقیق یک بیت (از کتابخانهٔ من یا دانشنامه).
  void _openRef(int catId, int epId, int ci) {
    StorySection? story;
    for (final s in allStories) {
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

  void _openContinue() {
    final story = _continueStory;
    final startIdx = _continueEpisodeIndex;
    if (story == null || startIdx == null) return;
    int epIdx = startIdx;
    final pos = positions[story.catId];
    if (pos != null) {
      final i = story.episodes.indexWhere((e) => '${e.id}' == '${pos['epId']}');
      if (i >= 0) epIdx = i;
    }
    _openEpisode(story, epIdx, initialVerseIndex: _verseIndexFromPos(story, pos));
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
        title: Text(
            widget.period == null
                ? 'شاهنامه فردوسی'
                : periodTitle(widget.period!),
            style: const TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'کتابخانه من (نشان‌ها، یادداشت‌ها، تاریخچه)',
            icon: const Icon(Icons.collections_bookmark),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => MyLibraryScreen(
                  stories: allStories,
                  onOpenRef: _openRef,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'دانشنامه شخصیت‌ها و داستان‌ها',
            icon: const Icon(Icons.groups),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => EncyclopediaScreen(
                  stories: allStories,
                  onOpenStory: _openStory,
                  onOpenVerse: (story, epIdx, verseIdx) =>
                      _openEpisode(story, epIdx, initialVerseIndex: verseIdx),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'درباره و منابع',
            icon: const Icon(Icons.info_outline),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (context) => const AboutScreen())),
          ),
          IconButton(
            tooltip: 'نشان‌شده‌ها',
            icon:
                Icon(showOnlyBookmarks ? Icons.bookmark : Icons.bookmark_border),
            onPressed: () {
              setState(() => showOnlyBookmarks = !showOnlyBookmarks);
              _applyFilters();
            },
          ),
          IconButton(
            tooltip: 'تنظیمات',
            icon: const Icon(Icons.settings),
            onPressed: () => showReaderSettingsSheet(
                context, _settings, _applySettings),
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
                      _buildContinueCard(
                          continueStory, continueIdx, positions[continueStory.catId]),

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
                      padding:
                          const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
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
                                    contentPadding:
                                        const EdgeInsets.symmetric(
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
                                    onTap: () => _openStory(story),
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

  Widget _buildContinueCard(StorySection story, int episodeIndex,
      Map<String, dynamic>? pos) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final ep = story.episodes[episodeIndex];
    // شمارهٔ پیوستهٔ بیت: اندیس بیت در بخش + جمع ابیاتِ بخش‌های پیشین همین داستان
    final int? ci = pos != null
        ? (pos['ci'] is int ? pos['ci'] as int : int.tryParse('${pos['ci']}'))
        : null;
    int verseOffset = 0;
    for (int i = 0; i < episodeIndex && i < story.episodes.length; i++) {
      verseOffset += story.episodes[i].verses.length;
    }
    final int? verseNo = ci != null ? verseOffset + ci + 1 : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: Card(
        elevation: 3,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        color: accent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _openContinue,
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
                        verseNo != null
                            ? '${story.title} — ${ep.title} (از بیت ${toFa(verseNo)})'
                            : '${story.title} — ${ep.title}',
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
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: Colors.amber.shade100,
        child: Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.system_update, color: Colors.brown),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                    'نسخه جدید ${toFa(updateVersionName ?? '')} منتشر شده است',
                    style: const TextStyle(
                        color: Colors.brown, fontSize: 13)),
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
// برگه تنظیمات مطالعه — مشترک میان صفحه اصلی و صفحه مطالعه
// ---------------------------------------------------------------------------
Future<void> showReaderSettingsSheet(
  BuildContext context,
  ReaderSettings settings,
  ValueChanged<ReaderSettings> onChanged,
) {
  // نسخهٔ زندهٔ برگه؛ عمداً بیرون از builder نگه داشته می‌شود. با هر تغییر
  // تنظیمات، پوستهٔ برنامه بالای Navigator دوباره build می‌شود و همهٔ مسیرها
  // — از جمله همین برگهٔ مودال — از نو ساخته می‌شوند. اگر این متغیر داخل
  // builder تعریف می‌شد، با هر بازسازی به کپیِ کهنهٔ لحظهٔ بازشدن ریست می‌شد؛
  // همان باگی که باعث می‌شد تیک حالت مطالعه و اعداد اسلایدرها «زنده» جابه‌جا
  // نشوند و تغییر دوم، تغییر اول را بازنویسی کند.
  ReaderSettings local = settings;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          void apply(ReaderSettings s) {
            local = s;
            onChanged(s);
            setModalState(() {});
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('تنظیمات مطالعه',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const Divider(height: 24),
                  _settingsPreview(local, context),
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
                    selected: {local.mode},
                    onSelectionChanged: (selection) =>
                        apply(local.copyWith(mode: selection.first)),
                  ),
                  const SizedBox(height: 18),
                  _sheetSliderRow(
                    icon: Icons.format_size,
                    label: 'اندازه قلم ابیات',
                    value: local.fontSize,
                    min: 14,
                    max: 28,
                    divisions: 14,
                    display: toFa(local.fontSize.round()),
                    onChanged: (v) => apply(local.copyWith(fontSize: v)),
                  ),
                  _sheetSliderRow(
                    icon: Icons.format_line_spacing,
                    label: 'ارتفاع خط',
                    value: local.lineHeight,
                    min: 1.4,
                    max: 2.4,
                    divisions: 10,
                    display: toFa(local.lineHeight.toStringAsFixed(1)),
                    onChanged: (v) => apply(local.copyWith(lineHeight: v)),
                  ),
                  _sheetSliderRow(
                    icon: Icons.vertical_align_center,
                    label: 'فاصله دو مصراع',
                    value: local.mesraSpacing,
                    min: 2,
                    max: 28,
                    divisions: 13,
                    display: toFa(local.mesraSpacing.round()),
                    onChanged: (v) =>
                        apply(local.copyWith(mesraSpacing: v)),
                  ),
                  const SizedBox(height: 10),
                  const Text('فونت ابیات:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                          value: kFontVazirmatn,
                          label: Text('وزیرمتن'),
                          icon: Icon(Icons.text_fields)),
                      ButtonSegment(
                          value: kFontNastaliq,
                          label: Text('ایران‌نستعلیق'),
                          icon: Icon(Icons.history_edu)),
                    ],
                    selected: {local.fontFamily},
                    onSelectionChanged: (selection) =>
                        apply(local.copyWith(fontFamily: selection.first)),
                  ),
                  if (local.fontFamily == kFontNastaliq)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                        'نستعلیق: قلم کمی بزرگ‌تر و فاصلهٔ خط دست‌کم ۲.۲ اعمال می‌شود',
                        style: TextStyle(fontSize: 11.5, height: 1.5),
                      ),
                    ),
                  const SizedBox(height: 18),
                  const Text('ضخامت قلم:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(
                          value: 0,
                          label: Text('معمولی',
                              style: TextStyle(fontWeight: FontWeight.w400))),
                      ButtonSegment(
                          value: 1,
                          label: Text('نیم‌ضخیم',
                              style: TextStyle(fontWeight: FontWeight.w600))),
                      ButtonSegment(
                          value: 2,
                          label: Text('ضخیم',
                              style: TextStyle(fontWeight: FontWeight.w700))),
                    ],
                    selected: {local.fontWeightIndex},
                    onSelectionChanged: (selection) => apply(
                        local.copyWith(fontWeightIndex: selection.first)),
                  ),
                  const Divider(height: 24),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('نمایش معنی بیت‌ها'),
                    subtitle: const Text(
                        'مثل راهنمای واژگان می‌توانید معنی خود بیت را هم مخفی کنید'),
                    value: local.showMeaning,
                    onChanged: (v) => apply(local.copyWith(showMeaning: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('حالت کتاب (مطالعهٔ پیوسته)'),
                    subtitle: const Text(
                        'ابیات بدون قاب پشت‌سرهم می‌آیند، مثل خواندن کتاب'),
                    value: local.bookMode,
                    onChanged: (v) => apply(local.copyWith(bookMode: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('شمارهٔ بیت‌ها'),
                    subtitle: const Text(
                        'در حالت کتاب، شمارهٔ هر بیت در سمت راست نمایش داده می‌شود'),
                    value: local.showVerseNumbers,
                    onChanged: (v) =>
                        apply(local.copyWith(showVerseNumbers: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('معنی واژه‌ها'),
                    subtitle: const Text(
                        'با ضربه روی هر واژه، معنی واژه‌نامه نمایش داده می‌شود'),
                    value: local.showWordMeaning,
                    onChanged: (v) =>
                        apply(local.copyWith(showWordMeaning: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('نمایش راهنمای واژگان'),
                    subtitle: const Text(
                        'زیرخط واژه‌های فرهنگ‌پذیر و فهرست معانی زیر هر بیت'),
                    value: local.showHints,
                    onChanged: (v) => apply(local.copyWith(showHints: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('حالت تمام‌صفحهٔ مطالعه'),
                    subtitle: const Text(
                        'مخفی‌شدن نوارها برای مطالعهٔ بی‌شلوغی؛ با ضربه، نوارها ظاهر می‌شوند'),
                    value: local.immersive,
                    onChanged: (v) => apply(local.copyWith(immersive: v)),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

/// پیش‌نمایش زندهٔ بیت آغازین شاهنامه با تنظیمات لحظه‌ای — تا کاربر بدون
/// بستن برگه، اثر اندازهٔ قلم، ارتفاع خط، فاصلهٔ مصراع‌ها، فونت و رنگ تم را
/// روی یک بیت واقعی ببیند.
Widget _settingsPreview(ReaderSettings s, BuildContext context) {
  final accent = Theme.of(context).colorScheme.primary;
  Color bg;
  Color fg;
  switch (s.mode) {
    case ReadingMode.sepia:
      bg = const Color(0xFFF6ECD9);
      fg = const Color(0xFF3E2F1C);
      break;
    case ReadingMode.dark:
      bg = const Color(0xFF12151C);
      fg = const Color(0xFFE8E3D5);
      break;
    case ReadingMode.light:
      bg = const Color(0xFFFBF8F1);
      fg = const Color(0xFF212121);
      break;
  }
  final style = TextStyle(
    fontFamily: s.fontFamily,
    fontSize: s.verseFontSize,
    height: s.verseLineHeight,
    fontWeight: s.verseFontWeight,
    color: fg,
  );
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
    margin: const EdgeInsets.only(bottom: 16),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: accent.withValues(alpha: 0.5)),
    ),
    child: Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.visibility, size: 13, color: accent),
            const SizedBox(width: 4),
            Text('پیش‌نمایش زنده',
                style: TextStyle(
                    fontSize: 11,
                    color: accent,
                    fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 6),
        Text('به نام خداوند جان و خرد',
            textAlign: TextAlign.center, style: style),
        SizedBox(height: s.mesraSpacing),
        Text('کزین برتر اندیشه برنگذرد',
            textAlign: TextAlign.center, style: style),
      ],
    ),
  );
}

Widget _sheetSliderRow({
  required IconData icon,
  required String label,
  required double value,
  required double min,
  required double max,
  required int divisions,
  required String display,
  required ValueChanged<double> onChanged,
}) {
  return Row(
    children: [
      Icon(icon, size: 20),
      const SizedBox(width: 10),
      SizedBox(
          width: 112,
          child: Text(label, style: const TextStyle(fontSize: 13))),
      Expanded(
        child: Slider(
          min: min,
          max: max,
          divisions: divisions,
          label: display,
          value: value.clamp(min, max),
          onChanged: onChanged,
        ),
      ),
      SizedBox(
          width: 40,
          child: Text(display,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12))),
    ],
  );
}

// ---------------------------------------------------------------------------
// کتابخانه من: نشان‌گذاری‌ها، یادداشت‌ها، برجسته‌سازی‌ها و تاریخچهٔ مطالعه
// ---------------------------------------------------------------------------
class MyLibraryScreen extends StatefulWidget {
  final List<StorySection> stories;
  final void Function(int catId, int epId, int ci) onOpenRef;

  const MyLibraryScreen({
    super.key,
    required this.stories,
    required this.onOpenRef,
  });

  @override
  State<MyLibraryScreen> createState() => _MyLibraryScreenState();
}

class _MyLibraryScreenState extends State<MyLibraryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  List<Map<String, dynamic>> _bookmarks = [];
  Map<String, String> _notes = {};
  Map<String, int> _highlights = {};
  List<Map<String, dynamic>> _history = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final bm = await ReadingStore.verseBookmarks();
    final nt = await ReadingStore.notes();
    final hl = await ReadingStore.highlights();
    final hs = await ReadingStore.history();
    if (!mounted) return;
    setState(() {
      _bookmarks = bm;
      _notes = nt;
      _highlights = hl;
      _history = hs;
      _loading = false;
    });
  }

  List<String>? _resolveKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final catId = int.tryParse(parts[0]);
    final epId = int.tryParse(parts[1]);
    final ci = int.tryParse(parts[2]);
    if (catId == null || epId == null || ci == null) return null;
    for (final s in widget.stories) {
      if (s.catId != catId) continue;
      for (final e in s.episodes) {
        if (e.id != epId) continue;
        for (final v in e.verses) {
          if (v.coupletIndex == ci) {
            return <String>[s.title, e.title, v.fullText];
          }
        }
        // بیت یافت نشد ولی بخش هست — با متن ثبت‌شده ادامه می‌دهیم
        return <String>[s.title, e.title, ''];
      }
    }
    return null;
  }

  String _fmtTs(Object? ts) {
    final ms = ts is int ? ts : int.tryParse('${ts ?? ''}');
    if (ms == null) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return toFa('${d.year}/${d.month}/${d.day} — $hh:$mm');
  }

  Widget _emptyState(IconData icon, String text) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: Colors.grey),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(text,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, height: 1.7)),
          ),
        ],
      ),
    );
  }

  Widget _entryTile({
    required String key,
    required IconData icon,
    required Color? iconColor,
    String? noteText,
    int? colorIdx,
  }) {
    final resolved = _resolveKey(key);
    final parts = key.split('-');
    final catId = int.tryParse(parts[0]);
    final epId = int.tryParse(parts[1]);
    final ci = int.tryParse(parts[2]);
    final theme = Theme.of(context);
    final versePreview = (noteText != null && noteText.isNotEmpty)
        ? noteText
        : (resolved != null && resolved[2].isNotEmpty ? resolved[2] : '');
    final where = resolved != null
        ? '${resolved[0]} — ${resolved[1]}'
        : 'بخش یافت نشد';
    return Card(
      elevation: 1.5,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: colorIdx != null
              ? kHighlightColors[colorIdx].withValues(alpha: 0.6)
              : theme.colorScheme.primary.withValues(alpha: 0.15),
        ),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Icon(icon, color: iconColor),
        title: Text(where,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (versePreview.isNotEmpty)
                Text(versePreview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, height: 1.6)),
              const SizedBox(height: 3),
              Text(_fmtTs(_tsOfKey(key)),
                  style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
        ),
        trailing: IconButton(
          tooltip: 'حذف',
          icon: const Icon(Icons.delete_outline, size: 20),
          onPressed: () async {
            if (colorIdx != null) {
              await ReadingStore.setHighlight(key, null);
            } else if (icon == Icons.sticky_note_2) {
              await ReadingStore.setNote(key, null);
            } else if (icon == Icons.history) {
              await ReadingStore.removeHistory(key);
            } else {
              await ReadingStore.removeVerseBookmark(key);
            }
            await _reload();
          },
        ),
        onTap: () {
          if (catId != null && epId != null && ci != null) {
            widget.onOpenRef(catId, epId, ci);
          }
        },
      ),
    );
  }

  Object? _tsOfKey(String key) {
    for (final list in [_bookmarks, _history]) {
      for (final e in list) {
        if (e['k'] == key) return e['ts'];
      }
    }
    return null;
  }

  Widget _buildList(List<Widget> tiles, {required Widget empty, int count = 0}) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (count == 0) return empty;
    return ListView(padding: const EdgeInsets.all(14), children: tiles);
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(
        title: const Text('کتابخانه من',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          // همان خوانایی تب‌های دانشنامه: متن روشن طلایی روی نوار تیره
          labelColor: Colors.amberAccent,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.amberAccent,
          tabs: const [
            Tab(text: 'نشان‌ها'),
            Tab(text: 'یادداشت‌ها'),
            Tab(text: 'برجسته‌ها'),
            Tab(text: 'تاریخچه'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _buildList(
            _bookmarks
                .map((e) => _entryTile(
                    key: '${e['k']}',
                    icon: Icons.bookmark,
                    iconColor: Colors.amber[700]))
                .toList(),
            count: _bookmarks.length,
            empty: _emptyState(Icons.bookmark_border,
                'هنوز بیتی نشان‌گذاری نکرده‌اید.\nدر صفحه مطالعه، انگشت خود را روی هر بیت نگه دارید و «نشان‌گذاری» را بزنید.'),
          ),
          _buildList(
            _notes.entries
                .map((e) => _entryTile(
                    key: e.key,
                    icon: Icons.sticky_note_2,
                    iconColor: accent,
                    noteText: e.value))
                .toList(),
            count: _notes.length,
            empty: _emptyState(Icons.note_alt_outlined,
                'یادداشتی ثبت نشده است.\nبا نگه‌داشتن انگشت روی هر بیت می‌توانید یادداشت شخصی بنویسید.'),
          ),
          _buildList(
            _highlights.entries
                .map((e) => _entryTile(
                    key: e.key,
                    icon: Icons.format_color_fill,
                    iconColor: kHighlightColors[e.value],
                    colorIdx: e.value))
                .toList(),
            count: _highlights.length,
            empty: _emptyState(Icons.format_color_fill,
                'بیت برجسته‌شده‌ای ندارید.\nبا نگه‌داشتن انگشت روی بیت، رنگ برجسته‌سازی را انتخاب کنید.'),
          ),
          _buildList(
            _history
                .map((e) => _entryTile(
                    key: '${e['k']}',
                    icon: Icons.history,
                    iconColor: accent))
                .toList(),
            count: _history.length,
            empty: _emptyState(Icons.history,
                'تاریخچه‌ای وجود ندارد.\nبا خواندن بخش‌ها، همین‌جا می‌توانید دقیقاً به آخرین بیتِ هر داستان برگردید.'),
          ),
        ],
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
  final void Function(int episodeIndex) onOpenEpisode;

  const StoryEpisodesScreen({
    super.key,
    required this.story,
    this.onlineNote,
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
            style: const TextStyle(
                fontSize: 16, fontWeight: FontWeight.bold)),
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
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: accent)),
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
                    style: const TextStyle(
                        fontSize: 12, color: Colors.grey)),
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
// صفحه مطالعه ابیات + معنی بیت‌به‌بیت + خوانش صوتی + تجربهٔ حرفه‌ای
// ---------------------------------------------------------------------------
class EpisodeDetailScreen extends StatefulWidget {
  final StorySection story;
  final int initialIndex;
  final int? initialVerseIndex; // شمارهٔ اندیس بیت برای «ادامه از آخرین بیت»
  final Map<String, String> dictionary;
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onSettingsChanged;
  final void Function(StorySection story, StoryEpisode episode) onEpisodeOpened;
  final void Function(int poemId) onEpisodeVisited;

  const EpisodeDetailScreen({
    super.key,
    required this.story,
    required this.initialIndex,
    this.initialVerseIndex,
    required this.dictionary,
    required this.settings,
    required this.onSettingsChanged,
    required this.onEpisodeOpened,
    required this.onEpisodeVisited,
  });

  @override
  State<EpisodeDetailScreen> createState() => _EpisodeDetailScreenState();
}

class _EpisodeDetailScreenState extends State<EpisodeDetailScreen> {
  late int currentIndex;
  final ScrollController _scrollController = ScrollController();
  final Map<String, String?> _lookupCache = {};
  final Map<String, List<String>> _hintsCache = {};
  final Map<int, GlobalKey> _verseKeys = {};
  Timer? _posTimer;
  bool _restoring = false;
  bool _chromeVisible = true;
  Timer? _chromeTimer;

  /// تنظیمات زندهٔ همین صفحه: مسیر (route) بعد از push دیگر با والد بازسازی
  /// نمی‌شود؛ بدون این state، هیچ تغییری از برگهٔ تنظیمات به متن اعمال نمی‌شد.
  late ReaderSettings _settings = widget.settings;

  /// اعمال تنظیمات: به‌روزرسانی همین صفحه + اطلاع‌رسانی و ذخیره در پوسته.
  void _applySettings(ReaderSettings s) {
    setState(() => _settings = s);
    widget.onSettingsChanged(s);
    _applySystemUi();
  }

  Map<int, int> _highlightIdx = {}; // coupletIndex → شمارهٔ رنگ
  Set<int> _bookmarkedCi = {}; // بیت‌های نشان‌گذاری‌شدهٔ این بخش
  Map<int, String> _notes = {}; // یادداشت‌های این بخش

  StoryEpisode get _episode => widget.story.episodes[currentIndex];

  /// شمارهٔ پیوستهٔ بیت: جمع ابیاتِ همهٔ بخش‌های پیشینِ همین داستان.
  /// شماره‌گذاری از نخستین بخش آغاز می‌شود و تا آخرین بخش ادامه می‌یابد.
  int get _verseOffset {
    final eps = widget.story.episodes;
    int off = 0;
    for (int i = 0; i < currentIndex && i < eps.length; i++) {
      off += eps[i].verses.length;
    }
    return off;
  }

  @override
  void initState() {
    super.initState();
    currentIndex = widget.initialIndex;
    unawaited(_loadEpisodeState());
    widget.onEpisodeOpened(widget.story, _episode);
    widget.onEpisodeVisited(_episode.id);
    _scrollController.addListener(_onScroll);
    _applySystemUi();
    if (_settings.immersive) {
      _scheduleChromeHide();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _restorePosition();
      unawaited(ReadingStore.addHistory(
        catId: widget.story.catId,
        epId: _episode.id,
        ci: _episode.verses.isNotEmpty
            ? _episode.verses.first.coupletIndex
            : 0,
        n: 1,
        t: _episode.verses.isNotEmpty ? _episode.verses.first.fullText : '',
        s: widget.story.title,
        e: _episode.title,
      ));
    });
  }

  @override
  void didUpdateWidget(EpisodeDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings != widget.settings) _settings = widget.settings;
    if (oldWidget.settings.immersive != _settings.immersive) {
      _applySystemUi();
      if (_settings.immersive) {
        setState(() => _chromeVisible = true);
        _scheduleChromeHide();
      } else {
        _chromeTimer?.cancel();
      }
    }
  }

  @override
  void dispose() {
    _posTimer?.cancel();
    _chromeTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _applySystemUi() {
    if (_settings.immersive) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  Future<void> _loadEpisodeState() async {
    final episode = _episode;
    final catId = widget.story.catId;
    final ciList = episode.verses.map((v) => v.coupletIndex).toList();
    final hlAll = await ReadingStore.highlights();
    final bmAll = await ReadingStore.verseBookmarks();
    final ntAll = await ReadingStore.notes();
    if (!mounted) return;
    setState(() {
      _highlightIdx = {};
      for (final ci in ciList) {
        final idx = hlAll[ReadingStore.refKey(catId, episode.id, ci)];
        if (idx != null) _highlightIdx[ci] = idx;
      }
      _bookmarkedCi = bmAll
          .where((x) => x['catId'] == catId && x['epId'] == episode.id)
          .map((x) =>
              x['ci'] is int ? x['ci'] as int : int.tryParse('${x['ci']}') ?? -1)
          .where((ci) => ci >= 0)
          .toSet();
      _notes = {};
      for (final ci in ciList) {
        final n = ntAll[ReadingStore.refKey(catId, episode.id, ci)];
        if (n != null) _notes[ci] = n;
      }
    });
  }

  // ---- پیگیری دقیق موقعیت خواندن ----
  void _onScroll() {
    if (_restoring) return;
    _posTimer?.cancel();
    _posTimer = Timer(const Duration(milliseconds: 600), _saveCurrentVerse);
  }

  void _saveCurrentVerse() {
    if (!mounted || _restoring) return;
    final episode = _episode;
    int? bestIndex;
    double bestDy = double.infinity;
    final double vh = MediaQuery.sizeOf(context).height;
    _verseKeys.forEach((idx, key) {
      final ctx = key.currentContext;
      if (ctx == null) return;
      final ro = ctx.findRenderObject();
      if (ro is! RenderBox || !ro.attached) return;
      final dy = ro.localToGlobal(Offset.zero).dy;
      if (dy > -60 && dy < vh * 0.8 && dy < bestDy) {
        bestDy = dy;
        bestIndex = idx;
      }
    });
    if (bestIndex == null) return;
    final vi = bestIndex!;
    if (vi < 0 || vi >= episode.verses.length) return;
    final verse = episode.verses[vi];
    unawaited(ReadingStore.savePosition(
      catId: widget.story.catId,
      epId: episode.id,
      ci: verse.coupletIndex,
      n: vi + 1,
      s: widget.story.title,
      e: episode.title,
    ));
    unawaited(ReadingStore.addHistory(
      catId: widget.story.catId,
      epId: episode.id,
      ci: verse.coupletIndex,
      n: vi + 1,
      t: verse.fullText,
      s: widget.story.title,
      e: episode.title,
    ));
  }

  Future<void> _restorePosition() async {
    final vi = widget.initialVerseIndex;
    if (vi == null || vi < 0 || vi >= _episode.verses.length) return;
    if (!_scrollController.hasClients) return;
    _restoring = true;
    try {
      for (int attempt = 0; attempt < 60; attempt++) {
        final ctx = mounted ? _verseKeys[vi]?.currentContext : null;
        if (ctx != null) {
          await Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
          break;
        }
        final pos = _scrollController.position;
        final target = pos.pixels + pos.viewportDimension * 1.4;
        if (target >= pos.maxScrollExtent) {
          _scrollController.jumpTo(pos.maxScrollExtent);
          await Future<void>.delayed(const Duration(milliseconds: 40));
          if (!mounted) return;
          final lastCtx = _verseKeys[vi]?.currentContext;
          if (lastCtx != null) {
            await Scrollable.ensureVisible(
              lastCtx,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
            );
          }
          break;
        }
        _scrollController.jumpTo(target);
        await Future<void>.delayed(const Duration(milliseconds: 40));
        if (!mounted) return;
      }
    } finally {
      if (mounted) {
        setState(() {});
      }
      _restoring = false;
      _saveCurrentVerse();
    }
  }

  // ---- حالت تمام‌صفحه / نوار شناور ----
  void _toggleChrome() {
    setState(() => _chromeVisible = !_chromeVisible);
    if (_chromeVisible) _scheduleChromeHide();
  }

  void _scheduleChromeHide() {
    _chromeTimer?.cancel();
    _chromeTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _chromeVisible) setState(() => _chromeVisible = false);
    });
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
          'ها', 'ان', 'را', 'ای', 'یم', 'ید', 'ند', 'اش', 'ات', 'ام'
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
    // واژه‌نامه از 5.0.4 تنبل بار می‌شود؛ اگر هنوز نرسیده، پیام روشن بده
    // نه «ثبت نشده» (دیکشنری واقعی هرگز خالی نیست).
    if (widget.dictionary.isEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
        content: Text(
            'واژه‌نامه در حال بارگذاری است؛ چند لحظه بعد دوباره روی واژه ضربه بزنید'),
        duration: Duration(seconds: 2),
      ));
      return;
    }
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

  void _goToEpisode(int newIndex) {
    if (newIndex < 0 || newIndex >= widget.story.episodes.length) return;
    setState(() {
      currentIndex = newIndex;
      _verseKeys.clear();
    });
    final episode = _episode;
    widget.onEpisodeOpened(widget.story, episode);
    widget.onEpisodeVisited(episode.id);
    unawaited(ReadingStore.addHistory(
      catId: widget.story.catId,
      epId: episode.id,
      ci: episode.verses.isNotEmpty ? episode.verses.first.coupletIndex : 0,
      n: 1,
      t: episode.verses.isNotEmpty ? episode.verses.first.fullText : '',
      s: widget.story.title,
      e: episode.title,
    ));
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    unawaited(_loadEpisodeState());
    if (_settings.immersive) {
      setState(() => _chromeVisible = true);
      _scheduleChromeHide();
    }
  }

  void _copyVerse(Verse verse, int number) {
    final episode = _episode;
    final text =
        '${verse.firstHemistich}\n${verse.secondHemistich}\n'
        '— شاهنامه فردوسی، ${widget.story.title}، ${episode.title} (بیت ${toFa(number)})';
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('بیت در حافظه کپی شد'),
            duration: Duration(seconds: 1)));
  }

  void _shareVerse(Verse verse, int number) {
    final episode = _episode;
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
    final size = MediaQuery.sizeOf(context);
    unawaited(SharePlus.instance
        .share(ShareParams(
          text: buf.toString(),
          subject: 'بیت ${toFa(number)} از شاهنامه',
          // آیپد برای نمایش پنجره اشتراک به نقطه لنگر نیاز دارد
          sharePositionOrigin: Rect.fromCenter(
              center: size.center(Offset.zero), width: 1, height: 1),
        ))
        .then<void>((_) {})
        .catchError((Object _) {}));
  }

  // ---- برگه نشان‌گذاری / برجسته‌سازی / یادداشت ----
  void _openVerseActions(Verse verse, int verseIndex) {
    final ci = verse.coupletIndex;
    final catId = widget.story.catId;
    final epId = _episode.id;
    final accent = Theme.of(context).colorScheme.primary;
    final noteCtrl = TextEditingController(text: _notes[ci] ?? '');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            Future<void> toggleBm() async {
              final res = await ReadingStore.toggleVerseBookmark(
                catId: catId,
                epId: epId,
                ci: ci,
                n: _verseOffset + verseIndex + 1,
                t: verse.fullText,
                s: widget.story.title,
                e: _episode.title,
              );
              if (mounted) {
                setState(() {
                  if (res == 'added') {
                    _bookmarkedCi.add(ci);
                  } else {
                    _bookmarkedCi.remove(ci);
                  }
                });
              }
              if (sheetCtx.mounted) setSheetState(() {});
            }

            Future<void> setHl(int? idx) async {
              await ReadingStore.setHighlight(
                  ReadingStore.refKey(catId, epId, ci), idx);
              if (mounted) {
                setState(() {
                  if (idx == null) {
                    _highlightIdx.remove(ci);
                  } else {
                    _highlightIdx[ci] = idx;
                  }
                });
              }
              if (sheetCtx.mounted) setSheetState(() {});
            }

            Future<void> saveNote() async {
              final text = noteCtrl.text;
              await ReadingStore.setNote(
                  ReadingStore.refKey(catId, epId, ci), text);
              if (mounted) {
                setState(() {
                  if (text.trim().isEmpty) {
                    _notes.remove(ci);
                  } else {
                    _notes[ci] = text.trim();
                  }
                });
              }
              if (sheetCtx.mounted) {
                Navigator.pop(sheetCtx);
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                  20, 18, 20, 20 + MediaQuery.of(sheetCtx).viewInsets.bottom),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.bookmarks, color: accent, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Text(
                              'بیت ${toFa(_verseOffset + verseIndex + 1)} — ${_episode.title}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${verse.firstHemistich}  /  ${verse.secondHemistich}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12.5,
                          height: 1.6,
                          color: Colors.grey.shade600),
                    ),
                    const Divider(height: 20),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(
                        _bookmarkedCi.contains(ci)
                            ? Icons.bookmark
                            : Icons.bookmark_border,
                        color: Colors.amber[700],
                      ),
                      title: Text(_bookmarkedCi.contains(ci)
                          ? 'برداشتن نشان‌گذاری این بیت'
                          : 'نشان‌گذاری این بیت'),
                      onTap: toggleBm,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Icon(Icons.format_color_fill,
                              size: 20,
                              color: _highlightIdx[ci] != null
                                  ? kHighlightColors[_highlightIdx[ci]!]
                                  : Colors.grey),
                          const SizedBox(width: 12),
                          const Text('برجسته‌سازی:',
                              style: TextStyle(fontSize: 13)),
                          const SizedBox(width: 10),
                          ...List.generate(kHighlightColors.length, (i) {
                            final selected = _highlightIdx[ci] == i;
                            return GestureDetector(
                              onTap: () => setHl(i),
                              child: Container(
                                width: 30,
                                height: 30,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                decoration: BoxDecoration(
                                  color: kHighlightColors[i],
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: selected
                                        ? accent
                                        : Colors.transparent,
                                    width: 2.5,
                                  ),
                                ),
                              ),
                            );
                          }),
                          if (_highlightIdx[ci] != null)
                            TextButton(
                              onPressed: () => setHl(null),
                              child: const Text('برداشتن'),
                            ),
                        ],
                      ),
                    ),
                    TextField(
                      controller: noteCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText: 'یادداشت شخصی برای این بیت...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton.icon(
                          onPressed: () async {
                            noteCtrl.clear();
                            await saveNote();
                          },
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('حذف یادداشت'),
                        ),
                        FilledButton.icon(
                          onPressed: saveNote,
                          icon: const Icon(Icons.save, size: 18),
                          label: const Text('ذخیره یادداشت'),
                        ),
                      ],
                    ),
                    const Divider(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              _copyVerse(verse, verseIndex + 1);
                            },
                            icon: const Icon(Icons.copy, size: 18),
                            label: const Text('کپی'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              _shareVerse(verse, verseIndex + 1);
                            },
                            icon: const Icon(Icons.share, size: 18),
                            label: const Text('اشتراک'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(noteCtrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final episode = _episode;
    final episodeKey = '${widget.story.catId}-${episode.id}';

    final bool hasAudio = episode.audio.isNotEmpty;
    final int headerCount = 2 + (hasAudio ? 1 : 0);
    final int itemCount = headerCount + episode.verses.length + 1;
    final bool immersive = _settings.immersive;

    Widget list = ListView.builder(
      controller: _scrollController,
      padding: EdgeInsets.fromLTRB(16, immersive ? 8 : 16, 16, 16),
      cacheExtent: 800,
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
                    style: const TextStyle(
                        fontSize: 13.5, height: 1.65)),
              ],
            ),
          );
        }
        if (index == 1 && hasAudio) {
          return _AudioBar(
              key: ValueKey(episode.id), tracks: episode.audio);
        }
        if (index == (hasAudio ? 2 : 1)) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              // وقتی معنی واژه خاموش است، راهنمای «ضربه روی واژه» بی‌معناست
              _settings.showWordMeaning
                  ? 'روی هر واژه ضربه بزنید تا معنی آن نمایش داده شود؛ با نگه‌داشتن انگشت روی بیت، نشان‌گذاری و یادداشت در دسترس است'
                  : 'با نگه‌داشتن انگشت روی بیت، نشان‌گذاری و یادداشت در دسترس است',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          );
        }

        // --- ابیات ---
        final verseIndex = index - headerCount;
        if (verseIndex < episode.verses.length) {
          final verse = episode.verses[verseIndex];
          final ci = verse.coupletIndex;
          final hints = _settings.showHints
              ? _hintsFor(episodeKey, verse)
              : const <String>[];
          final hlIdx = _highlightIdx[ci];
          return KeyedSubtree(
            key: _verseKeys.putIfAbsent(verseIndex, () => GlobalKey()),
            child: VerseCard(
              verse: verse,
              number: _verseOffset + verseIndex + 1,
              hints: hints,
              fontSize: _settings.fontSize,
              lookupWord: _lookupWord,
              onWordTap: _showWordDefinition,
              onCopy: () => _copyVerse(verse, _verseOffset + verseIndex + 1),
              onShare: () => _shareVerse(verse, _verseOffset + verseIndex + 1),
              mesraSpacing: _settings.mesraSpacing,
              lineHeight: _settings.lineHeight,
              fontWeightIndex: _settings.fontWeightIndex,
              fontFamily: _settings.fontFamily,
              showMeaning: _settings.showMeaning,
              bookMode: _settings.bookMode,
              showVerseNumber: _settings.showVerseNumbers,
              showWordMeaning: _settings.showWordMeaning,
              highlightColor:
                  hlIdx == null ? null : kHighlightColors[hlIdx],
              isBookmarked: _bookmarkedCi.contains(ci),
              noteText: _notes[ci],
              onLongPress: () => _openVerseActions(verse, verseIndex),
              onNoteTap: () => _openVerseActions(verse, verseIndex),
            ),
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
    );

    final Widget body;
    if (immersive) {
      body = GestureDetector(
        onTap: _toggleChrome,
        child: Stack(
          children: [
            list,
            _buildOverlayChrome(episode),
          ],
        ),
      );
    } else {
      body = list;
    }

    return Scaffold(
      appBar: immersive
          ? null
          : AppBar(
              title: Text(episode.title,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold)),
              actions: [
                IconButton(
                  tooltip: _settings.bookMode
                      ? 'خروج از حالت کتاب'
                      : 'حالت کتاب (مطالعهٔ پیوسته)',
                  icon: Icon(
                    Icons.menu_book,
                    color: _settings.bookMode ? accent : null,
                  ),
                  onPressed: () => _applySettings(
                      _settings.copyWith(bookMode: !_settings.bookMode)),
                ),
                IconButton(
                  tooltip: 'حالت تمام‌صفحه',
                  icon: const Icon(Icons.fullscreen),
                  onPressed: () => _applySettings(_settings.copyWith(immersive: true)),
                ),
                IconButton(
                  tooltip: 'تنظیمات مطالعه',
                  icon: const Icon(Icons.tune),
                  onPressed: () => showReaderSettingsSheet(
                      context, _settings, _applySettings),
                ),
              ],
            ),
      body: body,
    );
  }

  Widget _buildOverlayChrome(StoryEpisode episode) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final onAccent = theme.colorScheme.onPrimary;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnimatedOpacity(
        opacity: _chromeVisible ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        child: IgnorePointer(
          ignoring: !_chromeVisible,
          child: Container(
            color: accent.withValues(alpha: 0.94),
            child: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'بازگشت',
                    icon: const Icon(Icons.arrow_back),
                    color: onAccent,
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  Expanded(
                    child: Text(
                      '${widget.story.title} — ${episode.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: onAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 13),
                    ),
                  ),
                  IconButton(
                    tooltip: _settings.showMeaning
                        ? 'مخفی‌کردن معنی بیت‌ها'
                        : 'نمایش معنی بیت‌ها',
                    icon: Icon(_settings.showMeaning
                        ? Icons.visibility
                        : Icons.visibility_off),
                    color: onAccent,
                    onPressed: () => _applySettings(_settings.copyWith(
                            showMeaning: !_settings.showMeaning)),
                  ),
                  IconButton(
                    tooltip: 'خروج از حالت تمام‌صفحه',
                    icon: const Icon(Icons.fullscreen_exit),
                    color: onAccent,
                    onPressed: () => _applySettings(_settings.copyWith(immersive: false)),
                  ),
                  IconButton(
                    tooltip: 'تنظیمات مطالعه',
                    icon: const Icon(Icons.tune),
                    color: onAccent,
                    onPressed: () => showReaderSettingsSheet(
                        context, _settings, _applySettings),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// کارت بیت: شماره بیت + مصرع‌های لمس‌پذیر + معنی بیت + راهنمای واژگان +
// نشان‌گذاری + برجسته‌سازی + یادداشت + کپی/اشتراک
// ---------------------------------------------------------------------------
class VerseCard extends StatelessWidget {
  final Verse verse;
  final int number;
  final List<String> hints;
  final double fontSize;
  final String? Function(String) lookupWord;
  final void Function(String) onWordTap;
  final VoidCallback onCopy;
  final VoidCallback onShare;
  final double mesraSpacing;
  final double lineHeight;
  final int fontWeightIndex;
  final String fontFamily; // فونت ابیات (وزیرمتن یا ایران‌نستعلیق)
  final bool showMeaning;
  final bool bookMode; // حالت کتاب: بدون قاب، ابیات پیوسته با شماره در راست
  final bool showVerseNumber; // نمایش شمارهٔ بیت (فقط در حالت کتاب)
  final bool showWordMeaning; // فعال‌بودن ضربه روی واژه‌ها و زیرخط واژه‌نامه‌ای
  final Color? highlightColor;
  final bool isBookmarked;
  final String? noteText;
  final VoidCallback? onLongPress;
  final VoidCallback? onNoteTap;

  const VerseCard({
    super.key,
    required this.verse,
    required this.number,
    required this.hints,
    required this.fontSize,
    required this.lookupWord,
    required this.onWordTap,
    required this.onCopy,
    required this.onShare,
    this.mesraSpacing = 8.0,
    this.lineHeight = 1.7,
    this.fontWeightIndex = 1,
    this.fontFamily = kFontVazirmatn,
    this.showMeaning = true,
    this.bookMode = false,
    this.showVerseNumber = true,
    this.showWordMeaning = false,
    this.highlightColor,
    this.isBookmarked = false,
    this.noteText,
    this.onLongPress,
    this.onNoteTap,
  });

  Widget _hemistich(String text, BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final words = text.split(' ');
    // نستعلیق: قلم کمی بزرگ‌تر، ارتفاع خط دست‌کم ۲.۲ و وزن معمولی
    // (ایران‌نستعلیق نسخهٔ ضخیم ندارد و بولدِ ساختگی زشت می‌شود).
    final bool isNastaliq = fontFamily == kFontNastaliq;
    final double effSize = isNastaliq ? fontSize + 6 : fontSize;
    final double effHeight =
        isNastaliq ? (lineHeight < 2.2 ? 2.2 : lineHeight) : lineHeight;
    final FontWeight effFw = isNastaliq
        ? FontWeight.w400
        : const [
            FontWeight.w400,
            FontWeight.w600,
            FontWeight.w700,
          ][fontWeightIndex.clamp(0, 2)];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: isNastaliq ? 8 : 4,
      children: words.map((word) {
        // حالت واژهٔ خاموش: نه زیرخط، نه ضربه — فقط شعرِ خالص
        final hasDef = showWordMeaning && lookupWord(word) != null;
        return GestureDetector(
          onTap: showWordMeaning ? () => onWordTap(word) : null,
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
                fontFamily: fontFamily,
                fontSize: effSize,
                fontWeight: effFw,
                height: effHeight,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  /// بدنهٔ مشترک بیت: مصراع‌ها + یادداشت + معنی + راهنما (بدون قاب بیرونی).
  /// در حالت کتاب معنی بدون جعبه و با رنگ ملایم می‌آید تا جریان کتاب نشکند.
  Widget _verseContent(BuildContext context, {required bool framed}) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final hasMeaning = verse.summary.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _hemistich(verse.firstHemistich, context),
        SizedBox(height: mesraSpacing.clamp(2.0, 28.0)),
        if (verse.secondHemistich.isNotEmpty)
          _hemistich(verse.secondHemistich, context),
        if (noteText != null && noteText!.isNotEmpty) ...[
          const SizedBox(height: 8),
          InkWell(
            onTap: onNoteTap,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
                border:
                    Border.all(color: Colors.amber.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Icon(Icons.sticky_note_2,
                      size: 16, color: Colors.amber[800]),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'یادداشت: ${noteText!}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12.5,
                          height: 1.6,
                          color: theme.brightness == Brightness.dark
                              ? Colors.amber[200]
                              : Colors.brown[900]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (showMeaning && hasMeaning) ...[
          const SizedBox(height: 10),
          if (framed)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border:
                    Border.all(color: accent.withValues(alpha: 0.25)),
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
                      style: const TextStyle(
                          fontSize: 13.5, height: 1.7)),
                ],
              ),
            )
          else
            Text(
              verse.summary,
              style: TextStyle(
                fontSize: 13,
                height: 1.7,
                color: theme.textTheme.bodyMedium?.color
                        ?.withValues(alpha: 0.72) ??
                    theme.colorScheme.onSurface.withValues(alpha: 0.72),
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
    );
  }

  /// خانهٔ شمارهٔ بیت در حالت کتاب — سمت راست هر بیت؛ زیرش نشانگر
  /// نشان‌گذاری/برجسته‌سازی می‌آید تا این حالت‌ها در جریان کتاب گم نشوند.
  Widget _bookNumberCell(BuildContext context) {
    final showCell =
        showVerseNumber || isBookmarked || highlightColor != null;
    if (!showCell) return const SizedBox.shrink();
    final accent = Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: 30,
      child: Column(
        children: [
          if (showVerseNumber)
            Text(
              toFa(number),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: accent.withValues(alpha: 0.55),
              ),
            ),
          if (isBookmarked) ...[
            const SizedBox(height: 2),
            Icon(Icons.bookmark, size: 12, color: Colors.amber[700]),
          ],
          if (highlightColor != null) ...[
            const SizedBox(height: 2),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: highlightColor,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;

    // --- حالت کتاب: بدون قاب؛ ابیات پشت‌سرهم با شمارهٔ بیت در سمت راست ---
    if (bookMode) {
      return GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 4),
          padding: EdgeInsets.symmetric(
              horizontal: 10, vertical: highlightColor != null ? 8 : 3),
          decoration: highlightColor != null
              ? BoxDecoration(
                  color: highlightColor!.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(8),
                )
              : null,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            textDirection: TextDirection.rtl,
            children: [
              _bookNumberCell(context),
              const SizedBox(width: 6),
              Expanded(child: _verseContent(context, framed: false)),
            ],
          ),
        ),
      );
    }

    final Color cardColor =
        highlightColor != null ? highlightColor!.withValues(alpha: 0.08) : theme.cardColor;
    final Color borderColor = highlightColor != null
        ? highlightColor!.withValues(alpha: 0.6)
        : accent.withValues(alpha: 0.15);

    return GestureDetector(
      onLongPress: onLongPress,
      child: Card(
        margin: const EdgeInsets.only(bottom: 14),
        elevation: 1.5,
        color: cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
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
                      if (isBookmarked) ...[
                        const SizedBox(width: 6),
                        Icon(Icons.bookmark,
                            size: 16, color: Colors.amber[700]),
                      ],
                      if (highlightColor != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: highlightColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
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
              _verseContent(context, framed: true),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// پخش‌کننده خوانش صوتی گنجور — با کنترل سرعت، جابه‌جایی و پیش/بعد
// ---------------------------------------------------------------------------
/// موتور صوتی مشترک — یک‌بار ساخته می‌شود و با خروج از صفحهٔ مطالعه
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

// ---------------------------------------------------------------------------
// دانشنامه شخصیت‌ها و داستان‌ها
// ---------------------------------------------------------------------------
/// نقاش خطوط راهنمای درخت شجره (راست‌چین): خط عمودیِ نیاها + آرنجِ اتصال به والد.
class _TreeGuidesPainter extends CustomPainter {
  final int depth;
  final bool last;
  final List<bool> anc;
  final Color color;

  _TreeGuidesPainter({
    required this.depth,
    required this.last,
    required this.anc,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (depth <= 0) return;
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    const double elbowY = 26.0;
    const double col = 18.0;
    double xAt(int level) => size.width - 10.0 - level * col;
    // خطوط تمام‌قدِ سطوح نیایی (تا وقتی آن نیا شاخهٔ بعدی دارد)
    for (int i = 0; i <= depth - 2; i++) {
      if (i < anc.length && anc[i]) {
        canvas.drawLine(Offset(xAt(i), 0), Offset(xAt(i), size.height), p);
      }
    }
    // آرنج: از خط والد پایین می‌آید، افقی به کارت می‌رسد و اگر آخرین
    // فرزند نباشد، برای خواهر-برادرهای بعدی ادامه می‌یابد.
    final px = xAt(depth - 1);
    canvas.drawLine(Offset(px, 0), Offset(px, elbowY), p);
    canvas.drawLine(
        Offset(px, elbowY), Offset(size.width - depth * col + 2, elbowY), p);
    if (!last) {
      canvas.drawLine(Offset(px, elbowY), Offset(px, size.height), p);
    }
  }

  @override
  bool shouldRepaint(covariant _TreeGuidesPainter old) =>
      old.depth != depth ||
      old.last != last ||
      old.color != color ||
      !_listEq(old.anc, anc);

  static bool _listEq(List<bool> a, List<bool> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class EncyclopediaScreen extends StatefulWidget {
  final List<StorySection> stories;
  final void Function(StorySection story) onOpenStory;
  final void Function(StorySection story, int episodeIndex, int verseIndex)
      onOpenVerse;

  /// دادهٔ ازپیش‌بارخوردهٔ اختیاری (الگوی initialStories در StoryLineScreen):
  /// اگر داده شود، صفحه بدون هیچ I/O بالامی‌آید — هم سریع‌تر است و هم
  /// تست‌پذیری ویجت را ممکن می‌کند (در محیط flutter test آیندهٔ بارگذاری
  /// دارایی‌ها هرگز کامل نمی‌شود و اسپینر بی‌پایان می‌ماند).
  final EncyclopediaData? initialData;

  const EncyclopediaScreen({
    super.key,
    required this.stories,
    required this.onOpenStory,
    required this.onOpenVerse,
    this.initialData,
  });

  @override
  State<EncyclopediaScreen> createState() => _EncyclopediaScreenState();
}

class _EncyclopediaScreenState extends State<EncyclopediaScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  EncyclopediaData? _data;
  bool _loadFailed = false;
  GenealogyData? _gene;
  bool _geneFailed = false;
  int _dynIdx = 0; // دودمان فعال در تب شجره‌نامه
  final Set<String> _collapsed = {}; // اعضایی که زیرشاخه‌شان بسته شده
  String _query = '';
  // فیلتر نقش حذف شد: با دستهٔ دانشنامه هم‌پوشانی داشت (بانو≈بانوان،
  // دشمن≈تورانیان) و AND شدن دو ردیف فیلتر لیست را بی‌دلیل خالی می‌کرد.
  String _catFilter = kAllCategoriesLabel; // دستهٔ فعال دانشنامه
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    if (widget.initialData != null) {
      _data = widget.initialData;
    } else {
      _load();
    }
  }

  void _load() {
    setState(() {
      _loadFailed = false;
    });
    EncyclopediaData.load().then((d) {
      if (mounted) setState(() => _data = d);
    }).catchError((Object _) {
      // داده نبود یا خراب بود؟ اسپینر بی‌پایان نه — پیام تلاش مجدد.
      if (mounted) setState(() => _loadFailed = true);
    });
    GenealogyData.load().then((g) {
      if (mounted) setState(() => _gene = g);
    }).catchError((Object _) {
      if (mounted) setState(() => _geneFailed = true);
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _query = v);
    });
  }

  List<CharacterInfo> get _filtered {
    final d = _data;
    if (d == null) return const <CharacterInfo>[];
    final q = normalizePersianSearch(_query);
    return d.characters.where((c) {
      if (_catFilter != kAllCategoriesLabel &&
          c.categoryKey != _catFilter &&
          !c.categoryKeys.contains(_catFilter)) {
        return false;
      }
      return c.matchesQuery(q);
    }).toList();
  }

  void _openCharacter(CharacterInfo c) {
    final d = _data;
    if (d == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CharacterDetailScreen(
          character: c,
          data: d,
          stories: widget.stories,
          onOpenStory: widget.onOpenStory,
          onOpenVerse: widget.onOpenVerse,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('دانشنامه شاهنامه',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          // نوار بالا تیره است (سرمه‌ای/قهوه‌ای/مشکی در سه تم)؛ بدون این رنگ‌ها
          // عنوان تب‌ها با رنگ متن تیره روی زمینهٔ تیره می‌افتد و خوانده نمی‌شود.
          labelColor: Colors.amberAccent,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.amberAccent,
          tabs: const [
            Tab(text: 'شخصیت‌ها'),
            Tab(text: 'شجره‌نامه'),
            Tab(text: 'مکان‌ها'),
            Tab(text: 'خط زمانی'),
          ],
        ),
      ),
      body: _data == null
          ? Center(
              child: _loadFailed
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('بارگذاری دانشنامه ناموفق بود',
                            style: TextStyle(color: Colors.grey)),
                        const SizedBox(height: 10),
                        TextButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.refresh),
                          label: const Text('تلاش مجدد'),
                        ),
                      ],
                    )
                  : const CircularProgressIndicator(color: Colors.amberAccent),
            )
          : TabBarView(
              controller: _tabs,
              children: [
                _buildCharacters(),
                _buildFamilies(),
                _buildPlaces(),
                _buildTimeline(),
              ],
            ),
    );
  }

  Widget _buildCharacters() {
    final accent = Theme.of(context).colorScheme.primary;
    final list = _filtered;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'جستجوی شخصیت...',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onChanged: _onSearch,
          ),
        ),
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            children: categoryFilterChips(
              context: context,
              selected: _catFilter,
              onSelect: (r) {
                if (mounted) {
                  setState(() => _catFilter = r);
                }
              },
            ),
          ),
        ),
        // شمارندهٔ نتایج — پاسخ فوری به کاربر دربارهٔ شمار و دلیلِ فهرست فعلی
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 16, end: 16, bottom: 4),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              '${toFa(list.length)} شخصیت'
              '${_catFilter != kAllCategoriesLabel ? ' در ${kCharacterCategories[_catFilter] ?? _catFilter}' : ''}'
              '${_query.trim().isNotEmpty ? ' برای «${_query.trim()}»' : ''}',
              style: TextStyle(
                fontSize: 11.5,
                color: Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: 0.6),
              ),
            ),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const Center(
                  child: Text('شخصیتی یافت نشد',
                      style: TextStyle(color: Colors.grey)))
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: list.length,
                  itemBuilder: (context, index) {
                    final c = list[index];
                    return Card(
                      elevation: 1.5,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                            color: accent.withValues(alpha: 0.18)),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        leading: CircleAvatar(
                          backgroundColor: accent.withValues(alpha: 0.14),
                          child: Text(
                            c.name.substring(0, 1),
                            style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                        title: Text(c.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 15)),
                        subtitle: Text(
                            '${c.role} • ${c.era}'
                            '${c.aka.isNotEmpty ? ' • ${c.aka}' : ''}',
                            style: const TextStyle(
                                fontSize: 11.5, color: Colors.grey)),
                        trailing: const Icon(Icons.arrow_forward_ios,
                            size: 14, color: Colors.grey),
                        onTap: () => _openCharacter(c),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ───────────────── تب شجره‌نامه — نسخهٔ درختی پیشرفته (دانشنامهٔ v1.2) ─────────────────
  //
  // هر دودمان یک درخت واقعی است: خطوط راهنمای اتصال، رنگ هویتی هر نقش،
  // نشانِ شمار ذکرِ بیت، چیپ همسر/مادر/فرزندِ دودمان دیگر، یادداشت پژوهشی
  // و بازوبستن شاخه‌ها. ضربه روی هر نود، صفحهٔ کامل شخصیت را باز می‌کند.

  static const double _kTreeCol = 18.0; // عرض هر ستون تورفتگی درخت

  Widget _buildFamilies() {
    final g = _gene;
    if (g == null) {
      return Center(
        child: _geneFailed
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('بارگذاری شجره‌نامه ناموفق بود',
                      style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('تلاش مجدد'),
                  ),
                ],
              )
            : const CircularProgressIndicator(color: Colors.amberAccent),
      );
    }
    if (g.dynasties.isEmpty) {
      return const Center(
          child: Text('شجره‌نامه‌ای ثبت نشده است',
              style: TextStyle(color: Colors.grey)));
    }
    final d = _data;
    final dyn =
        g.dynasties[_dynIdx.clamp(0, g.dynasties.length - 1).toInt()];
    final totalMembers =
        g.dynasties.fold<int>(0, (s, x) => s + x.members.length);
    final totalMentions = g.dynasties.fold<int>(0,
        (s, x) => s + x.members.fold<int>(0, (a, m) => a + m.mentionCount));
    return Column(
      children: [
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            children: [
              for (int i = 0; i < g.dynasties.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(
                      g.dynasties[i].title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: i == _dynIdx
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: i == _dynIdx
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.72),
                      ),
                    ),
                    selected: i == _dynIdx,
                    showCheckmark: false,
                    onSelected: (_) {
                      if (mounted) {
                        setState(() {
                          _dynIdx = i;
                          _collapsed.clear();
                        });
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
            children: [
              _dynastyHeader(dyn),
              ..._dynastyTree(dyn, d),
              const SizedBox(height: 18),
              Center(
                child: Text(
                  'شجره‌نامهٔ پژوهشی شاهنامه — ${toFa(totalMembers)} عضو در '
                  '${toFa(g.dynasties.length)} دودمان • مجموع ${toFa(totalMentions)} ذکرِ بیت',
                  style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.55)),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dynastyHeader(DynastyInfo dyn) {
    final idsInDyn = {for (final m in dyn.members) m.id};
    final roots = dyn.members
        .where((m) => m.father == null || !idsInDyn.contains(m.father))
        .length;
    final dynMentions =
        dyn.members.fold<int>(0, (s, m) => s + m.mentionCount);
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(dyn.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16)),
              ),
              TextButton.icon(
                onPressed: () {
                  if (mounted) setState(() => _collapsed.clear());
                },
                icon: const Icon(Icons.unfold_more, size: 16),
                label:
                    const Text('بازکردن همه', style: TextStyle(fontSize: 11)),
              ),
              TextButton.icon(
                onPressed: () {
                  if (mounted) {
                    setState(() =>
                        _collapsed.addAll({for (final m in dyn.members) m.id}));
                  }
                },
                icon: const Icon(Icons.unfold_less, size: 16),
                label: const Text('بستن همه', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          if (dyn.description.isNotEmpty)
            Text(dyn.description,
                style: TextStyle(
                    fontSize: 12,
                    height: 1.7,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.75))),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _statPill('${toFa(dyn.members.length)} عضو'),
              _statPill('${toFa(roots)} ریشه'),
              _statPill('${toFa(dynMentions)} ذکر بیت'),
              if (dyn.era.isNotEmpty) _statPill(dyn.era),
            ],
          ),
          const SizedBox(height: 6),
          // راهنمای نمایش منبع و اطمینان روابط — مکمل فیلد conf در genealogy.json
          Text(
            '● رابطهٔ صریح درون دودمان در منابع پژوهشی    '
            '◐ پیوند بین‌دودمانی یا برآورد پژوهش',
            style: TextStyle(
                fontSize: 10.5,
                color: Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: 0.5)),
          ),
        ],
      ),
    );
  }

  Widget _statPill(String label) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 11, color: accent, fontWeight: FontWeight.w600)),
    );
  }

  List<Widget> _dynastyTree(DynastyInfo dyn, EncyclopediaData? d) {
    final ids = {for (final m in dyn.members) m.id: m};
    final childMap = <String, List<GenealogyMember>>{};
    final roots = <GenealogyMember>[];
    for (final m in dyn.members) {
      // پدر در اولویت است؛ اگر در همین دودمان موجود نباشد، شاخهٔ مادر
      // ساخته می‌شود تا فرزندانِ بی‌پدرِ درون‌دودمانی، بی‌ریشه نمانند.
      final parentId = (m.father != null && ids.containsKey(m.father))
          ? m.father
          : ((m.mother != null && ids.containsKey(m.mother)) ? m.mother : null);
      if (parentId != null) {
        childMap.putIfAbsent(parentId, () => []).add(m);
      } else {
        roots.add(m);
      }
    }
    if (roots.isEmpty) {
      return [const Text('—', style: TextStyle(color: Colors.grey))];
    }
    final out = <Widget>[];
    for (int i = 0; i < roots.length; i++) {
      _emitTreeNode(out, roots[i], 0, i == roots.length - 1, const <bool>[],
          childMap, ids, d, <String>{});
    }
    return out;
  }

  /// رندر بازگشتی نودها؛ anc[i] یعنی «نیای سطح i+1 شاخهٔ بعدی هم دارد»
  /// و ستون راهنمای تمام‌قدِ همان سطح را می‌کشد.
  void _emitTreeNode(
      List<Widget> out,
      GenealogyMember m,
      int depth,
      bool last,
      List<bool> anc,
      Map<String, List<GenealogyMember>> childMap,
      Map<String, GenealogyMember> ids,
      EncyclopediaData? d,
      Set<String> visited) {
    if (!visited.add(m.id)) return; // چرخه/ارجاع تکراری را متوقف کن تا درخت بی‌نهایت نشود.
    out.add(_treeRow(m, depth, last, anc, ids, d));
    if (_collapsed.contains(m.id)) return;
    final kids = childMap[m.id] ?? const <GenealogyMember>[];
    final childAnc = [...anc, !last];
    for (int i = 0; i < kids.length; i++) {
      _emitTreeNode(out, kids[i], depth + 1, i == kids.length - 1, childAnc,
          childMap, ids, d, visited);
    }
  }

  Widget _treeRow(GenealogyMember m, int depth, bool last, List<bool> anc,
      Map<String, GenealogyMember> ids, EncyclopediaData? d) {
    final lineColor =
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.22);
    final card =
        _treeNodeCard(m, ids, d, isRoot: depth == 0);
    if (depth == 0) return card;
    return Stack(
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _TreeGuidesPainter(
                depth: depth, last: last, anc: anc, color: lineColor),
          ),
        ),
        Padding(
          padding: EdgeInsetsDirectional.only(start: depth * _kTreeCol),
          child: card,
        ),
      ],
    );
  }

  Widget _treeNodeCard(GenealogyMember m, Map<String, GenealogyMember> ids,
      EncyclopediaData? d,
      {required bool isRoot}) {
    final c = genealogyRoleColor(m.roleCat);
    // فرزند از پدر یا مادر — شاخهٔ مادری هم دکمهٔ بازوبند دارد.
    final hasKids = ids.values.any((x) => x.father == m.id || x.mother == m.id);
    final collapsed = _collapsed.contains(m.id);
    final target = d?.byId(m.id);
    final spouses = m.spouses
        .map((id) => ids[id]?.name ?? d?.byId(id)?.name)
        .whereType<String>()
        .toList();
    // mother فیلد nullable است؛ برای promoteشدن در جریان null-safety
    // باید در متغیر محلی گرفته شود (فیلد کلاس promote نمی‌شود).
    final String? motherId = m.mother;
    final mother = motherId != null
        ? (ids[motherId]?.name ?? d?.byId(motherId)?.name)
        : null;
    final outerKids = m.children
        .where((id) => !ids.containsKey(id))
        .map((id) => d?.byId(id)?.name)
        .whereType<String>()
        .toList();
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Container(
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: c.withValues(alpha: 0.38)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: target != null ? () => _openCharacter(target) : null,
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: c.withValues(alpha: 0.16),
                  child: Text(
                    m.name.substring(0, 1),
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: c),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              m.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: c),
                            ),
                          ),
                          if (hasKids)
                            InkWell(
                              onTap: () {
                                if (mounted) {
                                  setState(() {
                                    if (collapsed) {
                                      _collapsed.remove(m.id);
                                    } else {
                                      _collapsed.add(m.id);
                                    }
                                  });
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: Icon(
                                  collapsed
                                      ? Icons.expand_more
                                      : Icons.expand_less,
                                  size: 18,
                                  color: onSurface.withValues(alpha: 0.6),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (m.roleText.isNotEmpty && m.roleText != m.roleCat)
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Text(
                            m.roleText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 11,
                                color: onSurface.withValues(alpha: 0.6)),
                          ),
                        ),
                      if (m.notes.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            m.notes,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 10.5,
                                height: 1.5,
                                fontStyle: FontStyle.italic,
                                color: onSurface.withValues(alpha: 0.5)),
                          ),
                        ),
                      if (m.mentionCount > 0 ||
                          spouses.isNotEmpty ||
                          mother != null ||
                          outerKids.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(
                            spacing: 5,
                            runSpacing: 3,
                            children: [
                              if (m.mentionCount > 0)
                                _miniPill(
                                    '${toFa(m.mentionCount)} ذکر در ${toFa(m.poemCount)} شعر',
                                    c,
                                    icon: Icons.auto_stories),
                              if (mother != null)
                                _miniPill(
                                    'مادر: $mother${_confMark(m.conf['mother'])}',
                                    const Color(0xFF7C3AED),
                                    icon: Icons.female),
                              for (final sname in spouses.take(3))
                                _miniPill(
                                    'همسر: $sname${_confMark(m.conf['spouses'])}',
                                    const Color(0xFFDB2777),
                                    icon: Icons.favorite_border),
                              for (final kname in outerKids.take(3))
                                _miniPill(
                                    'فرزند: $kname${_confMark(m.conf['children'])}',
                                    const Color(0xFF0E7490),
                                    icon: Icons.child_care),
                              if (outerKids.length > 3)
                                _miniPill('+${toFa(outerKids.length - 3)}',
                                    const Color(0xFF0E7490)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// پسوند نشانگر اطمینان روی قرص‌های رابطه:
  /// ● رابطهٔ صریح درون دودمان در منابع پژوهشی، ◐ پیوند بین‌دودمانی/برآوردی.
  String _confMark(String? level) {
    if (level == null) return '';
    return level == 'بالا' ? ' ●' : ' ◐';
  }

  Widget _miniPill(String label, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 3),
          ],
          Text(label,
              style: TextStyle(
                  fontSize: 10, color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildPlaces() {
    final d = _data;
    if (d == null) return const SizedBox.shrink();
    if (d.places.isEmpty) {
      return const Center(
          child: Text('مکانی ثبت نشده است',
              style: TextStyle(color: Colors.grey)));
    }
    final accent = Theme.of(context).colorScheme.primary;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: d.places
          .map((p) => Card(
                elevation: 1.5,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.place, size: 18, color: accent),
                          const SizedBox(width: 8),
                          Text(p.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(p.desc,
                          style: const TextStyle(
                              fontSize: 12.5, height: 1.7)),
                      if (p.charIds.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: p.charIds.map((id) {
                            final c = d.byId(id);
                            if (c == null) return const SizedBox.shrink();
                            return ActionChip(
                              label: Text(c.name,
                                  style: const TextStyle(fontSize: 12)),
                              onPressed: () => _openCharacter(c),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              ))
          .toList(),
    );
  }

  Widget _buildTimeline() {
    final d = _data;
    if (d == null) return const SizedBox.shrink();
    if (d.timeline.isEmpty) {
      return const Center(
          child: Text('خط زمانی ثبت نشده است',
              style: TextStyle(color: Colors.grey)));
    }
    final accent = Theme.of(context).colorScheme.primary;
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: d.timeline.length,
      itemBuilder: (context, index) {
        final t = d.timeline[index];
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration:
                        BoxDecoration(color: accent, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Text(toFa(index + 1),
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.onPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.bold)),
                  ),
                  if (index < d.timeline.length - 1)
                    Expanded(
                      child: Container(width: 2, color: accent),
                    ),
                ],
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                      start: 10, bottom: 12),
                  child: Card(
                    elevation: 1.5,
                    margin: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.title,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14)),
                          const SizedBox(height: 5),
                          Text(t.desc,
                              style: const TextStyle(
                                  fontSize: 12.5, height: 1.7)),
                          if (t.kings.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: t.kings.map((id) {
                                final c = d.byId(id);
                                if (c == null) {
                                  return const SizedBox.shrink();
                                }
                                return ActionChip(
                                  label: Text(c.name,
                                      style: const TextStyle(
                                          fontSize: 12)),
                                  onPressed: () => _openCharacter(c),
                                );
                              }).toList(),
                            ),
                          ],
                          if (t.catIds.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: t.catIds.map((cid) {
                                StorySection? story;
                                for (final s in widget.stories) {
                                  if (s.catId == cid) {
                                    story = s;
                                    break;
                                  }
                                }
                                if (story == null) {
                                  return const SizedBox.shrink();
                                }
                                return ActionChip(
                                  avatar: Icon(Icons.auto_stories,
                                      size: 14, color: accent),
                                  label: Text(story.title,
                                      style:
                                          const TextStyle(fontSize: 12)),
                                  onPressed: () =>
                                      widget.onOpenStory(story!),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// صفحه شخصیت: شرح، شجره‌نامه، پیوندها، مکان‌ها، داستان‌ها و ابیات مرتبط
// ---------------------------------------------------------------------------
class CharacterDetailScreen extends StatefulWidget {
  final CharacterInfo character;
  final EncyclopediaData data;
  final List<StorySection> stories;
  final void Function(StorySection story) onOpenStory;
  final void Function(StorySection story, int episodeIndex, int verseIndex)
      onOpenVerse;

  const CharacterDetailScreen({
    super.key,
    required this.character,
    required this.data,
    required this.stories,
    required this.onOpenStory,
    required this.onOpenVerse,
  });

  @override
  State<CharacterDetailScreen> createState() => _CharacterDetailScreenState();
}

class _CharacterDetailScreenState extends State<CharacterDetailScreen> {
  List<VerseMatch>? _matches;
  MentionsIndex? _mentionsIdx;
  MentionEntity? _mentions;
  GenealogyData? _gene; // برای برچسب‌های هم‌تبار در بخش خانواده

  @override
  void initState() {
    super.initState();
    CharacterVerseSearch.search(
      character: widget.character,
      stories: widget.stories,
    ).then((res) {
      if (mounted) setState(() => _matches = res);
    }).catchError((Object _) {
      if (mounted) setState(() => _matches = const <VerseMatch>[]);
    });
    // نمایهٔ ذکر پژوهشی — سبک و کش‌شده؛ نبودش بی‌سروصدا نادیده گرفته می‌شود.
    MentionsIndex.load().then((m) {
      if (mounted) {
        setState(() {
          _mentionsIdx = m;
          // جست‌وجو با شناسه؛ در نبود آن، با نام نرمال‌شده — برای هرگونه
          // ناهماهنگی کلید بین نمایه و characters.json.
          _mentions = m.byId(widget.character.id) ??
              m.byName(widget.character.name);
        });
      }
    }).catchError((Object _) {
      if (mounted) {
        setState(() {
          _mentionsIdx = null;
          _mentions = null;
        });
      }
    });
    // شجره‌نامه برای برچسب‌های هم‌تبار — سبک و کش‌شده؛ نبودش بی‌صدا نادیده می‌ماند.
    GenealogyData.load().then((g) {
      if (mounted) setState(() => _gene = g);
    }).catchError((Object _) {});
  }

  void _openCharacter(CharacterInfo c) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CharacterDetailScreen(
          character: c,
          data: widget.data,
          stories: widget.stories,
          onOpenStory: widget.onOpenStory,
          onOpenVerse: widget.onOpenVerse,
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    if (children.isEmpty) return const SizedBox.shrink();
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 16,
                color: accent,
                margin: const EdgeInsetsDirectional.only(end: 8),
              ),
              Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: accent)),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  Widget _charChip(String id, {String? prefix}) {
    final c = widget.data.byId(id);
    if (c == null) return const SizedBox.shrink();
    return ActionChip(
      label: Text(
          prefix != null ? '$prefix: ${c.name}' : c.name,
          style: const TextStyle(fontSize: 12.5)),
      onPressed: () => _openCharacter(c),
    );
  }

  /// هم‌تبارها — برادران/خواهران با همان پدر یا مادر در شجره‌نامه؛
  /// روابط خانوادگیِ صفحهٔ شخصیت را کامل می‌کند (بستهٔ ۱).
  List<Widget> _siblingChips() {
    final g = _gene;
    if (g == null) return const <Widget>[];
    for (final dyn in g.dynasties) {
      final same =
          dyn.members.where((m) => m.id == widget.character.id).toList();
      if (same.isEmpty) continue;
      final m = same.first;
      final siblingIds = <String>{
        for (final x in dyn.members)
          if (x.id != m.id &&
              ((m.father != null && x.father == m.father) ||
                  (m.mother != null && x.mother == m.mother)))
            x.id,
      };
      return <Widget>[
        for (final id in siblingIds)
          if (widget.data.byId(id) != null) _charChip(id, prefix: 'هم‌تبار'),
      ];
    }
    return const <Widget>[];
  }

  Widget _relTile(CharRel r) {
    final c = widget.data.byId(r.id);
    if (c == null) return const SizedBox.shrink();
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.link, size: 18),
      title: Text(c.name,
          style: const TextStyle(
              fontSize: 14, fontWeight: FontWeight.w600)),
      subtitle: Text(r.rel, style: const TextStyle(fontSize: 12)),
      onTap: () => _openCharacter(c),
    );
  }

  Widget _storyTile(StorySection s) {
    final theme = Theme.of(context);
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        dense: true,
        leading: Icon(Icons.auto_stories,
            size: 18, color: theme.colorScheme.primary),
        title: Text(s.title,
            style: const TextStyle(
                fontSize: 13.5, fontWeight: FontWeight.bold)),
        subtitle: Text(
            '${toFa(s.episodes.length)} بخش و ${toFa(s.episodes.fold<int>(0, (sum, e) => sum + e.verses.length))} بیت',
            style: const TextStyle(fontSize: 11.5)),
        trailing: const Icon(Icons.arrow_forward_ios, size: 12),
        onTap: () => widget.onOpenStory(s),
      ),
    );
  }

  Widget _verseTile(VerseMatch m) {
    final theme = Theme.of(context);
    final epIdx = m.story.episodes
        .indexWhere((e) => e.id == m.episode.id);
    final verseIdx = m.episode.verses
        .indexWhere((v) => v.coupletIndex == m.verse.coupletIndex);
    // شمارهٔ پیوستهٔ بیت در طول داستان — هماهنگ با صفحهٔ خواندن
    int verseOffset = 0;
    for (int i = 0; i < epIdx && i < m.story.episodes.length; i++) {
      verseOffset += m.story.episodes[i].verses.length;
    }
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        dense: true,
        leading: Icon(Icons.format_quote,
            size: 18, color: theme.colorScheme.primary),
        title: Text(m.verse.fullText,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, height: 1.7)),
        subtitle: Text(
            '${m.story.title} — ${m.episode.title} (بیت ${toFa(verseOffset + m.number)})',
            style: const TextStyle(fontSize: 11.5)),
        onTap: (epIdx >= 0 && verseIdx >= 0)
            ? () => widget.onOpenVerse(m.story, epIdx, verseIdx)
            : null,
      ),
    );
  }

  /// گشودن داستان در نخستین بیتی که واریانت‌های نام در آن آمده است —
  /// با این کار خواننده مستقیم به محل ذکر می‌رسد، نه صرفاً آغاز داستان.
  void _openMentionStory(StorySection story, List<MentionRow> rows) {
    final surfaces = <String>{
      for (final v in _mentions?.variants ?? const <MentionVariant>[])
        normalizePersianSearch(v.surface),
      normalizePersianSearch(widget.character.name),
      ...widget.character.aliases.map(normalizePersianSearch),
    }.where((s) => s.isNotEmpty).toList();
    for (final row in rows) {
      final epIdx = story.episodes.indexWhere((e) => e.id == row.poemId);
      if (epIdx < 0) continue;
      final ep = story.episodes[epIdx];
      for (int v = 0; v < ep.verses.length; v++) {
        final hay = ep.verses[v].normalizedText;
        for (final s in surfaces) {
          final needle = s.contains(' ') ? s : ' $s ';
          if (hay.contains(needle)) {
            widget.onOpenVerse(story, epIdx, v);
            return;
          }
        }
      }
    }
    // بیتِ حاوی نام پیدا نشد (دادهٔ قدیمی یا تفاوت جزئی متن) — آغاز داستان
    widget.onOpenStory(story);
  }

  Widget _mentionTile(String title, String subtitle, VoidCallback? onTap) {
    final theme = Theme.of(context);
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        dense: true,
        enabled: onTap != null,
        leading: Icon(Icons.query_stats,
            size: 18,
            color: onTap != null
                ? theme.colorScheme.primary
                : theme.disabledColor),
        title: Text(title,
            style: const TextStyle(
                fontSize: 13.5, fontWeight: FontWeight.bold)),
        subtitle:
            Text(subtitle, style: const TextStyle(fontSize: 11.5)),
        trailing: onTap != null
            ? const Icon(Icons.arrow_forward_ios, size: 12)
            : null,
        onTap: onTap,
      ),
    );
  }

  /// بخش «ذکرِ نام در متن» — آمار دقیق پژوهش + پیوند به داستان‌ها.
  List<Widget> _mentionSectionChildren() {
    final m = _mentions;
    if (m == null) return const [];
    final children = <Widget>[];
    final onSurface = Theme.of(context).colorScheme.onSurface;

    // کارت آمار کلی + واریانت‌های املا
    final distinctCats = m.rows.map((r) => r.catId).toSet().length;
    children.add(Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color:
                Theme.of(context).colorScheme.primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${toFa(m.total)} بار ذکرِ نام در ${toFa(m.poems)} بیت'
            '${distinctCats > 0 ? ' از ${toFa(distinctCats)} بخش داستان' : ''}',
            style: const TextStyle(
                fontSize: 13.5, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'تطبیق دقیق توکن روی متن کامل ${toFa(49610)} بیت گنجور —'
            ' شامل واریانت‌های املا',
            style: TextStyle(
                fontSize: 10.5,
                color: onSurface.withValues(alpha: 0.6)),
          ),
          if (m.variants.length > 1) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (final v in m.variants.take(6))
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${v.surface}: ${toFa(v.count)}',
                      style: TextStyle(
                          fontSize: 10.5,
                          color:
                              Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    ));

    // گروه‌بندی ردیف‌ها بر اساس بخش داستان (مرتب بر اساس بیشترین ذکر)
    final byCat = <int, List<MentionRow>>{};
    for (final r in m.rows) {
      byCat.putIfAbsent(r.catId, () => []).add(r);
    }
    StorySection? storyOf(int catId) {
      for (final s in widget.stories) {
        if (s.catId == catId) return s;
      }
      return null;
    }

    final catsSorted = byCat.keys.toList()
      ..sort((a, b) {
        final sa = byCat[a]!.fold<int>(0, (s, r) => s + r.count);
        final sb = byCat[b]!.fold<int>(0, (s, r) => s + r.count);
        final cmp = sb - sa;
        if (cmp != 0) return cmp;
        return a - b;
      });
    for (final catId in catsSorted) {
      final rows = byCat[catId]!;
      final sum = rows.fold<int>(0, (s, r) => s + r.count);
      final story = storyOf(catId);
      final catTitle = _mentionsIdx?.cats[catId] ?? 'بخش ${toFa(catId)}';
      if (story != null) {
        final epsWithRows = rows
            .where((r) => story.episodes.any((e) => e.id == r.poemId))
            .length;
        children.add(_mentionTile(
          story.title,
          '$catTitle • ${toFa(sum)} ذکر در ${toFa(rows.length)} بیت'
          ' از ${toFa(epsWithRows)} بخش',
          () => _openMentionStory(story, rows),
        ));
      } else {
        // بخشی که در اپ به‌صورت داستان مستقل نیست — فقط نمایش آمار
        children.add(_mentionTile(
          catTitle,
          '${toFa(sum)} ذکر در ${toFa(rows.length)} بیت',
          null,
        ));
      }
    }
    return children;
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final c = widget.character;

    final genealogy = <Widget>[
      if (c.father != null) _charChip(c.father!, prefix: 'پدر'),
      if (c.mother != null) _charChip(c.mother!, prefix: 'مادر'),
      ...c.spouses.map((id) => _charChip(id, prefix: 'همسر')),
      ...c.children.map((id) => _charChip(id, prefix: 'فرزند')),
      ..._siblingChips(),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(c.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(c.name,
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: accent)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(c.role,
                          style: TextStyle(
                              fontSize: 12,
                              color: accent,
                              fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                if (c.aka.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(c.aka,
                      style: const TextStyle(
                          fontSize: 12.5, color: Colors.grey)),
                ],
                const SizedBox(height: 10),
                Text(c.desc,
                    style: const TextStyle(fontSize: 14, height: 1.9)),
                const SizedBox(height: 6),
                Text('دوره: ${c.era}',
                    style: const TextStyle(
                        fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _section('شجره‌نامه و خانواده', [Wrap(spacing: 6, runSpacing: 6, children: genealogy)]),
          _section('پیوندها', c.rel.map(_relTile).toList()),
          _section(
            'مکان‌های مرتبط',
            [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: c.places.map((id) {
                  final p = widget.data.places
                      .where((x) => x.id == id)
                      .toList();
                  if (p.isEmpty) return const SizedBox.shrink();
                  return Chip(
                    avatar: const Icon(Icons.place, size: 14),
                    label: Text(p.first.name,
                        style: const TextStyle(fontSize: 12.5)),
                  );
                }).toList(),
              )
            ],
          ),
          _section(
            'داستان‌های مرتبط',
            c.storyCats.map((cid) {
              StorySection? s;
              for (final st in widget.stories) {
                if (st.catId == cid) {
                  s = st;
                  break;
                }
              }
              if (s == null) return const SizedBox.shrink();
              return _storyTile(s);
            }).toList(),
          ),
          _section('ذکرِ نام در متن — پژوهش گنجور', _mentionSectionChildren()),
          _section(
            'ابیات مرتبط با ${c.name}',
            [
              if (_matches == null)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_matches!.isEmpty)
                const Text('بیتی با نام این شخصیت در متن یافت نشد.',
                    style: TextStyle(fontSize: 13, color: Colors.grey))
              else
                ..._matches!.map(_verseTile),
            ],
          ),
        ],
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
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: accent)),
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
          const SizedBox(height: 14),
          const Text(
            'تجربهٔ مطالعهٔ حرفه‌ای: نشان‌گذاری بیت با نگه‌داشتن انگشت، یادداشت شخصی، '
            'برجسته‌سازی ابیات، تاریخچهٔ مطالعه و بازگشت دقیق به آخرین بیت؛ '
            'دانشنامهٔ شخصیت‌ها با شجره‌نامه، مکان‌ها، خط زمانی و ابیات مرتبط؛ '
            'مطالعهٔ تمام‌صفحه و تنظیمات پیشرفتهٔ قلم و فاصلهٔ مصراع‌ها.',
            style: TextStyle(fontSize: 13.5, height: 1.9),
          ),
          const SizedBox(height: 20),
          const Text('منابع داده',
              style:
                  TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
                'پشتیبان واژه‌نامه برای واژه‌هایی که در دهخدا نیامده است'),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () => _openLink(
                context, 'https://github.com/ham3da/moein-dictionary-free'),
          ),
          ListTile(
            leading: const Icon(Icons.font_download),
            title: const Text('فونت وزیرمتن'),
            subtitle: const Text('قلم نمایش متن — با مجوز آزاد OFL'),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () => _openLink(
                context, 'https://github.com/rastikerdar/vazirmatn'),
          ),
          const SizedBox(height: 12),
          const Text(
            'یادداشت شفافیت: بخشی از شرح بیت‌ها در گنجور به‌کمک هوش مصنوعی تولید و '
            'با برچسب «هوش مصنوعی» منتشر شده است؛ این شرح‌ها مرجع قطعی نیستند و '
            'برای مطالعه عمیق‌تر به شرح‌های چاپی شاهنامه (تصحیح خالقی مطلق) رجوع کنید.',
            style: TextStyle(
                fontSize: 12.5, height: 1.8, color: Colors.grey),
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
