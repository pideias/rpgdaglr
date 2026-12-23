import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

/// Pentagrama animado para substituir os orbes de atributo sem afetar
/// o texto/valor que fica legível e interativo no centro.
class RotatingPentagram extends StatefulWidget {
  const RotatingPentagram({
    super.key,
    required this.id,
    required this.value,
    required this.label,
    required this.onTap,
    this.color = const Color(0xFF00D2FF),
    this.animate = kIsWeb,
  });

  final String id;
  final int value;
  final String label;
  final VoidCallback onTap;
  final Color color;
  final bool animate;

  @override
  State<RotatingPentagram> createState() => _RotatingPentagramState();
}

class _RotatingPentagramState extends State<RotatingPentagram>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotationController;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    );
    if (widget.animate) _rotationController.repeat();
  }

  @override
  void dispose() {
    _rotationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${widget.label} ${widget.value}, editar atributo',
    child: InkWell(
      key: ValueKey('attribute-node-${widget.id}'),
      customBorder: const CircleBorder(),
      onTap: widget.onTap,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: RotationTransition(
              turns: _rotationController,
              child: CustomPaint(
                painter: _PentagramPainter(widget.color),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${widget.value}',
                style: const TextStyle(
                  fontSize: 21,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  shadows: [
                    Shadow(color: Color(0xFF090B12), blurRadius: 5),
                    Shadow(color: Color(0xFF090B12), blurRadius: 8),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                widget.label,
                style: TextStyle(
                  color: widget.color,
                  fontSize: 8,
                  fontWeight: FontWeight.w900,
                  letterSpacing: .6,
                  shadows: const [
                    Shadow(color: Color(0xFF090B12), blurRadius: 4),
                    Shadow(color: Color(0xFF090B12), blurRadius: 7),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _PentagramPainter extends CustomPainter {
  const _PentagramPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * .44;
    final vertices = List<Offset>.generate(5, (index) {
      final angle = -math.pi / 2 + index * 2 * math.pi / 5;
      return Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
    });

    final pentagram = Path()..moveTo(vertices[0].dx, vertices[0].dy);
    for (var step = 1; step <= 5; step++) {
      final point = vertices[(step * 2) % 5];
      pentagram.lineTo(point.dx, point.dy);
    }
    pentagram.close();

    canvas.drawPath(
      pentagram,
      Paint()
        ..color = color.withValues(alpha: .88)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.7
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 3),
    );
    canvas.drawPath(
      pentagram,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_PentagramPainter oldDelegate) =>
      oldDelegate.color != color;
}
