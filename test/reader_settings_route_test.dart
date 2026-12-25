import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shahnameh_app/main.dart';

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
}
