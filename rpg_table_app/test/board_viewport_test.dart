import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/board_viewport.dart';

void main() {
  group('BoardViewport', () {
    const size = Size(1000, 600);

    for (final zoom in [1.0, 2.0, 3.0]) {
      test('permite pan a ${(zoom * 100).round()}% de zoom', () {
        final moved = BoardViewport.pan(
          Offset.zero,
          const Offset(24, -18),
          size,
          zoom,
        );

        expect(moved, const Offset(24, -18));
      });
    }

    test('limita o zoom a 300% e mantém a conversão do arraste por escala', () {
      expect(BoardViewport.clampZoom(4), 3);
      expect(
        BoardViewport.tokenDeltaFromScreen(const Offset(300, 180), size, 3),
        const Offset(10, 10),
      );
    });

    test('fog converte tela e mapa corretamente após pan e zoom', () {
      const offset = Offset(74, -36);
      for (final zoom in [.5, 1.0, 2.0, 3.0]) {
        for (final point in [
          const Offset(0, 0),
          const Offset(50, 50),
          const Offset(100, 100),
        ]) {
          final screen = BoardViewport.percentToScreen(
            point,
            size,
            offset,
            zoom,
          );
          expect(
            BoardViewport.screenToPercent(screen, size, offset, zoom).dx,
            closeTo(point.dx, .0001),
          );
          expect(
            BoardViewport.screenToPercent(screen, size, offset, zoom).dy,
            closeTo(point.dy, .0001),
          );
        }
      }
    });

    test('continua permitindo reduzir o zoom até 50%', () {
      expect(BoardViewport.clampZoom(.1), .5);
    });

    test('escala acompanha somente o deslocamento horizontal do cursor', () {
      double scaleAt(double x) => BoardViewport.scaleFromHorizontalDrag(
        initialScale: 1,
        startX: 100,
        currentX: x,
        centerX: 0,
        screenDiameter: 46,
      );

      expect(scaleAt(100), 1);
      expect(scaleAt(123), closeTo(1.5, .001));
      expect(scaleAt(77), .5);
      expect(scaleAt(300), 2.5);
      expect(
        BoardViewport.scaleFromHorizontalDrag(
          initialScale: 1,
          startX: 20,
          currentX: -10,
          centerX: 0,
          screenDiameter: 46,
        ),
        closeTo(1 - 10 / 46, .001),
      );
    });

    test('escala acompanha o deslocamento radial para dentro e para fora', () {
      const center = Offset(200, 150);
      const start = Offset(223, 150);
      double scaleAt(Offset position) => BoardViewport.scaleFromRadialDrag(
        initialScale: 1,
        startPosition: start,
        currentPosition: position,
        center: center,
        screenDiameter: 46,
      );

      expect(scaleAt(const Offset(246, 150)), closeTo(1.5, .001));
      expect(scaleAt(const Offset(200, 150)), .5);
      expect(scaleAt(const Offset(200, 173)), 1);
      expect(scaleAt(const Offset(400, 150)), 2.5);
    });

    test('hitbox do token acompanha o diâmetro nas escalas alteradas', () {
      const center = Offset(200, 150);
      expect(
        BoardViewport.isWithinTokenBounds(const Offset(223, 150), center, 1),
        isTrue,
      );
      expect(
        BoardViewport.isWithinTokenBounds(const Offset(223.1, 150), center, 1),
        isFalse,
      );
      expect(
        BoardViewport.isWithinTokenBounds(const Offset(211, 150), center, .5),
        isTrue,
      );
      expect(
        BoardViewport.isWithinTokenBounds(const Offset(211.6, 150), center, .5),
        isFalse,
      );
    });

    test('rotação segue o sentido e atravessa 180° sem salto', () {
      expect(BoardViewport.shortestAngularDelta(0, 1), 1);
      expect(BoardViewport.shortestAngularDelta(0, -1), -1);
      expect(
        BoardViewport.shortestAngularDelta(3, -3),
        closeTo(2 * 3.141592653589793 - 6, .001),
      );
      expect(BoardViewport.normalizeDegrees(-45), 315);
      expect(
        BoardViewport.rotationDegreesFromDrag(350, 4 * 3.141592653589793),
        closeTo(1070, .001),
      );
    });
  });
}
