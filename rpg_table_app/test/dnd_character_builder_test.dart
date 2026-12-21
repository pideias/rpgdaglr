import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/dnd_character_builder.dart';

void main() {
  testWidgets('construtor D&D calcula proficiência, CA e perícias', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1500, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: DndCharacterBuilderScreen(
          characterName: 'Aria',
          playerName: 'Kaio',
          initialBuild: {
            'className': 'Guerreira',
            'subclass': 'Campeã',
            'species': 'Humana',
            'level': 5,
            'armorClass': 16,
            'currentHp': 44,
            'maxHp': 44,
            'abilities': {
              'str': 18,
              'dex': 14,
              'con': 16,
              'int': 10,
              'wis': 12,
              'cha': 8,
            },
            'skillProficiencies': {'Atletismo': true},
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('HomeDice  /  D&D 5e'), findsOneWidget);
    expect(find.textContaining('NÍVEL · 5'), findsOneWidget);
    expect(find.textContaining('PROF · +3'), findsOneWidget);
    expect(find.byKey(const ValueKey('dnd-token-picker')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('dnd-ability-node-str')));
    await tester.pumpAndSettle();
    expect(find.text('Força'), findsWidgets);
    expect(find.byType(Slider), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('dnd-tab-skills')));
    await tester.pumpAndSettle();
    expect(find.text('Perícias e resistências'), findsOneWidget);
    expect(find.textContaining('Atletismo'), findsWidgets);

    await tester.tap(find.textContaining('Atletismo').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Escalar'), findsOneWidget);
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();

    final save = find.byKey(const ValueKey('dnd-builder-save'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('construtor D&D compacto troca abas sem erro', (tester) async {
    tester.view.physicalSize = const Size(420, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: DndCharacterBuilderScreen(characterName: 'Bram')),
    );
    await tester.pumpAndSettle();
    for (final key in const [
      'dnd-tab-combat',
      'dnd-tab-skills',
      'dnd-tab-spells',
      'dnd-tab-inventory',
      'dnd-tab-description',
    ]) {
      final tab = find.byKey(ValueKey(key));
      await tester.ensureVisible(tab);
      await tester.tap(tab);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
