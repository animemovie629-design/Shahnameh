import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ShahnamehMapPlace {
  final String id;
  final String name;
  final String subtitle;
  final String era;
  final String eraLabel;
  final double x;
  final double y;
  final String modernLocation;
  final List<String> stories;
  final List<String> characters;
  final String description;
  final String scholarNote;

  const ShahnamehMapPlace({
    required this.id,
    required this.name,
    this.subtitle = '',
    required this.era,
    this.eraLabel = '',
    required this.x,
    required this.y,
    this.modernLocation = '',
    this.stories = const [],
    this.characters = const [],
    this.description = '',
    this.scholarNote = '',
  });

  factory ShahnamehMapPlace.fromJson(Map<String, dynamic> json) {
    return ShahnamehMapPlace(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? json['title'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      era: (json['era'] ?? json['category'] ?? 'heroic').toString(),
      eraLabel: (json['eraLabel'] ?? json['category'] ?? '').toString(),
      x: (json['x'] as num?)?.toDouble() ?? 0.5,
      y: (json['y'] as num?)?.toDouble() ?? 0.5,
      modernLocation: (json['modernLocation'] ?? '').toString(),
      stories: ((json['stories'] as List?) ?? []).map((e) => e.toString()).toList(),
      characters: ((json['characters'] as List?) ?? []).map((e) => e.toString()).toList(),
      description: (json['description'] ?? json['summary'] ?? '').toString(),
      scholarNote: (json['scholarNote'] ?? json['scholarAnalysis'] ?? '').toString(),
    );
  }
}

class ShahnamehMapTab extends StatelessWidget {
  final void Function(String storyTitle)? onSelectStory;
  final void Function(String storyTitle)? onOpenStory;
  final bool? isDark;

  const ShahnamehMapTab({
    super.key,
    this.onSelectStory,
    this.onOpenStory,
    this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return ShahnamehMapScreen(
      onOpenStory: onSelectStory ?? onOpenStory,
    );
  }
}

class ShahnamehMapScreen extends StatefulWidget {
  final void Function(String storyQuery)? onOpenStory;
  final void Function(String storyQuery)? onSelectStory;

  const ShahnamehMapScreen({
    super.key,
    this.onOpenStory,
    this.onSelectStory,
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
  final TransformationController _transformController = TransformationController();

  // تنظیم دقیق مختصات و جهت برچسب هر نقطه تا هیچ دو شهری روی هم نیفتند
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

  // جهت قرارگیری متن برچسب نسبت به پین (برای جلوگیری کامل از هم‌پوشانی)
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

  Future<void> _loadMapData() async {
    try {
      final raw = await rootBundle.loadString('assets/map_places.json');
      final decoded = json.decode(raw);
      Map<String, dynamic> normalized;
      if (decoded is List) {
        normalized = {'places': decoded, 'routes': [], 'regions': [], 'layers': []};
      } else {
        normalized = decoded as Map<String, dynamic>;
      }
      if (!mounted) return;
      setState(() {
        _mapData = normalized;
        final places = (normalized['places'] as List?) ?? [];
        if (places.isNotEmpty) {
          _selectedPlace = places.firstWhere(
            (p) => p['id'] == 'zabolestan',
            orElse: () => places.first,
          );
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
        return const Color(0xFFFFD54F); // طلایی
      case 'heroic':
      case 'پهلوانی':
        return const Color(0xFF26C6DA); // فیروزه‌ای
      case 'historical':
      case 'تاریخی':
        return const Color(0xFFBA68C8); // ارغوانی
      case 'borders':
        return const Color(0xFFFF8A65);
      default:
        return const Color(0xFFFFD54F);
    }
  }

  List<Map<String, dynamic>> get _filteredPlaces {
    final all = ((_mapData?['places'] as List?) ?? []).cast<Map<String, dynamic>>();
    if (_selectedLayer == 'all' || _selectedLayer == 'borders') return all;
    return all.where((p) => p['era'] == _selectedLayer || p['category'] == _selectedLayer).toList();
  }

  List<Map<String, dynamic>> get _filteredRoutes {
    if (!_showRoutes) return [];
    final all = ((_mapData?['routes'] as List?) ?? []).cast<Map<String, dynamic>>();
    if (_selectedLayer == 'all' || _selectedLayer == 'borders') return all;
    return all.where((r) => r['era'] == _selectedLayer).toList();
  }

  void _resetZoom() {
    _transformController.value = Matrix4.identity();
  }

  void _triggerStory(String title) {
    if (widget.onOpenStory != null) {
      widget.onOpenStory!(title);
    } else if (widget.onSelectStory != null) {
      widget.onSelectStory!(title);
    }
  }

  void _showLayersAndRoutesModal() {
    final layers = ((_mapData?['layers'] as List?) ?? []).cast<Map<String, dynamic>>();
    final routes = ((_mapData?['routes'] as List?) ?? []).cast<Map<String, dynamic>>();

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1C1812),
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
                      const Text(
                        'تنظیمات لایه‌ها و مسیرهای اطلس شاهنامه',
                        style: TextStyle(color: Color(0xFFFFD54F), fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'بر پایه پژوهش‌های دکتر جلال خالقی مطلق، مهرداد بهار و اسلامی ندوشن',
                        style: TextStyle(color: Colors.white60, fontSize: 12),
                      ),
                      const Divider(color: Colors.white12, height: 24),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeColor: const Color(0xFF26C6DA),
                        title: const Text('نمایش مسیرهای حماسی (هفت‌خوان، کوچ سیاوش و...)', style: TextStyle(color: Colors.white, fontSize: 14)),
                        value: _showRoutes,
                        onChanged: (val) {
                          setModalState(() => _showRoutes = val);
                          setState(() => _showRoutes = val);
                        },
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeColor: const Color(0xFFFFD54F),
                        title: const Text('نمایش نام سرزمین‌ها (ایران‌زمین، توران، هاماوران...)', style: TextStyle(color: Colors.white, fontSize: 14)),
                        value: _showRegions,
                        onChanged: (val) {
                          setModalState(() => _showRegions = val);
                          setState(() => _showRegions = val);
                        },
                      ),
                      const Divider(color: Colors.white12, height: 24),
                      const Text('انتخاب لایه جغرافیایی:', style: TextStyle(color: Color(0xFFFFE082), fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: layers.map((layer) {
                          final id = layer['id'] as String;
                          final active = _selectedLayer == id;
                          return FilterChip(
                            selected: active,
                            backgroundColor: const Color(0xFF282219),
                            selectedColor: _eraColor(id).withOpacity(0.25),
                            label: Text(layer['title'] ?? '', style: TextStyle(color: active ? _eraColor(id) : Colors.white)),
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
                      const Divider(color: Colors.white12, height: 24),
                      const Text('بررسی مسیرهای حماسی روی نقشه:', style: TextStyle(color: Color(0xFF26C6DA), fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ...routes.map((route) {
                        return Card(
                          color: const Color(0xFF262018),
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const Icon(Icons.route, color: Color(0xFF26C6DA)),
                            title: Text(route['title'] ?? '', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                            subtitle: Text(route['summary'] ?? '', style: const TextStyle(color: Colors.white70, fontSize: 12)),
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
    if (_mapData == null) {
      return const Scaffold(
        backgroundColor: Color(0xFF15130E),
        body: Center(child: CircularProgressIndicator(color: Color(0xFFFFD54F))),
      );
    }

    final layers = ((_mapData?['layers'] as List?) ?? []).cast<Map<String, dynamic>>();
    final regions = _showRegions ? ((_mapData?['regions'] as List?) ?? []).cast<Map<String, dynamic>>() : <Map<String, dynamic>>[];
    final places = _filteredPlaces;
    final routes = _filteredRoutes;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF15130E),
        appBar: AppBar(
          backgroundColor: const Color(0xFF1C1913),
          foregroundColor: const Color(0xFFF3E5AB),
          elevation: 0,
          title: const Text('نقشه جغرافیایی شاهنامه', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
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
            // نوار انتخاب لایه‌ها (طراحی جمع‌وجور و شیک)
            Container(
              height: 46,
              color: const Color(0xFF1A1711),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                itemCount: layers.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final layer = layers[index];
                  final id = layer['id'] as String;
                  final isSelected = _selectedLayer == id;
                  final dotColor = _eraColor(id);

                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedLayer = id;
                        _selectedRoute = null;
                        if (_selectedPlace != null && id != 'all' && id != 'borders' && _selectedPlace!['era'] != id) {
                          final nextList = _filteredPlaces;
                          _selectedPlace = nextList.isNotEmpty ? nextList.first : null;
                        }
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFF2E281D) : const Color(0xFF211D16),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isSelected ? dotColor : Colors.white12,
                          width: isSelected ? 1.2 : 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            layer['title'] as String,
                            style: TextStyle(
                              color: isSelected ? const Color(0xFFF3E5AB) : Colors.white70,
                              fontSize: 11.5,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // بوم نقشه با جهت LTR داخلی تا مختصات CustomPainter و پین‌ها ۱۰۰٪ منطبق باشند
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
                                // نقشه توپوگرافی و خطوط ساحلی واقعی ایران بزرگ
                                CustomPaint(
                                  size: Size(w, h),
                                  painter: _RealisticGreaterIranPainter(
                                    routes: routes,
                                    regions: regions,
                                    highlightBorders: _selectedLayer == 'borders',
                                  ),
                                ),

                                // پین‌های ظریف و بدون هم‌پوشانی
                                ...places.map((place) {
                                  final id = (place['id'] ?? '').toString();
                                  final calibrated = _calibratedCoords[id];
                                  final normX = calibrated?.dx ?? (place['x'] as num).toDouble();
                                  final normY = calibrated?.dy ?? (place['y'] as num).toDouble();
                                  final px = normX * w;
                                  final py = normY * h;

                                  final isSelected = _selectedPlace?['id'] == id;
                                  final pinColor = _eraColor((place['era'] ?? place['category'] ?? 'heroic') as String);
                                  final shortName = ((place['title'] ?? place['name'] ?? '') as String).split('(').first.trim();
                                  final align = _labelAlignments[id] ?? Alignment.bottomCenter;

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
                                          // هاله نورانی پین انتخاب‌شده
                                          if (isSelected)
                                            Container(
                                              width: 28,
                                              height: 28,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: pinColor.withOpacity(0.25),
                                              ),
                                            ),
                                          // آیکون قطره پین ظریف و تمیز
                                          Icon(
                                            Icons.location_on,
                                            size: isSelected ? 22 : 17,
                                            color: pinColor,
                                            shadows: [
                                              Shadow(
                                                color: Colors.black.withOpacity(0.9),
                                                blurRadius: 4,
                                              ),
                                              if (isSelected)
                                                Shadow(
                                                  color: pinColor.withOpacity(0.8),
                                                  blurRadius: 10,
                                                ),
                                            ],
                                          ),
                                          // برچسب نام مکان با موقعیت‌یابی هوشمند تا روی هم نیفتند
                                          Positioned(
                                            top: align == Alignment.bottomCenter ? 28 : 13,
                                            left: align == Alignment.centerRight ? 68 : (align == Alignment.centerLeft ? null : 0),
                                            right: align == Alignment.centerLeft ? 68 : (align == Alignment.centerRight ? null : 0),
                                            child: Directionality(
                                              textDirection: TextDirection.rtl,
                                              child: Center(
                                                child: Text(
                                                  shortName,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.visible,
                                                  style: TextStyle(
                                                    color: isSelected ? pinColor : const Color(0xFFF5EFE0),
                                                    fontSize: isSelected ? 10.5 : 9.2,
                                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                                    shadows: const [
                                                      Shadow(color: Colors.black, blurRadius: 4, offset: Offset(0, 1)),
                                                      Shadow(color: Colors.black, blurRadius: 8),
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

                  // دکمه شناور مسیرهای حماسی در گوشه پایین نقشه
                  Positioned(
                    bottom: 8,
                    left: 10,
                    child: GestureDetector(
                      onTap: _showLayersAndRoutesModal,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1C1913).withOpacity(0.9),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFF26C6DA).withOpacity(0.5)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.route, size: 13, color: Color(0xFF26C6DA)),
                            SizedBox(width: 5),
                            Text('مسیرهای حماسی', style: TextStyle(color: Color(0xFF26C6DA), fontSize: 10.5, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // کارت اطلاعات پایین (مشابه کارت شیک پیش‌نمایش)
            Expanded(
              flex: 5,
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Color(0xFF1E1A13),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                  border: Border(top: BorderSide(color: Color(0xFF4B3D2A), width: 1.0)),
                ),
                child: _selectedRoute != null
                    ? _buildRoutePanel(_selectedRoute!)
                    : _selectedPlace != null
                        ? _buildPlacePanel(_selectedPlace!)
                        : const Center(
                            child: Text('یک نقطه را روی نقشه انتخاب کنید', style: TextStyle(color: Colors.white70)),
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlacePanel(Map<String, dynamic> place) {
    final era = (place['era'] ?? place['category'] ?? 'heroic') as String;
    final color = _eraColor(era);
    final stories = ((place['stories'] as List?) ?? []).cast<String>();
    final characters = ((place['characters'] as List?) ?? []).cast<String>();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      children: [
        Center(
          child: Container(
            width: 36,
            height: 3.5,
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),
        ),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(color: color.withOpacity(0.16), shape: BoxShape.circle),
              child: Icon(Icons.location_on, color: color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place['name'] ?? place['title'] ?? '',
                    style: const TextStyle(color: Color(0xFFF7EED3), fontSize: 16.5, fontWeight: FontWeight.bold),
                  ),
                  if ((place['subtitle'] ?? '').toString().isNotEmpty)
                    Text(place['subtitle'], style: TextStyle(color: color.withOpacity(0.9), fontSize: 11.5)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: color.withOpacity(0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: color.withOpacity(0.45)),
              ),
              child: Text(place['eraLabel'] ?? place['category'] ?? '', style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        if ((place['modernLocation'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'تطبیق جغرافیایی: ${place['modernLocation']}',
            style: const TextStyle(color: Colors.white60, fontSize: 11.5),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          place['description'] ?? place['summary'] ?? '',
          style: const TextStyle(color: Color(0xFFE8E0CE), fontSize: 13, height: 1.6),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: const Color(0xFF272118),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF4B3D2A)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.history_edu, color: Color(0xFFFFD54F), size: 16),
                  SizedBox(width: 6),
                  Text(
                    'دیدگاه شاهنامه‌پژوهان',
                    style: TextStyle(color: Color(0xFFFFD54F), fontWeight: FontWeight.bold, fontSize: 12.5),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                place['scholarNote'] ?? place['scholarAnalysis'] ?? '',
                style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.55),
              ),
            ],
          ),
        ),
        if (stories.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: stories.map((st) {
              return ActionChip(
                backgroundColor: const Color(0xFF2A241A),
                side: BorderSide(color: color.withOpacity(0.45)),
                avatar: Icon(Icons.menu_book, size: 14, color: color),
                label: Text(st, style: const TextStyle(color: Color(0xFFF7EED3), fontSize: 11.5)),
                onPressed: () => _triggerStory(st),
              );
            }).toList(),
          ),
        ],
        if (characters.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'شخصیت‌های کلیدی: ${characters.join(' • ')}',
            style: const TextStyle(color: Color(0xFFFFE082), fontSize: 11.5),
          ),
        ],
      ],
    );
  }

  Widget _buildRoutePanel(Map<String, dynamic> route) {
    final waypoints = ((route['waypoints'] as List?) ?? []).cast<Map<String, dynamic>>();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
      children: [
        Row(
          children: [
            const Icon(Icons.route, color: Color(0xFF26C6DA), size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(route['title'] ?? '', style: const TextStyle(color: Color(0xFFF7EED3), fontSize: 15.5, fontWeight: FontWeight.bold)),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white54, size: 20),
              onPressed: () => setState(() => _selectedRoute = null),
            ),
          ],
        ),
        Text(route['summary'] ?? '', style: const TextStyle(color: Color(0xFFE8E0CE), fontSize: 12.5, height: 1.55)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: const Color(0xFF272118), borderRadius: BorderRadius.circular(10)),
          child: Text('بررسی پژوهشی: ${route['scholarNote'] ?? ''}', style: const TextStyle(color: Colors.white70, fontSize: 11.5, height: 1.5)),
        ),
        const SizedBox(height: 8),
        ...waypoints.asMap().entries.map((entry) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 2.5),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 9,
                  backgroundColor: const Color(0xFF26C6DA),
                  child: Text('${entry.key + 1}', style: const TextStyle(color: Colors.black, fontSize: 9.5, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(entry.value['label'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 12))),
              ],
            ),
          );
        }),
      ],
    );
  }
}

/// نقاش حرفه‌ای نقشه جغرافیایی واقعی ایران بزرگ با خطوط ساحلی طبیعی، رشته کوه‌ها، رودها و مرزهای باستانی
class _RealisticGreaterIranPainter extends CustomPainter {
  final List<Map<String, dynamic>> routes;
  final List<Map<String, dynamic>> regions;
  final bool highlightBorders;

  _RealisticGreaterIranPainter({
    required this.routes,
    required this.regions,
    required this.highlightBorders,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. پس‌زمینه بافت تیره توپوگرافیک (مشابه تصویر پیش‌نمایش)
    final bgPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(0.0, -0.1),
        radius: 1.1,
        colors: [Color(0xFF252118), Color(0xFF191610), Color(0xFF12100C)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    // 2. خطوط ظریف مختصات جغرافیایی
    final gridPaint = Paint()
      ..color = const Color(0xFFD4AF37).withOpacity(0.05)
      ..strokeWidth = 0.7;
    for (int i = 1; i < 10; i++) {
      canvas.drawLine(Offset(w * i / 10, 0), Offset(w * i / 10, h), gridPaint);
      canvas.drawLine(Offset(0, h * i / 10), Offset(w, h * i / 10), gridPaint);
    }

    // 3. رشته‌کوه‌های البرز و زاگرس (سایه‌روشن برجسته توپوگرافی)
    final mountainPaint = Paint()
      ..color = const Color(0xFF332C20).withOpacity(0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

    // رشته‌کوه البرز
    final alborzRange = Path()
      ..moveTo(w * 0.31, h * 0.33)
      ..quadraticBezierTo(w * 0.42, h * 0.36, w * 0.56, h * 0.36);
    canvas.drawPath(alborzRange, mountainPaint);

    // رشته‌کوه زاگرس
    final zagrosRange = Path()
      ..moveTo(w * 0.25, h * 0.32)
      ..quadraticBezierTo(w * 0.34, h * 0.52, w * 0.52, h * 0.68);
    canvas.drawPath(zagrosRange, mountainPaint);

    // رشته‌کوه هندوکش
    final hindukushRange = Path()
      ..moveTo(w * 0.76, h * 0.44)
      ..quadraticBezierTo(w * 0.84, h * 0.38, w * 0.92, h * 0.33);
    canvas.drawPath(hindukushRange, mountainPaint);

    // 4. پهنه‌های آبی با خطوط ساحلی طبیعی و واقعی
    final waterFill = Paint()..color = const Color(0xFF142126);
    final coastStroke = Paint()
      ..color = const Color(0xFF6B5D45).withOpacity(0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    // الف) دریای خزر (با انحنای واقعی خلیج گرگان، میانکاله و تالش)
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

    // ب) دریاچه خوارزم (آرال)
    final aral = Path()
      ..moveTo(w * 0.59, h * 0.11)
      ..quadraticBezierTo(w * 0.64, h * 0.10, w * 0.65, h * 0.15)
      ..quadraticBezierTo(w * 0.63, h * 0.19, w * 0.58, h * 0.18)
      ..close();
    canvas.drawPath(aral, waterFill);
    canvas.drawPath(aral, coastStroke);

    // ج) خلیج فارس، تنگه هرمز و دریای عمان (سواحل واقعی جنوب ایران و شبه جزیره عربستان)
    final persianGulfAndOman = Path()
      ..moveTo(w * 0.27, h * 0.58)
      ..quadraticBezierTo(w * 0.36, h * 0.65, w * 0.46, h * 0.70)
      ..quadraticBezierTo(w * 0.51, h * 0.72, w * 0.55, h * 0.69) // تنگه هرمز
      ..quadraticBezierTo(w * 0.63, h * 0.72, w * 0.76, h * 0.73) // سواحل مکران
      ..lineTo(w * 0.96, h * 0.75)
      ..lineTo(w * 0.96, h * 0.98)
      ..lineTo(w * 0.56, h * 0.98)
      ..quadraticBezierTo(w * 0.54, h * 0.80, w * 0.52, h * 0.74) // دماغه مسندم عمان
      ..quadraticBezierTo(w * 0.40, h * 0.76, w * 0.28, h * 0.65)
      ..close();
    canvas.drawPath(persianGulfAndOman, waterFill);
    canvas.drawPath(persianGulfAndOman, coastStroke);

    // د) دریاچه کیانسه (هامون)
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.67, h * 0.63), width: w * 0.032, height: h * 0.045),
      Paint()..color = const Color(0xFF1A353E),
    );

    // 5. رودهای مهم شاهنامه (جیحون، دجله و فرات، هیرمند)
    final riverPaint = Paint()
      ..color = const Color(0xFF4FC3F7).withOpacity(0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    // رود جیحون (مرز ایران و توران)
    final jayhoon = Path()
      ..moveTo(w * 0.64, h * 0.17)
      ..quadraticBezierTo(w * 0.70, h * 0.29, w * 0.78, h * 0.35)
      ..quadraticBezierTo(w * 0.85, h * 0.38, w * 0.92, h * 0.39);
    canvas.drawPath(jayhoon, riverPaint..strokeWidth = 2.1);

    // رودهای دجله و فرات (کنار تیسفون)
    final tigris = Path()
      ..moveTo(w * 0.18, h * 0.35)
      ..quadraticBezierTo(w * 0.24, h * 0.47, w * 0.28, h * 0.59);
    canvas.drawPath(tigris, riverPaint..strokeWidth = 1.3);

    // 6. مرزهای سرزمین‌های باستانی
    final borderPaint = Paint()
      ..color = highlightBorders
          ? const Color(0xFFFFB74D).withOpacity(0.45)
          : const Color(0xFF8D7B5C).withOpacity(0.22)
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

    // 7. برچسب‌های جغرافیایی با تایپوگرافی تمیز و کم‌نور در پس‌زمینه
    for (final reg in regions) {
      final rx = (reg['x'] as num).toDouble() * w;
      final ry = (reg['y'] as num).toDouble() * h;
      final name = (reg['name'] as String).split('(').first.trim();
      _drawMapLabel(
        canvas,
        name,
        Offset(rx, ry),
        name == 'ایران‌زمین' || name == 'توران' ? 13.0 : 10.5,
        const Color(0xFFE6D5A7).withOpacity(0.42),
      );
    }

    _drawMapLabel(canvas, 'دریای خزر', Offset(w * 0.39, h * 0.23), 9.0, const Color(0xFF81D4FA).withOpacity(0.45));
    _drawMapLabel(canvas, 'خلیج فارس', Offset(w * 0.40, h * 0.71), 9.5, const Color(0xFF81D4FA).withOpacity(0.50), angle: 0.38);
    _drawMapLabel(canvas, 'دریای عمان', Offset(w * 0.72, h * 0.83), 9.5, const Color(0xFF81D4FA).withOpacity(0.50));
    _drawMapLabel(canvas, 'رود جیحون', Offset(w * 0.73, h * 0.28), 8.5, const Color(0xFF4FC3F7).withOpacity(0.65), angle: 0.45);

    // 8. رسم مسیرهای حماسی (هفت‌خوان، کوچ سیاوش و...)
    for (final route in routes) {
      final waypoints = ((route['waypoints'] as List?) ?? []).cast<Map<String, dynamic>>();
      if (waypoints.length < 2) continue;

      final hex = (route['color'] as String? ?? '#26C6DA').replaceFirst('#', '');
      final routeColor = Color(int.parse('FF$hex', radix: 16));

      final path = Path();
      for (int i = 0; i < waypoints.length; i++) {
        final pt = Offset(
          (waypoints[i]['x'] as num).toDouble() * w,
          (waypoints[i]['y'] as num).toDouble() * h,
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
          ..color = routeColor.withOpacity(0.8)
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

  void _drawMapLabel(Canvas canvas, String text, Offset center, double fontSize, Color color, {double angle = 0.0}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: fontSize, fontWeight: FontWeight.w600),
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
  bool shouldRepaint(covariant _RealisticGreaterIranPainter oldDelegate) => true;
}
