import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shahnameh_app/main.dart';

/// تست یکپارچگی دانشنامه: دادهٔ characters.json باید سالم و هم‌پیوند باشد و
/// همهٔ ارجاع‌های داستانی آن با شناسه‌های واقعی shahnameh.json سازگار باشند.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<EncyclopediaData> loadData() async {
    final str = await rootBundle.loadString('assets/characters.json');
    final raw = json.decode(str) as Map<String, dynamic>;
    return EncyclopediaData.fromJsonMap(raw);
  }

  test('assets/characters.json ساختار سالم دارد', () async {
    final data = await loadData();

    expect(data.characters.length, greaterThan(30),
        reason: 'شخصیت‌های دانشنامه باید پرشمار باشند');
    final ids = data.characters.map((c) => c.id).toSet();
    expect(ids.length, data.characters.length,
        reason: 'شناسه شخصیت‌ها یکتا باشد');
    final placeIds = data.places.map((p) => p.id).toSet();

    for (final c in data.characters) {
      expect(c.name.isNotEmpty, true, reason: '${c.id} بی‌نام است');
      expect(c.desc.length, greaterThan(30),
          reason: 'شرح ${c.id} کوتاه است');
      expect(c.aliases, isNotEmpty,
          reason: '${c.id} بدون نام‌های جست‌وجو است');
      final refs = <String>[
        if (c.father != null) c.father!,
        if (c.mother != null) c.mother!,
        ...c.spouses,
        ...c.children,
        ...c.rel.map((r) => r.id),
      ];
      for (final ref in refs) {
        expect(ids.contains(ref), true,
            reason: 'ارجاع شخصیت ناشناخته «$ref» از ${c.id}');
      }
      // مکان‌ها در map_places.json نگه داشته می‌شوند؛ فقط وقتی
      // characters.json خودش places دارد اعتبارسنجی سخت انجام می‌شود.
      if (placeIds.isNotEmpty) {
        for (final p in c.places) {
          expect(placeIds.contains(p), true,
              reason: 'مکان ناشناخته $p در ${c.id}');
        }
      }
    }

    for (final f in data.families) {
      expect(f.members, isNotEmpty, reason: '${f.id} بی‌عضو است');
      for (final m in f.members) {
        expect(ids.contains(m), true,
            reason: 'عضو ناشناخته $m در خانواده ${f.id}');
      }
    }

    for (final p in data.places) {
      for (final ch in p.charIds) {
        expect(ids.contains(ch), true,
            reason: 'شخصیت ناشناخته $ch در مکان ${p.id}');
      }
    }
  });

  test('شجرهٔ رستم سازگار است', () async {
    final data = await loadData();
    final rostam = data.byId('rostam');
    expect(rostam, isNotNull);
    expect(rostam!.father, 'zal');
    expect(rostam.children, contains('sohrab'));
    final zal = data.byId('zal');
    expect(zal!.children, contains('rostam'));
    final sohrab = data.byId('sohrab');
    expect(sohrab!.father, 'rostam');
    expect(data.byId('nobody-here'), isNull);
  });

  test('ارجاع داستان‌های دانشنامه با شناسه‌های shahnameh.json سازگار است',
      () async {
    final data = await loadData();
    final List<dynamic> list =
        json.decode(await rootBundle.loadString('assets/shahnameh.json'));
    final catIds =
        list.map((e) => (e as Map<String, dynamic>)['catId']).toSet();

    for (final c in data.characters) {
      for (final cid in c.storyCats) {
        expect(catIds.contains(cid), true,
            reason: 'catId $cid در ${c.id} با دادهٔ شاهنامه سازگار نیست');
      }
    }
    for (final t in data.timeline) {
      for (final cid in t.catIds) {
        expect(catIds.contains(cid), true,
            reason: 'catId $cid در خط زمانی یافت نشد');
      }
    }
    // خط زمانی اختیاری است؛ اگر در characters.json نباشد از این تست رد می‌شود
    if (data.timeline.isNotEmpty) {
      expect(data.timeline.length, greaterThan(5),
          reason: 'خط زمانی باید دوره‌های شاهنامه را پوشش دهد');
    }
  });

  test('جست‌وجوی ابیات مرتبط با رستم نتیجه می‌دهد', () async {
    final data = await loadData();
    final List<dynamic> list =
        json.decode(await rootBundle.loadString('assets/shahnameh.json'));
    final stories =
        list.map((e) => StorySection.fromJson(e as Map<String, dynamic>)).toList();
    final rostam = data.byId('rostam')!;
    final matches = await CharacterVerseSearch.search(
        character: rostam, stories: stories, limit: 5);
    expect(matches, isNotEmpty,
        reason: 'نام رستم باید در متن ابیات یافت شود');
    for (final m in matches) {
      expect(m.number, greaterThan(0));
    }
  });
}
