// ============================================================================
// شاهنامه نسخه ۵ — قواعد رسمیِ تطبیق ارجاع داستان مکان‌های نقشه با داستان‌ها
// منبع واحد برای تست: هر ارجاع داستان باید با شناسهٔ ثابت گنجور (catId)
// گره بخورد؛ تطبیق اسمی فقط پشتیبانِ داده‌های قدیمی است و هرگز مبهم نمی‌ماند.
// (شیت داستان‌های shahnameh5_map.dart همین اولویت را اجرا می‌کند و
// تست مسیر واقعی کاربر، رفتار واقعی ویجت را سرتاسری می‌سنجد.)
// ============================================================================
import 'main.dart';

/// یک ارجاع داستان در دادهٔ مکان‌ها: عنوان توصیفی + شناسه‌های ثابت گنجور.
class PlaceStoryRef {
  final String title;
  final List<int> catIds;

  const PlaceStoryRef({required this.title, this.catIds = const []});

  factory PlaceStoryRef.fromJson(Map<String, dynamic> j) => PlaceStoryRef(
        title: (j['t'] ?? j['title'] ?? j['name'] ?? '')?.toString() ?? '',
        catIds: ((j['cats'] as List?) ?? (j['catIds'] as List?) ?? const [])
            .map((e) => int.tryParse('$e') ?? -1)
            .where((e) => e > 0)
            .toList(),
      );
}

/// تجزیهٔ ارجاع‌های داستان یک مکان از دادهٔ خام map_places.json.
List<PlaceStoryRef> parsePlaceStoryRefs(Map<String, dynamic> place) {
  return ((place['stories'] as List?) ?? const [])
      .whereType<Map>()
      .map((e) => PlaceStoryRef.fromJson(Map<String, dynamic>.from(e)))
      .toList();
}

/// گره‌زدن یک ارجاع به داستان واقعی شاهنامه.
/// اولویت: ۱) شناسهٔ ثابت گنجور (catId) ۲) عنوان دقیقِ نرمال‌شده
/// ۳) تطبیق جزئیِ فقط‌درصورت‌یکتا (اگر بیش از یکی باشد، هیچ —
/// تا تطبیق اشتباهِ بی‌صدا رخ ندهد).
StorySection? resolveMapStoryRef(
    PlaceStoryRef ref, List<StorySection> stories) {
  // ۱) شناسهٔ ثابت گنجور
  for (final catId in ref.catIds) {
    for (final s in stories) {
      if (s.catId == catId) return s;
    }
  }
  final needle = normalizePersianSearch(ref.title);
  if (needle.isEmpty) return null;
  // ۲) عنوان دقیق
  for (final s in stories) {
    if (normalizePersianSearch(s.title) == needle) return s;
  }
  // ۳) تطبیق جزئیِ یکتا
  StorySection? unique;
  for (final s in stories) {
    final hay = normalizePersianSearch(s.title);
    if (hay.contains(needle) || needle.contains(hay)) {
      if (unique != null) return null; // مبهم — پس هیچ
      unique = s;
    }
  }
  return unique;
}
