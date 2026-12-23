// ============================================================================
// شاهنامه نسخه ۵ — اطلس جغرافیایی تعاملی شاهنامه (نمای تمام‌صفحه + کارت شناور)
// ============================================================================
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'main.dart';

// ---------------------------------------------------------------------------
// مدل‌های داده نقشه
// ---------------------------------------------------------------------------
class _PlaceStoryItem {
  final String title;
  final List<int> cats;

  const _PlaceStoryItem({required this.title, required this.cats});

  factory _PlaceStoryItem.fromJson(Map<String, dynamic> j) => _PlaceStoryItem(
        title: j['title']?.toString() ?? '',
        cats: ((j['cats'] as List?) ?? const [])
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
  final List<_PlaceStoryItem> stories;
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
    return MapPlace(
      id: j['id']?.toString() ?? '',
      name: j['name']?.toString() ?? '',
      subtitle: j['subtitle']?.toString() ?? '',
      layer: j['layer']?.toString() ?? 'heroic',
      lon: (j['lon'] is num) ? (j['lon'] as num).toDouble() : 54.0,
      lat: (j['lat'] is num) ? (j['lat'] as num).toDouble() : 32.0,
      modern: j['modern']?.toString() ?? '',
      summary: j['summary']?.toString() ?? '',
      scholarNote: j['scholarNote']?.toString() ?? '',
      characters: ((j['characters'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      stories: ((j['stories'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => _PlaceStoryItem.fromJson(Map<String, dynamic>.from(e)))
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
  final List<String> placeIds;

  const MapRoute({
    required this.id,
    required this.title,
    required this.layer,
    required this.placeIds,
  });

  factory MapRoute.fromJson(Map<String, dynamic> j) => MapRoute(
        id: j['id']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        layer: j['layer']?.toString() ?? 'heroic',
        placeIds: ((j['places'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
}

class MapData {
  final List<MapPlace> places;
  final List<MapRoute> routes;

  const MapData({required this.places, required this.routes});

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
    return MapData(places: places, routes: routes);
  }
}

class _RegionLabel {
  final String text;
  final double lon;
  final double lat;
  final bool water;
  final bool big;

  const _RegionLabel({
    required this.text,
    required this.lon,
    required this.lat,
    required this.water,
    required this.big,
  });
}

// ---------------------------------------------------------------------------
// ویجت اصلی نقشه — تمام‌صفحه با کارت پایین قابل جمع‌شدن + سازگار با تست‌های خودکار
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
        final zabol = d.places.where((p) => p.id.contains('zabol')).toList();
        _selectedPlaceId = zabol.isNotEmpty
            ? zabol.first.id
            : (d.places.isNotEmpty ? d.places.first.id : null);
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

  Offset _geoToCanvas(double lon, double lat, double size) {
    const double lonMin = 43.0, lonMax = 71.0;
    const double latMin = 23.0, latMax = 43.0;
    final nx = ((lon - lonMin) / (lonMax - lonMin)).clamp(0.0, 1.0);
    final ny = (1.0 - (lat - latMin) / (latMax - latMin)).clamp(0.0, 1.0);
    final px = (0.04 + nx * 0.92) * size;
    final py = (0.06 + ny * 0.84) * size;
    return Offset(px, py);
  }

  String _shortPinLabel(MapPlace p) {
    final clean = p.name.split('(').first.split('/').first.trim();
    if (clean.contains('زابلستان')) return 'زابلستان';
    if (clean.contains('کیانسه') || clean.contains('هامون')) return 'دریاچه هامون';
    if (clean.contains('جیحون')) return 'رود جیحون';
    if (clean.contains('بلخ')) return 'بلخ';
    if (clean.contains('طوس')) return 'طوس';
    if (clean.contains('البرز')) return 'کوه البرز';
    if (clean.contains('دماوند')) return 'دماوند';
    if (clean.contains('مازندران')) return 'مازندران اساطیری';
    if (clean.contains('شوش')) return 'شوش و جندی‌شاپور';
    return clean;
  }

  Alignment _labelDirection(MapPlace p) {
    final id = p.id.toLowerCase();
    final name = p.name;
    if (id.contains('alborz') || name.contains('البرز')) {
      return Alignment.centerLeft;
    }
    if (id.contains('damavand') || name.contains('دماوند')) {
      return Alignment.bottomRight;
    }
    if (id.contains('rey') || id.contains('ray') || name.contains('ری')) {
      return Alignment.bottomCenter;
    }
    if (id.contains('mazandaran') || name.contains('مازندران')) {
      return Alignment.topRight;
    }
    if (id.contains('tus') || id.contains('tous') || name.contains('طوس')) {
      return Alignment.bottomLeft;
    }
    if (id.contains('siyavash') || name.contains('سیاوش')) {
      return Alignment.bottomCenter;
    }
    if (id.contains('samangan') || name.contains('سمنگان')) {
      return Alignment.centerRight;
    }
    if (id.contains('balkh') || name.contains('بلخ')) {
      return Alignment.topRight;
    }
    if (id.contains('jeyhun') || id.contains('oxus') || name.contains('جیحون')) {
      return Alignment.topLeft;
    }
    if (id.contains('iranvij') || name.contains('ایران‌ویج')) {
      return Alignment.topCenter;
    }
    if (id.contains('kang') || name.contains('کنگ')) {
      return Alignment.centerRight;
    }
    if (id.contains('hamun') || id.contains('kianseh') || name.contains('کیانسه')) {
      return Alignment.centerLeft;
    }
    if (id.contains('zabol') || name.contains('زابلستان')) {
      return Alignment.centerRight;
    }
    if (id.contains('tispoon') || id.contains('ctesiphon') || name.contains('تیسفون')) {
      return Alignment.centerLeft;
    }
    return Alignment.centerRight;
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

  List<StorySection> _matchedStoriesFor(MapPlace place) {
    final matchedStories = <StorySection>[];
    for (final cid in place.storyCats) {
      for (final s in widget.stories) {
        if (s.catId == cid && !matchedStories.any((x) => x.catId == s.catId)) {
          matchedStories.add(s);
        }
      }
    }
    return matchedStories;
  }

  void _openStoriesSheet(MapPlace place) {
    final matchedStories = _matchedStoriesFor(place);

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
                          st.title,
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
                          820.0,
                        );
                        return InteractiveViewer(
                          transformationController: _transformCtrl,
                          constrained: false,
                          minScale: 0.55,
                          maxScale: 3.5,
                          boundaryMargin:
                              const EdgeInsets.fromLTRB(40, 60, 40, 260),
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
                                        geoToCanvas: (lon, lat) =>
                                            _geoToCanvas(lon, lat, canvasSize),
                                      ),
                                    ),
                                  ),
                                if (_showRegions)
                                  ..._buildRegionLabels(canvasSize),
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
      {'id': 'all', 'label': 'همه', 'color': _gold},
      {'id': 'mythic', 'label': 'اساطیری', 'color': _mythicColor},
      {'id': 'heroic', 'label': 'پهلوانی', 'color': _heroicColor},
      {'id': 'historic', 'label': 'تاریخی', 'color': _historicColor},
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _cardBg.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _gold.withValues(alpha: 0.3)),
        boxShadow: const [
          BoxShadow(color: Colors.black45, blurRadius: 8),
        ],
      ),
      child: Row(
        children: items.map((item) {
          final id = item['id'] as String;
          final label = item['label'] as String;
          final color = item['color'] as Color;
          final isSelected = _selectedLayer == id;

          return Expanded(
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
                padding: const EdgeInsets.symmetric(vertical: 7),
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
    );
  }

  List<Widget> _buildRegionLabels(double size) {
    const regions = <_RegionLabel>[
      _RegionLabel(text: 'ایران‌زمین', lon: 53.5, lat: 32.0, water: false, big: true),
      _RegionLabel(text: 'توران', lon: 63.0, lat: 39.8, water: false, big: true),
      _RegionLabel(text: 'هاماوران', lon: 67.5, lat: 41.2, water: false, big: false),
      _RegionLabel(text: 'دریای کاسپین (دریای گیلان)', lon: 51.0, lat: 39.5, water: true, big: false),
      _RegionLabel(text: 'خلیج فارس', lon: 51.5, lat: 27.0, water: true, big: false),
      _RegionLabel(text: 'دریای عمان', lon: 61.5, lat: 24.3, water: true, big: false),
    ];

    return regions.map((r) {
      final pos = _geoToCanvas(r.lon, r.lat, size);
      return Positioned(
        left: pos.dx - 65,
        top: pos.dy - 12,
        child: IgnorePointer(
          child: SizedBox(
            width: 130,
            child: Text(
              r.text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: r.big ? 15 : 10.5,
                fontWeight: r.big ? FontWeight.bold : FontWeight.w500,
                letterSpacing: r.big ? 1.2 : 0.2,
                height: 1.3,
                color: r.water
                    ? const Color(0xFF7FAEC0).withValues(alpha: 0.85)
                    : const Color(0xFFE6D5B8).withValues(alpha: 0.52),
                shadows: const [
                  Shadow(color: Colors.black87, blurRadius: 4),
                ],
              ),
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
    final dir = _labelDirection(place);
    final labelText = _shortPinLabel(place);

    double labelDx = 14;
    double labelDy = -9;
    if (dir == Alignment.centerLeft) {
      labelDx = -86;
      labelDy = -9;
    } else if (dir == Alignment.topLeft) {
      labelDx = -82;
      labelDy = -24;
    } else if (dir == Alignment.bottomLeft) {
      labelDx = -78;
      labelDy = 8;
    } else if (dir == Alignment.topRight) {
      labelDx = 12;
      labelDy = -24;
    } else if (dir == Alignment.bottomRight) {
      labelDx = 12;
      labelDy = 8;
    } else if (dir == Alignment.topCenter) {
      labelDx = -35;
      labelDy = -28;
    } else if (dir == Alignment.bottomCenter) {
      labelDx = -35;
      labelDy = 10;
    }

    return Positioned(
      left: pos.dx,
      top: pos.dy,
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedPlaceId = place.id;
            _cardExpanded = true;
          });
        },
        child: SizedBox(
          width: 1,
          height: 1,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -12,
                top: -28,
                child: AnimatedScale(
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
                              color: color.withValues(
                                  alpha: isSelected ? 0.85 : 0.45),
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
                ),
              ),
              Positioned(
                left: labelDx,
                top: labelDy - 12,
                child: SizedBox(
                  width: 82,
                  child: Text(
                    labelText,
                    textAlign: (dir == Alignment.centerLeft ||
                            dir == Alignment.topLeft ||
                            dir == Alignment.bottomLeft)
                        ? TextAlign.end
                        : (dir == Alignment.topCenter ||
                                dir == Alignment.bottomCenter)
                            ? TextAlign.center
                            : TextAlign.start,
                    style: TextStyle(
                      color: isSelected ? Colors.white : const Color(0xFFF3E8D2),
                      fontSize: isSelected ? 11.5 : 10,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w600,
                      shadows: const [
                        Shadow(
                          color: Colors.black,
                          blurRadius: 5,
                          offset: Offset(0, 1),
                        ),
                        Shadow(color: Colors.black, blurRadius: 8),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingBottomCard(MapPlace place) {
    final color = _colorForLayer(place.layer);
    final matchedStories = _matchedStoriesFor(place);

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
                            : _labelForLayer(place.layer),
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
                if (place.modern.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(left: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      place.modern,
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
                      place.summary,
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
            if (matchedStories.isNotEmpty) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: matchedStories.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, i) {
                    final st = matchedStories[i];
                    return ActionChip(
                      backgroundColor: Colors.black26,
                      side: BorderSide(color: _gold.withValues(alpha: 0.45)),
                      avatar: const Icon(Icons.auto_stories,
                          size: 14, color: _gold),
                      label: Text(
                        st.title,
                        style: const TextStyle(
                          color: Color(0xFFF3E6C8),
                          fontSize: 11,
                        ),
                      ),
                      onPressed: () => widget.onOpenStory(st),
                    );
                  },
                ),
              ),
            ],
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
                  'نمایش داستان‌های مرتبط (${toFa(place.storyCats.length)})',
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
      for (final pid in route.placeIds) {
        final p = data.byId(pid);
        if (p != null) {
          points.add(geoToCanvas(p.lon, p.lat));
        }
      }
      if (points.length < 2) continue;

      final paint = Paint()
        ..color = const Color(0xFFD4AF37).withValues(alpha: 0.55)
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
