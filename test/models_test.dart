import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shahnameh_app/main.dart';

void main() {
  group('تبدیل ارقام فارسی', () {
    test('toFa اعداد را درست تبدیل می‌کند', () {
      expect(toFa(12345), '۱۲۳۴۵');
      expect(toFa(0), '۰');
      expect(toFa('12 بیت'), '۱۲ بیت');
    });

    test('toFa متن بدون رقم را دست‌نخورده نگه می‌دارد', () {
      expect(toFa('سهراب'), 'سهراب');
    });
  });

  group('نرمال‌سازی جست‌وجوی فارسی', () {
    test('ی و ک عربی با حروف فارسی یکسان می‌شوند', () {
      expect(normalizePersianSearch('كيان'), normalizePersianSearch('کیان'));
      expect(normalizePersianSearch('على'), normalizePersianSearch('علی'));
    });

    test('اعراب و نیم‌فاصله در جست‌وجو مانع تطبیق نمی‌شوند', () {
      expect(
        normalizePersianSearch('می‌رَوَد'),
        normalizePersianSearch('می رود'),
      );
    });

    test('فاصله‌های متوالی یکسان می‌شوند', () {
      expect(
        normalizePersianSearch('رستم   و   سهراب'),
        normalizePersianSearch('رستم و سهراب'),
      );
    });
  });

  group('پاک‌سازی واژه', () {
    test('حذف اعراب و علائم', () {
      expect(stripDiacritics('خداوندِ'), 'خداوند');
      expect(stripDiacritics('بُرد،'), 'برد');
      expect(stripDiacritics('«رستم»'), 'رستم');
    });
  });

  group('مدل داده شاهنامه', () {
    test('Verse.fromJson همه فیلدها را می‌خواند', () {
      final v = Verse.fromJson({
        'ci': 7,
        'm1': 'به نام خداوند جان و خرد',
        'm2': 'کز این برتر اندیشه بر نگذرد',
        'sum': 'ستایش آفریدگار',
      });
      expect(v.coupletIndex, 7);
      expect(v.firstHemistich, 'به نام خداوند جان و خرد');
      expect(v.secondHemistich, 'کز این برتر اندیشه بر نگذرد');
      expect(v.summary, 'ستایش آفریدگار');
      expect(v.fullText, contains('خرد'));
    });

    test('Verse.fromJson با فیلدهای گم‌شده نمی‌شکند', () {
      final v = Verse.fromJson({});
      expect(v.firstHemistich, '');
      expect(v.summary, '');
      expect(v.coupletIndex, 0);
    });

    test('StoryEpisode.fromJson صوت و ابیات را می‌خواند', () {
      final ep = StoryEpisode.fromJson({
        'id': 1321,
        'title': 'بخش ۱',
        'intro': 'خلاصه واقعی گنجور',
        'ganjoorUrl': 'https://ganjoor.net/ferdousi/shahname/aghaz/sh1',
        'audio': [
          {'title': 'خوانش', 'url': 'https://i.ganjoor.net/a2/1321-fh.mp3'}
        ],
        'verses': [
          {'ci': 0, 'm1': 'مصراع یک', 'm2': 'مصراع دو', 'sum': 'معنی'},
        ],
      });
      expect(ep.id, 1321);
      expect(ep.audio.length, 1);
      expect(ep.audio.first.url, contains('ganjoor'));
      expect(ep.verses.length, 1);
      expect(ep.verses.first.summary, 'معنی');
    });

    test('StorySection.fromJson ساختار کامل را می‌خواند', () {
      final section = StorySection.fromJson({
        'catId': 48,
        'title': 'سهراب',
        'era': 'شاهنامه فردوسی',
        'intro': 'معرفی',
        'scholarEnd': 'روایت پژوهشگران',
        'ganjoorUrl': 'https://ganjoor.net/ferdousi/shahname/sohrab',
        'episodes': [
          {
            'id': 1459,
            'title': 'بخش ۱',
            'intro': 'خ',
            'verses': [],
          }
        ],
      });
      expect(section.catId, 48);
      expect(section.title, 'سهراب');
      expect(section.episodes.length, 1);
    });
  });

  group('حالت مطالعه', () {
    test('modeFromString و modeToString قرینه‌اند', () {
      for (final m in ReadingMode.values) {
        expect(modeFromString(modeToString(m)), m);
      }
      expect(modeFromString(null), ReadingMode.light);
      expect(modeFromString('نامعتبر'), ReadingMode.light);
    });
  });

  group('پارس داده واقعی نمونه', () {
    test('JSON تولیدشده توسط fetch_shahnameh.py به‌درستی پارس می‌شود', () {
      // داده نمونه‌ای هم‌ساختار با خروجی واقعی اسکریپت
      const sample = '''
      [
        {
          "catId": 34,
          "title": "آغاز کتاب",
          "era": "شاهنامه فردوسی",
          "intro": "راهنمای داستان",
          "scholarEnd": "روایت شاهنامه‌پژوهان",
          "ganjoorUrl": "https://ganjoor.net/ferdousi/shahname/aghaz",
          "episodes": [
            {
              "id": 1321,
              "title": "بخش ۱ - آغاز کتاب",
              "intro": "خلاصه گنجور",
              "scholarAnalysis": "",
              "ganjoorUrl": "https://ganjoor.net/ferdousi/shahname/aghaz/sh1",
              "audio": [],
              "verses": [
                {"ci": 0, "m1": "به نام خداوندِ جان و خرد", "m2": "کز این برتر، اندیشه، بر نگذرد", "sum": "به نام آفریدگار جان و خرد"}
              ]
            }
          ]
        }
      ]
      ''';
      final List<dynamic> list = json.decode(sample);
      final stories = list.map((e) => StorySection.fromJson(e)).toList();
      expect(stories.length, 1);
      expect(stories.first.episodes.first.verses.first.summary, isNotEmpty);
    });
  });
}
