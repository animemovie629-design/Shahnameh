import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shahnameh_app/main.dart';

/// نمایهٔ ذکرِ نام (assets/mentions_index.json) — حاصل پژوهش تطبیق دقیق
/// توکن روی متن کامل ۴۹٬۶۱۰ بیت گنجور.
///
/// این تست‌ها تضمین می‌کنند که:
///  ۱) فایل سالم و هماهنگ با دادهٔ اپ است (idها واقعاً وجود دارند).
///  ۲) آمار مرجع پژوهش (رستم ۱۱۴۹، مجموع ۱۳٬۳۵۷) دست‌نخورده مانده است.
///  ۳) حفرهٔ نگاشت «گُردآفرید» (gordafarid → gurdafarid) رفع شده باقی می‌ماند.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Map<String, dynamic>> loadRaw() async {
    final str = await rootBundle.loadString('assets/mentions_index.json');
    return json.decode(str) as Map<String, dynamic>;
  }

  Future<Set<String>> loadAppCharacterIds() async {
    final str = await rootBundle.loadString('assets/characters.json');
    final raw = json.decode(str) as Map<String, dynamic>;
    final chars = (raw['characters'] as List)
        .map((e) => (e as Map)['id'].toString())
        .toSet();
    return chars;
  }

  test('ساختار و آمار مرجع نمایهٔ ذکر', () async {
    final raw = await loadRaw();
    final meta = raw['meta'] as Map<String, dynamic>;
    final entities = raw['entities'] as Map<String, dynamic>;
    final cats = raw['cats'] as Map<String, dynamic>;

    expect(meta['corpusCouplets'], 49610);
    expect((meta['entities'] as num).toInt(), entities.length,
        reason: 'شمار موجودیت اعلام‌شده باید با واقعیت بخواند');
    expect((meta['mentionTotal'] as num).toInt(), 13357,
        reason: 'مجموع ذکر باید با آمار رسمی پژوهش برابر بماند');
    expect(entities.length, greaterThanOrEqualTo(150));
    expect(cats.length, greaterThanOrEqualTo(50));

    // رستم — بزرگ‌ترین ذکر پژوهش
    final rostam = entities['rostam'] as Map<String, dynamic>;
    expect((rostam['total'] as num).toInt(), 1149);
    expect((rostam['poems'] as num).toInt(), 267);
    expect((rostam['rows'] as List).length, 267);
  });

  test('ردیف‌ها سالم و مرتب‌شده‌اند و catId در بازهٔ داستان‌های اپ است', () async {
    final raw = await loadRaw();
    final entities = raw['entities'] as Map<String, dynamic>;
    var totalRows = 0;
    entities.forEach((id, rawE) {
      final e = rawE as Map<String, dynamic>;
      final rows = (e['rows'] as List)
          .map((r) => r as Map<String, dynamic>)
          .toList();
      totalRows += rows.length;
      for (final r in rows) {
        expect((r['p'] as num).toInt(), greaterThan(0),
            reason: 'poemId نامعتبر برای $id');
        expect((r['n'] as num).toInt(), greaterThan(0),
            reason: 'count نامعتبر برای $id');
        final c = (r['c'] as num).toInt();
        expect(c, inInclusiveRange(30, 100),
            reason: 'catId خارج از بازهٔ شاهنامهٔ گنجور برای $id');
      }
      // مرتب‌سازی نزولی بر اساس count
      for (int i = 1; i < rows.length; i++) {
        final prev = (rows[i - 1]['n'] as num).toInt();
        final cur = (rows[i]['n'] as num).toInt();
        expect(prev, greaterThanOrEqualTo(cur),
            reason: 'ردیف‌های $id باید بر اساس count نزولی مرتب باشند');
      }
      // جمع ردیف‌ها باید با total بخواند
      final sum = rows.fold<int>(0, (s, r) => s + (r['n'] as num).toInt());
      expect(sum, (e['total'] as num).toInt(),
          reason: 'جمع ردیف‌های $id با total یکسان نیست');
    });
    expect(totalRows, 5219,
        reason: 'شمار ردیف‌های تجمیع‌شدهٔ نمایه (از ۵٬۵۳۹ ردیف خام پژوهش)');
  });

  test('همهٔ موجودیت‌های kind=app در دانشنامهٔ اپ واقعاً وجود دارند', () async {
    final raw = await loadRaw();
    final appIds = await loadAppCharacterIds();
    final entities = raw['entities'] as Map<String, dynamic>;
    final bad = <String>[];
    entities.forEach((id, rawE) {
      final e = rawE as Map<String, dynamic>;
      if (e['kind'] == 'app' && !appIds.contains(id)) {
        bad.add(id);
      }
      expect(e['name'] as String, isNotEmpty, reason: 'نام خالی برای $id');
    });
    expect(bad, isEmpty,
        reason: 'موجودیت‌های kind=app باید در characters.json باشند: $bad');
  });

  test('حفرهٔ نگاشت گُردآفرید رفع شده است', () async {
    final raw = await loadRaw();
    final entities = raw['entities'] as Map<String, dynamic>;
    expect(entities.containsKey('gordafarid'), false,
        reason: 'ردیف‌های گُردآفرید باید زیر شناسهٔ اپ (gurdafarid) باشند');
    final g = entities['gurdafarid'] as Map<String, dynamic>;
    expect((g['total'] as num).toInt(), greaterThan(0));
    expect((g['rows'] as List).length, greaterThan(0));
  });

  test('مدل‌های Dart نمایه را درست می‌خوانند (روند واریانت‌ها)', () async {
    final raw = await loadRaw();
    final idx = MentionsIndex.fromJsonMap(raw);
    final siavash = idx.byId('siavash');
    expect(siavash, isNotNull);
    expect(siavash!.name, 'سیاوش');
    expect(siavash.total, 444);
    // واریانت‌های املا: سیاوش / سیاووش (+۸۱) / سیاوخش
    final surfaces = siavash.variants.map((v) => v.surface).toList();
    expect(surfaces, contains('سیاووش'));
    final siavosh =
        siavash.variants.firstWhere((v) => v.surface == 'سیاووش');
    expect(siavosh.count, 81);
    expect(idx.cats.length, greaterThanOrEqualTo(50));
    expect(idx.cats[34], 'آغاز کتاب');
    // رستم از طریق مدل هم باید ۲۶۷ ردیف بدهد
    final rostam = idx.byId('rostam')!;
    expect(rostam.rows.length, 267);
    expect(rostam.rows.first.count, greaterThanOrEqualTo(rostam.rows.last.count));
  });
}
