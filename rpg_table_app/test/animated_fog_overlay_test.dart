import 'package:flutter/material.dart';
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
    });

    expect(oldReveal.sceneId, 'default');
    expect(oldReveal.isRevealed, isTrue);
    expect(hiddenPoint.sceneId, 'scenario:crypt');
    expect(hiddenPoint.isRevealed, isFalse);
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
}
