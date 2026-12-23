// ============================================================================
// شاهنامه نسخه ۵ — نقشهٔ جغرافیایی اطلس ایران بزرگ
// اتصال داستان‌ها با شناسهٔ ثابت گنجور (catId) — بدون تکیه بر تطبیق اسمیِ شکننده
// رنگ‌بندی هماهنگ با تم برنامه (روشن / سپیا / تاریک)
// ============================================================================
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'main.dart';

// ---------------------------------------------------------------------------
// ارجاع داستان‌های نقشه — عنوان توصیفی + شناسهٔ ثابت دستهٔ گنجور (catId)
// اسکیمای قدیمی (فهرست رشته‌ای) هم پشتیبانی می‌شود تا داده‌های موجود نشکنند.
// ---------------------------------------------------------------------------
class MapStoryRef {
  final String title;
  final List<int> catIds;

  const MapStoryRef({required this.title, this.catIds = const []});
}

List<MapStoryRef> parsePlaceStoryRefs(Map<String, dynamic> place) {
  final raw = (place['stories'] as List?) ?? const [];
  final refs = <MapStoryRef>[];
  for (final item in raw) {
    if (item is Map) {
      final title =
          (item['t'] ?? item['title'] ?? item['name'] ?? '').toString().trim();
      if (title.isEmpty) continue;
      final cats = ((item['cats'] as List?) ??
              (item['catIds'] as List?) ??
              const [])
          .map((e) => int.tryParse('$e') ?? -1)
          .where((e) => e > 0)
          .toList();
      refs.add(MapStoryRef(title: title, catIds: cats));
    } else {
      final title = '$item'.trim();
      if (title.isNotEmpty) refs.add(MapStoryRef(title: title));
    }
  }
  return refs;
}

/// گره‌زدن یک ارجاع نقشه به داستان واقعی شاهنامه.
/// اولویت: شناسهٔ ثابت catId → تطبیق دقیق عنوان نرمال‌شده → تطبیق جزئیِ یکتا.
/// اگر نتیجه مبهم باشد، «هیچ» برمی‌گردد تا چیپ غیرفعال شود؛ نه تخصیص اشتباه بی‌صدا.
StorySection? resolveMapStoryRef(MapStoryRef ref, List<StorySection> stories) {
  if (stories.isEmpty) return null;

  for (final catId in ref.catIds) {
    final byId = stories.where((s) => s.catId == catId).toList();
    if (byId.length == 1) return byId.first;
    if (byId.length > 1) {
      final needle = normalizePersianSearch(ref.title);
      final exact =
          byId.where((s) => normalizePersianSearch(s.title) == needle).toList();
      if (exact.length == 1) return exact.first;
    }
  }

  final needle = normalizePersianSearch(ref.title);
  if (needle.isEmpty) return null;
  final exact =
      stories.where((s) => normalizePersianSearch(s.title) == needle).toList();
  if (exact.length == 1) return exact.first;
  final partial = stories
      .where((s) =>
          normalizePersianSearch(s.title).contains(needle) ||
          needle.contains(normalizePersianSearch(s.title)))
      .toList();
  if (partial.length == 1) return partial.first;
  return null;
}

// ---------------------------------------------------------------------------
// پالت نقشه — هماهنگ با سه حالت تم برنامه
// ---------------------------------------------------------------------------
class _MapTheme {
  final Color bg;
  final Color panel;
  final Color panelAlt;
  final Color cardAlt;
  final Color border;
  final Color ink;
  final Color inkSoft;
  final Color accent;
  final Color gold;
  final Color cyan;

  const _MapTheme({
    required this.bg,
    required this.panel,
    required this.panelAlt,
    required this.cardAlt,
    required this.border,
    required this.ink,
    required this.inkSoft,
    required this.accent,
    required this.gold,
    required this.cyan,
  });

  static const _MapTheme dark = _MapTheme(
    bg: Color(0xFF15130E),
    panel: Color(0xFF1E1A13),
    panelAlt: Color(0xFF1C1913),
    cardAlt: Color(0xFF272118),
    border: Color(0xFF4B3D2A),
    ink: Color(0xFFF7EED3),
    inkSoft: Color(0xFFC9BFA8),
    accent: Color(0xFFF3E5AB),
    gold: Color(0xFFFFD54F),
    cyan: Color(0xFF26C6DA),
  );

  static const _MapTheme light = _MapTheme(
    bg: Color(0xFFF6ECD9),
    panel: Color(0xFFFDF6E5),
    panelAlt: Color(0xFFEFE3C8),
    cardAlt: Color(0xFFF9F1DE),
    border: Color(0xFFC9B8A0),
    ink: Color(0xFF3E2F1C),
    inkSoft: Color(0xFF6B5B45),
    accent: Color(0xFF6D4C2F),
    gold: Color(0xFF9C6B1F),
    cyan: Color(0xFF0E7490),
  );

  factory _MapTheme.of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

class _AtlasPalette {
  final List<Color> bgShades;
  final Color grid;
  final Color mountains;
  final Color waterFill;
  final Color waterCoast;
  final Color river;
  final Color seaLabel;
  final Color regionLabel;
  final Color borderStrong;
  final Color borderSoft;

  const _AtlasPalette({
    required this.bgShades,
    required this.grid,
    required this.mountains,
    required this.waterFill,
    required this.waterCoast,
    required this.river,
    required this.seaLabel,
    required this.regionLabel,
    required this.borderStrong,
    required this.borderSoft,
  });

  static const _AtlasPalette dark = _AtlasPalette(
    bgShades: [Color(0xFF252118), Color(0xFF191610), Color(0xFF12100C)],
    grid: Color(0x0DD4AF37),
    mountains: Color(0xBF332C20),
    waterFill: Color(0xFF142126),
    waterCoast: Color(0xBF6B5D45),
    river: Color(0x8C4FC3F7),
    seaLabel: Color(0x7381D4FA),
    regionLabel: Color(0x6BE6D5A7),
    borderStrong: Color(0x73FFB74D),
    borderSoft: Color(0x388D7B5C),
  );

  static const _AtlasPalette light = _AtlasPalette(
    bgShades: [Color(0xFFEFE0C2), Color(0xFFE9D8B6), Color(0xFFE2CFAC)],
    grid: Color(0x141B365D),
    mountains: Color(0x99C2A87E),
    waterFill: Color(0xFFBCD8E8),
    waterCoast: Color(0x998FA9C4),
    river: Color(0x993B9AC4),
    seaLabel: Color(0x8C2B6E8F),
    regionLabel: Color(0x735A4A32),
    borderStrong: Color(0x99B4713B),
    borderSoft: Color(0x4C8D7B5C),
  );
}

// ---------------------------------------------------------------------------
// پوستهٔ ناوبری: MapScreen / ShahnamehMapTab — امضای نوع‌دار
// ---------------------------------------------------------------------------
class MapScreen extends StatelessWidget {
  final List<StorySection> stories;
  final void Function(StorySection story)? onOpenStory;

  const MapScreen({
    super.key,
    this.stories = const [],
    this.onOpenStory,
  });

  @override
  Widget build(BuildContext context) {
    return ShahnamehMapScreen(
      stories: stories,
      onOpenStory: onOpenStory,
    );
  }
}

class ShahnamehMapTab extends StatelessWidget {
  final List<StorySection> stories;
  final void Function(StorySection story)? onOpenStory;

  const ShahnamehMapTab({
    super.key,
    this.stories = const [],
    this.onOpenStory,
  });

  @override
  Widget build(BuildContext context) {
    return MapScreen(stories: stories, onOpenStory: onOpenStory);
  }
}

// ---------------------------------------------------------------------------
// صفحهٔ خود اطلس
// ---------------------------------------------------------------------------
class ShahnamehMapScreen extends StatefulWidget {
  final List<StorySection> stories;
  final void Function(StorySection story)? onOpenStory;

  const ShahnamehMapScreen({
    super.key,
    this.stories = const [],
    this.onOpenStory,
  });

  @override
  State<ShahnamehMapScreen> createState() => _ShahnamehMapScreenState();
}

class _ShahnamehMapScreenState extends State<ShahnamehMapScreen> {
  Map<String, dynamic>? _mapData;
  String _selectedLayer = 'all';
  bool _showRoutes = true;
  bool _showRegions = true;
  Map<String, dynamic>? _selectedPlace;
  Map<String, dynamic>? _selectedRoute;
  final TransformationController _transformController =
      TransformationController();

  static const Map<String, Offset> _calibratedCoords = {
    'iranvij': Offset(0.65, 0.21),
    'alborz': Offset(0.41, 0.36),
    'damavand': Offset(0.47, 0.37),
    'mazandaran_myth': Offset(0.84, 0.32),
    'zabolestan': Offset(0.73, 0.61),
    'kabolestan': Offset(0.83, 0.50),
    'samangan': Offset(0.77, 0.41),
    'jayhoon': Offset(0.69, 0.31),
    'siyavashgerd': Offset(0.75, 0.20),
    'hamoun': Offset(0.66, 0.64),
    'balkh': Offset(0.78, 0.33),
    'toos': Offset(0.60, 0.39),
    'estakhr': Offset(0.46, 0.63),
    'ray': Offset(0.43, 0.43),
    'tisfoon': Offset(0.25, 0.48),
    'jondishapur': Offset(0.34, 0.55),
  };

  static const Map<String, Alignment> _labelAlignments = {
    'alborz': Alignment.centerLeft,
    'damavand': Alignment.centerRight,
    'ray': Alignment.bottomCenter,
    'hamoun': Alignment.centerLeft,
    'zabolestan': Alignment.centerRight,
    'jayhoon': Alignment.centerLeft,
    'balkh': Alignment.centerRight,
    'samangan': Alignment.bottomCenter,
    'iranvij': Alignment.centerLeft,
    'siyavashgerd': Alignment.centerRight,
  };

  @override
  void initState() {
    super.initState();
    _loadMapData();
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  Future<void> _loadMapData() async {
    try {
      final raw = await rootBundle.loadString('assets/map_places.json');
      final decoded = json.decode(raw);
      Map<String, dynamic> normalized;
      if (decoded is List) {
        normalized = {
          'places': decoded,
          'routes': [],
          'regions': [],
          'layers': [],
        };
      } else {
        normalized = Map<String, dynamic>.from(decoded as Map);
      }
      if (!mounted) return;
      setState(() {
        _mapData = normalized;
        final places = (normalized['places'] as List?) ?? [];
        if (places.isNotEmpty) {
          _selectedPlace = places.firstWhere(
            (p) => p is Map && p['id'] == 'zabolestan',
            orElse: () => places.first,
          ) as Map<String, dynamic>?;
        }
      });
    } catch (e) {
      debugPrint('Error loading map_places.json: $e');
    }
  }

  Color _eraColor(String era) {
    switch (era) {
      case 'mythological':
      case 'اساطیری':
        return const Color(0xFFFFD54F);
      case 'heroic':
      case 'پهلوانی':
        return const Color(0xFF26C6DA);
      case 'historical':
      case 'تاریخی':
        return const Color(0xFFBA68C8);
      case 'borders':
        return const Color(0xFFFF8A65);
      default:
        return const Color(0xFFFFD54F);
    }
  }

  List<Map<String, dynamic>> get _filteredPlaces {
    final all = ((_mapData?['places'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (_selectedLayer == 'all' || _selectedLayer == 'borders') return all;
    return all
        .where((p) =>
            (p['era'] ?? p['category'])?.toString() == _selectedLayer)
        .toList();
  }

  List<Map<String, dynamic>> get _filteredRoutes {
    if (!_showRoutes) return [];
    final all = ((_mapData?['routes'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    if (_selectedLayer == 'all' || _selectedLayer == 'borders') return all;
    return all
        .where((r) => (r['era'] ?? '')?.toString() == _selectedLayer)
        .toList();
  }

  void _resetZoom() {
    _transformController.value = Matrix4.identity();
  }

  void _openRefStory(MapStoryRef ref) {
    final story = resolveMapStoryRef(ref, widget.stories);
    if (story == null) {
      // جای تخصیص اشتباهِ بی‌صدا، کاربر را واضح راهنمایی می‌کنیم.
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('داستان «${ref.title}» در این نسخه یافت نشد'),
        duration: const Duration(seconds: 2),
      ));
      return;
    }
    widget.onOpenStory?.call(story);
  }

  Widget _buildLayerChip(Map<String, dynamic> layer, _MapTheme t) {
    final id = (layer['id'] ?? '').toString();
    final isSelected = _selectedLayer == id;
    final dotColor = _eraColor(id);

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedLayer = id;
          _selectedRoute = null;
          if (_selectedPlace != null &&
              id != 'all' &&
              id != 'borders' &&
              (_selectedPlace!['era'] ?? _selectedPlace!['category'])
                  .toString() !=
                  id) {
            final nextList = _filteredPlaces;
            _selectedPlace = nextList.isNotEmpty ? nextList.first : null;
          }
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? t.cardAlt : t.bg.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? dotColor : t.ink.withValues(alpha: 0.18),
            width: isSelected ? 1.2 : 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration:
                  BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              (layer['title'] ?? '').toString(),
              style: TextStyle(
                color: isSelected ? t.accent : t.inkSoft,
                fontSize: 11.5,
                fontWeight:
                    isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showLayersAndRoutesModal() {
    final t = _MapTheme.of(context);
    final layers = ((_mapData?['layers'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final routes = ((_mapData?['routes'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: t.panel,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: DraggableScrollableSheet(
                initialChildSize: 0.65,
                maxChildSize: 0.9,
                minChildSize: 0.4,
                expand: false,
                builder: (_, scrollCtrl) {
                  return ListView(
                    controller: scrollCtrl,
                    padding: const EdgeInsets.all(20),
                    children: [
                      Text(
                        'تنظیمات لایه‌ها و مسیرهای اطلس شاهنامه',
                        style: TextStyle(
                            color: t.accent,
                            fontSize: 17,
                            fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'بر پایه پژوهش‌های دکتر جلال خالقی مطلق، مهرداد بهار و اسلامی ندوشن',
                        style: TextStyle(color: t.inkSoft, fontSize: 12),
                      ),
                      Divider(color: t.border.withValues(alpha: 0.6), height: 24),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: t.cyan,
                        title: Text(
                            'نمایش مسیرهای حماسی (هفت‌خوان، کوچ سیاوش و...)',
                            style: TextStyle(color: t.ink, fontSize: 14)),
                        value: _showRoutes,
                        onChanged: (val) {
                          setModalState(() => _showRoutes = val);
                          setState(() => _showRoutes = val);
                        },
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: t.gold,
                        title: Text(
                            'نمایش نام سرزمین‌ها (ایران‌زمین، توران، هاماوران...)',
                            style: TextStyle(color: t.ink, fontSize: 14)),
                        value: _showRegions,
                        onChanged: (val) {
                          setModalState(() => _showRegions = val);
                          setState(() => _showRegions = val);
                        },
                      ),
                      Divider(color: t.border.withValues(alpha: 0.6), height: 24),
                      Text('انتخاب لایه جغرافیایی:',
                          style: TextStyle(
                              color: t.gold,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: layers.map((layer) {
                          final id = (layer['id'] ?? '').toString();
                          final active = _selectedLayer == id;
                          return FilterChip(
                            selected: active,
                            backgroundColor: t.cardAlt,
                            selectedColor:
                                _eraColor(id).withValues(alpha: 0.22),
                            checkmarkColor: t.accent,
                            label: Text(
                              (layer['title'] ?? '').toString(),
                              style: TextStyle(
                                  color:
                                      active ? _eraColor(id) : t.ink),
                            ),
                            onSelected: (_) {
                              setState(() {
                                _selectedLayer = id;
                                _selectedRoute = null;
                              });
                              Navigator.pop(ctx);
                            },
                          );
                        }).toList(),
                      ),
                      Divider(color: t.border.withValues(alpha: 0.6), height: 24),
                      Text('بررسی مسیرهای حماسی روی نقشه:',
                          style: TextStyle(
                              color: t.cyan, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ...routes.map((route) {
                        return Card(
                          color: t.cardAlt,
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(Icons.route, color: t.cyan),
                            title: Text((route['title'] ?? '').toString(),
                                style: TextStyle(
                                    color: t.ink,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14)),
                            subtitle: Text((route['summary'] ?? '').toString(),
                                style:
                                    TextStyle(color: t.inkSoft, fontSize: 12)),
                            onTap: () {
                              setState(() {
                                _showRoutes = true;
                                _selectedRoute = route;
                                _selectedPlace = null;
                              });
                              Navigator.pop(ctx);
                            },
                          ),
                        );
                      }),
                    ],
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = _MapTheme.of(context);
    final atlas = Theme.of(context).brightness == Brightness.dark
        ? _AtlasPalette.dark
        : _AtlasPalette.light;

    if (_mapData == null) {
      return Scaffold(
        backgroundColor: t.bg,
        body: Center(child: CircularProgressIndicator(color: t.gold)),
      );
    }

    final layers = ((_mapData?['layers'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final regions = _showRegions
        ? ((_mapData?['regions'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];
    final places = _filteredPlaces;
    final routes = _filteredRoutes;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: t.bg,
        appBar: AppBar(
          title: const Text('نقشه جغرافیایی شاهنامه',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          actions: [
            IconButton(
              tooltip: 'لایه‌ها و مسیرهای حماسی',
              icon: const Icon(Icons.layers_outlined),
              onPressed: _showLayersAndRoutesModal,
            ),
            IconButton(
              tooltip: 'بازنشانی زوم',
              icon: const Icon(Icons.center_focus_strong),
              onPressed: _resetZoom,
            ),
          ],
        ),
        body: Column(
          children: [
            Container(
              height: 46,
              color: t.panelAlt,
              // SingleChildScrollView + Row: هر پنج چیپ همیشه در درخت می‌مانند
              // (ListView المان‌های بیرون از دید را نابود می‌کند).
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: [
                    for (final layer in layers)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: _buildLayerChip(layer, t),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 6,
              child: Stack(
                children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: InteractiveViewer(
                      transformationController: _transformController,
                      minScale: 0.95,
                      maxScale: 4.5,
                      boundaryMargin: const EdgeInsets.all(40),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final w = constraints.maxWidth;
                          final h = constraints.maxHeight;
                          return SizedBox(
                            width: w,
                            height: h,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                CustomPaint(
                                  size: Size(w, h),
                                  painter: _RealisticGreaterIranPainter(
                                    routes: routes,
                                    regions: regions,
                                    highlightBorders:
                                        _selectedLayer == 'borders',
                                    palette: atlas,
                                  ),
                                ),
                                ...places.map((place) {
                                  final id = (place['id'] ?? '').toString();
                                  final calibrated = _calibratedCoords[id];
                                  final normX = calibrated?.dx ??
                                      ((place['x'] as num?)?.toDouble() ??
                                          0.5);
                                  final normY = calibrated?.dy ??
                                      ((place['y'] as num?)?.toDouble() ??
                                          0.5);
                                  final px = normX * w;
                                  final py = normY * h;

                                  final isSelected =
                                      _selectedPlace?['id'] == id;
                                  final pinColor = _eraColor(
                                      (place['era'] ??
                                              place['category'] ??
                                              'heroic')
                                          .toString());
                                  final shortName =
                                      (place['title'] ?? place['name'] ?? '')
                                          .toString()
                                          .split('(')
                                          .first
                                          .trim();
                                  final align =
                                      _labelAlignments[id] ??
                                          Alignment.bottomCenter;

                                  return Positioned(
                                    left: px - 60,
                                    top: py - 24,
                                    width: 120,
                                    height: 48,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        setState(() {
                                          _selectedPlace = place;
                                          _selectedRoute = null;
                                        });
                                      },
                                      child: Stack(
                                        alignment: Alignment.center,
                                        clipBehavior: Clip.none,
                                        children: [
                                          if (isSelected)
                                            Container(
                                              width: 28,
                                              height: 28,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: pinColor
                                                    .withValues(alpha: 0.25),
                                              ),
                                            ),
                                          Icon(
                                            Icons.location_on,
                                            size: isSelected ? 22 : 17,
                                            color: pinColor,
                                            shadows: [
                                              Shadow(
                                                color: Colors.black
                                                    .withValues(alpha: 0.9),
                                                blurRadius: 4,
                                              ),
                                              if (isSelected)
                                                Shadow(
                                                  color: pinColor
                                                      .withValues(alpha: 0.8),
                                                  blurRadius: 10,
                                                ),
                                            ],
                                          ),
                                          Positioned(
                                            top: align ==
                                                    Alignment.bottomCenter
                                                ? 28
                                                : 13,
                                            left: align ==
                                                    Alignment.centerRight
                                                ? 68
                                                : (align ==
                                                        Alignment.centerLeft
                                                    ? null
                                                    : 0),
                                            right: align ==
                                                    Alignment.centerLeft
                                                ? 68
                                                : (align ==
                                                        Alignment.centerRight
                                                    ? null
                                                    : 0),
                                            child: Directionality(
                                              textDirection:
                                                  TextDirection.rtl,
                                              child: Center(
                                                child: Text(
                                                  shortName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.visible,
                                                  style: TextStyle(
                                                    color: isSelected
                                                        ? pinColor
                                                        : t.ink,
                                                    fontSize:
                                                        isSelected
                                                            ? 10.5
                                                            : 9.2,
                                                    fontWeight:
                                                        isSelected
                                                            ? FontWeight
                                                                .bold
                                                            : FontWeight.w600,
                                                    shadows: const [
                                                      Shadow(
                                                          color: Colors.black,
                                                          blurRadius: 4,
                                                          offset: Offset(
                                                              0, 1)),
                                                      Shadow(
                                                          color: Colors.black,
                                                          blurRadius: 8),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 8,
                    left: 10,
                    child: GestureDetector(
                      onTap: _showLayersAndRoutesModal,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: t.panelAlt.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: t.cyan.withValues(alpha: 0.5)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.route,
                                size: 13, color: t.cyan),
                            const SizedBox(width: 5),
                            Text('مسیرهای حماسی',
                                style: TextStyle(
                                    color: t.cyan,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 5,
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: t.panel,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(22)),
                  border: Border(
                      top: BorderSide(color: t.border, width: 1.0)),
                ),
                child: _selectedRoute != null
                    ? _buildRoutePanel(_selectedRoute!, t)
                    : _selectedPlace != null
                        ? _buildPlacePanel(_selectedPlace!, t)
                        : Center(
                            child: Text('یک نقطه را روی نقشه انتخاب کنید',
                                style: TextStyle(color: t.inkSoft)),
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlacePanel(Map<String, dynamic> place, _MapTheme t) {
    final era = (place['era'] ?? place['category'] ?? 'heroic').toString();
    final color = _eraColor(era);
    final refs = parsePlaceStoryRefs(place);
    final characters = ((place['characters'] as List?) ?? [])
        .map((e) => e.toString())
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      children: [
        Center(
          child: Container(
            width: 36,
            height: 3.5,
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
                color: t.ink.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(2)),
          ),
        ),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  shape: BoxShape.circle),
              child: Icon(Icons.location_on, color: color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (place['name'] ?? place['title'] ?? '').toString(),
                    style: TextStyle(
                        color: t.ink,
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold),
                  ),
                  if ((place['subtitle'] ?? '').toString().isNotEmpty)
                    Text((place['subtitle'] ?? '').toString(),
                        style: TextStyle(
                            color: color.withValues(alpha: 0.9),
                            fontSize: 11.5)),
                ],
              ),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border:
                    Border.all(color: color.withValues(alpha: 0.45)),
              ),
              child: Text(
                  (place['eraLabel'] ?? place['category'] ?? '')
                      .toString(),
                  style: TextStyle(
                      color: color,
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        if ((place['modernLocation'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'تطبیق جغرافیایی: ${place['modernLocation']}',
            style: TextStyle(color: t.inkSoft, fontSize: 11.5),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          (place['description'] ?? place['summary'] ?? '').toString(),
          style: TextStyle(color: t.ink, fontSize: 13, height: 1.6),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: t.cardAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: t.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.history_edu, color: t.gold, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'دیدگاه شاهنامه‌پژوهان',
                    style: TextStyle(
                        color: t.gold,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                (place['scholarNote'] ?? place['scholarAnalysis'] ?? '')
                    .toString(),
                style: TextStyle(color: t.inkSoft, fontSize: 12, height: 1.55),
              ),
            ],
          ),
        ),
        if (refs.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: refs.map((ref) {
              final story = resolveMapStoryRef(ref, widget.stories);
              final canOpen = story != null && widget.onOpenStory != null;
              return ActionChip(
                backgroundColor: canOpen ? t.cardAlt : t.bg,
                side: BorderSide(
                    color: color.withValues(alpha: canOpen ? 0.45 : 0.2)),
                avatar: Icon(
                  canOpen ? Icons.menu_book : Icons.help_outline,
                  size: 14,
                  color: canOpen ? color : t.inkSoft,
                ),
                label: Text(ref.title,
                    style: TextStyle(
                        color: canOpen ? t.ink : t.inkSoft, fontSize: 11.5)),
                tooltip: story != null && widget.onOpenStory != null
                    ? 'گشودن داستان «${story.title}»'
                    : 'داستان مرتبط یافت نشد',
                onPressed: canOpen ? () => _openRefStory(ref) : null,
              );
            }).toList(),
          ),
        ],
        if (characters.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'شخصیت‌های کلیدی: ${characters.join(' • ')}',
            style: TextStyle(color: t.gold, fontSize: 11.5),
          ),
        ],
      ],
    );
  }

  Widget _buildRoutePanel(Map<String, dynamic> route, _MapTheme t) {
    final waypoints = ((route['waypoints'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
      children: [
        Row(
          children: [
            Icon(Icons.route, color: t.cyan, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text((route['title'] ?? '').toString(),
                  style: TextStyle(
                      color: t.ink,
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold)),
            ),
            IconButton(
              icon: Icon(Icons.close, color: t.inkSoft, size: 20),
              onPressed: () => setState(() => _selectedRoute = null),
            ),
          ],
        ),
        Text((route['summary'] ?? '').toString(),
            style: TextStyle(color: t.ink, fontSize: 12.5, height: 1.55)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: t.cardAlt, borderRadius: BorderRadius.circular(10)),
          child: Text(
              'بررسی پژوهشی: ${route['scholarNote'] ?? ''}',
              style: TextStyle(
                  color: t.inkSoft, fontSize: 11.5, height: 1.5)),
        ),
        const SizedBox(height: 8),
        ...waypoints.asMap().entries.map((entry) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 2.5),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 9,
                  backgroundColor: t.cyan,
                  child: Text('${entry.key + 1}',
                      style: TextStyle(
                          color: t.bg,
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 8),
                Expanded(
                    child: Text((entry.value['label'] ?? '').toString(),
                        style: TextStyle(color: t.ink, fontSize: 12))),
              ],
            ),
          );
        }),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// نقاش اطلس ایران بزرگ — رنگ‌ها هماهنگ با تم
// ---------------------------------------------------------------------------
class _RealisticGreaterIranPainter extends CustomPainter {
  final List<Map<String, dynamic>> routes;
  final List<Map<String, dynamic>> regions;
  final bool highlightBorders;
  final _AtlasPalette palette;

  _RealisticGreaterIranPainter({
    required this.routes,
    required this.regions,
    required this.highlightBorders,
    required this.palette,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final p = palette;

    final bgPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.0, -0.1),
        radius: 1.1,
        colors: p.bgShades,
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    final gridPaint = Paint()
      ..color = p.grid
      ..strokeWidth = 0.7;
    for (int i = 1; i < 10; i++) {
      canvas.drawLine(Offset(w * i / 10, 0), Offset(w * i / 10, h), gridPaint);
      canvas.drawLine(Offset(0, h * i / 10), Offset(w, h * i / 10), gridPaint);
    }

    final mountainPaint = Paint()
      ..color = p.mountains
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

    final alborzRange = Path()
      ..moveTo(w * 0.31, h * 0.33)
      ..quadraticBezierTo(w * 0.42, h * 0.36, w * 0.56, h * 0.36);
    canvas.drawPath(alborzRange, mountainPaint);

    final zagrosRange = Path()
      ..moveTo(w * 0.25, h * 0.32)
      ..quadraticBezierTo(w * 0.34, h * 0.52, w * 0.52, h * 0.68);
    canvas.drawPath(zagrosRange, mountainPaint);

    final hindukushRange = Path()
      ..moveTo(w * 0.76, h * 0.44)
      ..quadraticBezierTo(w * 0.84, h * 0.38, w * 0.92, h * 0.33);
    canvas.drawPath(hindukushRange, mountainPaint);

    final waterFill = Paint()..color = p.waterFill;
    final coastStroke = Paint()
      ..color = p.waterCoast
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final caspian = Path()
      ..moveTo(w * 0.34, h * 0.08)
      ..quadraticBezierTo(w * 0.39, h * 0.07, w * 0.41, h * 0.14)
      ..quadraticBezierTo(w * 0.40, h * 0.19, w * 0.44, h * 0.22)
      ..quadraticBezierTo(w * 0.46, h * 0.29, w * 0.45, h * 0.35)
      ..quadraticBezierTo(w * 0.40, h * 0.37, w * 0.35, h * 0.34)
      ..quadraticBezierTo(w * 0.34, h * 0.27, w * 0.32, h * 0.20)
      ..quadraticBezierTo(w * 0.32, h * 0.13, w * 0.34, h * 0.08)
      ..close();
    canvas.drawPath(caspian, waterFill);
    canvas.drawPath(caspian, coastStroke);

    final aral = Path()
      ..moveTo(w * 0.59, h * 0.11)
      ..quadraticBezierTo(w * 0.64, h * 0.10, w * 0.65, h * 0.15)
      ..quadraticBezierTo(w * 0.63, h * 0.19, w * 0.58, h * 0.18)
      ..close();
    canvas.drawPath(aral, waterFill);
    canvas.drawPath(aral, coastStroke);

    final persianGulfAndOman = Path()
      ..moveTo(w * 0.27, h * 0.58)
      ..quadraticBezierTo(w * 0.36, h * 0.65, w * 0.46, h * 0.70)
      ..quadraticBezierTo(w * 0.51, h * 0.72, w * 0.55, h * 0.69)
      ..quadraticBezierTo(w * 0.63, h * 0.72, w * 0.76, h * 0.73)
      ..lineTo(w * 0.96, h * 0.75)
      ..lineTo(w * 0.96, h * 0.98)
      ..lineTo(w * 0.56, h * 0.98)
      ..quadraticBezierTo(w * 0.54, h * 0.80, w * 0.52, h * 0.74)
      ..quadraticBezierTo(w * 0.40, h * 0.76, w * 0.28, h * 0.65)
      ..close();
    canvas.drawPath(persianGulfAndOman, waterFill);
    canvas.drawPath(persianGulfAndOman, coastStroke);

    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.67, h * 0.63),
          width: w * 0.032,
          height: h * 0.045),
      Paint()..color = p.waterFill,
    );

    final riverPaint = Paint()
      ..color = p.river
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    final jayhoon = Path()
      ..moveTo(w * 0.64, h * 0.17)
      ..quadraticBezierTo(w * 0.70, h * 0.29, w * 0.78, h * 0.35)
      ..quadraticBezierTo(w * 0.85, h * 0.38, w * 0.92, h * 0.39);
    canvas.drawPath(jayhoon, riverPaint..strokeWidth = 2.1);

    final tigris = Path()
      ..moveTo(w * 0.18, h * 0.35)
      ..quadraticBezierTo(w * 0.24, h * 0.47, w * 0.28, h * 0.59);
    canvas.drawPath(tigris, riverPaint..strokeWidth = 1.3);

    final borderPaint = Paint()
      ..color = highlightBorders ? p.borderStrong : p.borderSoft
      ..style = PaintingStyle.stroke
      ..strokeWidth = highlightBorders ? 1.3 : 0.9;

    final iranBorder = Path()
      ..moveTo(w * 0.26, h * 0.30)
      ..lineTo(w * 0.35, h * 0.35)
      ..lineTo(w * 0.46, h * 0.36)
      ..lineTo(w * 0.64, h * 0.36)
      ..lineTo(w * 0.72, h * 0.48)
      ..lineTo(w * 0.71, h * 0.71)
      ..lineTo(w * 0.54, h * 0.69)
      ..lineTo(w * 0.28, h * 0.58)
      ..close();
    canvas.drawPath(iranBorder, borderPaint);

    for (final reg in regions) {
      final rx = ((reg['x'] as num?)?.toDouble() ?? 0.5) * w;
      final ry = ((reg['y'] as num?)?.toDouble() ?? 0.5) * h;
      final name = ((reg['name'] ?? '') as String).split('(').first.trim();
      _drawMapLabel(
        canvas,
        name,
        Offset(rx, ry),
        name == 'ایران‌زمین' || name == 'توران' ? 13.0 : 10.5,
        p.regionLabel,
      );
    }

    _drawMapLabel(canvas, 'دریای خزر', Offset(w * 0.39, h * 0.23), 9.0,
        p.seaLabel);
    _drawMapLabel(canvas, 'خلیج فارس', Offset(w * 0.40, h * 0.71), 9.5,
        p.seaLabel,
        angle: 0.38);
    _drawMapLabel(canvas, 'دریای عمان', Offset(w * 0.72, h * 0.83), 9.5,
        p.seaLabel);
    _drawMapLabel(canvas, 'رود جیحون', Offset(w * 0.73, h * 0.28), 8.5,
        p.seaLabel,
        angle: 0.45);

    for (final route in routes) {
      final waypoints = ((route['waypoints'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (waypoints.length < 2) continue;

      final hex =
          ((route['color'] as String?) ?? '#26C6DA').replaceFirst('#', '');
      final routeColor = Color(int.parse('FF$hex', radix: 16));

      final path = Path();
      for (int i = 0; i < waypoints.length; i++) {
        final pt = Offset(
          ((waypoints[i]['x'] as num?)?.toDouble() ?? 0.5) * w,
          ((waypoints[i]['y'] as num?)?.toDouble() ?? 0.5) * h,
        );
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
        canvas.drawCircle(pt, 2.6, Paint()..color = routeColor);
      }

      _drawDashedPath(
        canvas,
        path,
        Paint()
          ..color = routeColor.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7,
      );
    }
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    for (final metric in path.computeMetrics()) {
      double distance = 0.0;
      const dashLength = 6.0;
      const gapLength = 4.5;
      while (distance < metric.length) {
        final next = math.min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  void _drawMapLabel(Canvas canvas, String text, Offset center,
      double fontSize, Color color,
      {double angle = 0.0}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
            color: color,
            fontSize: fontSize,
            fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.rtl,
    )..layout();

    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (angle != 0.0) {
      canvas.rotate(angle);
    }
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RealisticGreaterIranPainter oldDelegate) =>
      oldDelegate.palette != palette ||
      oldDelegate.highlightBorders != highlightBorders ||
      oldDelegate.routes != routes ||
      oldDelegate.regions != regions;
}
