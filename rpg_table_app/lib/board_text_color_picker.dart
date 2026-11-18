import 'package:flutter/material.dart';

class BoardTextSaturationSquare extends StatelessWidget {
  const BoardTextSaturationSquare({
    super.key,
    required this.hue,
    required this.saturation,
    required this.value,
    required this.onChanged,
  });

  final double hue;
  final double saturation;
  final double value;
  final void Function(double saturation, double value) onChanged;

  void _select(Offset position, Size size) {
    onChanged(
      (position.dx / size.width).clamp(0, 1).toDouble(),
      (1 - position.dy / size.height).clamp(0, 1).toDouble(),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = Size(constraints.maxWidth, constraints.maxWidth);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanDown: (details) => _select(details.localPosition, size),
        onPanUpdate: (details) => _select(details.localPosition, size),
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: CustomPaint(
            painter: _BoardTextSaturationPainter(hue),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: saturation * size.width - 8,
                  top: (1 - value) * size.height - 8,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: const [
                        BoxShadow(color: Colors.black54, blurRadius: 3),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _BoardTextSaturationPainter extends CustomPainter {
  const _BoardTextSaturationPainter(this.hue);

  final double hue;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final radius = Radius.circular(5);
    final shape = RRect.fromRectAndRadius(rect, radius);
    final hueColor = HSVColor.fromAHSV(1, hue, 1, 1).toColor();
    canvas.save();
    canvas.clipRRect(shape);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(colors: [Colors.white, hueColor])
            .createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black],
        ).createShader(rect),
    );
    canvas.restore();
    canvas.drawRRect(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.white24,
    );
  }

  @override
  bool shouldRepaint(covariant _BoardTextSaturationPainter oldDelegate) =>
      hue != oldDelegate.hue;
}

class BoardTextHuePicker extends StatelessWidget {
  const BoardTextHuePicker({
    super.key,
    required this.hue,
    required this.onChanged,
  });

  final double hue;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      void select(double x) =>
          onChanged((x / width * 360).clamp(0, 360).toDouble());
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanDown: (details) => select(details.localPosition.dx),
        onPanUpdate: (details) => select(details.localPosition.dx),
        child: SizedBox(
          width: width,
          height: 22,
          child: CustomPaint(painter: _BoardTextHuePainter(hue)),
        ),
      );
    },
  );
}

class _BoardTextHuePainter extends CustomPainter {
  const _BoardTextHuePainter(this.hue);

  final double hue;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 3, size.width, 16);
    final shape = RRect.fromRectAndRadius(rect, const Radius.circular(8));
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xFFFF0000),
            Color(0xFFFFFF00),
            Color(0xFF00FF00),
            Color(0xFF00FFFF),
            Color(0xFF0000FF),
            Color(0xFFFF00FF),
            Color(0xFFFF0000),
          ],
        ).createShader(rect),
    );
    final x = (hue / 360).clamp(0, 1) * size.width;
    canvas.drawCircle(
      Offset(x, size.height / 2),
      8,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      Offset(x, size.height / 2),
      5,
      Paint()..color = HSVColor.fromAHSV(1, hue, 1, 1).toColor(),
    );
  }

  @override
  bool shouldRepaint(covariant _BoardTextHuePainter oldDelegate) =>
      hue != oldDelegate.hue;
}
