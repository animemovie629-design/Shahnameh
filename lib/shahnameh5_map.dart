// ============================================================================
// شاهنامه نسخه ۵ — اطلس جغرافیایی تعاملی شاهنامه
// نسخهٔ ۴: موتور نقشهٔ کاشی‌باز (flutter_map — معادل Leaflet در فلاتر) با
//   کاشی‌های توپوگرافی «بی‌مرز» (Esri) و مختصات واقعی زمین (WGS84).
//   زوم بی‌نهایت بدون تار شدن، پین‌های قفل‌شده به مختصات جغرافیایی،
//   خط‌کش مقیاس واقعی و مسیرهای حماسی با خط‌چین طلایی.
// ============================================================================
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'main.dart';
import 'map_story_ref.dart';

class MapPlace {
  final String id;
  final String name;
  final String title;
  final String subtitle;
  final String era;
  final String category;
  final double x; // مختصات نرمال روی بوم قدیمی — برای سازگاری حفظ شده
  final double y;
  final double lat; // عرض جغرافیایی واقعی (WGS84)
  final double lng; // طول جغرافیایی واقعی (WGS84)
  final String modernLocation;
  final String description;
  final String scholarNote;
  final bool isResearch; // از بستهٔ پژوهشی آمده (بدون برچسب دائمی روی اطلس)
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
    required this.lat,
    required this.lng,
    required this.modernLocation,
    required this.description,
    required this.scholarNote,
    this.isResearch = false,
    required this.characters,
    required this.stories,
    required this.storyCats,
  });

  LatLng get latLng => LatLng(lat, lng);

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
      lat: (j['lat'] is num) ? (j['lat'] as num).toDouble() : 0.0,
      lng: (j['lng'] is num) ? (j['lng'] as num).toDouble() : 0.0,
      modernLocation:
          (j['modernLocation'] ?? j['modern'] ?? '').toString(),
      description:
          (j['description'] ?? j['summary'] ?? '').toString(),
      scholarNote: j['scholarNote']?.toString() ?? '',
      isResearch: (j['source']?.toString() ?? '') == 'research_v2',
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
  final double lat;
  final double lng;
  final String label;

  const MapWaypoint({
    required this.x,
    required this.y,
    required this.lat,
    required this.lng,
    required this.label,
  });

  LatLng get latLng => LatLng(lat, lng);

  factory MapWaypoint.fromJson(Map<String, dynamic> j) => MapWaypoint(
        x: (j['x'] is num) ? (j['x'] as num).toDouble() : 0.5,
        y: (j['y'] is num) ? (j['y'] as num).toDouble() : 0.5,
        lat: (j['lat'] is num) ? (j['lat'] as num).toDouble() : 0.0,
        lng: (j['lng'] is num) ? (j['lng'] as num).toDouble() : 0.0,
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
  final double lat;
  final double lng;

  const MapRegion({
    required this.id,
    required this.name,
    required this.x,
    required this.y,
    required this.lat,
    required this.lng,
  });

  LatLng get latLng => LatLng(lat, lng);

  factory MapRegion.fromJson(Map<String, dynamic> j) => MapRegion(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        x: (j['x'] is num) ? (j['x'] as num).toDouble() : 0.5,
        y: (j['y'] is num) ? (j['y'] as num).toDouble() : 0.5,
        lat: (j['lat'] is num) ? (j['lat'] as num).toDouble() : 0.0,
        lng: (j['lng'] is num) ? (j['lng'] as num).toDouble() : 0.0,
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

  /// کادر محصورکنندهٔ همهٔ پین‌های داده — برای نمای اولیهٔ اطلس
  LatLngBounds get bounds {
    final pts = <LatLng>[
      for (final p in places) if (p.lat != 0 || p.lng != 0) p.latLng,
    ];
    if (pts.isEmpty) {
      return LatLngBounds(const LatLng(25.0, 44.0), const LatLng(42.0, 70.0));
    }
    return LatLngBounds.fromPoints(pts);
  }

  /// کادر نمای اولیه: پهنهٔ ایران بزرگ. مکان‌های دورِ دریایی (اندلس، چین و
  /// ماچین، روم، بربرستان) در کادر نخست نمی‌آیند تا اطلس روی فلات ایران باز
  /// شود و پین‌های اصلی بزرگ و لمس‌پذیر بمانند؛ آن مکان‌ها با پن رسیدنی‌اند.
  LatLngBounds get coreBounds {
    final pts = <LatLng>[
      for (final p in places)
        if ((p.lat != 0 || p.lng != 0) &&
            p.lat > 10 &&
            p.lat < 55 &&
            p.lng > 30 &&
            p.lng < 85)
          p.latLng,
    ];
    if (pts.length < 4) return bounds;
    return LatLngBounds.fromPoints(pts);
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
// کاشی‌های پایهٔ «بی‌مرز» — بدون مرز سیاسی و بدون نام‌های مدرن
// ---------------------------------------------------------------------------
class _Basemap {
  final String id;
  final String title;
  final String subtitle;
  final String urlTemplate;
  final int maxNativeZoom;

  const _Basemap({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.urlTemplate,
    required this.maxNativeZoom,
  });
}

const List<_Basemap> kBasemaps = [
  _Basemap(
    id: 'physical',
    title: 'زمین‌ریخت (طبیعی)',
    subtitle: 'کاشی‌های World Physical إسری — بدون مرز و نام مدرن',
    urlTemplate:
        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Physical_Map/MapServer/tile/{z}/{y}/{x}',
    maxNativeZoom: 8,
  ),
  _Basemap(
    id: 'relief',
    title: 'سایه‌روشن کوهستان',
    subtitle: 'کاشی‌های Shaded Relief إسری — مقیاس دقیق‌تر برای زوم نزدیک',
    urlTemplate:
        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Shaded_Relief/MapServer/tile/{z}/{y}/{x}',
    maxNativeZoom: 13,
  ),
  _Basemap(
    id: 'imagery',
    title: 'ماهواره‌ای',
    subtitle: 'کاشی‌های World Imagery إسری — تصویر ماهواره‌ای بی‌نشان',
    urlTemplate:
        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    maxNativeZoom: 18,
  ),
];

// پهنه‌های آبی — برچسب‌های فارسی ثابت روی مختصات واقعی
const List<Map<String, dynamic>> kWaterLabels = [
  {'text': 'دریای کاسپین (دریای گیلان)', 'lat': 41.60, 'lng': 50.80},
  {'text': 'خلیج فارس', 'lat': 27.20, 'lng': 52.30},
  {'text': 'دریای عمان', 'lat': 25.20, 'lng': 60.30},
];

/// کاشی سادهٔ شفاف برای حالت تست (بدون شبکه) — CI و flutter test
class _SolidTileProvider extends TileProvider {
  static final Uint8List _tileBytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=');

  /// تصویر کاشی خطا — همان کاشی شفاف تا خانه‌های ناموفق تیره دیده نشوند
  static final ImageProvider<Object> transparentTileImage =
      MemoryImage(_tileBytes);

  @override
  ImageProvider<Object> getImage(
      TileCoordinates coordinates, TileLayer options) {
    return MemoryImage(_tileBytes);
  }
}

class MapScreen extends StatefulWidget {
  final List<StorySection> stories;
  final void Function(StorySection story) onOpenStory;

  /// فقط برای تست‌ها: کاشی‌های شبکه را با کاشی شفاف جایگزین می‌کند تا
  /// اجرای تست‌ها قطعی و بدون وابستگی به اینترنت باشد.
  static bool tilesForcedOffline = false;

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
  MentionsIndex? _mentionsIdx;
  String _selectedLayer = 'all';
  String? _selectedPlaceId;
  bool _showRoutes = true;
  bool _showRegions = true;
  bool _isSearching = false;
  bool _cardExpanded = true;
  String _searchQuery = '';
  String _basemapId = 'physical';
  int _cameraVersion = 0; // برای بازسازی خط‌کش مقیاس هنگام حرکت نقشه
  final MapController _mapCtrl = MapController();

  static const Color _bgDark = Color(0xFF15130E);
  static const Color _cardBg = Color(0xFF1E1B14);
  static const Color _gold = Color(0xFFD4AF37);
  static const Color _mythicColor = Color(0xFFF4B942);
  static const Color _heroicColor = Color(0xFF2EC4B6);
  static const Color _historicColor = Color(0xFFBA68C8);

  // کادر مجاز حرکت حذف شد — flutter_map v8 پارامتر maxBounds ندارد؛
  // محدودهٔ مکان‌ها خودبه‌خود مسیر کاربر را نگه می‌دارد.
  @override
  void initState() {
    super.initState();
    MapData.load().then((d) {
      if (!mounted) return;
      setState(() {
        _data = d;
        _selectedPlaceId = d.places.isNotEmpty ? d.places.first.id : null;
      });
    }).catchError((Object _) {});
    // نمایهٔ ذکر پژوهشی — برای نمایش «ذکرِ نام» در کارت مکان‌ها
    MentionsIndex.load().then((m) {
      if (!mounted) return;
      setState(() => _mentionsIdx = m);
    }).catchError((Object _) {});
  }

  /// خطِ «ذکرِ نام» کارت مکان — فقط وقتی پژوهش برای این مکان ردیف دارد.
  String _mentionLine(String placeId) {
    final m = _mentionsIdx?.byId(placeId);
    if (m == null || m.total == 0) return '';
    return 'ذکرِ نام در شاهنامه: ${toFa(m.total)} بار در ${toFa(m.poems)} بیت'
        ' — بر پایهٔ پژوهش تطبیق دقیق گنجور';
  }

  @override
  void dispose() {
    _mapCtrl.dispose();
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

  /// جهت برچسب هر مکان کنار پین (طوری که پین‌ها همدیگر را نپوشانند)
  Alignment _labelDirection(MapPlace p) {
    switch (p.id) {
      case 'alborz':
        return Alignment.centerLeft;
      case 'damavand':
        return Alignment.centerRight;
      case 'ray':
        return Alignment.bottomCenter;
      case 'mazandaran_myth':
        return Alignment.centerRight;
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
      case 'jondishapur':
        return Alignment.centerLeft;
      case 'estakhr':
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
          _fitTo(vis);
          return;
        }
      }
      if (vis.isNotEmpty) {
        _selectedPlaceId = vis.first.id;
      }
      _fitTo(vis);
    });
  }

  // ---- کنترل دوربین نقشه -------------------------------------------------

  void _onCameraChanged() {
    if (mounted) setState(() => _cameraVersion++);
  }

  void _fitTo(List<MapPlace> places) {
    if (places.isEmpty) return;
    final pts = <LatLng>[for (final p in places) p.latLng];
    try {
      _mapCtrl.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(pts),
          padding: const EdgeInsets.fromLTRB(70, 130, 70, 240),
          maxZoom: 6.5,
        ),
      );
    } catch (_) {
      // دوربین هنوز آماده نیست؛ نمای اولیه خودش کادر درست را می‌گیرد.
    }
  }

  void _centerOnPlace(MapPlace p) {
    try {
      _mapCtrl.move(p.latLng, math.max(_mapCtrl.camera.zoom, 5.2));
    } catch (_) {}
  }

  void _zoomBy(double delta) {
    try {
      final cam = _mapCtrl.camera;
      _mapCtrl.move(cam.center, (cam.zoom + delta).clamp(3.0, 15.0).toDouble());
    } catch (_) {}
  }

  void _resetView() {
    final d = _data;
    if (d != null) _fitTo(d.places);
  }

  // ---- شیت داستان‌های مرتبط ----------------------------------------------

  void _openStoriesSheet(MapPlace place) {
    final items = <Map<String, dynamic>>[];

    for (final ref in place.stories) {
      final target = resolveMapStoryRef(ref, widget.stories);
      if (target != null && !items.any((x) => x['title'] == ref.title)) {
        items.add({'title': ref.title, 'story': target});
      }
    }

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

  // ---- شیت تنظیم لایه‌ها و کاشی پایه -------------------------------------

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
            void selectBasemap(String id) {
              setState(() => _basemapId = id);
              setModalState(() {});
            }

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
                  const Text(
                    'کاشی پایهٔ زمین (بدون مرز سیاسی و نام‌های مدرن):',
                    style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  for (final bm in kBasemaps)
                    RadioListTile<String>(
                      value: bm.id,
                      groupValue: _basemapId,
                      onChanged: (v) {
                        if (v != null) selectBasemap(v);
                      },
                      activeColor: _gold,
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(
                        bm.title,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        bm.subtitle,
                        style: const TextStyle(
                            color: Colors.white54, fontSize: 11.5),
                      ),
                    ),
                  const Divider(color: Colors.white24, height: 20),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: _gold,
                    title: const Text(
                      'مسیرهای حماسی (هفت‌خوان و کوچ سیاوش)',
                      style: TextStyle(color: Colors.white, fontSize: 14),
                    ),
                    subtitle: const Text(
                      'خط‌چین طلایی لشکرکشی‌ها و سفرهای پهلوانان',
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
                        Navigator.pop(ctx);
                        _resetView();
                      },
                      icon: const Icon(Icons.center_focus_strong, size: 18),
                      label: const Text('بازگشت به نمای کل ایران بزرگ'),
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

  // ---- ساخت بدنهٔ نقشه ----------------------------------------------------

  Widget _buildTileLayer() {
    final bm =
        kBasemaps.firstWhere((b) => b.id == _basemapId, orElse: () => kBasemaps.first);
    return TileLayer(
      urlTemplate: bm.urlTemplate,
      userAgentPackageName: 'ir.shahnameh.app',
      maxNativeZoom: bm.maxNativeZoom,
      tileProvider: MapScreen.tilesForcedOffline
          ? _SolidTileProvider()
          : NetworkTileProvider(),
      // کاشی خطا: شفاف — پس‌زمینهٔ تیرهٔ اطلس دیده می‌شود (حالت آفلاین هم تمیز است)
      errorImage: _SolidTileProvider.transparentTileImage,
    );
  }

  List<Polyline> _buildRoutePolylines() {
    final data = _data;
    if (data == null) return const [];
    final polylines = <Polyline>[];
    for (final route in data.routes) {
      if (_selectedLayer != 'all' && route.era != _selectedLayer) continue;
      if (route.waypoints.length < 2) continue;
      polylines.add(
        Polyline(
          points: [for (final w in route.waypoints) w.latLng],
          strokeWidth: 3.0,
          color: _gold.withValues(alpha: 0.8),
          pattern: StrokePattern.dashed(segments: const [7, 6]),
        ),
      );
    }
    return polylines;
  }

  List<Marker> _buildRegionLabelMarkers() {
    final data = _data;
    if (data == null) return const [];
    final markers = <Marker>[];
    for (final r in data.regions) {
      final shortName = r.name.split('(').first.trim();
      markers.add(
        Marker(
          point: r.latLng,
          width: 190,
          height: 26,
          alignment: Alignment.center,
          child: IgnorePointer(
            child: Center(
              child: Text(
                shortName,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                  color: const Color(0xFFE6D5B8).withValues(alpha: 0.75),
                  shadows: const [
                    Shadow(color: Colors.black87, blurRadius: 6),
                    Shadow(color: Colors.black87, blurRadius: 10),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    for (final w in kWaterLabels) {
      markers.add(
        Marker(
          point:
              LatLng((w['lat'] as num).toDouble(), (w['lng'] as num).toDouble()),
          width: 190,
          height: 22,
          alignment: Alignment.center,
          child: IgnorePointer(
            child: Center(
              child: Text(
                w['text'] as String,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF8CC5DB).withValues(alpha: 0.95),
                  shadows: const [
                    Shadow(color: Colors.black87, blurRadius: 5),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return markers;
  }

  Widget _buildPinVisual(MapPlace place, bool isSelected) {
    final color = _colorForEra(place.era, place.category);
    return AnimatedScale(
      scale: isSelected ? 1.3 : 1.0,
      duration: const Duration(milliseconds: 180),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? Colors.white : Colors.black87,
                width: isSelected ? 2.5 : 1.6,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: isSelected ? 0.9 : 0.5),
                  blurRadius: isSelected ? 14 : 7,
                ),
              ],
            ),
            child: Center(
              child: Container(
                width: 7.5,
                height: 7.5,
                decoration: const BoxDecoration(
                  color: Color(0xFF15130E),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          Container(
            width: 2.5,
            height: 7,
            color: color,
          ),
        ],
      ),
    );
  }

  List<Marker> _buildPlacePinMarkers(List<MapPlace> visible, MapPlace? active) {
    final markers = <Marker>[];
    for (final place in visible) {
      final isSelected = active?.id == place.id;
      markers.add(
        Marker(
          point: place.latLng,
          width: 44,
          height: 44,
          alignment: Alignment.center,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              setState(() {
                _selectedPlaceId = place.id;
                _cardExpanded = true;
              });
            },
            child: Center(child: _buildPinVisual(place, isSelected)),
          ),
        ),
      );
    }
    return markers;
  }

  List<Marker> _buildPlaceLabelMarkers(List<MapPlace> visible, MapPlace? active) {
    // تراکم برچسب: با ۸۲ مکان، همهٔ برچسب‌ها در نمای باز روی هم می‌افتند —
    // قانون اطلس‌وار: در نمای باز فقط مکان‌های شاخص (دست‌ساز) و انتخاب‌شده
    // برچسب دارند؛ با زوم نزدیک (۵٫۵ به بالا) برچسب همه دیده می‌شود.
    double zoom = 0;
    try {
      zoom = _mapCtrl.camera.zoom;
    } catch (_) {}
    final showAllLabels = zoom >= 5.5;
    final markers = <Marker>[];
    for (final place in visible) {
      final isSelected = active?.id == place.id;
      if (!isSelected && !showAllLabels && place.isResearch) continue;
      final dir = _labelDirection(place);

      // لنگر برچسب: کادر متن باید سمت درستِ پین بنشیند
      Alignment anchor;
      if (dir == Alignment.centerLeft || dir == Alignment.topLeft) {
        anchor = Alignment.centerRight; // متن سمت چپِ نقطه
      } else if (dir == Alignment.topCenter) {
        anchor = Alignment.bottomCenter; // متن بالای نقطه
      } else if (dir == Alignment.bottomCenter) {
        anchor = Alignment.topCenter; // متن زیر نقطه
      } else {
        anchor = Alignment.centerLeft; // متن سمت راستِ نقطه
      }

      markers.add(
        Marker(
          point: place.latLng,
          width: 120,
          height: 22,
          alignment: anchor,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              setState(() {
                _selectedPlaceId = place.id;
                _cardExpanded = true;
              });
            },
            child: Center(
              child: Text(
                place.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isSelected ? Colors.white : const Color(0xFFF6ECD6),
                  fontSize: isSelected ? 13 : 11.5,
                  fontWeight:
                      isSelected ? FontWeight.bold : FontWeight.w600,
                  shadows: const [
                    Shadow(color: Colors.black, blurRadius: 6, offset: Offset(0, 1)),
                    Shadow(color: Colors.black, blurRadius: 10),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return markers;
  }

  // ---- خط‌کش مقیاس واقعی (پایین-چپ) --------------------------------------

  Widget _buildScaleBar() {
    LatLng center;
    double zoom;
    try {
      final cam = _mapCtrl.camera;
      center = cam.center;
      zoom = cam.zoom;
    } catch (_) {
      return const SizedBox.shrink();
    }

    // متر بر پیکسل در سطح زوم فعلی (مدل Web Mercator)
    final mpp = 156543.03392 * math.cos(center.latitude * math.pi / 180) /
        math.pow(2, zoom);

    // انتخاب عدد «خوش‌قواره»: ۱، ۲، ۵ × ۱۰^n که در ~۹۰ پیکسل جا شود
    final targetMeters = mpp * 90;
    double nice = 1;
    const niceSet = [
      1.0, 2.0, 5.0, 10.0, 20.0, 50.0, 100.0, 200.0, 500.0,
      1000.0, 2000.0, 5000.0, 10000.0, 20000.0, 50000.0,
    ];
    for (final v in niceSet) {
      if (v <= targetMeters) nice = v;
    }
    final barWidth = (nice / mpp).clamp(24.0, 140.0);

    final isKm = nice >= 1000;
    final value = isKm ? (nice / 1000) : nice;
    final valueText = toFa(value == value.roundToDouble()
        ? value.round().toString()
        : value.toStringAsFixed(1));
    final unitText = isKm ? 'کیلومتر' : 'متر';

    return IgnorePointer(
      child: Container(
        margin: const EdgeInsets.only(left: 14, bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: barWidth.toDouble(),
              child: Text(
                '$valueText $unitText',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  height: 1.2,
                  shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                ),
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              width: barWidth.toDouble(),
              height: 5,
              child: CustomPaint(painter: _ScaleBarPainter()),
            ),
          ],
        ),
      ),
    );
  }

  // ---- build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final activePlace = _activePlace;
    final visiblePlaces = _visiblePlaces;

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
                  onChanged: (v) => setState(() {
                    _searchQuery = v;
                    // جست‌وجو = انتخاب: نخستین نتیجه بلافاصله مکان فعال
                    // می‌شود تا کارت پایین همان مکان را نشان دهد؛ انتخاب
                    // پس از بستن جست‌وجو هم باقی می‌ماند.
                    final q = normalizePersianSearch(v);
                    if (q.isNotEmpty) {
                      final hits = _visiblePlaces;
                      if (hits.isNotEmpty) _selectedPlaceId = hits.first.id;
                    }
                  }),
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
                  // ---- نقشهٔ کاشی‌باز تعاملی ----
                  FlutterMap(
                    mapController: _mapCtrl,
                    options: MapOptions(
                      // کادر اولیه: پهنهٔ ایران بزرگ (coreBounds) با فاصلهٔ
                      // کافی از نوار لایه‌ها (بالا) و کارت مکان (پایین)؛
                      // مکان‌های دور دریایی با پن قابل دسترسی‌اند
                      initialCameraFit: CameraFit.bounds(
                        bounds: data.coreBounds,
                        padding: const EdgeInsets.fromLTRB(70, 130, 70, 240),
                        maxZoom: 6.5,
                      ),
                      minZoom: 3.0,
                      maxZoom: 15.0,
                      onMapEvent: (_) => _onCameraChanged(),
                    ),
                    children: [
                      _buildTileLayer(),
                      if (_showRoutes)
                        PolylineLayer(polylines: _buildRoutePolylines()),
                      if (_showRegions)
                        MarkerLayer(markers: _buildRegionLabelMarkers()),
                      MarkerLayer(
                          markers: _buildPlaceLabelMarkers(
                              visiblePlaces, activePlace)),
                      MarkerLayer(
                          markers:
                              _buildPlacePinMarkers(visiblePlaces, activePlace)),
                    ],
                  ),

                  // ---- نوار لایه‌های دوره‌ای ----
                  Positioned(
                    top: 4,
                    left: 12,
                    right: 12,
                    child: _buildFilterBar(),
                  ),

                  // ---- دکمه‌های شناور زوم و نمای کل ----
                  Positioned(
                    top: 56,
                    left: 14,
                    child: Column(
                      children: [
                        _floatingMiniBtn(
                          icon: Icons.add,
                          tooltip: 'بزرگ‌نمایی',
                          onTap: () => _zoomBy(1),
                        ),
                        const SizedBox(height: 6),
                        _floatingMiniBtn(
                          icon: Icons.remove,
                          tooltip: 'کوچک‌نمایی',
                          onTap: () => _zoomBy(-1),
                        ),
                        const SizedBox(height: 6),
                        _floatingMiniBtn(
                          icon: Icons.my_location,
                          tooltip: 'نمای کل ایران بزرگ',
                          onTap: _resetView,
                        ),
                      ],
                    ),
                  ),

                  // ---- خط‌کش مقیاس واقعی ----
                  Positioned(
                    left: 0,
                    bottom: 0,
                    child: _buildScaleBar(),
                  ),

                  // ---- منبع کاشی‌ها ----
                  const Positioned(
                    right: 10,
                    bottom: 8,
                    child: IgnorePointer(
                      child: Text(
                        'کاشی‌ها: Esri — بدون مرز سیاسی',
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 9,
                        ),
                      ),
                    ),
                  ),

                  // ---- کارت پایین: جزئیات مکان انتخاب‌شده ----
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
    return Tooltip(
      message: tooltip,
      child: Material(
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
                // مختصات واقعی زمین — مثل نشانی مکان در اطلس‌های پژوهشی
                Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${toFa(place.lat.toStringAsFixed(1))}°N، '
                    '${toFa(place.lng.toStringAsFixed(1))}°E',
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 10,
                      fontFamily: 'monospace',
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
                    if (_mentionLine(place.id).isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        _mentionLine(place.id),
                        style: const TextStyle(
                          color: _gold,
                          fontSize: 11.5,
                          height: 1.55,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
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
                    icon: const Icon(Icons.article_outlined,
                        size: 17, color: _gold),
                    label: Text(
                      'نمایش داستان‌های مرتبط (${toFa(place.stories.length)})',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _floatingMiniBtn(
                  icon: Icons.center_focus_weak,
                  tooltip: 'قرار دادن مکان در مرکز نقشه',
                  onTap: () => _centerOnPlace(place),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// خط‌کش زیر عدد مقیاس — نیم‌پلهٔ کلاسیک نقشه‌ها
class _ScaleBarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    final path = ui.Path()
      ..moveTo(0, 0)
      ..lineTo(0, size.height)
      ..moveTo(0, size.height / 2)
      ..lineTo(size.width, size.height / 2)
      ..moveTo(size.width, 0)
      ..lineTo(size.width, size.height);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ScaleBarPainter oldDelegate) => false;
}
