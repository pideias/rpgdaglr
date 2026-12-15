import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/animated_fog_overlay.dart';

void main() {
  test('lê revelações antigas e operações de ocultar', () {
    final oldReveal = FogRevealMarker.fromJson({
      'participantId': 'player-1',
      'x': 25,
      'y': 40,
    });
    final hiddenPoint = FogRevealMarker.fromJson({
      'participantId': 'player-1',
      'sceneId': 'scenario:crypt',
      'x': 50,
      'y': 60,
      'isRevealed': false,
      'brushShape': 'square',
      'brushSize': .24,
    });

    expect(oldReveal.sceneId, 'default');
    expect(oldReveal.isRevealed, isTrue);
    expect(hiddenPoint.sceneId, 'scenario:crypt');
    expect(hiddenPoint.isRevealed, isFalse);
    expect(hiddenPoint.brushShape, 'square');
    expect(hiddenPoint.brushSize, .24);
  });

  testWidgets('carrega o GIF e descarta o overlay sem erro', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 640,
          height: 480,
          child: AnimatedFogOverlay(
            reveals: [],
            sceneId: 'project:crypt',
            opacity: .82,
            visionRadius: .16,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(AnimatedFogOverlay), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('renderiza áreas pintadas sem cobrir a base toda', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 640,
          height: 480,
          child: AnimatedFogOverlay(
            reveals: [
              FogRevealMarker(
                participantId: 'player-1',
                sceneId: 'scenario:crypt',
                x: 25,
                y: 40,
                isRevealed: false,
                brushShape: 'square',
                brushSize: .24,
              ),
            ],
            sceneId: 'scenario:crypt',
            opacity: .82,
            visionRadius: .16,
            startsCovered: false,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(AnimatedFogOverlay), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pincel quadrado cobre os cantos e não pinta fora do traço', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(100, 100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const boundaryKey = ValueKey('fog-square-pixel-test');
    await tester.pumpWidget(
      const MaterialApp(
        home: RepaintBoundary(
          key: boundaryKey,
          child: SizedBox(
            width: 100,
            height: 100,
            child: Stack(
              children: [
                const Positioned.fill(child: ColoredBox(color: Colors.white)),
                Positioned.fill(
                  child: AnimatedFogOverlay(
                    reveals: [
                      FogRevealMarker(
                        participantId: '',
                        sceneId: 'default',
                        x: 50,
                        y: 50,
                        isRevealed: false,
                        brushShape: 'square',
                        brushSize: .4,
                      ),
                    ],
                    sceneId: 'default',
                    opacity: 1,
                    visionRadius: .16,
                    startsCovered: false,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final pixels = await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(boundaryKey),
      );
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data!;
    });

    int brightnessAt(int x, int y) {
      final offset = (y * 100 + x) * 4;
      return pixels!.getUint8(offset) +
          pixels.getUint8(offset + 1) +
          pixels.getUint8(offset + 2);
    }

    expect(brightnessAt(35, 35), lessThan(500));
    expect(brightnessAt(20, 50), greaterThan(700));
    expect(tester.takeException(), isNull);
  });

  testWidgets('fog ativa pinta a camada base', (tester) async {
    const boundaryKey = ValueKey('fog-base-pixel-test');
    await tester.pumpWidget(
      const MaterialApp(
        home: RepaintBoundary(
          key: boundaryKey,
          child: SizedBox(
            width: 100,
            height: 100,
            child: Stack(
              children: [
                Positioned.fill(child: ColoredBox(color: Colors.white)),
                Positioned.fill(
                  child: AnimatedFogOverlay(
                    reveals: [],
                    sceneId: 'default',
                    opacity: .95,
                    visionRadius: .16,
                    startsCovered: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final pixels = await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(boundaryKey),
      );
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data!;
    });
    final centerOffset = (50 * 100 + 50) * 4;
    final centerBrightness =
        pixels!.getUint8(centerOffset) +
        pixels.getUint8(centerOffset + 1) +
        pixels.getUint8(centerOffset + 2);
    expect(centerBrightness, lessThan(500));
    expect(tester.takeException(), isNull);
  });
}
