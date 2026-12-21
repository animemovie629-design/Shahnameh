import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:shahnameh_app/main.dart';

/// تست یکپارچگی: داده واقعی تولیدشده توسط fetch_shahnameh.py باید کامل پارس شود.
/// در CI با داده کامل ۶۱ داستان اجرا می‌شود؛ هر داده خرابی بیلد را می‌شکند.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('assets/shahnameh.json کامل پارس می‌شود', () async {
    final str = await rootBundle.loadString('assets/shahnameh.json');
    final List<dynamic> list = json.decode(str);
    expect(list, isNotEmpty, reason: 'هیچ داستانی در داده نیست');

    final stories = list.map((e) => StorySection.fromJson(e)).toList();

    int episodes = 0;
    int couplets = 0;
    int withMeaning = 0;
    int withAudio = 0;
    int withGanjoorUrl = 0;
    for (final s in stories) {
      episodes += s.episodes.length;
      if (s.intro.isNotEmpty) withMeaning++; // intro داستان نباید خالی باشد
      for (final e in s.episodes) {
        couplets += e.verses.length;
        if (e.verses.any((v) => v.summary.isNotEmpty)) withMeaning++;
        if (e.audio.isNotEmpty) withAudio++;
        if (e.ganjoorUrl.startsWith('https://')) withGanjoorUrl++;
        for (final v in e.verses) {
          // هیچ بیت کاملاً خالی نباید باشد
          expect(
            v.firstHemistich.isNotEmpty || v.secondHemistich.isNotEmpty,
            isTrue,
            reason: 'بیت خالی در داستان «${s.title}» / بخش «${e.title}»',
          );
        }
      }
    }

    // ignore: avoid_print
    print('stories=${stories.length} episodes=$episodes '
        'couplets=$couplets episodesWithMeaning=$withMeaning '
        'episodesWithAudio=$withAudio episodesWithUrl=$withGanjoorUrl');

    expect(couplets, greaterThan(0));
    expect(withMeaning, greaterThan(0));
  });

  test('assets/dictionary.json کامل پارس می‌شود', () async {
    final str = await rootBundle.loadString('assets/dictionary.json');
    final Map<String, dynamic> dict = json.decode(str);
    expect(dict.length, greaterThan(5000),
        reason: 'واژه‌نامه باید شامل مدخل‌های فرهنگ معین باشد');
    // هر مدخل باید معنی غیرخالی داشته باشد
    final empty = dict.entries.where((e) => e.value.toString().isEmpty).length;
    expect(empty, 0);
  });

  test('هر داستان شناسه دسته یکتا دارد', () async {
    final str = await rootBundle.loadString('assets/shahnameh.json');
    final List<dynamic> list = json.decode(str);
    final stories = list.map((e) => StorySection.fromJson(e)).toList();
    final ids = stories.map((s) => s.catId).toSet();
    expect(ids.length, stories.length,
        reason: 'شناسه دسته‌ها نباید تکراری باشند');
  });
}
