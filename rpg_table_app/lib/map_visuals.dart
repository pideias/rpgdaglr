import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

bool isBuiltinAsset(String? assetId) =>
    assetId?.startsWith('builtin:') ?? false;

String builtinAssetPath(String assetId) {
  final name = assetId.substring('builtin:'.length);
  return name.startsWith('props/')
      ? 'assets/map_props/${name.substring('props/'.length)}'
      : 'assets/map_tiles/$name';
}

bool isWaterAsset(String? assetId) => assetId == 'builtin:rpgTile013.png';

Color? leafColorFor(String? assetId) {
  if (assetId == null || !assetId.startsWith('builtin:props/')) return null;
  if (assetId.contains('kenney_tree_orange')) return const Color(0xFFE08A2E);
  if (assetId.contains('kenney_tree_teal')) return const Color(0xFF3E9A6A);
  if (assetId.contains('kenney_tree_green')) return const Color(0xFF7DB84A);
  if (assetId.contains('kenney_pine_orange')) return const Color(0xFFE08A2E);
  if (assetId.contains('kenney_pine_teal')) return const Color(0xFF3E9A6A);
  if (assetId.contains('kenney_pine_green')) return const Color(0xFF7DB84A);
  if (assetId.contains('nature_tree')) return const Color(0xFF9ACD4A);
  return null;
}

class MapBuiltinVisual extends StatelessWidget {
  const MapBuiltinVisual({
    super.key,
    required this.assetId,
    required this.size,
    this.tile = false,
  });

  final String assetId;
  final double size;
  final bool tile;

  @override
  Widget build(BuildContext context) {
    if (isWaterAsset(assetId)) {
      return MapWaterTile(assetId: assetId, size: size);
    }
    if (tile) {
      return SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          builtinAssetPath(assetId),
          fit: BoxFit.fill,
          filterQuality: FilterQuality.none,
        ),
      );
    }
    return MapPropVisual(
      assetId: assetId,
      size: size,
      leafColor: leafColorFor(assetId),
    );
  }
}

class MapWaterTile extends StatefulWidget {
  const MapWaterTile({super.key, required this.assetId, required this.size});

  final String assetId;
  final double size;

  @override
  State<MapWaterTile> createState() => _MapWaterTileState();
}

class _MapWaterTileState extends State<MapWaterTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  void _syncAnimation() {
    final shouldAnimate =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.of(context).disableAnimations;
    if (shouldAnimate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldAnimate && _controller.isAnimating) {
      _controller.stop(canceled: false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.size,
    height: widget.size,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          builtinAssetPath(widget.assetId),
          fit: BoxFit.fill,
          filterQuality: FilterQuality.none,
        ),
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) =>
                CustomPaint(painter: _WaterPainter(_controller.value)),
          ),
        ),
      ],
    ),
  );
}

class _WaterPainter extends CustomPainter {
  const _WaterPainter(this.phase);

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    const tau = math.pi * 2;
    final glow = .5 + .5 * math.sin(phase * tau);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = const Color(0xFFBFF3FF).withValues(alpha: .04 + .05 * glow),
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.0, size.shortestSide * .045);
    for (var row = 0; row < 3; row++) {
      final baseY = size.height * (.22 + row * .28);
      final amplitude = size.height * .035;
      final path = Path();
      for (var step = 0; step <= 16; step++) {
        final t = step / 16;
        final x = t * size.width;
        final y =
            baseY +
            math.sin(t * tau * 2 + (phase + row * .33) * tau) * amplitude;
        if (step == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      final shimmer = .5 + .5 * math.sin((phase + row * .2) * tau);
      stroke.color = Colors.white.withValues(alpha: .10 + .16 * shimmer);
      canvas.drawPath(path, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _WaterPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

class MapPropVisual extends StatefulWidget {
  const MapPropVisual({
    super.key,
    required this.assetId,
    required this.size,
    this.leafColor,
  });

  final String assetId;
  final double size;
  final Color? leafColor;

  @override
  State<MapPropVisual> createState() => _MapPropVisualState();
}

class _MapPropVisualState extends State<MapPropVisual>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(
      milliseconds: 5200 + math.Random(widget.assetId.hashCode).nextInt(2400),
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant MapPropVisual oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  void _syncAnimation() {
    final shouldAnimate =
        widget.leafColor != null &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.of(context).disableAnimations;
    if (shouldAnimate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldAnimate && _controller.isAnimating) {
      _controller.stop(canceled: false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final path = builtinAssetPath(widget.assetId);
    final image = SizedBox.expand(
      child: Image.asset(
        path,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.none,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      ),
    );
    final shadow = Transform.translate(
      offset: Offset(widget.size * .03, widget.size * .05),
      child: ColorFiltered(
        colorFilter: ColorFilter.mode(
          Colors.black.withValues(alpha: .42),
          BlendMode.srcIn,
        ),
        child: ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: 2.2, sigmaY: 2.2),
          child: SizedBox.expand(
            child: Image.asset(
              path,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.none,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    final leafColor = widget.leafColor;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          shadow,
          image,
          if (leafColor != null)
            Positioned.fill(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => CustomPaint(
                    painter: _FallingLeavesPainter(
                      phase: _controller.value,
                      color: leafColor,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FallingLeavesPainter extends CustomPainter {
  const _FallingLeavesPainter({required this.phase, required this.color});

  final double phase;
  final Color color;

  static const _leafCount = 8;

  @override
  void paint(Canvas canvas, Size size) {
    const tau = math.pi * 2;
    final paint = Paint();
    final leafSize = size.shortestSide * .075;
    for (var index = 0; index < _leafCount; index++) {
      final random = math.Random(index * 7919 + 13);
      final seed = random.nextDouble();
      final startX = size.width * (.22 + .56 * random.nextDouble());
      final drift = size.width * (.04 + .05 * random.nextDouble());
      final t = (phase + seed) % 1.0;
      final x = startX + math.sin(t * tau * 1.5 + seed * tau) * drift;
      final y = size.height * (.14 + t * .95);
      final fade = math.sin(t * math.pi).clamp(0.0, 1.0);
      final tint = index.isEven
          ? color
          : Color.lerp(color, const Color(0xFF8A5A2B), .35)!;
      paint.color = tint.withValues(alpha: .85 * fade);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * tau * 2.2 + seed * tau);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: leafSize * 1.6,
          height: leafSize,
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _FallingLeavesPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.color != color;
}
