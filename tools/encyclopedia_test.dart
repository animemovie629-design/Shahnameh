import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shahnameh_app/main.dart';
import 'package:shahnameh_app/shahnameh5_data.dart';
import 'package:shahnameh_app/shahnameh5_home.dart';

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
      for (final p in c.places) {
        expect(placeIds.contains(p), true,
            reason: 'مکان ناشناخته $p در ${c.id}');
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
    expect(data.timeline.length, greaterThan(5),
        reason: 'خط زمانی باید دوره‌های شاهنامه را پوشش دهد');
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

  test('چهار دستهٔ دانشنامه داده دارند و categoryKey سرگردان نیست', () async {
    final data = await loadData();
    for (final key in kCharacterCategories.keys) {
      expect(
        data.characters.where((c) => c.categoryKey == key).length,
        greaterThan(0),
        reason: 'دستهٔ «$key» در characters.json خالی است',
      );
    }
    final stray = data.characters
        .map((c) => c.categoryKey)
        .toSet()
        .difference(kCharacterCategories.keys.toSet());
    expect(stray, isEmpty, reason: 'categoryKey ناشناخته در داده: $stray');
  });

  test('رگرسیون چیپ‌های دسته: مقدار فیلتر باید کلید لاتین باشد نه برچسب فارسی',
      () async {
    // باگ پیشین: categoryFilterValues از kCharacterCategories.values (برچسب
    // فارسی) ساخته می‌شد و مقایسه با categoryKey (heroes/...) هرگز برابر نمی‌شد
    // و به‌محض انتخاب یک دسته، لیست خالی می‌شد.
    expect(categoryFilterValues.first, kAllCategoriesLabel);
    for (final v in categoryFilterValues.skip(1)) {
      expect(kCharacterCategories.containsKey(v), true,
          reason: 'مقدار چیپ «$v» کلید دسته نیست — فیلتر دانشنامه را خالی می‌کند');
    }
    // و برچسب نمایشی چیپ همان متن فارسی باشد.
    expect(kCharacterCategories['heroes'], 'پهلوانان و شهریاران');
  });

  /// بارگذاری دادهٔ دانشنامه در محیط ویجت‌تست: آیندهٔ I/O دارایی در ناحیهٔ
  /// FakeAsync هرگز کامل نمی‌شود؛ با runAsync از آن خارج می‌شویم و داده را
  /// از پارامتر initialData به صفحه تزریق می‌کنیم (بدون اسپینر بی‌پایان).
  Future<EncyclopediaData?> loadForWidget(WidgetTester tester) =>
      tester.runAsync(() => EncyclopediaData.load());

  testWidgets('هر چهار دستهٔ دانشنامه در رابط خالی نمی‌شوند (رگرسیون باگ فیلتر)',
      (tester) async {
    final data = await loadForWidget(tester);
    expect(data, isNotNull, reason: 'characters.json در محیط تست باید بخواند');
    await tester.pumpWidget(MaterialApp(
      home: EncyclopediaScreen(
        stories: const [],
        onOpenStory: (_) {},
        onOpenVerse: (_, __, ___) {},
        initialData: data,
      ),
    ));
    await tester.pumpAndSettle();

    for (final label in kCharacterCategories.values) {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text('شخصیتی یافت نشد'), findsNothing,
          reason: 'انتخاب دستهٔ «$label» نباید لیست را خالی کند');
    }
  });

  testWidgets('ترکیب فیلتر دسته و نقش کار می‌کند — پهلوانان و شهریاران + پهلوان',
      (tester) async {
    final data = await loadForWidget(tester);
    expect(data, isNotNull, reason: 'characters.json در محیط تست باید بخواند');
    await tester.pumpWidget(MaterialApp(
      home: EncyclopediaScreen(
        stories: const [],
        onOpenStory: (_) {},
        onOpenVerse: (_, __, ___) {},
        initialData: data,
      ),
    ));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('پهلوانان و شهریاران'));
    await tester.tap(find.text('پهلوانان و شهریاران'));
    await tester.pumpAndSettle();
    expect(find.text('شخصیتی یافت نشد'), findsNothing,
        reason: 'دستهٔ پهلوانان و شهریاران باید پُر باشد (رستم و…)');
    expect(find.byType(ListTile).evaluate().length, greaterThan(0),
        reason: 'فهرست شخصیت‌ها باید تایل داشته باشد');

    await tester.ensureVisible(find.text('پهلوان'));
    await tester.tap(find.text('پهلوان'));
    await tester.pumpAndSettle();
    expect(find.text('شخصیتی یافت نشد'), findsNothing,
        reason: 'ترکیب «پهلوانان و شهریاران» + نقش «پهلوان» نباید خالی باشد');
    expect(find.byType(ListTile).evaluate().length, greaterThan(0));
  });
}
