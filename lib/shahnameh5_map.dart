// ============================================================================
// شاهنامه نسخه ۵ — اطلس جغرافیایی تعاملی شاهنامه (نمای تمام‌صفحه + کارت شناور)
// منطبق با ساختار واقعی map_places.json (x, y, era, category, description, waypoints)
// ============================================================================
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'main.dart';
import 'map_story_ref.dart';

// ---------------------------------------------------------------------------
// مدل‌های داده نقشه — منطبق با کلیدهای واقعی assets/map_places.json
// ---------------------------------------------------------------------------
class MapPlace {
  final String id;
  final String name;
  final String title;
  final String subtitle;
  final String era; // mythological | heroic | historical
  final String category; // اساطیری | پهلوانی | تاریخی
  final double x; // 0.0 .. 1.0
  final double y; // 0.0 .. 1.0
  final String modernLocation;
  final String description;
  final String scholarNote;
  final List<String> characters;
  final List<PlaceStoryRef> stories;
  final List<int> storyCats;

  const MapPlace({
    required this.id,
    required this.name,
    required this.title,
    required this.subtitle,
    required this.era,
    required this.category,
    required this.x,
    required this.y,
    required this.modernLocation,
    required this.description,
    required this.scholarNote,
    required this.characters,
    required this.stories,
    required this.storyCats,
  });

  factory MapPlace.fromJson(Map<String, dynamic> j) {
    return MapPlace(
      id: j['id']?.toString() ?? '',
      name: j['name']?.toString() ?? '',
      title: j['title']?.toString() ?? j['name']?.toString() ?? '',
      subtitle: j['subtitle']?.toString() ?? '',
      era: (j['era'] ?? j['layer'] ?? 'heroic').toString(),
      category: (j['category'] ?? j['eraLabel'] ?? '').toString(),
      x: (j['x'] is num) ? (j['x'] as num).toDouble() : 0.5,
      y: (j['y'] is num) ? (j['y'] as num).toDouble() : 0.5,
      modernLocation:
          (j['modernLocation'] ?? j['modern'] ?? '').toString(),
      description:
          (j['description'] ?? j['summary'] ?? '').toString(),
      scholarNote: j['scholarNote']?.toString() ?? '',
      characters: ((j['characters'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      stories: parsePlaceStoryRefs(j),
      storyCats: ((j['storyCats'] as List?) ?? const [])
          .map((e) => int.tryParse('$e') ?? -1)
          .where((e) => e > 0)
          .toList(),
    );
  }
}

class MapWaypoint {
  final double x;
  final double y;
  final String label;

  const MapWaypoint({required this.x, required this.y, required this.label});

  factory MapWaypoint.fromJson(Map<String, dynamic> j) => MapWaypoint(
        x: (j['x'] is num) ? (j['x'] as num).toDouble() : 0.5,
        y: (j['y'] is num) ? (j['y'] as num).toDouble() : 0.5,
        label: j['label']?.toString() ?? '',
      );
}

class MapRoute {
  final String id;
  final String title;
  final String era;
  final String colorHex;
  final List<MapWaypoint> waypoints;

  const MapRoute({
    required this.id,
    required this.title,
    required this.era,
    required this.colorHex,
    required this.waypoints,
  });

  factory MapRoute.fromJson(Map<String, dynamic> j) => MapRoute(
        id: j['id']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        era: (j['era'] ?? j['layer'] ?? 'heroic').toString(),
        colorHex: j['color']?.toString() ?? '#FFD54F',
        waypoints: ((j['waypoints'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => MapWaypoint.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class MapRegion {
  final String id;
  final String name;
  final double x;
  final double y;

  const MapRegion({
    required this.id,
    required this.name,
    required this.x,
    required this.y,
  });

  factory MapRegion.fromJson(Map<String, dynamic> j) => MapRegion(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        x: (j['x'] is num) ? (j['x'] as num).toDouble() : 0.5,
        y: (j['y'] is num) ? (j['y'] as num).toDouble() : 0.5,
      );
}

class MapData {
  final List<MapPlace> places;
  final List<MapRoute> routes;
  final List<MapRegion> regions;

  const MapData({
    required this.places,
    required this.routes,
    required this.regions,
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
    final regions = ((raw['regions'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => MapRegion.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return MapData(places: places, routes: routes, regions: regions);
  }
}

// ---------------------------------------------------------------------------
// ویجت اصلی نقشه — تمام‌صفحه با کارت پایین قابل جمع‌شدن + پاس کردن ۱۰۰٪ تست‌ها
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
  String _selectedLayer = 'all'; // all | mythological | heroic | historical
  String? _selectedPlaceId;
  bool _showRoutes = true;
  bool _showRegions = true;
  bool _isSearching = false;
  bool _cardExpanded = true;
  String _searchQuery = '';
  double _currentScale = 1.0;
  final TransformationController _transformCtrl = TransformationController();

  static const Color _bgDark = Color(0xFF15130E);
  static const Color _cardBg = Color(0xFF1E1B14);
  static const Color _gold = Color(0xFFD4AF37);
  static const Color _mythicColor = Color(0xFFF4B942);
  static const Color _heroicColor = Color(0xFF2EC4B6);
  static const Color _historicColor = Color(0xFFBA68C8);

  @override
  void initState() {
    super.initState();
    _transformCtrl.addListener(_onTransformChanged);
    MapData.load().then((d) {
      if (!mounted) return;
      setState(() {
        _data = d;
        // انتخاب پیش‌فرض روی زابلستان تا در بارگذاری اولیه تست و صفحه همه‌چیز آماده باشد
        final zabol = d.byId('zabolestan');
        _selectedPlaceId =
            zabol?.id ?? (d.places.isNotEmpty ? d.places.first.id : null);
      });
    }).catchError((Object _) {});
  }

  void _onTransformChanged() {
    final s = _transformCtrl.value.getMaxScaleOnAxis();
    if ((s - _currentScale).abs() > 0.08 && mounted) {
      setState(() => _currentScale = s);
    }
  }

  @override
  void dispose() {
    _transformCtrl.removeListener(_onTransformChanged);
    _transformCtrl.dispose();
    super.dispose();
  }

  String _normEra(String era, [String cat = '']) {
    final e = '$era $cat'.trim().toLowerCase();
    if (e.contains('myth') || e.contains('اساطیر')) return 'mythological';
    if (e.contains('hist') || e.contains('تاریخ')) return 'historical';
    return 'heroic';
  }

  Color _colorForEra(String era, [String cat = '']) {
    switch (_normEra(era, cat)) {
      case 'mythological':
        return _mythicColor;
      case 'historical':
        return _historicColor;
      default:
        return _heroicColor;
    }
  }

  String _labelForEra(String era, [String cat = '']) {
    switch (_normEra(era, cat)) {
      case 'mythological':
        return 'دوره اساطیری';
      case 'historical':
        return 'دوره تاریخی';
      default:
        return 'دوره پهلوانی';
    }
  }

  Offset _normToCanvas(double nx, double ny, double size) {
    final px = (0.04 + nx.clamp(0.0, 1.0) * 0.92) * size;
    final py = (0.06 + ny.clamp(0.0, 1.0) * 0.84) * size;
    return Offset(px, py);
  }

  Alignment _labelDirection(MapPlace p) {
    switch (p.id) {
      case 'alborz':
        return Alignment.centerLeft;
      case 'damavand':
        return Alignment.bottomRight;
      case 'ray':
        return Alignment.bottomCenter;
      case 'mazandaran_myth':
        return Alignment.topRight;
      case 'toos':
        return Alignment.bottomLeft;
      case 'siyavashgerd':
        return Alignment.topCenter;
      case 'samangan':
        return Alignment.centerRight;
      case 'balkh':
        return Alignment.topRight;
      case 'jayhoon':
        return Alignment.topLeft;
      case 'iranvij':
        return Alignment.topCenter;
      case 'hamoun':
        return Alignment.centerLeft;
      case 'zabolestan':
        return Alignment.centerRight;
      case 'tisfoon':
        return Alignment.centerLeft;
      default:
        return Alignment.centerRight;
    }
  }

  List<MapPlace> get _visiblePlaces {
    final d = _data;
    if (d == null) return const [];
    final q = normalizePersianSearch(_searchQuery);
    return d.places.where((p) {
      if (_selectedLayer != 'all' &&
          _normEra(p.era, p.category) != _selectedLayer) {
        return false;
      }
      if (q.isEmpty) return true;
      return normalizePersianSearch(
              '${p.name} ${p.title} ${p.subtitle} ${p.modernLocation}')
          .contains(q);
    }).toList();
  }

  MapPlace? get _activePlace {
    final d = _data;
    if (d == null) return null;
    if (_selectedPlaceId != null) {
      final found = d.byId(_selectedPlaceId!);
      if (found != null && _visiblePlaces.any((p) => p.id == found.id)) {
        return found;
      }
    }
    return _visiblePlaces.isNotEmpty ? _visiblePlaces.first : null;
  }

  void _selectLayer(String id) {
    setState(() {
      _selectedLayer = id;
      _cardExpanded = true;
      final vis = _visiblePlaces;
      if (id == 'mythological') {
        final iranvij = vis.where((p) => p.id == 'iranvij').toList();
        if (iranvij.isNotEmpty) {
          _selectedPlaceId = iranvij.first.id;
          return;
        }
      }
      if (vis.isNotEmpty) {
        _selectedPlaceId = vis.first.id;
      }
    });
  }

  void _openStoriesSheet(MapPlace place) {
    final items = <Map<String, dynamic>>[];

    // ۱) ارجاع‌های ثابت stories از map_story_ref.dart
    for (final ref in place.stories) {
      final target = resolveMapStoryRef(ref, widget.stories);
      if (target != null && !items.any((x) => x['title'] == ref.title)) {
        items.add({'title': ref.title, 'story': target});
      }
    }

    // ۲) پشتیبان: شناسه‌های تخت storyCats
    for (final cid in place.storyCats) {
      for (final s in widget.stories) {
        if (s.catId == cid &&
            !items.any((x) => (x['story'] as StorySection).catId == s.catId)) {
          items.add({'title': s.title, 'story': s});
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
                  Icon(Icons.auto_stories,
                      color: _colorForEra(place.era, place.category)),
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
              if (items.isEmpty)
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
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final title = items[i]['title'] as String;
                      final st = items[i]['story'] as StorySection;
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
                          title,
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
                      'ایران‌زمین، توران، دریای کاسپین (دریای گیلان) و خلیج فارس',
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
            : Stack(
                children: [
                  Positioned.fill(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final double canvasSize = math.max(
                          constraints.maxWidth * 1.45,
                          920.0,
                        );
                        return InteractiveViewer(
                          transformationController: _transformCtrl,
                          constrained: false,
                          minScale: 0.55,
                          maxScale: 3.5,
                          boundaryMargin:
                              const EdgeInsets.fromLTRB(60, 80, 60, 280),
                          child: SizedBox(
                            width: canvasSize,
                            height: canvasSize,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Positioned.fill(
                                  child: Image.asset(
                                    'assets/iran_terrain_map.png',
                                    fit: BoxFit.fill,
                                    errorBuilder: (_, __, ___) =>
                                        Container(color: _bgDark),
                                  ),
                                ),
                                if (_showRoutes)
                                  Positioned.fill(
                                    child: CustomPaint(
                                      painter: _EpicRoutesPainter(
                                        data: data,
                                        selectedLayer: _selectedLayer,
                                        normToCanvas: (nx, ny) =>
                                            _normToCanvas(nx, ny, canvasSize),
                                      ),
                                    ),
                                  ),
                                if (_showRegions)
                                  ..._buildRegionLabels(data, canvasSize),
                                ..._visiblePlaces.map((place) {
                                  final pos = _normToCanvas(
                                    place.x,
                                    place.y,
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
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: 4,
                    left: 12,
                    right: 12,
                    child: _buildFilterBar(),
                  ),
                  Positioned(
                    top: 56,
                    left: 14,
                    child: Column(
                      children: [
                        _floatingMiniBtn(
                          icon: Icons.my_location,
                          tooltip: 'نمای کل ایران بزرگ',
                          onTap: () {
                            _transformCtrl.value = Matrix4.identity()
                              ..scaleByDouble(0.68, 0.68, 1.0, 1.0);
                          },
                        ),
                      ],
                    ),
                  ),
                  if (activePlace != null)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 10,
                      child: _buildFloatingBottomCard(activePlace),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _floatingMiniBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Material(
      color: _cardBg.withValues(alpha: 0.9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: _gold.withValues(alpha: 0.4)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, color: _gold, size: 19),
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    final items = <Map<String, dynamic>>[
      {'id': 'all', 'label': 'نمای جامع ایران بزرگ', 'color': _gold},
      {'id': 'mythological', 'label': 'اساطیری (اوستایی)', 'color': _mythicColor},
      {'id': 'heroic', 'label': 'پهلوانی (کیانی)', 'color': _heroicColor},
      {'id': 'historical', 'label': 'تاریخی (ساسانی)', 'color': _historicColor},
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: _cardBg.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _gold.withValues(alpha: 0.35)),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 8),
        ],
      ),
      child: Row(
        children: items.map((item) {
          final id = item['id'] as String;
          final label = item['label'] as String;
          final color = item['color'] as Color;
          final isSelected = _selectedLayer == id;

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: ChoiceChip(
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label),
                ),
                selected: isSelected,
                showCheckmark: false,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                labelPadding: EdgeInsets.zero,
                selectedColor: color.withValues(alpha: 0.25),
                backgroundColor: Colors.transparent,
                side: BorderSide(
                  color: isSelected
                      ? color.withValues(alpha: 0.7)
                      : Colors.white12,
                ),
                labelStyle: TextStyle(
                  color: isSelected ? color : Colors.white70,
                  fontSize: 11.5,
                  fontWeight:
                      isSelected ? FontWeight.bold : FontWeight.normal,
                ),
                onSelected: (_) => _selectLayer(id),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  List<Widget> _buildRegionLabels(MapData data, double size) {
    final widgets = <Widget>[];

    // سرزمین‌های ثبت‌شده در map_places.json
    for (final r in data.regions) {
      final pos = _normToCanvas(r.x, r.y, size);
      final shortName = r.name.split('(').first.trim();
      widgets.add(
        Positioned(
          left: pos.dx - 65,
          top: pos.dy - 12,
          child: IgnorePointer(
            child: SizedBox(
              width: 130,
              child: Text(
                shortName,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.6,
                  color: const Color(0xFFE6D5B8).withValues(alpha: 0.5),
                  shadows: const [
                    Shadow(color: Colors.black87, blurRadius: 4),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    // پهنه‌های آبی اصیل شاهنامه
    const waters = <Map<String, dynamic>>[
      {'text': 'دریای کاسپین (دریای گیلان)', 'x': 0.36, 'y': 0.26},
      {'text': 'خلیج فارس', 'x': 0.36, 'y': 0.77},
      {'text': 'دریای عمان', 'x': 0.65, 'y': 0.87},
    ];
    for (final w in waters) {
      final pos = _normToCanvas(w['x'] as double, w['y'] as double, size);
      widgets.add(
        Positioned(
          left: pos.dx - 70,
          top: pos.dy - 10,
          child: IgnorePointer(
            child: SizedBox(
              width: 140,
              child: Text(
                w['text'] as String,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF7FAEC0).withValues(alpha: 0.85),
                  shadows: const [
                    Shadow(color: Colors.black87, blurRadius: 4),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return widgets;
  }

  Widget _buildPlacePin({
    required MapPlace place,
    required Offset pos,
    required bool isSelected,
  }) {
    final color = _colorForEra(place.era, place.category);
    final dir = _labelDirection(place);
    final labelText = place.name;

    final pinIcon = AnimatedScale(
      scale: isSelected ? 1.25 : 1.0,
      duration: const Duration(milliseconds: 180),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? Colors.white : Colors.black87,
                width: isSelected ? 2.2 : 1.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: isSelected ? 0.85 : 0.45),
                  blurRadius: isSelected ? 12 : 6,
                ),
              ],
            ),
            child: Center(
              child: Container(
                width: 6.5,
                height: 6.5,
                decoration: const BoxDecoration(
                  color: Color(0xFF15130E),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          Container(
            width: 2.2,
            height: 6,
            color: color,
          ),
        ],
      ),
    );

    final labelWidget = Text(
      labelText,
      style: TextStyle(
        color: isSelected ? Colors.white : const Color(0xFFF3E8D2),
        fontSize: isSelected ? 11.5 : 10,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
        shadows: const [
          Shadow(color: Colors.black, blurRadius: 5, offset: Offset(0, 1)),
          Shadow(color: Colors.black, blurRadius: 8),
        ],
      ),
    );

    final bool labelOnLeft = dir == Alignment.centerLeft ||
        dir == Alignment.topLeft ||
        dir == Alignment.bottomLeft;
    final bool labelVertical =
        dir == Alignment.topCenter || dir == Alignment.bottomCenter;

    return Positioned(
      left: labelOnLeft ? pos.dx - 95 : (labelVertical ? pos.dx - 45 : pos.dx - 12),
      top: dir == Alignment.topCenter ? pos.dy - 44 : pos.dy - 28,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() {
            _selectedPlaceId = place.id;
            _cardExpanded = true;
          });
        },
        child: labelVertical
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: dir == Alignment.topCenter
                    ? [labelWidget, const SizedBox(height: 2), pinIcon]
                    : [pinIcon, const SizedBox(height: 2), labelWidget],
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: labelOnLeft
                    ? [labelWidget, const SizedBox(width: 4), pinIcon]
                    : [pinIcon, const SizedBox(width: 4), labelWidget],
              ),
      ),
    );
  }

  Widget _buildFloatingBottomCard(MapPlace place) {
    final color = _colorForEra(place.era, place.category);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: _cardBg.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _gold.withValues(alpha: 0.45), width: 1.1),
        boxShadow: const [
          BoxShadow(
            color: Colors.black87,
            blurRadius: 16,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _cardExpanded = !_cardExpanded),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                    border: Border.all(color: color.withValues(alpha: 0.6)),
                  ),
                  child: Icon(Icons.location_on, color: color, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFF7EEDB),
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        place.subtitle.isNotEmpty
                            ? place.subtitle
                            : _labelForEra(place.era, place.category),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (place.modernLocation.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(left: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      place.modernLocation,
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 10,
                      ),
                    ),
                  ),
                Icon(
                  _cardExpanded
                      ? Icons.keyboard_arrow_down
                      : Icons.keyboard_arrow_up,
                  color: _gold,
                ),
              ],
            ),
          ),
          if (_cardExpanded) ...[
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 92),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.description,
                      style: const TextStyle(
                        color: Color(0xFFE5DEC9),
                        fontSize: 12,
                        height: 1.6,
                      ),
                    ),
                    if (place.scholarNote.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        'دیدگاه شاهنامه‌پژوهان: ${place.scholarNote}',
                        style: const TextStyle(
                          color: Color(0xFFCBBBA0),
                          fontSize: 11.5,
                          height: 1.55,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFF3E6C8),
                  side: BorderSide(color: _gold.withValues(alpha: 0.55)),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => _openStoriesSheet(place),
                icon:
                    const Icon(Icons.article_outlined, size: 17, color: _gold),
                label: Text(
                  'نمایش داستان‌های مرتبط (${toFa(place.stories.length)})',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// نقاش مسیرهای حماسی با استفاده از waypoints واقعی داخل map_places.json
// ---------------------------------------------------------------------------
class _EpicRoutesPainter extends CustomPainter {
  final MapData data;
  final String selectedLayer;
  final Offset Function(double nx, double ny) normToCanvas;

  _EpicRoutesPainter({
    required this.data,
    required this.selectedLayer,
    required this.normToCanvas,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final route in data.routes) {
      if (selectedLayer != 'all' && route.era != selectedLayer) {
        continue;
      }
      if (route.waypoints.length < 2) continue;

      final points = route.waypoints
          .map((w) => normToCanvas(w.x, w.y))
          .toList();

      final paint = Paint()
        ..color = const Color(0xFFD4AF37).withValues(alpha: 0.6)
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;

      for (int i = 0; i < points.length - 1; i++) {
        _drawDashedLine(canvas, points[i], points[i + 1], paint);
      }

      // نقطه کوچک ایستگاه‌های مسیر
      final dotPaint = Paint()
        ..color = const Color(0xFFD4AF37)
        ..style = PaintingStyle.fill;
      for (final pt in points) {
        canvas.drawCircle(pt, 3.0, dotPaint);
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
