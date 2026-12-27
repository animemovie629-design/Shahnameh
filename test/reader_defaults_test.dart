import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shahnameh_app/main.dart';

/// پیش‌فرض‌های کاربر تازه (از 5.0.3 به بعد): شعرِ خالص مثل کتاب —
/// معنی بیت و معنی واژه خاموش؛ حالت کتاب خاموش؛ شمارهٔ بیت‌ها روشن.
/// این تست جلوی برگشتِ ناخواستهٔ پیش‌فرض‌ها در تغییرهای آینده را می‌گیرد.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('پیش‌فرض‌های کاربر تازه: معنی بیت و معنی واژه خاموش است', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final s = await ReaderSettings.load();
    expect(s.showMeaning, false,
        reason: 'معنی بیت باید برای کاربر تازه خاموش باشد');
    expect(s.showWordMeaning, false,
        reason: 'معنی واژه‌ها باید برای کاربر تازه خاموش باشد');
    expect(s.bookMode, false, reason: 'حالت کتاب پیش‌فرض خاموش است');
    expect(s.showVerseNumbers, true,
        reason: 'شمارهٔ بیت‌ها در حالت کتاب پیش‌فرض روشن است');
    expect(s.showHints, true, reason: 'راهنمای واژگان پیش‌فرض روشن است');
  });
}
