import 'package:flutter_test/flutter_test.dart';
import 'package:shahnameh_app/main.dart';

/// بستهٔ ۱+۲ — جست‌وجوی نام‌های مستعار، عضویت چنددسته‌ای و مدل شجره‌نامه.
/// بر پایهٔ snippet پیشنهادی کاربر؛ گسترش‌یافته با رفتارهای تازهٔ این بسته.
void main() {
  test('نام‌های جایگزین در جست‌وجوی دانشنامه پیدا می‌شوند', () {
    final c = CharacterInfo.fromJson({
      'id': 'sample', 'name': 'نام اصلی', 'aka': 'لقب',
      'aliases': ['صورت جایگزین', 'املای دیگر'],
      'role': 'پهلوان', 'era': 'پهلوانی', 'desc': 'شرح آزمایشی',
      'categoryKey': 'heroes', 'categoryKeys': ['heroes', 'women'],
    });
    expect(c.matchesQuery('صورت جایگزین'), isTrue);
    expect(c.matchesQuery('املای دیگر'), isTrue);
    expect(c.matchesQuery('لقب'), isTrue);
    expect(c.matchesQuery('نام اصلی'), isTrue);
    // پرس‌وجوی نرمال‌شده (فاصله/نیم‌فاصله) هم باید بخواند
    expect(c.matchesQuery('صورت جایگزین'), isTrue);
    expect(c.categoryKeys, contains('women'));
    // نبود پرس‌وجو یعنی همه
    expect(c.matchesQuery(''), isTrue);
    expect(c.matchesQuery('ندارد'), isFalse);
  });

  test('بدون categoryKeys مدل باید با سازگاری کامل ساخته شود', () {
    final c = CharacterInfo.fromJson({
      'id': 'legacy', 'name': 'قدیمی', 'role': 'شاه',
      'era': 'تاریخی', 'desc': 'شرح آزمایشی قدیمی',
    });
    expect(c.categoryKeys, isEmpty);
    expect(c.categoryKey, 'heroes');
    expect(c.matchesQuery('قدیمی'), isTrue);
  });

  test('فیلتر چنددسته‌ای: عضویت در هر یک از دسته‌ها کافی است', () {
    final list = <CharacterInfo>[
      CharacterInfo.fromJson({
        'id': 'a', 'name': 'الف', 'role': 'شاه', 'era': 'e',
        'desc': 'شرح آزمایشی الف', 'categoryKey': 'heroes',
        'categoryKeys': ['heroes', 'women'],
      }),
      CharacterInfo.fromJson({
        'id': 'b', 'name': 'ب', 'role': 'بانو', 'era': 'e',
        'desc': 'شرح آزمایشی ب', 'categoryKey': 'women',
        'categoryKeys': ['women'],
      }),
    ];
    final hit = list
        .where((c) => c.categoryKey == 'women' || c.categoryKeys.contains('women'))
        .toList();
    expect(hit.map((c) => c.id), containsAll(['a', 'b']));
  });

  test('عضو شجره‌نامه فیلد اطمینان روابط را می‌خواند', () {
    final m = GenealogyMember.fromJson({
      'id': 'g1', 'name': 'عضو آزمایشی', 'roleCat': 'پهلوان', 'roleText': '',
      'father': 'g0', 'conf': {'father': 'بالا', 'spouses': 'متوسط'},
    });
    expect(m.conf['father'], 'بالا');
    expect(m.conf['spouses'], 'متوسط');
    expect(m.father, 'g0');
  });
}
