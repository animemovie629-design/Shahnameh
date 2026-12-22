# -*- coding: utf-8 -*-
"""
make_icon.py — دو وظیفه در CI:
۱) ساخت آیکون اپلیکیشن شاهنامه (شمسه هشت‌پر ایرانی)
۲) «مونتاژ معماری نسخه ۵»: وصلهٔ idempotent روی lib/main.dart برای اتصال
   داشبورد + نوار ناوبری + سه دوره + دانشنامهٔ ۴ دسته به کد اصلی.
   کد جدید در lib/shahnameh5_*.dart است و این اسکریپت فقط آن‌ها را سیم‌کشی می‌کند.
   اگر main.dart از قبل وصله شده باشد (مارکر موجود)، دوباره کاری نمی‌کند.
"""
import math
import os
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
