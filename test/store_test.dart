import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shahnameh_app/main.dart';

/// تست‌های حافظهٔ مطالعه: نشان‌گذاری، یادداشت، برجسته‌سازی، تاریخچه و موقعیت دقیق
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('نشان‌گذاری بیت: افزودن و برداشتن', () async {
    final r1 = await ReadingStore.toggleVerseBookmark(
        catId: 48, epId: 1459, ci: 3, n: 4, t: 'متن بیت', s: 'سهراب', e: 'بخش ۱');
    expect(r1, 'added');
    final list = await ReadingStore.verseBookmarks();
    expect(list.length, 1);
    expect(list.first['k'], '48-1459-3');
    final r2 = await ReadingStore.toggleVerseBookmark(
        catId: 48, epId: 1459, ci: 3, n: 4, t: 'متن بیت', s: 'سهراب', e: 'بخش ۱');
    expect(r2, 'removed');
    expect((await ReadingStore.verseBookmarks()).length, 0);
  });

  test('یادداشت: ذخیره، به‌روزرسانی و حذف', () async {
    final key = ReadingStore.refKey(49, 1500, 2);
    await ReadingStore.setNote(key, 'یادداشت اول');
    expect((await ReadingStore.notes())[key], 'یادداشت اول');
    await ReadingStore.setNote(key, 'ویراسته');
    expect((await ReadingStore.notes())[key], 'ویراسته');
    await ReadingStore.setNote(key, '   ');
    expect((await ReadingStore.notes()).containsKey(key), isFalse);
  });

  test('برجسته‌سازی: ثبت رنگ معتبر و برداشتن', () async {
    final key = ReadingStore.refKey(55, 1600, 5);
    await ReadingStore.setHighlight(key, 2);
    expect((await ReadingStore.highlights())[key], 2);
    // شمارهٔ رنگ خارج از بازه ثبت نمی‌شود
    await ReadingStore.setHighlight(key, 99);
    expect((await ReadingStore.highlights())[key], 2);
    await ReadingStore.setHighlight(key, null);
    expect((await ReadingStore.highlights()).containsKey(key), isFalse);
  });

  test('تاریخچه: یک ردیف برای هر بخش و سقف ۶۰ ردیف', () async {
    for (int i = 0; i < 70; i++) {
      await ReadingStore.addHistory(
          catId: 40, epId: 1000 + i, ci: i, n: i + 1, t: 't$i', s: 's$i', e: 'e$i');
    }
    final list = await ReadingStore.history();
    expect(list.length, 60);
    // بازگشایی همان بخش، ردیف تکراری نمی‌سازد و به بالای فهرست می‌آید
    await ReadingStore.addHistory(
        catId: 40, epId: 1069, ci: 69, n: 70, t: 't69', s: 's69', e: 'e69');
    final list2 = await ReadingStore.history();
    expect(list2.length, 60);
    expect(list2.first['epId'], 1069);
  });

  test('موقعیت دقیق: ذخیره و بازیابی آخرین بیت', () async {
    await ReadingStore.savePosition(
        catId: 48, epId: 1459, ci: 7, n: 8, s: 'سهراب', e: 'بخش ۲');
    final pos = await ReadingStore.positionFor(48);
    expect(pos, isNotNull);
    expect(pos!['ci'], 7);
    expect(pos['n'], 8);
    expect(await ReadingStore.positionFor(99), isNull);
  });
}
