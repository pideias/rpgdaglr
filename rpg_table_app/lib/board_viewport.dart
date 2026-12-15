import 'dart:math' as math;
import 'dart:ui';

/// Shared viewport math for map navigation and token dragging.
class BoardViewport {
  static const double minZoom = .5;
  static const double maxZoom = 3;

  static double clampZoom(double value) =>
      value.clamp(minZoom, maxZoom).toDouble();

  static Offset clampOffset(Offset value, Size size, double zoom) {
    // Keep a navigation margin at 100%, where the old formula clamped to zero.
    final maxX = size.width * math.max((zoom - 1) / 2, .35);
    final maxY = size.height * math.max((zoom - 1) / 2, .35);
    return Offset(
      value.dx.clamp(-maxX, maxX).toDouble(),
      value.dy.clamp(-maxY, maxY).toDouble(),
    );
  }

  static Offset pan(Offset current, Offset delta, Size size, double zoom) =>
      clampOffset(current + delta, size, zoom);

  static Offset tokenDeltaFromScreen(Offset delta, Size size, double zoom) {
    if (size.width <= 0 || size.height <= 0 || zoom <= 0) return Offset.zero;
    return Offset(
      delta.dx / (size.width * zoom) * 100,
      delta.dy / (size.height * zoom) * 100,
    );
  }

  static Offset screenToPercent(
    Offset screenPosition,
    Size size,
    Offset offset,
    double zoom,
  ) {
    if (size.width <= 0 || size.height <= 0 || zoom <= 0) return Offset.zero;
    final center = Offset(size.width / 2, size.height / 2);
    final mapPosition = center + (screenPosition - offset - center) / zoom;
    return Offset(
      mapPosition.dx / size.width * 100,
      mapPosition.dy / size.height * 100,
    );
  }

  static Offset percentToScreen(
    Offset position,
    Size size,
    Offset offset,
    double zoom,
  ) {
    if (size.width <= 0 || size.height <= 0 || zoom <= 0) return Offset.zero;
    final center = Offset(size.width / 2, size.height / 2);
    final mapPosition = Offset(
      size.width * position.dx / 100,
      size.height * position.dy / 100,
    );
    return offset + center + (mapPosition - center) * zoom;
  }

  static double scaleFromHorizontalDrag({
    required double initialScale,
    required double startX,
    required double currentX,
    required double centerX,
    required double screenDiameter,
  }) =>
      (initialScale +
              ((currentX - centerX).abs() - (startX - centerX).abs()) /
                  math.max(screenDiameter, 1))
          .clamp(.5, 2.5)
          .toDouble();

  static double scaleFromRadialDrag({
    required double initialScale,
    required Offset startPosition,
    required Offset currentPosition,
    required Offset center,
    required double screenDiameter,
  }) =>
      (initialScale +
              ((currentPosition - center).distance -
                      (startPosition - center).distance) /
                  math.max(screenDiameter, 1))
          .clamp(.5, 2.5)
          .toDouble();

  static bool isWithinTokenBounds(Offset point, Offset center, double scale) {
    final halfDiameter = 23 * scale;
    return (point.dx - center.dx).abs() <= halfDiameter &&
        (point.dy - center.dy).abs() <= halfDiameter;
  }

  static double shortestAngularDelta(
    double previousAngle,
    double currentAngle,
  ) {
    var delta = currentAngle - previousAngle;
    if (delta > math.pi) delta -= math.pi * 2;
    if (delta < -math.pi) delta += math.pi * 2;
    return delta;
  }

  static double normalizeDegrees(double angle) {
    final normalized = angle % 360;
    return normalized < 0 ? normalized + 360 : normalized;
  }

  static double rotationDegreesFromDrag(
    double initialRotation,
    double accumulatedRadians,
  ) => initialRotation + accumulatedRadians * 180 / math.pi;
}
