import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/dice_roller.dart';

void main() {
  testWidgets('dock de dados funciona e pode ser rolado no celular', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final rolls = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: DiceRollerDock(
              lastRoll: null,
              rolling: false,
              onRoll: rolls.add,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    await tester.tap(find.text('d20'));
    await tester.pump();
    expect(rolls, contains('d20'));

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(-240, 0),
    );
    await tester.pump();
    expect(find.text('d100'), findsOneWidget);
    await tester.tap(find.text('d100'));
    await tester.pump();
    expect(rolls, contains('d100'));
    expect(tester.takeException(), isNull);
  });
}
