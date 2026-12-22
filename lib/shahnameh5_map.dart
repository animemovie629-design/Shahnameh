// ============================================================================
// شاهنامه نسخه ۵ — نقشهٔ جغرافیایی شاهنامه: نقشهٔ سبک‌نگاری ایران بزرگ با
// دو لایهٔ اساطیری و حماسی-تاریخی، پین‌های تعاملی و دیدگاه شاهنامه‌پژوهان
// ============================================================================
import 'package:flutter/material.dart';

import 'main.dart';
import 'shahnameh5_data.dart';

// ---------------------------------------------------------------------------
// نقشهٔ جغرافیایی شاهنامه — سبک‌نگاری با دو لایه و پین‌های تعاملی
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
  List<MapPlace>? _places;
  String _layer = 'all'; // all | myth | heroic
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final places = await loadMapPlaces();
      if (!mounted) return;
      setState(() => _places = places);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  List<MapPlace> get _visible {
    final places = _places;
    if (places == null) return const [];
    return places.where((p) {
      switch (_layer) {
        case 'myth':
          return p.isMythic;
        case 'heroic':
          return p.isHeroic;
        default:
          return true;
      }
    }).toList();
  }

  void _showPlaceSheet(MapPlace place) {
    final accent = Theme.of(context).colorScheme.primary;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          maxChildSize: 0.9,
          builder: (context, controller) {
            final relatedStories = place.storyCats
                .map((cid) {
                  for (final s in widget.stories) {
                    if (s.catId == cid) return s;
                  }
                  return null;
                })
                .whereType<StorySection>()
                .toList();
            return ListView(
              controller: controller,
              padding: const EdgeInsets.all(18),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(place.name,
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: accent)),
                    ),
                    if (place.isMythic)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF6A4C93).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text('لایهٔ اساطیری',
                            style: TextStyle(
                                fontSize: 11, color: Color(0xFF6A4C93))),
                      ),
                    if (place.isHeroic) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFB0722A).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text('حماسی و تاریخی',
                            style: TextStyle(
                                fontSize: 11, color: Color(0xFFB0722A))),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Text(place.desc,
                    style: const TextStyle(fontSize: 14, height: 1.9)),
                if (place.scholar.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                      border:
                          Border.all(color: accent.withValues(alpha: 0.25)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.school,
                                size: 16, color: accent),
                            const SizedBox(width: 6),
                            Text('نگاه شاهنامه‌پژوهان',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: accent)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(place.scholar,
                            style: const TextStyle(
                                fontSize: 12.5, height: 1.9)),
                      ],
                    ),
                  ),
                ],
                if (place.modern.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(Icons.place, size: 15, color: Colors.grey),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text('امروز: ${place.modern}',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.grey)),
                      ),
                    ],
                  ),
                ],
                if (relatedStories.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Text('داستان‌های مرتبط',
                      style: TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 8),
                  for (final s in relatedStories)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        dense: true,
                        leading: Icon(Icons.auto_stories,
                            size: 18, color: accent),
                        title: Text(s.title,
                            style: const TextStyle(fontSize: 13.5)),
                        trailing:
                            const Icon(Icons.arrow_forward_ios, size: 12),
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onOpenStory(s);
                        },
                      ),
                    ),
                ],
                const SizedBox(height: 12),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('نقشهٔ جغرافیایی شاهنامه'),
      ),
      body: Column(
        children: [
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'all', label: Text('همه')),
                  ButtonSegment(
                      value: 'myth', label: Text('اساطیری')),
                  ButtonSegment(
                      value: 'heroic', label: Text('حماسی و تاریخی')),
                ],
                selected: {_layer},
                onSelectionChanged: (sel) =>
                    setState(() => _layer = sel.first),
              ),
            ),
          ),
          Expanded(
            child: _places == null
                ? _failed
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('دادهٔ نقشه بارگذاری نشد.',
                                style: TextStyle(color: Colors.grey)),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: _load,
                              icon: const Icon(Icons.refresh),
                              label: const Text('تلاش دوباره'),
                            ),
                          ],
                        ),
                      )
                    : const Center(child: CircularProgressIndicator())
                : LayoutBuilder(builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    final mapH = (w - 24) / 1.25;
                    return SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: SizedBox(
                          height: mapH,
                          child: InteractiveViewer(
                            maxScale: 3.5,
                            child: SizedBox(
                              width: w - 24,
                              height: mapH,
                              child: _MapCanvas(
                                places: _visible,
                                onPlaceTap: _showPlaceSheet,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Text(
              'برای بزرگ‌نمایی دو انگشت را باز کنید • با لمس هر پین، داستان‌ها و '
              'دیدگاه پژوهشگران را ببینید',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 11,
                  height: 1.6,
                  color:
                      Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5)),
            ),
          ),
        ],
      ),
    );
  }
}

/// بومِ سبک‌نگاری نقشهٔ ایران بزرگ — پس‌زمینهٔ پارچمنت، آب‌ها، رودها و کوه‌ها.
class _MapCanvas extends StatelessWidget {
  final List<MapPlace> places;
  final void Function(MapPlace) onPlaceTap;

  const _MapCanvas({required this.places, required this.onPlaceTap});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _MapBasePainter(),
              ),
            ),
            for (final p in places)
              Positioned(
                left: p.x * constraints.maxWidth - 15,
                top: p.y * constraints.maxHeight - 15,
                child: GestureDetector(
                  onTap: () => onPlaceTap(p),
                  child: SizedBox(
                    width: 30,
                    height: 30,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: p.isMythic
                                ? const Color(0xFF6A4C93)
                                : const Color(0xFFB0722A),
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: Colors.white, width: 2),
                            boxShadow: const [
                              BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 3),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            for (final p in places)
              Positioned(
                left: p.x * constraints.maxWidth - 60,
                top: p.y * constraints.maxHeight + 8,
                width: 120,
                child: GestureDetector(
                  onTap: () => onPlaceTap(p),
                  child: Text(
                    p.name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: p.isMythic
                          ? const Color(0xFF513C77)
                          : const Color(0xFF8A5A1E),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }
}

class _MapBasePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // زمینهٔ پارچمنت
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFF1E6CF),
    );

    // دریاها: خلیج فارس (پایین چپ) و بحر تبرستان/خزر (بالا چپ)
    final seaPaint = Paint()..color = const Color(0xFFA9C7D8);
    final gulf = Path()
      ..moveTo(0.02 * w, 0.86 * h)
      ..quadraticBezierTo(0.14 * w, 0.80 * h, 0.24 * w, 0.86 * h)
      ..quadraticBezierTo(0.18 * w, 0.94 * h, 0.10 * w, 0.98 * h)
      ..lineTo(0, 0.98 * h)
      ..lineTo(0, 0.86 * h)
      ..close();
    canvas.drawPath(gulf, seaPaint);
    final caspian = Path()
      ..moveTo(0.24 * w, 0.10 * h)
      ..quadraticBezierTo(0.33 * w, 0.06 * h, 0.40 * w, 0.12 * h)
      ..quadraticBezierTo(0.44 * w, 0.22 * h, 0.40 * w, 0.30 * h)
      ..quadraticBezierTo(0.33 * w, 0.36 * h, 0.26 * w, 0.30 * h)
      ..quadraticBezierTo(0.21 * w, 0.20 * h, 0.24 * w, 0.10 * h)
      ..close();
    canvas.drawPath(caspian, seaPaint);

    // خشکی اصلی: فلات ایران + ماوراءالنهر + لبهٔ بین‌النهرین
    final landPaint = Paint()..color = const Color(0xFFE7D8B4);
    final landBorder = Paint()
      ..color = const Color(0xFFA98B5F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final land = Path()
      ..moveTo(0.06 * w, 0.66 * h)
      ..quadraticBezierTo(0.14 * w, 0.52 * h, 0.26 * w, 0.44 * h)
      ..quadraticBezierTo(0.30 * w, 0.30 * h, 0.44 * w, 0.20 * h)
      ..quadraticBezierTo(0.56 * w, 0.10 * h, 0.72 * w, 0.10 * h)
      ..quadraticBezierTo(0.90 * w, 0.10 * h, 0.96 * w, 0.22 * h)
      ..quadraticBezierTo(0.90 * w, 0.34 * h, 0.80 * w, 0.42 * h)
      ..quadraticBezierTo(0.76 * w, 0.56 * h, 0.80 * w, 0.68 * h)
      ..quadraticBezierTo(0.72 * w, 0.84 * h, 0.60 * w, 0.88 * h)
      ..quadraticBezierTo(0.46 * w, 0.92 * h, 0.34 * w, 0.86 * h)
      ..quadraticBezierTo(0.20 * w, 0.80 * h, 0.12 * w, 0.72 * h)
      ..close();
    canvas.drawPath(land, landPaint);
    canvas.drawPath(land, landBorder);

    // دریاچهٔ کیانسه (هامون)
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(0.545 * w, 0.615 * h),
          width: 0.09 * w,
          height: 0.05 * h),
      seaPaint,
    );

    // رودها: جیحون (مرز ایران و توران) و هیرمند
    final riverPaint = Paint()
      ..color = const Color(0xFF7FAFC7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final oxus = Path()
      ..moveTo(0.94 * w, 0.06 * h)
      ..quadraticBezierTo(0.80 * w, 0.10 * h, 0.66 * w, 0.14 * h)
      ..quadraticBezierTo(0.55 * w, 0.16 * h, 0.44 * w, 0.22 * h);
    canvas.drawPath(oxus, riverPaint);
    final hilmand = Path()
      ..moveTo(0.64 * w, 0.54 * h)
      ..quadraticBezierTo(0.60 * w, 0.58 * h, 0.575 * w, 0.605 * h);
    canvas.drawPath(hilmand, riverPaint);

    // رشته‌کوه البرز (مثلث‌های سبک)
    final mountainPaint = Paint()..color = const Color(0xFFB9975B);
    for (double i = 0; i < 6; i++) {
      final mx = (0.27 + i * 0.05) * w;
      final my = 0.335 * h;
      final mh = (i == 2 ? 0.030 : 0.022) * h;
      final tri = Path()
        ..moveTo(mx - 0.020 * w, my)
        ..lineTo(mx, my - mh)
        ..lineTo(mx + 0.020 * w, my)
        ..close();
      canvas.drawPath(tri, mountainPaint);
    }
    // دماوند — قلهٔ بلندتر
    final damavand = Path()
      ..moveTo(0.46 * w, 0.325 * h)
      ..lineTo(0.482 * w, 0.27 * h)
      ..lineTo(0.504 * w, 0.325 * h)
      ..close();
    canvas.drawPath(damavand, mountainPaint);

    // تیتروار ناحیه‌ها
    void label(String text, Offset c,
        {double size = 10,
        Color color = const Color(0xFF8A7250),
        bool bold = false}) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: size,
            color: color,
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    }

    label('دریای تبرستان', Offset(0.325 * w, 0.21 * h), size: 8.5, color: const Color(0xFF5A7E96));
    label('بحر پارس', Offset(0.10 * w, 0.93 * h), size: 8.5, color: const Color(0xFF5A7E96));
    label('رود جیحون', Offset(0.74 * w, 0.115 * h), size: 9, color: const Color(0xFF486F8C));
    label('تـوران', Offset(0.86 * w, 0.26 * h), size: 11, bold: true, color: const Color(0xFF9A7B4F));
    label('ایـران', Offset(0.45 * w, 0.50 * h), size: 13, bold: true, color: const Color(0xFF8A6D3B));
    label('پارس', Offset(0.36 * w, 0.78 * h), size: 9.5, color: const Color(0xFF9A7B4F));
    label('سـیستان', Offset(0.50 * w, 0.71 * h), size: 9.5, color: const Color(0xFF9A7B4F));
    label('هند', Offset(0.93 * w, 0.80 * h), size: 9.5, color: const Color(0xFF9A7B4F));
  }

  @override
  bool shouldRepaint(covariant _MapBasePainter oldDelegate) => false;
}
