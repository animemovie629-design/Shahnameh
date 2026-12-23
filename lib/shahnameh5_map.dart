// ============================================================================
// شاهنامه نسخه ۵ — اطلس جغرافیایی تعاملی شاهنامه (با پس‌زمینه توپوگرافی + لایه‌ها)
// ============================================================================
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'main.dart';

// ---------------------------------------------------------------------------
// مدل‌های داده نقشه
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// هماهنگی مختصات با make_map_bg.py
// دادهٔ فعلی مختصات مکان‌ها و مسیرها را به‌صورت کسر بوم (x/y در بازهٔ ۰..۱)
// نگه می‌دارد؛ دو تابع زیر تصویرِ معکوسِ geo_to_px در make_map_bg.py هستند
// تا پین‌ها و مسیرها دقیقاً روی توپوگرافی تازه بنشینند.
// ---------------------------------------------------------------------------
double _lonFromFraction(double x) =>
    43.0 + ((x - 0.04) / 0.92).clamp(0.0, 1.0).toDouble() * 28.0;

double _latFromFraction(double y) =>
    43.0 - ((y - 0.06) / 0.84).clamp(0.0, 1.0).toDouble() * 20.0;

String _eraToLayer(String? era) {
  switch (era) {
    case 'mythological':
      return 'mythic';
    case 'historical':
      return 'historic';
    case 'mythic':
    case 'historic':
    case 'heroic':
    case 'all':
      return era!;
    default:
      return 'heroic';
  }
}

Color _hexToColor(String? hex, [Color fallback = const Color(0xFFD4AF37)]) {
  if (hex == null) return fallback;
  var h = hex.replaceFirst('#', '').trim();
  if (h.length == 6) h = 'FF$h';
  final v = int.tryParse(h, radix: 16);
  return v == null ? fallback : Color(v);
}

class MapStoryRef {
  final String title;
  final List<int> cats;

  const MapStoryRef({required this.title, required this.cats});

  factory MapStoryRef.fromJson(Map<String, dynamic> j) => MapStoryRef(
        title: (j['t'] ?? j['title'] ?? j['name'] ?? '')?.toString() ?? '',
        cats: ((j['cats'] as List?) ?? (j['catIds'] as List?) ?? const [])
            .map((e) => int.tryParse('$e') ?? -1)
            .where((e) => e > 0)
            .toList(),
      );
}

class MapPlace {
  final String id;
  final String name;
  final String subtitle;
  final String layer; // mythic | heroic | historic
  final double lon;
  final double lat;
  final String modern;
  final String summary;
  final String scholarNote;
  final List<String> characters;
  final List<MapStoryRef> stories;
  final List<int> storyCats;

  const MapPlace({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.layer,
    required this.lon,
    required this.lat,
    required this.modern,
    required this.summary,
    required this.scholarNote,
    required this.characters,
    required this.stories,
    required this.storyCats,
  });

  factory MapPlace.fromJson(Map<String, dynamic> j) {
    // اسکیمای فعلی داده: x/y (کسر بوم)، era، modernLocation، description
    final double fx = (j['x'] is num) ? (j['x'] as num).toDouble() : 0.5;
    final double fy = (j['y'] is num) ? (j['y'] as num).toDouble() : 0.5;
    return MapPlace(
      id: j['id']?.toString() ?? '',
      name: (j['name'] ?? j['title'] ?? '')?.toString() ?? '',
      subtitle: j['subtitle']?.toString() ?? '',
      layer: _eraToLayer(j['era']?.toString() ?? j['layer']?.toString()),
      lon: (j['lon'] is num)
          ? (j['lon'] as num).toDouble()
          : _lonFromFraction(fx),
      lat: (j['lat'] is num)
          ? (j['lat'] as num).toDouble()
          : _latFromFraction(fy),
      modern: (j['modernLocation'] ?? j['modern'] ?? '')?.toString() ?? '',
      summary: (j['description'] ?? j['summary'] ?? '')?.toString() ?? '',
      scholarNote: j['scholarNote']?.toString() ?? '',
      characters: ((j['characters'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      stories: ((j['stories'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => MapStoryRef.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      storyCats: ((j['storyCats'] as List?) ?? const [])
          .map((e) => int.tryParse('$e') ?? -1)
          .where((e) => e > 0)
          .toList(),
    );
  }
}

class MapRoute {
  final String id;
  final String title;
  final String layer;
  final Color color;
  // نقاط مسیر به‌صورت (lon, lat) — هماهنگ با تصویر توپوگرافی
  final List<Offset> geoPoints;

  const MapRoute({
    required this.id,
    required this.title,
    required this.layer,
    required this.color,
    required this.geoPoints,
  });

  factory MapRoute.fromJson(Map<String, dynamic> j) {
    // اسکیمای فعلی داده: waypoints با x/y (کسر بوم) — و پشتیبانی از lon/lat مستقیم
    final pts = <Offset>[];
    for (final w in ((j['waypoints'] as List?) ?? const [])) {
      if (w is! Map) continue;
      final wm = Map<String, dynamic>.from(w);
      if (wm['lon'] is num && wm['lat'] is num) {
        pts.add(Offset(
          (wm['lon'] as num).toDouble(),
          (wm['lat'] as num).toDouble(),
        ));
      } else {
        final wx = (wm['x'] is num) ? (wm['x'] as num).toDouble() : 0.5;
        final wy = (wm['y'] is num) ? (wm['y'] as num).toDouble() : 0.5;
        pts.add(Offset(_lonFromFraction(wx), _latFromFraction(wy)));
      }
    }
    return MapRoute(
      id: j['id']?.toString() ?? '',
      title: j['title']?.toString() ?? '',
      layer: _eraToLayer(j['era']?.toString() ?? j['layer']?.toString()),
      color: _hexToColor(j['color']?.toString()),
      geoPoints: pts,
    );
  }
}

class MapLayer {
  final String id; // همه | mythic | heroic | historic
  final String title; // عنوان فارسی چیپ از داده
  final Color color;

  const MapLayer({required this.id, required this.title, required this.color});
}

class MapData {
  final List<MapPlace> places;
  final List<MapRoute> routes;
  final List<MapLayer> layers;

  const MapData({
    required this.places,
    required this.routes,
    this.layers = const [],
  });

  MapPlace? byId(String id) {
    for (final p in places) {
      if (p.id == id) return p;
    }
    return null;
  }

  static Future<MapData> load() async {
    final rawStr = await rootBundle.loadString('assets/map_places.json');
    final raw = json.decode(rawStr) as Map<String, dynamic>;
    final places = ((raw['places'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => MapPlace.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final routes = ((raw['routes'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => MapRoute.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final layers = <MapLayer>[];
    for (final l in ((raw['layers'] as List?) ?? const [])) {
      if (l is! Map) continue;
      final lm = Map<String, dynamic>.from(l);
      final lid = (lm['id'] ?? '')?.toString() ?? '';
      final title = (lm['title'] ?? '')?.toString() ?? '';
      if (lid.isEmpty || lid == 'borders' || title.isEmpty) continue;
      layers.add(MapLayer(
        id: _eraToLayer(lid),
        title: title,
        color: _hexToColor(lm['color']?.toString()),
      ));
    }
    return MapData(places: places, routes: routes, layers: layers);
  }
}

// ---------------------------------------------------------------------------
// ویجت اصلی نقشه — هم‌نام با MapScreen در shahnameh5_home.dart
// ---------------------------------------------------------------------------
class MapScreen extends StatefulWidget {
  final List<StorySection> stories;
  final void Function(StorySection story) onOpenStory;

  const MapScreen({
    super.key,
    required this.stories,
    required this.onOpenStory,
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  MapData? _data;
  String _selectedLayer = 'all'; // all | mythic | heroic | historic
  String? _selectedPlaceId;
  bool _showRoutes = true;
  bool _showRegions = true;
  bool _isSearching = false;
  String _searchQuery = '';
  final TransformationController _transformCtrl = TransformationController();

  // پالت رنگی طلایی و چرم باستانی
  static const Color _bgDark = Color(0xFF15130E);
  static const Color _cardBg = Color(0xFF1F1C15);
  static const Color _gold = Color(0xFFD4AF37);
  static const Color _mythicColor = Color(0xFFF4B942);
  static const Color _heroicColor = Color(0xFF2EC4B6);
  static const Color _historicColor = Color(0xFFBA68C8);

  @override
  void initState() {
    super.initState();
    MapData.load().then((d) {
      if (!mounted) return;
      setState(() {
        _data = d;
        final zabol = d.places.where((p) => p.id.contains('zabol')).toList();
        _selectedPlaceId =
            zabol.isNotEmpty ? zabol.first.id : (d.places.isNotEmpty ? d.places.first.id : null);
      });
    }).catchError((Object _) {});
  }

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  Color _colorForLayer(String layer) {
    switch (layer) {
      case 'mythic':
        return _mythicColor;
      case 'historic':
        return _historicColor;
      default:
        return _heroicColor;
    }
  }

  String _labelForLayer(String layer) {
    switch (layer) {
      case 'mythic':
        return 'دوره اساطیری';
      case 'historic':
        return 'دوره تاریخی';
      default:
        return 'دوره پهلوانی';
    }
  }

  // تبدیل دقیق مختصات جغرافیایی به نقطه روی بوم ۱۴۰۰×۱۴۰۰ (هماهنگ با make_map_bg.py)
  Offset _geoToCanvas(double lon, double lat, double size) {
    const double lonMin = 43.0, lonMax = 71.0;
    const double latMin = 23.0, latMax = 43.0;
    final nx = ((lon - lonMin) / (lonMax - lonMin)).clamp(0.0, 1.0);
    final ny = (1.0 - (lat - latMin) / (latMax - latMin)).clamp(0.0, 1.0);
    final px = (0.04 + nx * 0.92) * size;
    final py = (0.06 + ny * 0.84) * size;
    return Offset(px, py);
  }

  List<MapPlace> get _visiblePlaces {
    final d = _data;
    if (d == null) return const [];
    final q = normalizePersianSearch(_searchQuery);
    return d.places.where((p) {
      if (_selectedLayer != 'all' && p.layer != _selectedLayer) return false;
      if (q.isEmpty) return true;
      return normalizePersianSearch('${p.name} ${p.subtitle} ${p.modern}')
          .contains(q);
    }).toList();
  }

  MapPlace? get _activePlace {
    final d = _data;
    if (d == null) return null;
    if (_selectedPlaceId != null) {
      final found = d.byId(_selectedPlaceId!);
      if (found != null) return found;
    }
    return _visiblePlaces.isNotEmpty ? _visiblePlaces.first : null;
  }

  void _openStoriesSheet(MapPlace place) {
    // اولویت با ارجاع‌های نام‌دار داده (t + cats با شناسهٔ ثابت گنجور)؛
    // سپس storyCats تخت به‌عنوان پشتوانه — بدون تکرار.
    final matchedStories = <StorySection>[];
    final displayTitles = <String>[];
    void addStory(StorySection s, String customTitle) {
      if (matchedStories.any((x) => x.catId == s.catId)) return;
      matchedStories.add(s);
      displayTitles.add(customTitle);
    }

    for (final ref in place.stories) {
      if (ref.cats.isEmpty) continue;
      for (final s in widget.stories) {
        if (ref.cats.contains(s.catId)) {
          addStory(s, ref.title.isNotEmpty ? ref.title : s.title);
          break;
        }
      }
    }
    for (final cid in place.storyCats) {
      for (final s in widget.stories) {
        if (s.catId == cid) {
          addStory(s, s.title);
          break;
        }
      }
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_stories, color: _colorForLayer(place.layer)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'داستان‌های مرتبط با ${place.name}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(color: Colors.white24, height: 22),
              if (matchedStories.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'داستان مستقیمی برای این مکان ثبت نشده است.',
                    style: TextStyle(color: Colors.white70),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: matchedStories.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final st = matchedStories[i];
                      return ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: _gold.withValues(alpha: 0.35),
                          ),
                        ),
                        tileColor: Colors.black26,
                        leading: const Icon(Icons.menu_book, color: _gold),
                        title: Text(
                          displayTitles[i].isNotEmpty
                              ? displayTitles[i]
                              : st.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          '${toFa(st.episodes.length)} بخش داستانی',
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 12,
                          ),
                        ),
                        trailing: const Icon(
                          Icons.arrow_forward_ios,
                          size: 14,
                          color: _gold,
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          widget.onOpenStory(st);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _showLayerControls() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.layers, color: _gold),
                      SizedBox(width: 10),
                      Text(
                        'تنظیم لایه‌های اطلس شاهنامه',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const Divider(color: Colors.white24, height: 22),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: _gold,
                    title: const Text(
                      'مسیرهای حماسی (هفت‌خوان و کوچ سیاوش)',
                      style: TextStyle(color: Colors.white, fontSize: 14),
                    ),
                    subtitle: const Text(
                      'نمایش خط‌چین لشکرکشی‌ها و سفرهای پهلوانان',
                      style: TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                    value: _showRoutes,
                    onChanged: (v) {
                      setState(() => _showRoutes = v);
                      setModalState(() {});
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: _gold,
                    title: const Text(
                      'برچسب سرزمین‌ها و پهنه‌های آبی',
                      style: TextStyle(color: Colors.white, fontSize: 14),
                    ),
                    subtitle: const Text(
                      'ایران‌زمین، توران، دریای کاسپین (گیلان)، خلیج فارس و رود جیحون',
                      style: TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                    value: _showRegions,
                    onChanged: (v) {
                      setState(() => _showRegions = v);
                      setModalState(() {});
                    },
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _gold,
                        side: const BorderSide(color: _gold),
                      ),
                      onPressed: () {
                        _transformCtrl.value = Matrix4.identity();
                        Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.center_focus_strong, size: 18),
                      label: const Text('بازنشانی بزرگ‌نمایی نقشه'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final activePlace = _activePlace;

    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: _bgDark,
        colorScheme: const ColorScheme.dark(
          primary: _gold,
          surface: _cardBg,
        ),
      ),
      child: Scaffold(
        backgroundColor: _bgDark,
        appBar: AppBar(
          backgroundColor: _bgDark,
          elevation: 0,
          centerTitle: true,
          title: _isSearching
              ? TextField(
                  autofocus: true,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: const InputDecoration(
                    hintText: 'جستجوی شهر، کوه یا سرزمین...',
                    hintStyle: TextStyle(color: Colors.white54),
                    border: InputBorder.none,
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v),
                )
              : const Text(
                  'نقشه جغرافیایی شاهنامه',
                  style: TextStyle(
                    color: Color(0xFFF4EAD2),
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
          leading: IconButton(
            tooltip: 'تنظیم لایه‌ها',
            icon: const Icon(Icons.layers_outlined, color: _gold),
            onPressed: _showLayerControls,
          ),
          actions: [
            IconButton(
              tooltip: _isSearching ? 'بستن جستجو' : 'جستجو در نقشه',
              icon: Icon(
                _isSearching ? Icons.close : Icons.search,
                color: _gold,
              ),
              onPressed: () {
                setState(() {
                  _isSearching = !_isSearching;
                  if (!_isSearching) _searchQuery = '';
                });
              },
            ),
          ],
        ),
        body: data == null
            ? const Center(child: CircularProgressIndicator(color: _gold))
            : Column(
                children: [
                  // --- نوار فیلتر لایه‌های بالا (همه، اساطیری، پهلوانی، تاریخی) ---
                  _buildFilterBar(),

                  // --- بوم تعاملی نقشه توپوگرافی + پین‌ها ---
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final double canvasSize = math.max(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                        return ClipRect(
                          child: InteractiveViewer(
                            transformationController: _transformCtrl,
                            constrained: false,
                            minScale: 0.75,
                            maxScale: 3.5,
                            boundaryMargin: const EdgeInsets.all(80),
                            child: SizedBox(
                              width: canvasSize,
                              height: canvasSize,
                              child: Stack(
                                children: [
                                  // 1. تصویر پس‌زمینه توپوگرافی باکیفیت
                                  Positioned.fill(
                                    child: Image.asset(
                                      'assets/iran_terrain_map.png',
                                      fit: BoxFit.fill,
                                      errorBuilder: (_, __, ___) =>
                                          Container(color: _bgDark),
                                    ),
                                  ),

                                  // 2. لایه مسیرهای حماسی (هفت‌خوان و کوچ سیاوش)
                                  if (_showRoutes)
                                    Positioned.fill(
                                      child: CustomPaint(
                                        painter: _EpicRoutesPainter(
                                          data: data,
                                          selectedLayer: _selectedLayer,
                                          geoToCanvas: (lon, lat) =>
                                              _geoToCanvas(lon, lat, canvasSize),
                                        ),
                                      ),
                                    ),

                                  // 3. برچسب سرزمین‌ها و پهنه‌های آبی با نام‌های اصیل شاهنامه
                                  if (_showRegions)
                                    ..._buildRegionLabels(canvasSize),

                                  // 4. پین‌های تعاملی مکان‌ها
                                  ..._visiblePlaces.map((place) {
                                    final pos = _geoToCanvas(
                                      place.lon,
                                      place.lat,
                                      canvasSize,
                                    );
                                    final isSelected =
                                        activePlace?.id == place.id;
                                    return _buildPlacePin(
                                      place: place,
                                      pos: pos,
                                      isSelected: isSelected,
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  // --- کارت اطلاعاتی پایین صفحه ---
                  if (activePlace != null) _buildBottomDetailCard(activePlace),
                ],
              ),
      ),
    );
  }

  Widget _buildFilterBar() {
    // عنوان چیپ‌ها دقیقاً از دادهٔ لایه‌ها می‌آید («نمای جامع ایران بزرگ»،
    // «اساطیری (اوستایی)» و…)؛ در نبود داده، همین چهار عنوان پیش‌فرض است.
    final items = <Map<String, dynamic>>[
      for (final l in (_data?.layers ?? const <MapLayer>[]))
        if (l.title.isNotEmpty) {'id': l.id, 'label': l.title, 'color': l.color},
    ];
    if (items.isEmpty) {
      const labels = <String, String>{
        'all': 'نمای جامع ایران بزرگ',
        'mythic': 'اساطیری (اوستایی)',
        'heroic': 'پهلوانی (کیانی)',
        'historic': 'تاریخی (ساسانی)',
      };
      final colors = <String, Color>{
        'all': _gold,
        'mythic': _mythicColor,
        'heroic': _heroicColor,
        'historic': _historicColor,
      };
      labels.forEach((id, label) {
        items.add({'id': id, 'label': label, 'color': colors[id]});
      });
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 6),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _cardBg.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _gold.withValues(alpha: 0.25)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
        children: items.map((item) {
          final id = item['id'] as String;
          final label = item['label'] as String;
          final color = item['color'] as Color;
          final isSelected = _selectedLayer == id;

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedLayer = id;
                  final vis = _visiblePlaces;
                  if (vis.isNotEmpty &&
                      !vis.any((p) => p.id == _selectedPlaceId)) {
                    _selectedPlaceId = vis.first.id;
                  }
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? color.withValues(alpha: 0.22)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected
                        ? color.withValues(alpha: 0.65)
                        : Colors.transparent,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (id != 'all') ...[
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        color: isSelected ? color : Colors.white70,
                        fontSize: 12.5,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
        ),
      ),
    );
  }

  List<Widget> _buildRegionLabels(double size) {
    final regions = [
      {'text': 'ایران‌زمین', 'lon': 53.5, 'lat': 32.2, 'water': false, 'big': true},
      {'text': 'توران', 'lon': 62.5, 'lat': 39.2, 'water': false, 'big': true},
      {'text': 'هاماوران', 'lon': 67.5, 'lat': 40.8, 'water': false, 'big': false},
      {'text': 'دریای کاسپین\n(دریای گیلان)', 'lon': 51.2, 'lat': 39.4, 'water': true, 'big': false},
      {'text': 'خلیج فارس', 'lon': 51.5, 'lat': 27.0, 'water': true, 'big': false},
      {'text': 'دریای عمان', 'lon': 61.5, 'lat': 24.3, 'water': true, 'big': false},
      {'text': 'رود جیحون', 'lon': 63.8, 'lat': 39.4, 'water': true, 'big': false},
    ];

    return regions.map((r) {
      final pos = _geoToCanvas(
        r['lon'] as double,
        r['lat'] as double,
        size,
      );
      final isWater = r['water'] as bool;
      final isBig = r['big'] as bool;
      return Positioned(
        left: pos.dx - 55,
        top: pos.dy - 12,
        child: IgnorePointer(
          child: Text(
            r['text'] as String,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isBig ? 14 : 10.5,
              fontWeight: isBig ? FontWeight.bold : FontWeight.w500,
              letterSpacing: isBig ? 1.0 : 0.2,
              height: 1.3,
              color: isWater
                  ? const Color(0xFF7FAEC0).withValues(alpha: 0.82)
                  : const Color(0xFFE6D5B8).withValues(alpha: 0.55),
              shadows: const [
                Shadow(color: Colors.black87, blurRadius: 4),
              ],
            ),
          ),
        ),
      );
    }).toList();
  }

  Widget _buildPlacePin({
    required MapPlace place,
    required Offset pos,
    required bool isSelected,
  }) {
    final color = _colorForLayer(place.layer);
    final bool labelOnLeft =
        place.id.contains('alborz') ||
        place.id.contains('hamun') ||
        place.id.contains('kianseh') ||
        place.id.contains('tispoon') ||
        place.id.contains('ctesiphon');

    return Positioned(
      left: pos.dx - (labelOnLeft ? 95 : 16),
      top: pos.dy - 30,
      child: GestureDetector(
        onTap: () => setState(() => _selectedPlaceId = place.id),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (labelOnLeft) ...[
              _buildPinText(place.name, isSelected),
              const SizedBox(width: 4),
            ],
            AnimatedScale(
              scale: isSelected ? 1.25 : 1.0,
              duration: const Duration(milliseconds: 180),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? Colors.white : Colors.black87,
                        width: isSelected ? 2.2 : 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: isSelected ? 0.8 : 0.45),
                          blurRadius: isSelected ? 12 : 6,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Color(0xFF15130E),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 2.5,
                    height: 6,
                    color: color,
                  ),
                ],
              ),
            ),
            if (!labelOnLeft) ...[
              const SizedBox(width: 4),
              _buildPinText(place.name, isSelected),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPinText(String name, bool isSelected) {
    return Text(
      name,
      style: TextStyle(
        color: isSelected ? Colors.white : const Color(0xFFF3E8D2),
        fontSize: isSelected ? 12 : 10.5,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
        shadows: const [
          Shadow(color: Colors.black, blurRadius: 5, offset: Offset(0, 1)),
          Shadow(color: Colors.black, blurRadius: 8),
        ],
      ),
    );
  }

  Widget _buildBottomDetailCard(MapPlace place) {
    final color = _colorForLayer(place.layer);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: _cardBg.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _gold.withValues(alpha: 0.42), width: 1.1),
        boxShadow: const [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 14,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                  border: Border.all(color: color.withValues(alpha: 0.6)),
                ),
                child: Icon(Icons.location_on, color: color, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.name,
                      style: const TextStyle(
                        color: Color(0xFFF7EEDB),
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      place.subtitle.isNotEmpty
                          ? place.subtitle
                          : _labelForLayer(place.layer),
                      style: TextStyle(
                        color: color,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (place.modern.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    place.modern,
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 10.5,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 115),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.summary,
                    style: const TextStyle(
                      color: Color(0xFFE5DEC9),
                      fontSize: 12.5,
                      height: 1.65,
                    ),
                  ),
                  if (place.scholarNote.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'دیدگاه شاهنامه‌پژوهان: ${place.scholarNote}',
                      style: const TextStyle(
                        color: Color(0xFFCBBBA0),
                        fontSize: 12,
                        height: 1.6,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFF3E6C8),
                side: BorderSide(color: _gold.withValues(alpha: 0.55)),
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              onPressed: () => _openStoriesSheet(place),
              icon: const Icon(Icons.article_outlined, size: 18, color: _gold),
              label: Text(
                'نمایش داستان‌های مرتبط (${toFa(place.storyCats.length)})',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// نقاش مسیرهای حماسی (هفت‌خوان و کوچ سیاوش)
// ---------------------------------------------------------------------------
class _EpicRoutesPainter extends CustomPainter {
  final MapData data;
  final String selectedLayer;
  final Offset Function(double lon, double lat) geoToCanvas;

  _EpicRoutesPainter({
    required this.data,
    required this.selectedLayer,
    required this.geoToCanvas,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final route in data.routes) {
      if (selectedLayer != 'all' && route.layer != selectedLayer) continue;
      final points = <Offset>[];
      for (final geo in route.geoPoints) {
        points.add(geoToCanvas(geo.dx, geo.dy));
      }
      if (points.length < 2) continue;

      final paint = Paint()
        ..color = route.color.withValues(alpha: 0.6)
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke;

      for (int i = 0; i < points.length - 1; i++) {
        _drawDashedLine(canvas, points[i], points[i + 1], paint);
      }
    }
  }

  void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint) {
    const double dashWidth = 6.0;
    const double dashSpace = 5.0;
    final dx = p2.dx - p1.dx;
    final dy = p2.dy - p1.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist <= 0) return;
    final ux = dx / dist;
    final uy = dy / dist;
    double current = 0.0;
    while (current < dist) {
      final end = math.min(current + dashWidth, dist);
      canvas.drawLine(
        Offset(p1.dx + ux * current, p1.dy + uy * current),
        Offset(p1.dx + ux * end, p1.dy + uy * end),
        paint,
      );
      current += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _EpicRoutesPainter oldDelegate) =>
      oldDelegate.selectedLayer != selectedLayer;
}
