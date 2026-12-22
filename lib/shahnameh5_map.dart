import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'main.dart';

/// مدل استاندارد مکان در نقشه شاهنامه (سازگار با تست‌ها و ویجت‌های قبلی)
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

/// ویجت تب نقشه برای اتصال به shahnameh5_home.dart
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

/// ویجت صفحه اطلس چندلایه شاهنامه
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
        return const Color(0xFFFFD54F);
      case 'heroic':
      case 'پهلوانی':
        return const Color(0xFF00E5FF);
      case 'historical':
      case 'تاریخی':
        return const Color(0xFFE040FB);
      case 'borders':
        return const Color(0xFFFF8A65);
      default:
        return const Color(0xFFFFB74D);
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
      backgroundColor: const Color(0xFF1E1912),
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
                      const SizedBox(height: 6),
                      const Text(
                        'بر پایه پژوهش‌های دکتر جلال خالقی مطلق، مهرداد بهار و اسلامی ندوشن',
                        style: TextStyle(color: Colors.white60, fontSize: 12),
                      ),
                      const Divider(color: Colors.white24, height: 24),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeColor: const Color(0xFF00E5FF),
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
                        title: const Text('نمایش نام سرزمین‌ها و مرزهای باستانی (ایران، توران، هاماوران...)', style: TextStyle(color: Colors.white, fontSize: 14)),
                        value: _showRegions,
                        onChanged: (val) {
                          setModalState(() => _showRegions = val);
                          setState(() => _showRegions = val);
                        },
                      ),
                      const Divider(color: Colors.white24, height: 24),
                      const Text('انتخاب دوره جغرافیایی:', style: TextStyle(color: Color(0xFFFFE082), fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: layers.map((layer) {
                          final id = layer['id'] as String;
                          final active = _selectedLayer == id;
                          return FilterChip(
                            selected: active,
                            backgroundColor: const Color(0xFF2B2318),
                            selectedColor: _eraColor(id).withValues(alpha: 0.25),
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
                      const Divider(color: Colors.white24, height: 24),
                      const Text('بررسی مسیرهای حماسی روی نقشه:', style: TextStyle(color: Color(0xFF00E5FF), fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ...routes.map((route) {
                        return Card(
                          color: const Color(0xFF2A2319),
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const Icon(Icons.route, color: Color(0xFF00E5FF)),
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
        backgroundColor: Color(0xFF14110C),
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
        backgroundColor: const Color(0xFF14110C),
        appBar: AppBar(
          backgroundColor: const Color(0xFF1E1912),
          foregroundColor: const Color(0xFFFFE082),
          title: const Text('اطلس چندلایه شاهنامه', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold)),
          actions: [
            IconButton(
              tooltip: 'لایه‌ها و مسیرهای حماسی',
              icon: const Icon(Icons.layers),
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
              height: 50,
              color: const Color(0xFF1A150F),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                itemCount: layers.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final layer = layers[index];
                  final id = layer['id'] as String;
                  final isSelected = _selectedLayer == id;
                  final dotColor = _eraColor(id);

                  return ChoiceChip(
                    selected: isSelected,
                    backgroundColor: const Color(0xFF262017),
                    selectedColor: dotColor.withValues(alpha: 0.22),
                    side: BorderSide(color: isSelected ? dotColor : Colors.white24),
                    avatar: CircleAvatar(backgroundColor: dotColor, radius: 5),
                    label: Text(
                      layer['title'] as String,
                      style: TextStyle(
                        color: isSelected ? dotColor : Colors.white70,
                        fontSize: 11.5,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    onSelected: (_) {
                      setState(() {
                        _selectedLayer = id;
                        _selectedRoute = null;
                        if (_selectedPlace != null && id != 'all' && id != 'borders' && _selectedPlace!['era'] != id) {
                          final nextList = _filteredPlaces;
                          _selectedPlace = nextList.isNotEmpty ? nextList.first : null;
                        }
                      });
                    },
                  );
                },
              ),
            ),
            Expanded(
              flex: 6,
              child: Stack(
                children: [
                  InteractiveViewer(
                    transformationController: _transformController,
                    minScale: 0.9,
                    maxScale: 4.5,
                    boundaryMargin: const EdgeInsets.all(60),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final w = constraints.maxWidth;
                        final h = constraints.maxHeight;
                        return SizedBox(
                          width: w,
                          height: h,
                          child: Stack(
                            children: [
                              CustomPaint(
                                size: Size(w, h),
                                painter: _MultiLayerIranPainter(
                                  routes: routes,
                                  regions: regions,
                                  highlightBorders: _selectedLayer == 'borders' || _selectedLayer == 'all',
                                ),
                              ),
                              ...places.map((place) {
                                final px = (place['x'] as num).toDouble() * w;
                                final py = (place['y'] as num).toDouble() * h;
                                final isSelected = _selectedPlace?['id'] == place['id'];
                                final pinColor = _eraColor((place['era'] ?? place['category'] ?? 'heroic') as String);
                                final shortName = ((place['title'] ?? place['name'] ?? '') as String).split('(').first.trim();

                                return Positioned(
                                  left: px - 50,
                                  top: py - 34,
                                  width: 100,
                                  child: GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _selectedPlace = place;
                                        _selectedRoute = null;
                                      });
                                    },
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        AnimatedContainer(
                                          duration: const Duration(milliseconds: 180),
                                          padding: EdgeInsets.all(isSelected ? 6 : 4),
                                          decoration: BoxDecoration(
                                            color: isSelected ? pinColor : const Color(0xFF1E1912),
                                            shape: BoxShape.circle,
                                            border: Border.all(color: pinColor, width: 2),
                                            boxShadow: [
                                              BoxShadow(
                                                color: pinColor.withValues(alpha: isSelected ? 0.75 : 0.35),
                                                blurRadius: isSelected ? 12 : 5,
                                              ),
                                            ],
                                          ),
                                          child: Icon(
                                            Icons.location_on,
                                            size: isSelected ? 17 : 13,
                                            color: isSelected ? Colors.black : pinColor,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withValues(alpha: 0.78),
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(
                                              color: isSelected ? pinColor : Colors.white12,
                                              width: 0.8,
                                            ),
                                          ),
                                          child: Text(
                                            shortName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: isSelected ? pinColor : Colors.white,
                                              fontSize: isSelected ? 10.5 : 9.2,
                                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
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
                  Positioned(
                    bottom: 10,
                    left: 10,
                    right: 10,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: const Text(
                            'زوم با دو انگشت • انتخاب لایه‌ها از بالا',
                            style: TextStyle(color: Colors.white70, fontSize: 10),
                          ),
                        ),
                        ActionChip(
                          backgroundColor: const Color(0xFF1E1912),
                          side: const BorderSide(color: Color(0xFF00E5FF)),
                          avatar: const Icon(Icons.route, size: 15, color: Color(0xFF00E5FF)),
                          label: const Text('مسیرهای هفت‌خوان و کوچ', style: TextStyle(color: Color(0xFF00E5FF), fontSize: 11)),
                          onPressed: _showLayersAndRoutesModal,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 5,
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Color(0xFF1E1912),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  border: Border(top: BorderSide(color: Color(0xFF4E3D28), width: 1.2)),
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
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
      children: [
        Center(
          child: Container(
            width: 38,
            height: 4,
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
          ),
        ),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.account_balance, color: color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(place['name'] ?? place['title'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.bold)),
                  if ((place['subtitle'] ?? '').toString().isNotEmpty)
                    Text(place['subtitle'], style: TextStyle(color: color, fontSize: 12)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: color.withValues(alpha: 0.5)),
              ),
              child: Text(place['eraLabel'] ?? place['category'] ?? '', style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        if ((place['modernLocation'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.public, size: 15, color: Colors.white54),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'تطبیق امروزی: ${place['modernLocation']}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        Text(
          place['description'] ?? place['summary'] ?? '',
          style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.6),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF292116),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF5D482E)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.history_edu, color: Color(0xFFFFD54F), size: 17),
                  SizedBox(width: 6),
                  Text(
                    'دیدگاه شاهنامه‌پژوهان',
                    style: TextStyle(color: Color(0xFFFFD54F), fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                place['scholarNote'] ?? place['scholarAnalysis'] ?? '',
                style: const TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.6),
              ),
            ],
          ),
        ),
        if (stories.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text('داستان‌های مرتبط (ضربه بزنید):', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: stories.map((st) {
              return ActionChip(
                backgroundColor: const Color(0xFF2B241A),
                side: BorderSide(color: color.withValues(alpha: 0.45)),
                avatar: Icon(Icons.menu_book, size: 14, color: color),
                label: Text(st, style: const TextStyle(color: Colors.white, fontSize: 11.5)),
                onPressed: () => _triggerStory(st),
              );
            }).toList(),
          ),
        ],
        if (characters.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            'شخصیت‌های کلیدی: ${characters.join(' • ')}',
            style: const TextStyle(color: Color(0xFFFFE082), fontSize: 12),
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
            const Icon(Icons.route, color: Color(0xFF00E5FF), size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(route['title'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white54),
              onPressed: () => setState(() => _selectedRoute = null),
            ),
          ],
        ),
        Text(route['summary'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.6)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: const Color(0xFF292116), borderRadius: BorderRadius.circular(10)),
          child: Text('بررسی پژوهشی: ${route['scholarNote'] ?? ''}', style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.5)),
        ),
        const SizedBox(height: 10),
        ...waypoints.asMap().entries.map((entry) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 10,
                  backgroundColor: const Color(0xFF00E5FF),
                  child: Text('${entry.key + 1}', style: const TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(entry.value['label'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 12.5))),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class _MultiLayerIranPainter extends CustomPainter {
  final List<Map<String, dynamic>> routes;
  final List<Map<String, dynamic>> regions;
  final bool highlightBorders;

  _MultiLayerIranPainter({
    required this.routes,
    required this.regions,
    required this.highlightBorders,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1A1610), Color(0xFF120F0A), Color(0xFF1D1811)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    final gridPaint = Paint()
      ..color = const Color(0xFFFFD54F).withValues(alpha: 0.06)
      ..strokeWidth = 0.8;
    for (int i = 1; i < 8; i++) {
      canvas.drawLine(Offset(w * i / 8, 0), Offset(w * i / 8, h), gridPaint);
      canvas.drawLine(Offset(0, h * i / 8), Offset(w, h * i / 8), gridPaint);
    }

    final landPath = Path()
      ..moveTo(w * 0.06, h * 0.16)
      ..lineTo(w * 0.95, h * 0.10)
      ..lineTo(w * 0.96, h * 0.77)
      ..lineTo(w * 0.65, h * 0.78)
      ..lineTo(w * 0.45, h * 0.74)
      ..lineTo(w * 0.25, h * 0.56)
      ..lineTo(w * 0.10, h * 0.45)
      ..close();
    canvas.drawPath(landPath, Paint()..color = const Color(0xFF241E15));
    canvas.drawPath(
      landPath,
      Paint()
        ..color = highlightBorders ? const Color(0xFFFF8A65).withValues(alpha: 0.55) : const Color(0xFF4E3D28).withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlightBorders ? 1.6 : 1.1,
    );

    final seaFill = Paint()..color = const Color(0xFF0E2A38);
    final seaStroke = Paint()
      ..color = const Color(0xFF29B6F6).withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;

    final caspian = Path()
      ..moveTo(w * 0.36, h * 0.14)
      ..quadraticBezierTo(w * 0.44, h * 0.14, w * 0.45, h * 0.24)
      ..quadraticBezierTo(w * 0.46, h * 0.34, w * 0.41, h * 0.35)
      ..quadraticBezierTo(w * 0.35, h * 0.34, w * 0.36, h * 0.22)
      ..close();
    canvas.drawPath(caspian, seaFill);
    canvas.drawPath(caspian, seaStroke);

    final aral = Rect.fromCenter(center: Offset(w * 0.63, h * 0.18), width: w * 0.08, height: h * 0.06);
    canvas.drawOval(aral, seaFill);
    canvas.drawOval(aral, seaStroke);

    final persianGulf = Path()
      ..moveTo(w * 0.27, h * 0.57)
      ..quadraticBezierTo(w * 0.39, h * 0.68, w * 0.52, h * 0.74)
      ..quadraticBezierTo(w * 0.62, h * 0.76, w * 0.88, h * 0.78)
      ..lineTo(w * 0.88, h * 0.96)
      ..lineTo(w * 0.18, h * 0.96)
      ..lineTo(w * 0.22, h * 0.62)
      ..close();
    canvas.drawPath(persianGulf, seaFill);
    canvas.drawPath(persianGulf, seaStroke);

    final jayhoon = Path()
      ..moveTo(w * 0.65, h * 0.20)
      ..quadraticBezierTo(w * 0.71, h * 0.31, w * 0.77, h * 0.36)
      ..quadraticBezierTo(w * 0.84, h * 0.39, w * 0.90, h * 0.41);
    canvas.drawPath(
      jayhoon,
      Paint()
        ..color = const Color(0xFF4FC3F7).withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );

    for (final reg in regions) {
      final rx = (reg['x'] as num).toDouble() * w;
      final ry = (reg['y'] as num).toDouble() * h;
      _drawLabel(
        canvas,
        (reg['name'] as String).split('(').first.trim(),
        Offset(rx, ry),
        12.5,
        highlightBorders ? const Color(0xFFFFCC80).withValues(alpha: 0.75) : const Color(0xFFFFE082).withValues(alpha: 0.45),
      );
    }

    _drawLabel(canvas, 'دریای خزر', Offset(w * 0.40, h * 0.24), 9.5, const Color(0xFF81D4FA).withValues(alpha: 0.65));
    _drawLabel(canvas, 'خلیج فارس', Offset(w * 0.42, h * 0.79), 10.5, const Color(0xFF81D4FA).withValues(alpha: 0.65));
    _drawLabel(canvas, 'دریای عمان', Offset(w * 0.71, h * 0.84), 10.5, const Color(0xFF81D4FA).withValues(alpha: 0.65));
    _drawLabel(canvas, 'رود جیحون', Offset(w * 0.73, h * 0.30), 9.5, const Color(0xFF4FC3F7).withValues(alpha: 0.85));

    for (final route in routes) {
      final waypoints = ((route['waypoints'] as List?) ?? []).cast<Map<String, dynamic>>();
      if (waypoints.length < 2) continue;

      final hex = (route['color'] as String? ?? '#00E5FF').replaceFirst('#', '');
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
        canvas.drawCircle(pt, 3.2, Paint()..color = routeColor);
      }

      _drawDashedPath(
        canvas,
        path,
        Paint()
          ..color = routeColor.withValues(alpha: 0.88)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.1,
      );
    }
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    for (final metric in path.computeMetrics()) {
      double distance = 0.0;
      const dashLength = 7.0;
      const gapLength = 5.0;
      while (distance < metric.length) {
        final next = math.min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  void _drawLabel(Canvas canvas, String text, Offset center, double fontSize, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: fontSize, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _MultiLayerIranPainter oldDelegate) => true;
}

// ===========================================================================
// آداپتور اتصال اطلس چندلایه به داشبورد نسخهٔ ۵ — هم‌امضا با نسخهٔ قبلی
// «داستان‌های مرتبط» روی نقشه، عنوانِ متنی دارد؛ اینجا به بخشِ متناظرِ
// shahnameh.json پیوند می‌خورد تا خواننده با یک ضربه وارد داستان شود.
// ===========================================================================
class MapScreen extends StatefulWidget {
  final List<StorySection> stories;
  final void Function(StorySection story) onOpenStory;

  const MapScreen({
    super.key,
    required this.stories,
    required this.onOpenStory,
  });

  @override
  State<MapScreen> createState() => _MapScreenAdapterState();
}

class _MapScreenAdapterState extends State<MapScreen> {
  StorySection? _matchStory(String query) {
    final q = normalizePersianSearch(query);
    StorySection? best;
    int bestScore = 0;
    for (final s in widget.stories) {
      final t = normalizePersianSearch(s.title);
      int score = 0;
      if (t == q) {
        score = 100;
      } else if (q.contains(t) || t.contains(q)) {
        score = 80;
      } else {
        final qt = q.split(' ').where((w) => w.length > 2).toSet();
        final tt = t.split(' ').where((w) => w.length > 2).toSet();
        if (qt.isNotEmpty && tt.isNotEmpty) {
          final inter = qt.intersection(tt).length;
          if (inter > 0) score = 40 + inter * 5;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = s;
      }
    }
    return bestScore >= 40 ? best : null;
  }

  @override
  Widget build(BuildContext context) {
    return ShahnamehMapScreen(
      onOpenStory: (query) {
        final story = _matchStory(query);
        if (story != null) widget.onOpenStory(story);
      },
    );
  }
}
