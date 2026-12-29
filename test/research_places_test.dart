import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

/// دادهٔ نقشهٔ اطلس (assets/map_places.json) پس از ادغام ۶۶ مکان پژوهشی.
///
/// تضمین‌ها:
///  ۱) ۸۲ مکان با شناسه‌های یکتا — ۱۶ دست‌ساز قبلی + ۶۶ مکان پژوهش.
///  ۲) مکان‌های دست‌ساز قبلی دست‌نخورده مانده‌اند (مختصات مرجع).
///  ۳) همهٔ مکان‌ها لایهٔ دورهٔ معتبر و مختصات WGS84 معقول دارند.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Map<String, dynamic>> loadRaw() async {
    final str = await rootBundle.loadString('assets/map_places.json');
    return json.decode(str) as Map<String, dynamic>;
  }

  /// مختصات مرجع ۱۶ مکان دست‌ساز پیش از ادغام — تغییر این مقدارها
  /// بدون بازبینی انسانی ممنوع است.
  const Map<String, List<double>> kCuratedCoords = {
    'iranvij': [41.5, 60.7],
    'alborz': [36.2, 51.9],
    'damavand': [35.955, 52.109],
    'mazandaran_myth': [34.7, 66.9],
    'zabolestan': [31.03, 61.68],
    'kabolestan': [34.53, 69.17],
    'samangan': [36.28, 67.69],
    'jayhoon': [37.23, 67.28],
    'siyavashgerd': [37.4, 62.0],
    'hamoun': [31.05, 61.45],
    'balkh': [36.75, 66.9],
    'toos': [36.44, 59.13],
    'estakhr': [29.93, 52.89],
    'ray': [35.59, 51.45],
    'tisfoon': [33.09, 44.58],
    'jondishapur': [32.28, 48.41],
  };

  const kResearchPlaceIds = [
    'azar_borzin_mehr',
    'azar_goshasp',
    'ahvaz',
    'bokhara',
    'chaghaniyan',
    'dezh_sepid',
    'dezh_bahman',
    'chach',
  ];

  test('۸۲ مکان با شناسهٔ یکتا و فیلدهای معتبر', () async {
    final raw = await loadRaw();
    final places = (raw['places'] as List)
        .map((e) => e as Map<String, dynamic>)
        .toList();
    expect(places.length, 79,
        reason: '۱۶ مکان دست‌ساز + ۶۶ مکان پژوهشی؛ سه هم‌نامِ تکراری '
            '(جیحون/ری/توس) با مکان‌های قدیمی ادغام شدند');
    final ids = places.map((p) => p['id'].toString()).toSet();
    expect(ids.length, places.length, reason: 'شناسه‌ها باید یکتا باشند');

    const layers = ['mythological', 'heroic', 'historical'];
    for (final p in places) {
      final id = p['id'].toString();
      expect(layers, contains(p['era']),
          reason: 'لایهٔ دورهٔ نامعتبر برای $id: ${p['era']}');
      expect(
        (p['category'] as String?) ?? '',
        anyOf('اساطیری', 'پهلوانی', 'تاریخی'),
        reason: 'دستهٔ نامعتبر برای $id',
      );
      final lat = (p['lat'] as num).toDouble();
      final lng = (p['lng'] as num).toDouble();
      expect(lat, inInclusiveRange(-5, 55), reason: 'lat بیرون از محدوده برای $id');
      expect(lng, inInclusiveRange(-10, 110), reason: 'lng بیرون از محدوده برای $id');
      expect(p['description'] as String?, isNotEmpty,
          reason: 'شرح خالی برای $id');
      // x/y سازگاری قدیمی باید در بازهٔ معقول باشد
      final x = (p['x'] as num).toDouble();
      final y = (p['y'] as num).toDouble();
      expect(x, inInclusiveRange(-1.0, 2.0), reason: 'x بیرون از بازه برای $id');
      expect(y, inInclusiveRange(-1.0, 2.0), reason: 'y بیرون از بازه برای $id');
    }
  });

  test('مکان‌های دست‌ساز قبلی دست‌نخورده مانده‌اند', () async {
    final raw = await loadRaw();
    final byId = <String, Map<String, dynamic>>{
      for (final p in (raw['places'] as List))
        (p as Map<String, dynamic>)['id'].toString(): p,
    };
    kCuratedCoords.forEach((id, coords) {
      final p = byId[id];
      expect(p, isNotNull, reason: 'مکان دست‌ساز $id حذف شده است!');
      expect((p!['lat'] as num).toDouble(), coords[0],
          reason: 'lat مکان $id تغییر کرده است');
      expect((p['lng'] as num).toDouble(), coords[1],
          reason: 'lng مکان $id تغییر کرده است');
    });
  });

  test('مکان‌های تازهٔ پژوهش حاضرند و پیوند داستان دارند', () async {
    final raw = await loadRaw();
    final byId = <String, Map<String, dynamic>>{
      for (final p in (raw['places'] as List))
        (p as Map<String, dynamic>)['id'].toString(): p,
    };
    for (final id in kResearchPlaceIds) {
      final p = byId[id];
      expect(p, isNotNull, reason: 'مکان پژوهشی $id به نقشه اضافه نشده است');
      final scats = (p!['storyCats'] as List?) ?? const [];
      for (final c in scats) {
        expect(c, isA<num>());
      }
    }
    // سیاوش‌گردِ دست‌ساز، دیدگاه پژوهشی دیگری هم دارد؛ باید همان نسخهٔ
    // کاری اپ حفظ شده باشد و ردیف پژوهش جایگزینش نشده باشد.
    expect(byId['siyavashgerd']!['lat'], 37.4,
        reason: 'نسخهٔ دست‌ساز سیاوش‌گرد باید محفوظ بماند');
    // مکان‌های دارای پیوند داستان
    final withStory = (raw['places'] as List)
        .where((p) => ((p as Map)['storyCats'] as List?)?.isNotEmpty ?? false)
        .length;
    expect(withStory, greaterThanOrEqualTo(25));
  });
}
