import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shahnameh_app/main.dart';

/// میزبان شبیه‌سازی‌شدهٔ پوستهٔ برنامه: با هر تغییر تنظیمات، MaterialApp از
/// نو ساخته می‌شود (تم عوض می‌شود) — درست مثل رفتار واقعی ShahnamehApp.
/// این بازسازی، برگهٔ مودال تنظیمات را هم از نو می‌سازد؛ پس رگرسیونِ
/// «ریست‌شدن state برگه» را همین‌جا می‌گیرد.
class _Host extends StatefulWidget {
  const _Host({required this.onSettingsChanged});

  final ValueChanged<ReaderSettings> onSettingsChanged;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  ReaderSettings _settings = const ReaderSettings();

  ThemeData _theme(ReadingMode mode) => ThemeData(
        useMaterial3: true,
        fontFamily: 'Vazirmatn',
        colorScheme: mode == ReadingMode.dark
            ? const ColorScheme.dark(primary: Color(0xFFD4AF37))
            : const ColorScheme.light(primary: Color(0xFF1B365D)),
      );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: const Locale('fa', 'IR'),
      theme: _theme(ReadingMode.light),
      darkTheme: _theme(ReadingMode.dark),
      themeMode: _settings.mode == ReadingMode.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      home: StoryLineScreen(
        settings: _settings,
        onSettingsChanged: (s) {
          setState(() => _settings = s);
          widget.onSettingsChanged(s);
        },
        initialStories: const [],
        initialDictionary: const {},
      ),
    );
  }
}

Future<void> _openSheet(WidgetTester tester) async {
  await tester.tap(find.byTooltip('تنظیمات'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'تنظیمات در StoryLineScreen بعد از بستن و بازکردن برگه حفظ می‌شود',
    (tester) async {
      SharedPreferences.setMockInitialValues({});

      await tester.pumpWidget(
        MaterialApp(
          home: StoryLineScreen(
            settings: const ReaderSettings(),
            onSettingsChanged: (_) {},
            initialStories: const [],
            initialDictionary: const {},
          ),
        ),
      );

      await tester.pump();
      await tester.pumpAndSettle();

      final settingsButton = find.byTooltip('تنظیمات');
      expect(settingsButton, findsOneWidget);

      await tester.tap(settingsButton);
      await tester.pumpAndSettle();

      final meaningSwitch =
          find.widgetWithText(SwitchListTile, 'نمایش معنی بیت‌ها');
      expect(meaningSwitch, findsOneWidget);
      expect(tester.widget<SwitchListTile>(meaningSwitch).value, isTrue);

      // برگه با پیش‌نمایش زنده بلندتر شده؛ سوییچ باید پیش از ضربه اسکرول شود
      await tester.ensureVisible(meaningSwitch);
      await tester.pumpAndSettle();

      await tester.tap(meaningSwitch);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(meaningSwitch).value, isFalse);

      Navigator.of(tester.element(meaningSwitch)).pop();
      await tester.pumpAndSettle();

      await tester.tap(settingsButton);
      await tester.pumpAndSettle();

      expect(meaningSwitch, findsOneWidget);
      expect(tester.widget<SwitchListTile>(meaningSwitch).value, isFalse);
    },
  );

  testWidgets(
    'برگهٔ تنظیمات با بازسازی مودال ریست نمی‌شود و تغییر دوم، تغییر اول را بازنویسی نمی‌کند',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final List<ReaderSettings> seen = [];

      await tester.pumpWidget(_Host(onSettingsChanged: seen.add));
      await tester.pumpAndSettle();
      await _openSheet(tester);

      // ۱) انتخاب «شب» — باید هم در برگه و هم در پوسته فوری اعمال شود.
      await tester.tap(find.text('شب'));
      await tester.pumpAndSettle();

      var modeSeg = tester.widget<SegmentedButton<ReadingMode>>(
          find.byType(SegmentedButton<ReadingMode>));
      expect(modeSeg.selected, {ReadingMode.dark});
      expect(seen.last.mode, ReadingMode.dark);

      // ۲) کشیدن اسلایدر اندازهٔ قلم — بازسازی مودال (در اثر تغییر تم)
      // نباید انتخاب «شب» را به حالت قبل برگرداند.
      final beforeSize = seen.last.fontSize;
      await tester.drag(find.byType(Slider).first, const Offset(-60, 0));
      await tester.pumpAndSettle();

      modeSeg = tester.widget<SegmentedButton<ReadingMode>>(
          find.byType(SegmentedButton<ReadingMode>));
      expect(modeSeg.selected, {ReadingMode.dark});
      expect(seen.last.mode, ReadingMode.dark);
      expect(seen.last.fontSize, isNot(beforeSize));
    },
  );

  testWidgets(
    'پیش‌نمایش زنده در برگه هست و با انتخاب نستعلیق در لحظه عوض می‌شود',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final List<ReaderSettings> seen = [];

      await tester.pumpWidget(_Host(onSettingsChanged: seen.add));
      await tester.pumpAndSettle();
      await _openSheet(tester);

      // بیت نمونهٔ شاهنامه با فونت پیش‌فرض (وزیرمتن)
      const mesra = 'به نام خداوند جان و خرد';
      expect(find.text(mesra), findsOneWidget);
      expect(
        tester.widget<Text>(find.text(mesra)).style!.fontFamily,
        kFontVazirmatn,
      );

      // انتخاب ایران‌نستعلیق → فونت پیش‌نمایش و مقدار ذخیره‌شده، زنده عوض شود
      await tester.tap(find.text('ایران‌نستعلیق'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<Text>(find.text(mesra)).style!.fontFamily,
        kFontNastaliq,
      );
      final fontSeg = tester.widget<SegmentedButton<String>>(
          find.byType(SegmentedButton<String>));
      expect(fontSeg.selected, {kFontNastaliq});
      expect(seen.last.fontFamily, kFontNastaliq);
    },
  );

  test('ذخیره و بازیابی فونت ابیات + منطق نستعلیق', () async {
    SharedPreferences.setMockInitialValues({});
    const base = ReaderSettings();

    // وزیرمتن: اندازه‌ها دست‌نخورده
    expect(base.isNastaliq, isFalse);
    expect(base.verseFontSize, base.fontSize);
    expect(base.verseLineHeight, base.lineHeight);

    // نستعلیق: قلم +۶، ارتفاع خط دست‌کم ۲.۲، وزن معمولی
    final n = base.copyWith(
      fontFamily: kFontNastaliq,
      fontSize: 20.0,
      lineHeight: 1.6,
      fontWeightIndex: 2,
    );
    await n.save();
    final loaded = await ReaderSettings.load();
    expect(loaded.fontFamily, kFontNastaliq);
    expect(loaded.verseFontSize, 26.0);
    expect(loaded.verseLineHeight, 2.2);
    expect(loaded.verseFontWeight, FontWeight.w400);

    // نستعلیق با ارتفاع خط ۲.۴ (بیش از کف) — باید ۲.۴ بماند
    final taller = base.copyWith(fontFamily: kFontNastaliq, lineHeight: 2.4);
    expect(taller.verseLineHeight, 2.4);
  });

  test('مقدار فونت ناشناختهٔ ذخیره‌شده به وزیرمتن برمی‌گردد', () async {
    SharedPreferences.setMockInitialValues({'fontFamily': 'BrokenFont'});
    final s = await ReaderSettings.load();
    expect(s.fontFamily, kFontVazirmatn);
    expect(s.isNastaliq, isFalse);
  });
}
