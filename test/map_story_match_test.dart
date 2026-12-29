import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shahnameh_app/main.dart';
import 'package:shahnameh_app/map_story_ref.dart';

/// تست تطبیق داستان‌های نقشه: هر ارجاع داستان هر مکان باید با شناسهٔ ثابت
/// گنجور (catId) دقیقاً به یک داستان واقعی شاهنامه گره بخورد —
/// نه تطبیقِ شکنندهٔ «شامل بودن نام».
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  bool storyDataAvailable = true;

  setUpAll(() async {
    try {
      await rootBundle.loadString('assets/shahnameh.json');
    } catch (_) {
      // داده‌های گنجور فقط در CI ساخته می‌شوند.
      storyDataAvailable = false;
    }
  });

  Future<List<StorySection>> loadStories() async {
    final str = await rootBundle.loadString('assets/shahnameh.json');
    final list = json.decode(str) as List;
    return list
        .whereType<Map>()
        .map((e) => StorySection.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<List<Map<String, dynamic>>> loadPlaces() async {
    final str = await rootBundle.loadString('assets/map_places.json');
    final raw = json.decode(str) as Map<String, dynamic>;
    return ((raw['places'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  test('هر مکانِ نقشه ارجاع داستان دارد و هر ارجاع دقیقاً یک داستان است',
      () async {
    final places = await loadPlaces();
    expect(places, isNotEmpty);

    if (!storyDataAvailable) return; // گره‌زدن فقط با دادهٔ گنجور معنا دارد

    final stories = await loadStories();
    expect(stories, isNotEmpty);

    for (final place in places) {
      final refs = parsePlaceStoryRefs(place);
      final isResearch =
          (place['source']?.toString() ?? '') == 'research_v2';
      if (isResearch) {
        // مکان‌های تازهٔ بستهٔ پژوهشی: اگر در متن هرگز نامی از مکان نیامده
        // باشد، ارجاعی ندارد؛ اما هر ارجاعِ موجود باید دقیق گره بخورد.
        for (final ref in refs) {
          expect(ref.catIds, isNotEmpty,
              reason: '«${ref.title}» در «${place['id']}» catId ندارد');
          final resolved = resolveMapStoryRef(ref, stories);
          expect(resolved, isNotNull,
              reason: '«${ref.title}» در «${place['id']}» به هیچ داستانی وصل نشد');
          expect(ref.catIds, contains(resolved!.catId),
              reason: '«${ref.title}» در «${place['id']}» به دستهٔ نادرستی وصل شد');
        }
        continue;
      }
      expect(refs, isNotEmpty,
          reason: 'مکان «${place['id']}» هیچ ارجاع داستانی ندارد');
      for (final ref in refs) {
        expect(ref.catIds, isNotEmpty,
            reason: '«${ref.title}» در «${place['id']}» شناسهٔ ثابت catId ندارد');
        final resolved = resolveMapStoryRef(ref, stories);
        expect(resolved, isNotNull,
            reason: '«${ref.title}» در «${place['id']}» به هیچ داستانی وصل نشد');
        expect(ref.catIds, contains(resolved!.catId),
            reason: '«${ref.title}» در «${place['id']}» به دستهٔ نادرستی وصل شد');
      }
    }
  });

  test('شناسه‌های تخت storyCats با ارجاع‌های تو در تو هماهنگ‌اند', () async {
    final places = await loadPlaces();
    for (final place in places) {
      final nested = <int>{};
      for (final r in (place['stories'] as List?) ?? const []) {
        if (r is Map) {
          for (final c in (r['cats'] as List?) ?? const []) {
            final v = int.tryParse('$c');
            if (v != null && v > 0) nested.add(v);
          }
        }
      }
      final flat = ((place['storyCats'] as List?) ?? const [])
          .map((e) => int.tryParse('$e') ?? -1)
          .where((e) => e > 0)
          .toSet();
      expect(flat, nested,
          reason: 'مکان «${place['id']}»: storyCats با ارجاع‌ها یکی نیست');
    }
  });

  test('هر مکان، سرزمین و نقطهٔ مسیر، مختصات واقعی زمین (WGS84) دارد',
      () async {
    final str = await rootBundle.loadString('assets/map_places.json');
    final raw = json.decode(str) as Map<String, dynamic>;

    double latOf(Map<String, dynamic> j, String who) {
      final v = j['lat'];
      expect(v, isA<num>(), reason: '$who: کلید lat ندارند');
      return (v as num).toDouble();
    }

    double lngOf(Map<String, dynamic> j, String who) {
      final v = j['lng'];
      expect(v, isA<num>(), reason: '$who: کلید lng ندارند');
      return (v as num).toDouble();
    }

    void expectInIranRegion(double lat, double lng, String who) {
      // پهنهٔ ایران بزرگ و همسایه‌ها: آناتولی تا هند، خوارزم تا خلیج فارس
      expect(lat, greaterThan(10.0), reason: '$who: lat نادرست');
      expect(lat, lessThan(55.0), reason: '$who: lat نادرست');
      expect(lng, greaterThan(30.0), reason: '$who: lng نادرست');
      expect(lng, lessThan(85.0), reason: '$who: lng نادرست');
    }

    // مکان‌های خارج از پهنهٔ ایران بزرگ که خودِ شاهنامه نام می‌برد —
    // اطلس جهانی است و این چهار مورد مختصات واقعی دارند؛ در گارد داخل
    // پهنه نمی‌گنجند ولی بازهٔ جهان‌گیریشان همچنان کنترل می‌شود.
    const outOfRegion = {
      'andalus', // اسپانیا
      'rum', // روم (قسطنطنیه)
      'china_chin', // چین و ماچین
      'barbaristan', // سواحل سند و هند
    };

    for (final p in (raw['places'] as List?) ?? const []) {
      final place = Map<String, dynamic>.from(p as Map);
      final lat = latOf(place, 'مکان ${place['id']}');
      final lng = lngOf(place, 'مکان ${place['id']}');
      if (outOfRegion.contains(place['id'])) {
        expect(lat, inInclusiveRange(-45.0, 70.0),
            reason: 'مکان ${place['id']}: lat بیرون از بازهٔ جهان');
        expect(lng, inInclusiveRange(-15.0, 140.0),
            reason: 'مکان ${place['id']}: lng بیرون از بازهٔ جهان');
        continue;
      }
      expectInIranRegion(lat, lng, 'مکان ${place['id']}');
    }

    for (final r in (raw['regions'] as List?) ?? const []) {
      final region = Map<String, dynamic>.from(r as Map);
      final lat = latOf(region, 'سرزمین ${region['id']}');
      final lng = lngOf(region, 'سرزمین ${region['id']}');
      expectInIranRegion(lat, lng, 'سرزمین ${region['id']}');
    }

    for (final r in (raw['routes'] as List?) ?? const []) {
      final route = Map<String, dynamic>.from(r as Map);
      final waypoints = ((route['waypoints'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      expect(waypoints.length, greaterThanOrEqualTo(2),
          reason: 'مسیر ${route['id']} کمتر از دو نقطه دارد');
      for (final w in waypoints) {
        final who = 'مسیر ${route['id']} نقطهٔ «${w['label']}»';
        expectInIranRegion(latOf(w, who), lngOf(w, who), who);
      }
      // دو نقطهٔ متوالی نباید دقیقاً روی هم باشند (مسیر بی‌معنا می‌شود)
      for (int i = 1; i < waypoints.length; i++) {
        final same = waypoints[i]['lat'] == waypoints[i - 1]['lat'] &&
            waypoints[i]['lng'] == waypoints[i - 1]['lng'];
        expect(same, isFalse,
            reason: 'مسیر ${route['id']}: نقاط $i و ${i - 1} روی هم‌اند');
      }
    }
  });
}
