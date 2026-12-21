import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shahnameh_app/main.dart';

void main() {
  testWidgets('صفحه «درباره و منابع» بدون خطا ساخته می‌شود و منابع را نشان می‌دهد',
      (tester) async {
    // صفحه بلند تا همه آیتم‌های ListView ساخته و دیده شوند
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    await tester.pump();

    expect(find.text('درباره و منابع'), findsOneWidget);
    expect(find.textContaining('گنجور'), findsWidgets);
    expect(find.textContaining('معین'), findsWidgets);
    expect(find.textContaining('وزیرمتن'), findsWidgets);
    expect(find.textContaining(toFa(kAppVersion)), findsOneWidget);
  });

  testWidgets('کارت بیت، شماره بیت فارسی و معنی را نشان می‌دهد',
      (tester) async {
    final verse = Verse(
      coupletIndex: 0,
      firstHemistich: 'به نام خداوند جان و خرد',
      secondHemistich: 'کز این برتر اندیشه بر نگذرد',
      summary: 'ستایش آفریدگار خردمند',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: VerseCard(
              verse: verse,
              number: 1,
              hints: const [],
              fontSize: 18,
              lookupWord: (_) => null,
              onWordTap: (_) {},
              onCopy: () {},
              onShare: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('بیت ۱'), findsOneWidget);
    expect(find.textContaining('معنی بیت'), findsWidgets);
    expect(find.textContaining('ستایش آفریدگار'), findsOneWidget);
  });
}
