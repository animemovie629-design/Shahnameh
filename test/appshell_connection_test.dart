import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shahnameh_app/main.dart';
import 'package:shahnameh_app/shahnameh5_home.dart';
import 'package:shahnameh_app/shahnameh5_map.dart';

/// تست مسیر واقعی کاربر: اپلیکیشن واقعی (ShahnamehApp) باید پوستهٔ نسخهٔ ۵
/// (AppShell با داشبورد و نوار ناوبری خانه/دانشنامه/کودکان/نقشه) را بالا بیاورد،
/// نه صفحهٔ خط داستانی قدیمی را؛ و تب نقشه باید واقعاً به داستان‌ها وصل باشد.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  bool dataAvailable = true;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    try {
      await rootBundle.loadString('assets/shahnameh.json');
    } catch (_) {
      // داده‌های گنجور فقط در CI ساخته می‌شوند؛ محیط بدون داده، تست را رد می‌کند.
      dataAvailable = false;
    }
  });

  testWidgets(
      'مسیر واقعی کاربر: AppShell صفحهٔ اصلی است، اطلس باز می‌شود، '
      'لایه عوض می‌شود و داستانِ گره‌خورده با شناسهٔ ثابت باز و بسته می‌شود',
      (tester) async {
    if (!dataAvailable) return;
    SharedPreferences.setMockInitialValues(<String, Object>{});

    // پین‌های اطلس پایین بوم قرار می‌گیرند؛ ویوی پیش‌فرض تست (۸۰۰×۶۰۰)
    // کوتاه است و تپِ پین به‌خاطر بیرون‌زدن از کادر جا می‌خورد.
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // ---------- ۱) راه‌اندازی اپ واقعی ----------
    // بارخوانی فایل‌های حجیم گنجور (۱۳MB شاهنامه + ۶MB واژه‌نامه) به زمان
    // واقعی نیاز دارد؛ با runAsync polling تا ظاهر شدن داشبورد منتظر می‌مانیم.
    await tester.pumpWidget(const ShahnamehApp());

    var booted = false;
    for (int i = 0; i < 120 && !booted; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 50));
      booted = find.byType(NavigationBar).evaluate().isNotEmpty;
    }
    expect(booted, true, reason: 'پوستهٔ AppShell با داده‌ها بارگذاری نشد');

    // زمان ساختگی را تا آستانهٔ مهلت درخواست‌های شبکه جلو می‌بریم تا تایمرهای
    // معلق، پایان تست را خطادار نکنند.
    await tester.pump(const Duration(seconds: 9));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(AppShell), findsOneWidget,
        reason: 'پوستهٔ نسخهٔ ۵ باید صفحهٔ اصلی باشد');
    expect(find.byType(StoryLineScreen), findsNothing,
        reason: 'صفحهٔ خط داستانی دیگر نباید خانهٔ برنامه باشد');
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('خانه'), findsWidgets);
    expect(find.text('دانشنامه'), findsWidgets);
    expect(find.text('کودکان'), findsWidgets);
    expect(find.text('نقشه'), findsWidgets);
    expect(find.textContaining('به نام خداوند جان و خرد'), findsOneWidget,
        reason: 'داشبورد خانه باید دیده شود');

    // ---------- ۲) رفتن به تب نقشه ----------
    await tester.tap(find.text('نقشه').last);
    await tester.pump(const Duration(milliseconds: 300));

    // بارخوانی اطلس به زمان واقعی نیاز دارد
    var mapReady = false;
    for (int i = 0; i < 40 && !mapReady; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 50));
      mapReady = find.textContaining('زابلستان').evaluate().isNotEmpty;
    }
    expect(mapReady, true, reason: 'اطلس نقشه بارگذاری نشد');
    expect(find.text('نقشه جغرافیایی شاهنامه'), findsOneWidget);
    expect(find.byType(MapScreen), findsOneWidget);

    // ---------- ۳) تغییر لایهٔ جغرافیایی (اساطیری) ----------
    // نوار لایه‌ها با SingleChildScrollView همهٔ چیپ‌ها را همیشه در درخت نگه
    // می‌دارد؛ پس چیپ‌ها بدون اسکرول هم پیدا و قابل‌لمس‌اند.
    await tester.tap(find.text('اساطیری (اوستایی)'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('ایران‌ویج'), findsWidgets,
        reason: 'پس از تغییر لایه، پنل مکان اساطیری دیده می‌شود');

    // ---------- ۴) بازگشت به نمای جامع و انتخاب زابلستان ----------
    await tester.tap(find.text('نمای جامع ایران بزرگ'));
    await tester.pump(const Duration(milliseconds: 300));

    final placePin = find.text('زابلستان و نیمروز');
    expect(placePin, findsWidgets,
        reason: 'در نمای جامع، پین زابلستان روی اطلس هست');
    // بوم اطلس بزرگ‌تر از کادر دید است (InteractiveViewer با constrained:false)
    // و پین ممکن است بیرون از کادر اولیه باشد؛ مثل کاربر واقعی، اطلس را
    // طوری جابه‌جا می‌کنیم که پین به مرکز دید بیاید، بعد ضربه می‌زنیم.
    final viewer = find.byType(InteractiveViewer);
    final viewCenter = tester.getCenter(viewer.first);
    final pinCenter = tester.getCenter(placePin.first);
    await tester.drag(viewer.first, viewCenter - pinCenter);
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    // تپ روی پین: خودِ GestureDetector پین هدف واقعی ضربه است
    // (RenderParagraph متنی hit-test نمی‌شود؛ هشدار warnIfMissed بی‌اثر است).
    await tester.tap(placePin, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));

    // ---------- ۵) گشودن داستانِ گره‌خورده با شناسهٔ ثابت گنجور ----------
    // کارت پایین اطلس: دکمهٔ «نمایش داستان‌های مرتبط» → شیت → تیتر ثابت داده
    final storiesButton = find.textContaining('نمایش داستان‌های مرتبط');
    expect(storiesButton, findsOneWidget,
        reason: 'دکمهٔ داستان‌های مرتبط باید در کارت پایین اطلس باشد');
    await tester.tap(storiesButton);
    await tester.pumpAndSettle(const Duration(milliseconds: 400));

    final storyChip = find.text('داستان رستم و شغاد');
    expect(storyChip, findsOneWidget,
        reason: 'تیتر داستان باید از ارجاع ثابت دادهٔ نقشه بیاید');
    await tester.tap(storyChip);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(StoryEpisodesScreen), findsOneWidget,
        reason: 'چیپ داستانِ مکان باید صفحهٔ بخش‌های همان داستان را باز کند');

    // ---------- ۶) بازگشت از داستان به نقشه ----------
    // بازگشت با دکمهٔ Material نوار بالای صفحهٔ داستان
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(find.byType(StoryEpisodesScreen), findsNothing);
    expect(find.text('نقشه جغرافیایی شاهنامه'), findsOneWidget);
  });
}
