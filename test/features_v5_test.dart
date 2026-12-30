import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shahnameh_app/main.dart';
import 'package:shahnameh_app/shahnameh5_data.dart';
import 'package:shahnameh_app/shahnameh5_home.dart';
import 'package:shahnameh_app/shahnameh5_kids.dart';

/// تست‌های معماری نسخه ۵: سه دوره، چهار دستهٔ دانشنامه، ویراستار املایی،
/// قصه‌های کودکان، نقشهٔ جغرافیایی و ویجت‌های داشبورد/ناوبری.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('سه‌دوره‌بندی شاهنامه بر پایهٔ catId گنجور', () {
    test('بازهٔ اساطیری (۳۴ تا ۴۴)', () {
      expect(periodOfCatId(34), ShahnamehPeriod.mythic);
      expect(periodOfCatId(35), ShahnamehPeriod.mythic); // کیومرث
      expect(periodOfCatId(39), ShahnamehPeriod.mythic); // ضحاک
      expect(periodOfCatId(44), ShahnamehPeriod.mythic); // گرشاسپ
    });

    test('بازهٔ پهلوانی (۴۵ تا ۶۲)', () {
      expect(periodOfCatId(45), ShahnamehPeriod.heroic); // کیقباد
      expect(periodOfCatId(46), ShahnamehPeriod.heroic); // مازندران
      expect(periodOfCatId(48), ShahnamehPeriod.heroic); // سهراب
      expect(periodOfCatId(62), ShahnamehPeriod.heroic); // رستم و شغاد
    });

    test('بازهٔ تاریخی (۶۳ تا ۹۶)', () {
      expect(periodOfCatId(63), ShahnamehPeriod.historical); // بهمن
      expect(periodOfCatId(67), ShahnamehPeriod.historical); // اسکندر
      expect(periodOfCatId(83), ShahnamehPeriod.historical); // بهرام گور
      expect(periodOfCatId(96), ShahnamehPeriod.historical); // یزدگرد
    });

    test('شناسه‌های بیرون از شاهنامه هیچ دوره‌ای نیستند', () {
      expect(periodOfCatId(33), isNull);
      expect(periodOfCatId(0), isNull);
      expect(periodOfCatId(97), isNull);
      expect(periodOfCatId(-5), isNull);
    });

    test('سه دورهٔ تعریف‌شده عنوان و گسترهٔ توصیفی دارند', () {
      expect(kPeriods.length, 3);
      expect(periodTitle(ShahnamehPeriod.mythic), contains('اساطیری'));
      expect(periodTitle(ShahnamehPeriod.heroic), contains('پهلوانی'));
      expect(periodTitle(ShahnamehPeriod.historical), contains('تاریخی'));
      for (final p in kPeriods) {
        expect(p.span.isNotEmpty, true, reason: '${p.title} بدون گستره');
        expect(p.desc.length, greaterThan(20), reason: '${p.title} بدون شرح');
      }
    });

    test('دسته‌های دانشنامه تعریف کامل دارند', () {
      // ۴ دستهٔ پایه + ۷ دستهٔ افزودهٔ دانشنامهٔ پژوهشی
      // (enemies/women/wise/mythical/yazatas/houses/concepts)
      expect(kCharacterCategories.length, 11);
      expect(kCharacterCategories['heroes'], contains('پهلوانان'));
      expect(kCharacterCategories['gods'], contains('ایزدان'));
      expect(kCharacterCategories['demons'], contains('دشمنان'));
      expect(kCharacterCategories['beasts'], contains('جانوران'));
      expect(kCharacterCategories['enemies'], contains('دشمنان'));
      expect(kCharacterCategories['women'], contains('بانوان'));
      expect(kCharacterCategories['wise'], contains('دانایان'));
      expect(kCharacterCategories['mythical'], contains('شگفت'));
      expect(kCharacterCategories['yazatas'], contains('امشاسپندان'));
      expect(kCharacterCategories['houses'], contains('خاندان'));
      expect(kCharacterCategories['concepts'], contains('مفاهیم'));
    });
  });

  group('ویراستار املایی در CI', () {
    const typos = ['سوهراب', 'اسفندایر', 'افرسایاب'];

    Future<String> assetText(String path) async {
      final str = await rootBundle.loadString(path);
      return json.encode(json.decode(str));
    }

    test('characters.json بدون غلط املایی شناخته‌شده است', () async {
      final text = await assetText('assets/characters.json');
      for (final t in typos) {
        expect(text.contains(t), false,
            reason: 'غلط «$t» در characters.json — با fix_typos.py اصلاح شود');
      }
      final raw = json.decode(await rootBundle
          .loadString('assets/characters.json')) as Map<String, dynamic>;
      final sohrab = (raw['characters'] as List)
          .firstWhere((c) => (c as Map<String, dynamic>)['id'] == 'sohrab')
          as Map<String, dynamic>;
      expect(sohrab['name'], 'سهراب');
    });

    test('شخصیت‌های ناقص افزوده شده‌اند و هر چهار دسته پر هستند', () async {
      final raw = json.decode(await rootBundle
          .loadString('assets/characters.json')) as Map<String, dynamic>;
      final chars = (raw['characters'] as List)
          .map((e) =>
              CharacterInfo.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();

      final ids = chars.map((c) => c.id).toSet();
      for (final must in [
        'soroush', // سروش — ایزد پیام‌آور
        'div_sepid', // دیو سپید
        'arjang', // ارژنگ دیو
        'gurdafarid', // گردآفرید
        'gav_barmayeh', // گاو برمایه
        'shabrang', // شبرنگ بهزاد
        'azhdaha_haftkhan', // اژدهای هفت‌خوان
        'yazdan_bahram', // بهرام ایزد
        'simorgh', // سیمرغ
        'rakhsh', // رخش
        'tahmineh', // تهمینه
        'piran', // پیران ویسه
        'akvan', // اکوان دیو
      ]) {
        expect(ids.contains(must), true, reason: 'شخصیت $must در دانشنامه نیست');
      }

      for (final c in chars) {
        expect(kCharacterCategories.containsKey(c.categoryKey), true,
            reason: '${c.id} بدون دستهٔ معتبر');
      }
      for (final key in kCharacterCategories.keys) {
        final count = chars.where((c) => c.categoryKey == key).length;
        expect(count, greaterThan(0), reason: 'دستهٔ $key خالی است');
      }
    });

    test('سروش ایزد پیام‌آور معرفی شده است', () async {
      final raw = json.decode(await rootBundle
          .loadString('assets/characters.json')) as Map<String, dynamic>;
      final soroush = (raw['characters'] as List)
          .firstWhere((c) => (c as Map<String, dynamic>)['id'] == 'soroush')
          as Map<String, dynamic>;
      expect(soroush['category'], 'gods');
      expect(soroush['name'], 'سروش');
      expect((soroush['desc'] as String).contains('پیام'), true,
          reason: 'سروش باید ایزد پیام‌آور معرفی شود');
    });
  });

  group('شاهنامه برای کودکان — داده', () {
    Future<List<KidStory>> loadData() async {
      final str = await rootBundle.loadString('assets/kids_stories.json');
      final raw = json.decode(str) as Map<String, dynamic>;
      return ((raw['stories'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => KidStory.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    test('شمار درست قصه و شناسهٔ یکتا', () async {
      final stories = await loadData();
      expect(stories.length, greaterThanOrEqualTo(10),
          reason: 'حداقل ۱۰ قصه برای شب‌های کودکان لازم است');
      final ids = stories.map((s) => s.id).toSet();
      expect(ids.length, stories.length, reason: 'شناسه قصه‌ها یکتا باشد');
    });

    test('هر قصه عنوان، پیام اخلاقی، زمان مطالعه و پاراگراف سالم دارد',
        () async {
      final stories = await loadData();
      for (final s in stories) {
        expect(s.title.isNotEmpty, true, reason: '${s.id} بی‌عنوان است');
        expect(s.moral.length, greaterThan(10),
            reason: 'پیام اخلاقی ${s.id} کوتاه است');
        expect(s.minutes, greaterThan(0), reason: 'زمان مطالعه ${s.id}');
        expect(s.paragraphs.length, greaterThanOrEqualTo(3),
            reason: 'قصهٔ ${s.id} کوتاه‌تر از حد است');
      }
    });

    // قانون محتوا در نسخهٔ ۵: نثر هر قصه از خط داستانی خود شاهنامهٔ فردوسی
    // است؛ واژه‌های حماسی شاهنامه برای دبستانی‌ها تابو نیستند و سانسور نمی‌شوند.
    test('هر قصه به متن کامل خود برنامه وصل است و بیت پایانی فردوسی دارد',
        () async {
      final stories = await loadData();
      final shah =
          json.decode(await rootBundle.loadString('assets/shahnameh.json'))
              as List<dynamic>;
      final catIds = shah
          .map((e) => (e as Map<String, dynamic>)['catId'])
          .whereType<int>()
          .toSet();
      expect(catIds, isNotEmpty, reason: 'دادهٔ شاهنامه باید دسته داشته باشد');
      for (final s in stories) {
        expect(s.cats, isNotEmpty,
            reason: '${s.id} به متن کامل خود برنامه وصل نیست');
        for (final c in s.cats) {
          expect(catIds.contains(c), true,
              reason: '${s.id}: دستهٔ $c در شاهنامهٔ برنامه نیست');
        }
        expect(s.verses, isNotEmpty,
            reason: '${s.id} بیت پایانی فردوسی ندارد');
        for (final v in s.verses) {
          expect(v.m1.isNotEmpty && v.m2.isNotEmpty, true,
              reason: '${s.id}: بیت پایانی ناقص است');
        }
        expect(s.colorValue > 0, true, reason: '${s.id}: رنگ اختصاصی ندارد');
      }
    });
  });

  group('نقشهٔ جغرافیایی شاهنامه — داده', () {
    Future<List<MapPlace>> loadData() async {
      final str = await rootBundle.loadString('assets/map_places.json');
      final raw = json.decode(str) as Map<String, dynamic>;
      return ((raw['places'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => MapPlace.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }

    test('پوشش درست دو لایه (اساطیری + حماسی و تاریخی)', () async {
      final places = await loadData();
      expect(places.length, greaterThanOrEqualTo(12),
          reason: 'نقشه باید سرزمین‌های کلیدی را داشته باشد');
      final ids = places.map((p) => p.id).toSet();
      expect(ids.length, places.length, reason: 'شناسه مکان‌ها یکتا باشد');
      expect(places.where((p) => p.isMythic).length, greaterThanOrEqualTo(4),
          reason: 'لایهٔ اساطیری کم است');
      expect(places.where((p) => p.isHeroic).length, greaterThanOrEqualTo(10),
          reason: 'لایهٔ حماسی و تاریخی کم است');
    });

    test('مختصات درون بوم و شرح/یادداشت پژوهش کامل', () async {
      final places = await loadData();
      for (final p in places) {
        expect(p.x, greaterThan(0.0), reason: '${p.id}: x');
        expect(p.x, lessThan(1.0), reason: '${p.id}: x');
        expect(p.y, greaterThan(0.0), reason: '${p.id}: y');
        expect(p.y, lessThan(1.0), reason: '${p.id}: y');
        expect(p.layers, isNotEmpty, reason: '${p.id} بدون لایه است');
        expect(p.desc.length, greaterThan(30), reason: 'شرح ${p.id} کوتاه است');
        expect(p.scholar.length, greaterThan(30),
            reason: 'یادداشت پژوهشگران ${p.id} کوتاه است');
      }
    });

    test('شهرهای کلیدی شاهنامه روی اطلس هستند', () async {
      final str = await rootBundle.loadString('assets/map_places.json');
      final raw = json.decode(str) as Map<String, dynamic>;
      // نام‌ها را از مکان‌ها + سرزمین‌ها (regions) + مسیرهای حماسی جمع می‌کنیم
      final names = <String>[
        for (final p in (raw['places'] as List?) ?? const [])
          ((p as Map)['name'] ?? p['title'] ?? '').toString(),
        for (final r in (raw['regions'] as List?) ?? const [])
          ((r as Map)['name'] ?? '').toString(),
        for (final r in (raw['routes'] as List?) ?? const [])
          ((r as Map)['title'] ?? '').toString(),
      ].join(' ');
      for (final key in [
        'زابلستان', 'توران', 'البرز', 'کیانسه', 'دماوند',
        'مازندران', 'کابلستان', 'استخر', 'تیسفون', 'ایران‌ویج',
      ]) {
        expect(names.contains(key), true, reason: '$key روی اطلس نیست');
      }
    });
  });

  group('ویجت‌های معماری نسخه ۵', () {
    List<StorySection> fakeStories() => [
          StorySection(
            catId: 35,
            title: 'کیومرث',
            era: 'اساطیری',
            intro: '',
            scholarEnd: '',
            ganjoorUrl: 'https://ganjoor.net',
            episodes: [],
          ),
          StorySection(
            catId: 48,
            title: 'سهراب',
            era: 'کیانی',
            intro: '',
            scholarEnd: '',
            ganjoorUrl: 'https://ganjoor.net',
            episodes: [],
          ),
          StorySection(
            catId: 83,
            title: 'بهرام گور',
            era: 'تاریخی',
            intro: '',
            scholarEnd: '',
            ganjoorUrl: 'https://ganjoor.net',
            episodes: [],
          ),
        ];

    testWidgets('صفحهٔ سه دوره هر سه دوره را نشان می‌دهد', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: PeriodPickerScreen(
          stories: fakeStories(),
          dictionary: const {},
          settings: const ReaderSettings(),
          onSettingsChanged: (_) {},
        ),
      ));
      await tester.pump();

      expect(find.text('دورهٔ اساطیری'), findsOneWidget);
      expect(find.text('دورهٔ پهلوانی'), findsOneWidget);
      expect(find.text('دورهٔ تاریخی'), findsOneWidget);
      expect(find.text('از کیومرث تا گرشاسپ'), findsOneWidget);
      expect(find.text('از کیقباد تا رستم و شغاد'), findsOneWidget);
      expect(find.text('از بهمن تا یزدگرد'), findsOneWidget);
    });

    testWidgets(
        'فیلتر دوره در StoryLineScreen فقط داستان‌های همان دوره را نشان می‌دهد',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        home: StoryLineScreen(
          settings: const ReaderSettings(),
          onSettingsChanged: (_) {},
          period: ShahnamehPeriod.heroic,
          initialStories: fakeStories(),
          initialDictionary: const {},
        ),
      ));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('دورهٔ پهلوانی'), findsOneWidget);
      expect(find.text('سهراب'), findsOneWidget);
      expect(find.text('کیومرث'), findsNothing);
      expect(find.text('بهرام گور'), findsNothing);
    });

    testWidgets('شاهنامه برای کودکان قصه‌ها را نشان می‌دهد', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const MaterialApp(home: KidsScreen()));
      // بارگذاری دارایی در محیط تست به زمان واقعی نیاز دارد؛ با بودجهٔ کافی
      // تا ظاهر شدن فهرست قصه‌ها منتظر می‌مانیم (polling تا ~۶ ثانیه).
      var kidsLoaded = false;
      for (int i = 0; i < 40 && !kidsLoaded; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 150)));
        await tester.pump(const Duration(milliseconds: 50));
        kidsLoaded =
            find.text('قصه‌های شب برای پدر و مادرها').evaluate().isNotEmpty;
      }
      await tester.pump(const Duration(seconds: 1));

      expect(kidsLoaded, isTrue,
          reason: 'فهرست قصه‌ها پس از ۶ ثانیه بارگذاری نشد');
      expect(find.text('شاهنامه برای کودکان'), findsOneWidget);
      expect(find.text('قصه‌های شب برای پدر و مادرها'), findsOneWidget);
      expect(find.byIcon(Icons.favorite), findsWidgets);
    });

    testWidgets('قصه‌خوان کودکان پاراگراف‌ها و کارت پیام را نشان می‌دهد',
        (tester) async {
      final story = KidStory(
        id: 'test-story',
        title: 'قصهٔ آزمون',
        icon: 'favorite',
        minutes: 2,
        age: '۴ سال به بالا',
        moral: 'پیام آزمایشی قصه برای تست',
        paragraphs: ['پاراگراف اول قصه.', 'پاراگراف دوم قصه.'],
      );
      await tester.pumpWidget(MaterialApp(
        home: KidStoryScreen(
          stories: [story],
          initialIndex: 0,
          fontSize: 20,
          onFontSizeChanged: (_) {},
        ),
      ));
      await tester.pump();

      expect(find.text('قصهٔ آزمون'), findsOneWidget);
      expect(find.text('پیام قصه'), findsOneWidget);
      expect(find.text('پیام آزمایشی قصه برای تست'), findsOneWidget);
      expect(find.textContaining('دقیقه مطالعه'), findsOneWidget);
    });

    testWidgets('پوستهٔ اصلی با نوار ناوبری و داشبورد بالا می‌آید',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const ShahnamehApp());
      await tester.pump();
      // دادهٔ واقعی شاهنامه چند مگابایت است؛ خواندن و پردازش آن در محیط تست
      // به زمان واقعی نیاز دارد — تا ظاهر شدن داشبورد منتظر می‌مانیم (~۱۲ ثانیه).
      var shellLoaded = false;
      for (int i = 0; i < 80 && !shellLoaded; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 150)));
        await tester.pump(const Duration(milliseconds: 50));
        shellLoaded = find.text('خانه').evaluate().isNotEmpty;
      }
      await tester.pump(const Duration(seconds: 1));

      expect(shellLoaded, isTrue,
          reason: 'داشبورد پس از ۱۲ ثانیه بارگذاری نشد');
      expect(find.text('خانه'), findsOneWidget);
      expect(find.text('دانشنامه'), findsOneWidget);
      expect(find.text('کودکان'), findsOneWidget);
      expect(find.text('نقشه'), findsOneWidget);
      expect(find.text('شاهنامه'), findsWidgets);
      expect(find.text('شاهنامه برای کودکان'), findsOneWidget);
      expect(find.text('نقشهٔ جغرافیایی'), findsOneWidget);
      expect(find.text('کتابخانهٔ من'), findsOneWidget);
    });
  });

  group('برگهٔ تنظیمات مطالعه — نمایش و اعمال زنده', () {
    testWidgets('انتخاب حالت شب، هم برگه و هم میزبان را به‌روز می‌کند',
        (tester) async {
      ReaderSettings host0 = const ReaderSettings();
      void set(ReaderSettings s) => host0 = s;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: const Center(child: Text('میزبان')),
            floatingActionButton: FloatingActionButton(
              onPressed: () =>
                  showReaderSettingsSheet(context, host0, (s) => set(s)),
            ),
          ),
        ),
      ));
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      await tester.tap(find.text('شب'));
      await tester.pumpAndSettle();

      final seg = tester.widget<SegmentedButton<ReadingMode>>(
          find.byType(SegmentedButton<ReadingMode>).first);
      expect(seg.selected, {ReadingMode.dark},
          reason: 'برگه باید انتخاب تازه را نشان دهد (رفع باگ نمایش)');
      expect(host0.mode, ReadingMode.dark,
          reason: 'میزبان هم باید تنظیم تازه را بگیرد');
    });

    testWidgets('سوییچ معنی بیت‌ها در برگه واقعاً تغییر می‌کند',
        (tester) async {
      ReaderSettings host0 = const ReaderSettings();
      void set(ReaderSettings s) => host0 = s;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: const Center(child: Text('میزبان')),
            floatingActionButton: FloatingActionButton(
              onPressed: () =>
                  showReaderSettingsSheet(context, host0, (s) => set(s)),
            ),
          ),
        ),
      ));
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      // برگه با پیش‌نمایش زنده بلندتر شده؛ سوییچ باید پیش از ضربه اسکرول شود
      await tester.ensureVisible(find.text('نمایش معنی بیت‌ها'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('نمایش معنی بیت‌ها'));
      await tester.pumpAndSettle();

      expect(host0.showMeaning, false, reason: 'میزبان باید تغییر را بگیرد');
      final tile =
          tester.widget<SwitchListTile>(find.byType(SwitchListTile).first);
      expect(tile.value, false, reason: 'برگه باید وضعیت تازه را نشان دهد');
    });

    testWidgets(
        'تغییر اندازه قلم در صفحهٔ مطالعه بلافاصله روی ابیات اعمال می‌شود',
        (tester) async {
      tester.view.physicalSize = const Size(900, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final story = StorySection(
        catId: 35,
        title: 'کیومرث',
        era: 'اساطیری',
        intro: '',
        scholarEnd: '',
        ganjoorUrl: 'https://ganjoor.net',
        episodes: [
          StoryEpisode(
            id: 1,
            title: 'بخش ۱ — پادشاهی کیومرث',
            intro: '',
            ganjoorUrl: 'https://ganjoor.net',
            audio: const [],
            verses: [
              Verse(
                coupletIndex: 1,
                firstHemistich: 'برفت و جهان مردری ماند ازوی',
                secondHemistich: 'نگر تا که را نزد او آبروی',
                summary: 'جهان فسانه است؛ بد و نیک نمی‌ماند',
              ),
            ],
          ),
        ],
      );
      ReaderSettings host0 = const ReaderSettings();
      await tester.pumpWidget(MaterialApp(
        home: EpisodeDetailScreen(
          story: story,
          initialIndex: 0,
          dictionary: const {},
          settings: host0,
          onSettingsChanged: (s) => host0 = s,
          onEpisodeOpened: (_, __) {},
          onEpisodeVisited: (_) {},
        ),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('تنظیمات مطالعه'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Slider).first, const Offset(70, 0));
      await tester.pumpAndSettle();

      expect(host0.fontSize, greaterThan(18.0),
          reason: 'اسلایدر باید اندازهٔ قلم را تغییر دهد');
      final card = tester.widget<VerseCard>(find.byType(VerseCard).first);
      expect(card.fontSize, host0.fontSize,
          reason: 'ابیات باید همان لحظه با اندازهٔ تازه رندر شوند '
              '(رفع باگ کهنه‌ماندن settings در مسیر push)');

      // بستن و بازکردن برگه: مقدار نباید به کهنه برگردد
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('تنظیمات مطالعه'));
      await tester.pumpAndSettle();
      final slider = tester.widget<Slider>(find.byType(Slider).first);
      expect(slider.value, host0.fontSize,
          reason: 'برگهٔ دوباره‌بازشده باید مقدار ذخیره‌شده را نشان دهد');
    });
  });
}
