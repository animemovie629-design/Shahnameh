# -*- coding: utf-8 -*-
"""
make_icon.py — دو وظیفه در CI:
۱) ساخت آیکون اپلیکیشن شاهنامه (شمسه هشت‌پر ایرانی)
۲) «مونتاژ معماری نسخه ۵»: وصلهٔ idempotent روی lib/main.dart برای اتصال
   داشبورد + نوار ناوبری + سه دوره + دانشنامهٔ ۴ دسته به کد اصلی.
   کد جدید در lib/shahnameh5_*.dart است و این اسکریپت فقط آن‌ها را سیم‌کشی می‌کند.
   اگر main.dart از قبل وصله شده باشد (مارکر موجود)، دوباره کاری نمی‌کند.
۳) بازتولید assets/characters.json در ۴ دستهٔ حرفه‌ای + اصلاح غلط‌های املایی
   (سوهراب→سهراب و...) + افزودن شخصیت‌های ناقص — idempotent.
"""
import math
import os
import re
import sys

from PIL import Image, ImageDraw

os.makedirs("assets/icon", exist_ok=True)

NAVY = (20, 33, 61)
NAVY_DARK = (13, 22, 41)
GOLD = (212, 175, 55)
GOLD_LIGHT = (243, 220, 130)
GOLD_DARK = (156, 122, 32)


def eight_point_star(cx, cy, r_outer, r_inner_ratio=0.42, rotation=0.0):
    """مختصات شمسه هشت‌پر (اشتراک دو مربع ۴۵ درجه چرخیده)."""
    pts = []
    n = 16
    for i in range(n):
        angle = rotation + (math.pi * i) / (n / 2)
        if i % 2 == 0:
            r = r_outer
        else:
            r = r_outer * r_inner_ratio * 1.55
        pts.append((cx + r * math.sin(angle), cy - r * math.cos(angle)))
    return pts


def make_base(size, transparent_bg=False):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0) if transparent_bg else NAVY + (255,))
    d = ImageDraw.Draw(img)
    c = size / 2

    if not transparent_bg:
        # پس‌زمینه با سایه‌روشن شعاعی نرم
        for i in range(int(c), 0, -1):
            t = 1 - i / c
            col = tuple(int(NAVY[k] + (NAVY_DARK[k] - NAVY[k]) * (1 - t)) for k in range(3)) + (255,)
            d.ellipse([c - i, c - i, c + i, c + i], fill=col)

        # حلقه‌های تزیینی طلایی
        ring1 = size * 0.415
        ring2 = size * 0.365
        d.ellipse([c - ring1, c - ring1, c + ring1, c + ring1], outline=GOLD_DARK + (255,), width=max(2, size // 90))
        d.ellipse([c - ring2, c - ring2, c + ring2, c + ring2], outline=GOLD + (255,), width=max(2, size // 60))

    # شمسه بیرونی
    outer = eight_point_star(c, c, size * 0.30)
    d.polygon(outer, fill=GOLD + (255,), outline=GOLD_DARK + (255,), width=max(2, size // 110))

    # شمسه میانی (۴۵ درجه چرخیده، روشن‌تر)
    inner = eight_point_star(c, c, size * 0.185, rotation=math.pi / 8)
    d.polygon(inner, fill=GOLD_LIGHT + (255,), outline=GOLD_DARK + (255,), width=max(2, size // 130))

    # هسته مرکزی
    core_r = size * 0.055
    d.ellipse([c - core_r, c - core_r, c + core_r, c + core_r], fill=GOLD_DARK + (255,))
    core_r2 = size * 0.03
    d.ellipse([c - core_r2, c - core_r2, c + core_r2, c + core_r2], fill=GOLD_LIGHT + (255,))

    # چهار نقطه تزیینی اطراف
    for ang in (0, math.pi / 2, math.pi, 3 * math.pi / 2):
        x = c + size * 0.335 * math.sin(ang)
        y = c - size * 0.335 * math.cos(ang)
        r = size * 0.014
        d.ellipse([x - r, y - r, x + r, y + r], fill=GOLD + (255,))

    return img


def build_icons():
    icon = make_base(1024)
    icon.save("assets/icon/icon.png")

    # آیکون foreground اندروید adaptive: محتوا در ناحیه امن (۶۶٪) با پس‌زمینه شفاف
    fg = make_base(1024, transparent_bg=True)
    scale = 0.82
    fg = fg.resize((int(1024 * scale), int(1024 * scale)), Image.LANCZOS)
    canvas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    off = (1024 - fg.size[0]) // 2
    canvas.paste(fg, (off, off), fg)
    canvas.save("assets/icon/icon_foreground.png")

    print("Icons saved: assets/icon/icon.png, assets/icon/icon_foreground.png")


# ===========================================================================
# مونتاژ معماری نسخه ۵ — وصلهٔ idempotent روی lib/main.dart
# ===========================================================================
MAIN_DART = os.path.join("lib", "main.dart")
PATCH_MARKER = "shahnameh5_home.dart"

PATCHES = [
    # ۰) سربرگ نسخه
    (
        "// شاهنامه فردوسی — نسخه ۴\n",
        "// شاهنامه فردوسی — نسخه ۵ (داشبورد + سه دوره + کودکان + نقشه)\n",
    ),
    # ۱) ایمپورت‌ها
    (
        "import 'package:url_launcher/url_launcher.dart';\n",
        "import 'package:url_launcher/url_launcher.dart';\n"
        "\n"
        "// معماری نسخه ۵ — داشبورد، سه دوره، دانشنامهٔ ۴ دسته (مونتاژشده با make_icon.py)\n"
        "import 'shahnameh5_data.dart';\n"
        "import 'shahnameh5_home.dart';\n",
    ),
    # ۲) خانهٔ برنامه → پوستهٔ ناوبری
    (
        "      home: _settingsLoaded\n"
        "          ? StoryLineScreen(\n"
        "              settings: _settings,\n"
        "              onSettingsChanged: _updateSettings,\n"
        "            )\n",
        "      home: _settingsLoaded\n"
        "          ? AppShell(\n"
        "              settings: _settings,\n"
        "              onSettingsChanged: _updateSettings,\n"
        "            )\n",
    ),
    # ۳) پارامترهای دورهٔ StoryLineScreen
    (
        "class StoryLineScreen extends StatefulWidget {\n"
        "  final ReaderSettings settings;\n"
        "  final ValueChanged<ReaderSettings> onSettingsChanged;\n"
        "\n"
        "  const StoryLineScreen({\n"
        "    super.key,\n"
        "    required this.settings,\n"
        "    required this.onSettingsChanged,\n"
        "  });\n",
        "class StoryLineScreen extends StatefulWidget {\n"
        "  final ReaderSettings settings;\n"
        "  final ValueChanged<ReaderSettings> onSettingsChanged;\n"
        "  /// فیلتر دورهٔ شاهنامه (وقتی از صفحهٔ سه دوره باز می‌شود).\n"
        "  final ShahnamehPeriod? period;\n"
        "  /// داده‌های ازپیش‌بارگذاری‌شده از پوستهٔ اصلی — از دوبارِ خواندن فایل‌ها جلوگیری می‌کند.\n"
        "  final List<StorySection>? initialStories;\n"
        "  final Map<String, String>? initialDictionary;\n"
        "  /// اگر درست باشد، بلافاصله آخرین بیتِ مطالعه باز می‌شود (ادامهٔ دقیق).\n"
        "  final bool autoContinue;\n"
        "\n"
        "  const StoryLineScreen({\n"
        "    super.key,\n"
        "    required this.settings,\n"
        "    required this.onSettingsChanged,\n"
        "    this.period,\n"
        "    this.initialStories,\n"
        "    this.initialDictionary,\n"
        "    this.autoContinue = false,\n"
        "  });\n",
    ),
    # ۴) بارگذاری ازپیش‌بارگذاری‌شده در _initData
    (
        "      final String shahnamehStr =\n"
        "          await rootBundle.loadString('assets/shahnameh.json');\n"
        "      final List<dynamic> shahnamehJson = json.decode(shahnamehStr);\n"
        "      final loadedStories =\n"
        "          shahnamehJson.map((e) => StorySection.fromJson(e)).toList();\n"
        "\n"
        "      final String dictStr =\n"
        "          await rootBundle.loadString('assets/dictionary.json');\n"
        "      final Map<String, dynamic> dictJson = json.decode(dictStr);\n"
        "      final loadedDict = dictJson.map((k, v) => MapEntry(k, v.toString()));\n",
        "      List<StorySection> loadedStories;\n"
        "      Map<String, String> loadedDict;\n"
        "      if (widget.initialStories != null) {\n"
        "        loadedStories = widget.initialStories!;\n"
        "        loadedDict = widget.initialDictionary ?? {};\n"
        "      } else {\n"
        "        final String shahnamehStr =\n"
        "            await rootBundle.loadString('assets/shahnameh.json');\n"
        "        final List<dynamic> shahnamehJson = json.decode(shahnamehStr);\n"
        "        loadedStories =\n"
        "            shahnamehJson.map((e) => StorySection.fromJson(e)).toList();\n"
        "\n"
        "        final String dictStr =\n"
        "            await rootBundle.loadString('assets/dictionary.json');\n"
        "        final Map<String, dynamic> dictJson = json.decode(dictStr);\n"
        "        loadedDict = dictJson.map((k, v) => MapEntry(k, v.toString()));\n"
        "      }\n",
    ),
    # ۵) اعمال فیلتر دوره پس از بارگذاری + ادامهٔ دقیق خودکار
    (
        "      _fetchOnlineUpdates();\n"
        "    } catch (_) {",
        "      // فیلتر دورهٔ فعال (در صورت وجود) + جست‌وجو و نشان‌ها اعمال شود.\n"
        "      _applyFilters();\n"
        "      _fetchOnlineUpdates();\n"
        "      if (widget.autoContinue && _continueStory != null) {\n"
        "        WidgetsBinding.instance.addPostFrameCallback((_) {\n"
        "          if (mounted) _openContinue();\n"
        "        });\n"
        "      }\n"
        "    } catch (_) {",
    ),
    # ۶) فیلتر دوره در _applyFilters
    (
        "      filteredStories = allStories.where((s) {\n"
        "        final matchesBookmark =\n",
        "      filteredStories = allStories.where((s) {\n"
        "        if (widget.period != null &&\n"
        "            periodOfCatId(s.catId) != widget.period) {\n"
        "          return false;\n"
        "        }\n"
        "        final matchesBookmark =\n",
    ),
    # ۷) عنوان AppBar بر پایهٔ دوره
    (
        "        title: const Text('شاهنامه فردوسی',\n"
        "            style: TextStyle(fontWeight: FontWeight.bold)),\n"
        "        actions: [\n"
        "          IconButton(\n"
        "            tooltip: 'کتابخانه من (نشان‌ها، یادداشت‌ها، تاریخچه)',\n",
        "        title: Text(\n"
        "            widget.period != null\n"
        "                ? periodTitle(widget.period!)\n"
        "                : 'شاهنامه فردوسی',\n"
        "            style: const TextStyle(fontWeight: FontWeight.bold)),\n"
        "        actions: [\n"
        "          IconButton(\n"
        "            tooltip: 'کتابخانه من (نشان‌ها، یادداشت‌ها، تاریخچه)',\n",
    ),
    # ۸) حذف دکمه‌های دانشنامه/درباره از StoryLineScreen (حالا برگهٔ جدا دارند)
    (
        "          IconButton(\n"
        "            tooltip: 'دانشنامه شخصیت‌ها و داستان‌ها',\n"
        "            icon: const Icon(Icons.groups),\n"
        "            onPressed: () => Navigator.push(\n"
        "              context,\n"
        "              MaterialPageRoute(\n"
        "                builder: (context) => EncyclopediaScreen(\n"
        "                  stories: allStories,\n"
        "                  onOpenStory: _openStory,\n"
        "                  onOpenVerse: (story, epIdx, verseIdx) =>\n"
        "                      _openEpisode(story, epIdx, initialVerseIndex: verseIdx),\n"
        "                ),\n"
        "              ),\n"
        "            ),\n"
        "          ),\n"
        "          IconButton(\n"
        "            tooltip: 'درباره و منابع',\n"
        "            icon: const Icon(Icons.info_outline),\n"
        "            onPressed: () => Navigator.push(context,\n"
        "                MaterialPageRoute(builder: (context) => const AboutScreen())),\n"
        "          ),\n",
        "",
    ),
    # ۹) فیلد category در CharacterInfo
    (
        "  final String desc;\n"
        "  final String? father;\n",
        "  final String desc;\n"
        "  final String category; // heroes / gods / demons / beasts\n"
        "  final String? father;\n",
    ),
    # ۱۰) سازندهٔ CharacterInfo
    (
        "    required this.desc,\n"
        "    this.father,\n",
        "    required this.desc,\n"
        "    this.category = '',\n"
        "    this.father,\n",
    ),
    # ۱۱) fromJson برای category
    (
        "      desc: j['desc']?.toString() ?? '',\n"
        "      father: j['father']?.toString(),\n",
        "      desc: j['desc']?.toString() ?? '',\n"
        "      category: j['category']?.toString() ?? '',\n"
        "      father: j['father']?.toString(),\n",
    ),
    # ۱۲) getter دستهٔ معتبر
    (
        "  bool matchesQuery(String q) {\n"
        "    if (q.isEmpty) return true;\n"
        "    return normalizePersianSearch('$name $aka').contains(q);\n"
        "  }",
        "  /// کلید دستهٔ معتبر (برای دادهٔ قدیمیِ بدون دسته، بر پایهٔ نقش حدس می‌زند).\n"
        "  String get categoryKey {\n"
        "    if (kCharacterCategories.containsKey(category)) return category;\n"
        "    if (role == 'دشمن') return 'demons';\n"
        "    return 'heroes';\n"
        "  }\n"
        "\n"
        "  bool matchesQuery(String q) {\n"
        "    if (q.isEmpty) return true;\n"
        "    return normalizePersianSearch('$name $aka').contains(q);\n"
        "  }",
    ),
    # ۱۳) فیلتر دسته در دانشنامه
    (
        "  String _query = '';\n"
        "  String _roleFilter = 'همه';\n"
        "  Timer? _debounce;\n",
        "  String _query = '';\n"
        "  String _roleFilter = 'همه';\n"
        "  String _categoryFilter = 'همه'; // همه + چهار دستهٔ حرفه‌ای\n"
        "  Timer? _debounce;\n",
    ),
    # ۱۴) getter فیلترشده با دسته‌ها
    (
        "  List<CharacterInfo> get _filtered {\n"
        "    final d = _data;\n"
        "    if (d == null) return const <CharacterInfo>[];\n"
        "    final q = normalizePersianSearch(_query);\n"
        "    return d.characters.where((c) {\n"
        "      if (_roleFilter != 'همه' && c.role != _roleFilter) return false;\n"
        "      return c.matchesQuery(q);\n"
        "    }).toList();\n"
        "  }",
        "  List<CharacterInfo> get _filtered {\n"
        "    final d = _data;\n"
        "    if (d == null) return const <CharacterInfo>[];\n"
        "    final q = normalizePersianSearch(_query);\n"
        "    final list = d.characters.where((c) {\n"
        "      if (_roleFilter != 'همه' && c.role != _roleFilter) return false;\n"
        "      if (_categoryFilter != 'همه' &&\n"
        "          kCharacterCategories[c.categoryKey] != _categoryFilter) {\n"
        "        return false;\n"
        "      }\n"
        "      return c.matchesQuery(q);\n"
        "    }).toList();\n"
        "    return sortCharactersByCategory(list);\n"
        "  }",
    ),
    # ۱۵) ردیف چیپ‌های چهار دسته بالای نقش‌ها
    (
        "        SizedBox(\n"
        "          height: 46,\n"
        "          child: ListView(\n"
        "            scrollDirection: Axis.horizontal,\n"
        "            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),\n"
        "            children: _roles\n",
        "        SizedBox(\n"
        "          height: 46,\n"
        "          child: ListView(\n"
        "            scrollDirection: Axis.horizontal,\n"
        "            padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),\n"
        "            children: categoryFilterChips(\n"
        "              context: context,\n"
        "              selected: _categoryFilter,\n"
        "              onSelect: (r) {\n"
        "                if (mounted) {\n"
        "                  setState(() => _categoryFilter = r);\n"
        "                }\n"
        "              },\n"
        "            ),\n"
        "          ),\n"
        "        ),\n"
        "        SizedBox(\n"
        "          height: 46,\n"
        "          child: ListView(\n"
        "            scrollDirection: Axis.horizontal,\n"
        "            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),\n"
        "            children: _roles\n",
    ),
    # ۱۶) نمایش دسته در صفحهٔ جزئیات شخصیت
    (
        "                const SizedBox(height: 6),\n"
        "                Text('دوره: ${c.era}',\n"
        "                    style: const TextStyle(\n"
        "                        fontSize: 12, color: Colors.grey)),\n",
        "                const SizedBox(height: 6),\n"
        "                Text(\n"
        "                    'دسته: ${kCharacterCategories[c.categoryKey] ?? c.categoryKey} • دوره: ${c.era}',\n"
        "                    style: const TextStyle(\n"
        "                        fontSize: 12, color: Colors.grey)),\n",
    ),
    # ۱۷) متن درباره — بخش اول
    (
        "            'این اپلیکیشن با هدف خوانش آسان و آفلاین شاهنامه ساخته شده است: '\n"
        "            'مرور خط داستانی از آغاز تا پایان، معنی هر بیت، واژه‌نامه جامع، '\n"
        "            'خوانش صوتی و یادداشت‌های شاهنامه‌پژوهان.',\n",
        "            'این اپلیکیشن با هدف خوانش آسان و آفلاین شاهنامه ساخته شده است: '\n"
        "            'داشبورد خانه با چهار برگه (خانه، دانشنامه، کودکان، نقشه)، '\n"
        "            'خوانش سه دورهٔ اساطیری و پهلوانی و تاریخی، معنی هر بیت، واژه‌نامه جامع، '\n"
        "            'خوانش صوتی و یادداشت‌های شاهنامه‌پژوهان.',\n",
    ),
    # ۱۸) متن درباره — بخش دوم
    (
        "            'تجربهٔ مطالعهٔ حرفه‌ای: نشان‌گذاری بیت با نگه‌داشتن انگشت، یادداشت شخصی، '\n"
        "            'برجسته‌سازی ابیات، تاریخچهٔ مطالعه و بازگشت دقیق به آخرین بیت؛ '\n"
        "            'دانشنامهٔ شخصیت‌ها با شجره‌نامه، مکان‌ها، خط زمانی و ابیات مرتبط؛ '\n"
        "            'مطالعهٔ تمام‌صفحه و تنظیمات پیشرفتهٔ قلم و فاصلهٔ مصراع‌ها.',\n",
        "            'تجربهٔ مطالعهٔ حرفه‌ای: نشان‌گذاری بیت با نگه‌داشتن انگشت، یادداشت شخصی، '\n"
        "            'برجسته‌سازی ابیات، تاریخچهٔ مطالعه و بازگشت دقیق به آخرین بیت؛ '\n"
        "            'دانشنامهٔ شخصیت‌ها در چهار دستهٔ پهلوانان و شهریاران، ایزدان و نیروهای مینوی، '\n"
        "            'دیوان و اژدهایان و دشمنان، و جانوران اساطیری با شجره‌نامه، مکان‌ها، خط زمانی و ابیات مرتبط؛ '\n"
        "            'قصه‌های شب کودکان با زمان مطالعه و پیام اخلاقی؛ '\n"
        "            'نقشهٔ جغرافیایی با دو لایهٔ اساطیری و حماسی-تاریخی و دیدگاه پژوهشگران؛ '\n"
        "            'مطالعهٔ تمام‌صفحه و تنظیمات پیشرفتهٔ قلم و فاصلهٔ مصراع‌ها.',\n",
    ),
]


def patch_main_dart() -> None:
    if not os.path.exists(MAIN_DART):
        print("make_icon: lib/main.dart not found — skip architecture patch.")
        return
    with open(MAIN_DART, "r", encoding="utf-8") as f:
        content = f.read()

    if PATCH_MARKER in content:
        print("make_icon: main.dart already assembled for v5 — patch skipped.")
        return

    applied = 0
    for i, (old, new) in enumerate(PATCHES):
        if new and new in content:
            continue  # قبلاً اعمال شده
        count = content.count(old)
        if count != 1:
            print(
                f"FATAL: patch #{i} anchor found {count} times (expected 1).\n"
                f"--- anchor start ---\n{old[:300]}\n--- anchor end ---",
                file=sys.stderr,
            )
            raise SystemExit(1)
        content = content.replace(old, new, 1)
        applied += 1

    with open(MAIN_DART, "w", encoding="utf-8") as f:
        f.write(content)
    print(f"make_icon: architecture v5 assembled into main.dart ({applied} patches).")


# ===========================================================================
# بازنویسی characters.json — چهار دستهٔ حرفه‌ای + اصلاح غلط‌ها + شخصیت‌های ناقص
# (منطق یکسان با اسکریپت build_characters؛ idempotent و fail-loud)
# ===========================================================================
CHARACTERS_JSON = os.path.join("assets", "characters.json")

CHAR_TYPOS = [
    ("سَم", "سام"),  # نام پدربزرگ رستم: سام پسر نریمان
    ("سوهراب", "سهراب"),
    ("اسفندایر", "اسفندیار"),
    ("افرسایاب", "افراسیاب"),
    ("طهمینه", "تهمینه"),
    ("گشتاسب", "گشتاسپ"),
    ("لهراسب", "لهراسپ"),
]

DEMON_IDS = {"zahhak", "salm", "tur", "afrasiyab", "garsivaz", "piran",
             "shaghad", "akvan", "bahramchobin"}
BEAST_IDS = {"simorgh", "rakhsh"}
GOD_IDS = {"soroush", "yazdan_bahram", "yazdan_mehr"}

NEW_CHARACTERS = [
    {"id": "soroush", "name": "سروش", "role": "ایزد", "era": "اساطیری",
     "category": "gods",
     "desc": ("ایزد پیام‌آور و نگهبان در فرهنگ ایران باستان؛ ندای خداوند را به انسان‌ها می‌رساند و "
              "مرز نیکی و بدی را پاس می‌دارد. در روایات حماسی، سروش یاور شاهان دادگستر — از کیومرث "
              "تا فریدون و کیخسرو — در دشواری‌هاست، سپر مردم در برابر دروغ و ستم است و هرگاه "
              "پهلوانی در راه نیکی تنها می‌ماند، پناه او می‌شود."),
     "aliases": ["سروش", "سروش پاک"], "places": [], "storyCats": [35]},
    {"id": "yazdan_bahram", "name": "بهرام (ایزد پیروزی)", "aka": "ورهران",
     "role": "ایزد", "era": "اساطیری", "category": "gods",
     "desc": ("ایزد پیروزی و توانمندی در ایران باستان؛ شاهان و پهلوانان پیش از نبرد از او یاری "
              "می‌خواستند و سوار بر اسب، نماد یاری غیبی بود. نام بهرام گور، شاه ساسانی شاهنامه، "
              "از همین ایزد است و داستان‌های شکار و جوان‌مردی او با یاد این ایزد پیوند دارد."),
     "aliases": ["بهرام", "ورهران", "بهرام ایزد"], "places": [], "storyCats": [83]},
    {"id": "yazdan_mehr", "name": "ایزد مهر", "aka": "میثرا", "role": "ایزد",
     "era": "اساطیری", "category": "gods",
     "desc": ("ایزد پیمان، دوستی و روشنایی در ایران باستان؛ واژهٔ «مهر» در زبان پارسی یادگار نام "
              "اوست و در شاهنامه نشانهٔ پیمان‌داری و جوان‌مردی است. نام ماه مهر نیز از او مانده "
              "و در فرهنگ حماسی، پای‌بندی به مهر، والاترین فضیلت پهلوانی به شمار می‌رفت."),
     "aliases": ["مهر", "میثرا", "ایزد مهر"], "places": [], "storyCats": []},
    {"id": "div_sepid", "name": "دیو سپید", "aka": "دیو سفید", "role": "دشمن",
     "era": "کیانی", "category": "demons",
     "desc": ("فرماندهٔ دیوان مازندران، پیکر سپید و جادویی که چشم کی‌کاووس و سپاهش را کور کرد و "
              "سال‌ها ایران را گرفتار ساخت. در خوان هفتم هفت‌خوان، رستم با یاری سیمرغ به جنگ او "
              "رفت، پهلوانانِ خفته در آتشِ جادویش را رهانید و سرانجام دیو سپید را کشت و چشم‌های "
              "شاه و همرزمانش را درمان کرد."),
     "aliases": ["دیو سپید", "دیو سفید"], "places": ["mazandaran"], "storyCats": [46]},
    {"id": "arjang", "name": "ارژنگ دیو", "aka": "ارژنگ", "role": "دشمن",
     "era": "کیانی", "category": "demons",
     "desc": ("دیوی سرشناس در راه هفت‌خوان رستم که راه رسیدن به کاووس را بر پهلوانان بسته بود؛ "
              "پیکری پیل‌وار و نیرنگ‌آمیز. در خوان ششم، رستم با او رزم کرد و سرانجام او را از "
              "میان برداشت و راه ادامهٔ خوان‌ها و گشایش مازندران گشود."),
     "aliases": ["ارژنگ", "ارژنگ دیو"], "places": ["mazandaran"], "storyCats": [46]},
    {"id": "gurdafarid", "name": "گردآفرید", "aka": "گردیه", "role": "بانو",
     "era": "کیانی", "category": "heroes",
     "desc": ("دختر گژدهم، سردار دژ سپید؛ بانویی دلیر که در نبرد سهراب با ایران، زره پوشید و "
              "کلاه‌خود بر سر گذاشت و به میدان رفت و با سهراب رزم کرد. او با چیرگی بر سهراب در "
              "آغاز نبرد و سپس دورنگ‌داشتن هویت خویش، جان خود و دژ را نجات داد؛ نام او "
              "نمونهٔ شجاعت بانوان در شاهنامه است."),
     "aliases": ["گردآفرید", "گردیه"], "places": [], "storyCats": [48]},
    {"id": "gav_barmayeh", "name": "گاو برمایه", "aka": "برمایه", "role": "اسطوره",
     "era": "اساطیری", "category": "beasts",
     "desc": ("گاوی مهربان و نیرومند که فریدونِ خردسال را در دوردست پنهان کرد و با شیر خود "
              "پروراند. فریدون در بزرگی گرز گاوسر برگزید تا یاد این یار مهربان همیشه زنده "
              "بماند. ستم ضحاک بر او و بر مردم، خیزش کاوه و فریدون را برانگیخت و روزگار "
              "زور و بیداد را پایان داد."),
     "aliases": ["برمایه", "گاو برمایه"], "places": [], "storyCats": [39, 40]},
    {"id": "shabrang", "name": "شبرنگ بهزاد", "aka": "گور شبرنگ", "role": "اسطوره",
     "era": "تاریخی", "category": "beasts",
     "desc": ("گورِ افسانه‌ای و چابکِ دشت‌های هند که بهرام گور در جوانی به‌کمک بهزاد شکارش "
              "می‌کرد؛ نام «گور» از سوارکاری بر همین جانور بر او ماند. در یکی از شکارها، گور "
              "شبرنگ در دل زمین فرو رفت و بهرام را در اندیشهٔ راز زندگی و پیدای دنیا فرو برد."),
     "aliases": ["شبرنگ", "گور", "شبرنگ بهزاد"], "places": [], "storyCats": [83]},
    {"id": "azhdaha_haftkhan", "name": "اژدهای هفت‌خوان", "aka": "اژدهای خان سوم",
     "role": "اسطوره", "era": "کیانی", "category": "beasts",
     "desc": ("اژدهای سترگ راه مازندران که در خوان سوم هفت‌خوان، رستم و رخش را در تاریکی شب "
              "گرفت. چون اژدها دیده نمی‌شد، سیمرغ فرمان داد پهلوان جایی که جابه‌جا می‌شود "
              "شمشیر بزند؛ رستم با یاری رخش و فرمان سیمرغ اژدها را از میان برد و راه ادامه "
              "یافت."),
     "aliases": ["اژدهای هفت‌خوان", "اژدها"], "places": [], "storyCats": [46]},
]


# اعرابِ حذف‌شدنی: تنوین، فتحه/کسره/ضمه، سکون، تطویل، الف بالانگشتی.
# همزهٔ اضافهٔ استاندارد (خانهٔ / دورهٔ — U+0654) حفظ می‌شود.
_CHAR_DIACRITICS = re.compile(r"[\u064B\u064C\u064D\u064E\u064F\u0650\u0652\u0640\u0670]")


_CHAR_SAM_WORD = re.compile(r"\bسم\b")  # «سم» تنها = غلط نام سام؛ «اسم» دست‌نخورده می‌ماند


def _fix_char_typos(text):
    for bad, good in CHAR_TYPOS:
        text = text.replace(bad, good)
    # اعراب کوتاه از نام‌ها و متن‌ها برداشته می‌شود (اَسب → اسب؛ همزهٔ «خانهٔ» حفظ)
    text = _CHAR_DIACRITICS.sub("", text)
    # پس از حذف اعراب، «سم»ِ تنها به نام درست سام بازمی‌گردد
    text = _CHAR_SAM_WORD.sub("سام", text)
    return text


def _char_category(c):
    cid = c["id"]
    if cid in GOD_IDS:
        return "gods"
    if cid in BEAST_IDS:
        return "beasts"
    if cid in DEMON_IDS:
        return "demons"
    if c.get("category"):
        return c["category"]
    return "heroes"


def regenerate_characters():
    import json
    if not os.path.exists(CHARACTERS_JSON):
        print("make_icon: assets/characters.json not found — skip regeneration.")
        return
    with open(CHARACTERS_JSON, "r", encoding="utf-8") as f:
        raw = json.load(f)
    chars = raw["characters"]
    already = all(c.get("category") for c in chars) and len(chars) >= 60
    if already:
        print("make_icon: characters.json already v5 — regeneration skipped.")
        return

    for c in chars:
        c["name"] = _fix_char_typos(c.get("name", ""))
        for k in ("desc", "aka", "role", "era"):
            if isinstance(c.get(k), str):
                c[k] = _fix_char_typos(c[k])
        for k in ("aliases", "places", "children", "spouses"):
            if isinstance(c.get(k), list):
                c[k] = [_fix_char_typos(str(x)) for x in c[k]]
        # نماهای تکراری (مثلاً پس از «سم → سام») حذف می‌شوند
        if isinstance(c.get("aliases"), list):
            c["aliases"] = list(dict.fromkeys(c["aliases"]))
        if isinstance(c.get("rel"), list):
            for r in c["rel"]:
                if isinstance(r.get("rel"), str):
                    r["rel"] = _fix_char_typos(r["rel"])
        c["category"] = _char_category(c)

    existing = {c["id"] for c in chars}
    for nc in NEW_CHARACTERS:
        if nc["id"] not in existing:
            chars.append(nc)

    order = {"heroes": 0, "gods": 1, "demons": 2, "beasts": 3}
    chars.sort(key=lambda c: order.get(c.get("category", "heroes"), 9))
    raw["characters"] = chars

    out = json.dumps(raw, ensure_ascii=False, indent=2) + "\n"
    out = _fix_char_typos(out)
    with open(CHARACTERS_JSON, "w", encoding="utf-8") as f:
        f.write(out)

    # اعتبارسنجی fail-loud (هم‌پیوند با تست‌ها)
    data = json.load(open(CHARACTERS_JSON, encoding="utf-8"))
    ids = [c["id"] for c in data["characters"]]
    assert len(ids) == len(set(ids)), "تکرار شناسه شخصیت"
    place_ids = {p["id"] for p in data["places"]}
    for c in data["characters"]:
        assert c["name"], c["id"]
        assert len(c["desc"]) > 30, c["id"]
        assert c["aliases"], c["id"]
        refs = [c.get("father"), c.get("mother"), *c.get("spouses", []),
                *c.get("children", []), *[r["id"] for r in c.get("rel", [])]]
        for r in [x for x in refs if x]:
            assert r in ids, f"ارجاع ناشناخته {r} در {c['id']}"
        for p in c.get("places", []):
            assert p in place_ids, f"مکان ناشناخته {p} در {c['id']}"
    cats = {}
    for c in data["characters"]:
        cats[c["category"]] = cats.get(c["category"], 0) + 1
    print(f"make_icon: characters.json regenerated — {len(ids)} characters in "
          f"4 categories: {cats}")


def bootstrap_v5() -> None:
    """مونتاژ نسخهٔ ۵ در CI + ثبت وضعیت در مخزن (idempotent).

    معماری نسخهٔ ۵ حالا با tools/connect_v5.py روی lib/main.dart مونتاژ می‌شود
    (اتصال AppShell، پارامترهای دوره، موتور صوتی مشترک، categoryKey و
    هماهنگی kAppVersion/updates.json) و داده‌های دانشنامه/نقشه با
    tools/add_categorykeys.py و tools/add_missing_characters.py و
    tools/add_storycats.py سره‌سازی می‌شوند. این تابع آن‌ها را به ترتیب درست
    صدا می‌زند و پس از آن، وضعیت حاصل را در مخزن ثبت می‌کند تا main.dart
    به‌صورت دائمی وصل بماند (پیام commit دارای [skip ci] است تا حلقه نشود).

    توابع قدیمی patch_main_dart() و regenerate_characters() زیر دیگر صدا
    زده نمی‌شوند — مونتاژ به tools/connect_v5.py منتقل شده که با
    flutter analyze و flutter test اعتبارسنجی شده است. اجرای هر دو سیستم
    باهم، main.dart را خراب می‌کند؛ پس فقط سیستم tools/ مرجع است.
    """
    if os.environ.get("GITHUB_ACTIONS") != "true":
        print("make_icon: خارج از CI — bootstrap نسخهٔ ۵ رد شد.")
        return

    import subprocess

    def run(script: str) -> None:
        print(f"make_icon/bootstrap: ▶ {script}")
        subprocess.run([sys.executable, script], check=True)

    run(os.path.join("tools", "connect_v5.py"))
    for name in ("add_categorykeys.py", "add_missing_characters.py",
                 "add_storycats.py"):
        run(os.path.join("tools", name))

    paths = ["lib/main.dart", "updates.json",
             "assets/characters.json", "assets/map_places.json"]
    subprocess.run(["git", "add", "--"] + paths, check=False)
    changed = subprocess.run(["git", "diff", "--cached", "--quiet"],
                             check=False).returncode != 0
    if not changed:
        print("make_icon/bootstrap: تغییر تازه‌ای برای ثبت نیست.")
        return
    subprocess.run(["git", "config", "user.name", "shahnameh-ci"], check=True)
    subprocess.run(["git", "config", "user.email", "actions@github.com"],
                   check=True)
    subprocess.run(["git", "commit", "-m",
                    "chore(ci): اتصال نسخهٔ ۵ به AppShell + هماهنگی نسخه و "
                    "داده‌ها [skip ci]"], check=True)
    branch = os.environ.get("GITHUB_REF_NAME", "main")
    pushed = subprocess.run(["git", "push", "origin", f"HEAD:{branch}"],
                            check=False,
                            stdout=subprocess.DEVNULL,
                            stderr=subprocess.DEVNULL).returncode == 0
    if pushed:
        print("make_icon/bootstrap: وضعیت نسخهٔ ۵ در مخزن ثبت شد.")
    else:
        print("make_icon/bootstrap: push ناموفق (به‌روزرسانی هم‌زمان؟) — "
              "اجرای بعدی دوباره تلاش می‌کند.")


def main():
    bootstrap_v5()
    build_icons()
    # patch_main_dart() و regenerate_characters() بازنشسته شدند —
    # مونتاژ معماری نسخهٔ ۵ و سره‌سازی داده حالا در tools/ است (بالا را ببینید).


if __name__ == "__main__":
    main()
