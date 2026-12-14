import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rpg_table_app/standalone_character_creator.dart';

void main() {
  testWidgets('criador preservado oferece importação por link do C.R.I.S.', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: StandaloneCharacterCreatorScreen(
          apiBase: 'http://localhost:5080/api',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Criador de personagens'), findsOneWidget);
    expect(find.text('Importar ficha'), findsOneWidget);
    expect(find.text('Importar ficha pelo link'), findsOneWidget);
    expect(find.text('Importar JSON, CSV ou XML'), findsOneWidget);
    expect(find.text('Conta HomeDice'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ficha salva pode ser aberta no modo de edição', (tester) async {
    SharedPreferences.setMockInitialValues({
      'homedice.standalone-characters.v1': '''
        [
          {
            "id": "personagem-1",
            "clientId": "cliente-1",
            "name": "Lina",
            "player": "Kaio",
            "className": "Maga",
            "system": "Ordem Paranormal",
              "level": 4,
              "hp": 22,
              "maxHp": 30,
              "sheetFields": {
              "cris.source": "C.R.I.S.",
              "attributes.str.value": "1",
              "nex": "5%",
              "nexString": "10%",
              "currentPe": "10",
              "currentPd": "10",
              "maxPd": "10",
              "maxSan": "18",
              "inventory[0].name": "Poção de cura",
              "inventory[0].itemType": "misc",
              "inventory[0].slots": "1",
              "attacks[0].name": "Faca Tática",
              "attacks[0].damage": "1d6",
              "attacks[0].damageType": "Corte",
              "skills[0].name": "Acrobacia",
              "skills[0].attribute": "AGI",
              "skills[0].bonus": "5",
              "skills[0].trainingDegree": "0",
              "powers[0].name": "Motor de Busca",
              "powers[0].description": "<p>Substitui um teste por Tecnologia.</p>"
            }
          }
        ]
      ''',
    });
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: StandaloneCharacterCreatorScreen(
          apiBase: 'http://localhost:5080/api',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('edit-character-personagem-1')));
    await tester.pumpAndSettle();

    final nameField = tester.widget<TextField>(
      find.byKey(const ValueKey('standalone-character-name')),
    );
    expect(nameField.controller?.text, 'Lina');
    final strengthField = tester.widget<TextField>(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Força',
      ),
    );
    expect(strengthField.controller?.text, '1');
    expect(find.byKey(const ValueKey('cris-sheet-preview')), findsOneWidget);
    expect(find.text('PERÍCIAS · 1'), findsOneWidget);
    expect(find.text('Acrobacia'), findsOneWidget);
    expect(
      find.text('Atributo: Agilidade  ·  Bônus: 5  ·  Treinamento: 0'),
      findsOneWidget,
    );
    expect(find.text('COMBATE · 1'), findsOneWidget);
    expect(find.text('HABILIDADES · 1'), findsOneWidget);
    expect(find.text('INVENTÁRIO · 1'), findsOneWidget);
    expect(find.text('Poção de cura'), findsOneWidget);
    for (final entry in {
      'NEX': '10%',
      'Sanidade': '18',
      'PE': '10',
      'Defesa': '10/10',
    }.entries) {
      final field = tester.widget<TextField>(
        find.byWidgetPredicate(
          (widget) =>
              widget is TextField && widget.decoration?.labelText == entry.key,
        ),
      );
      expect(field.controller?.text, entry.value);
    }
    expect(find.text('Atualizar ficha'), findsOneWidget);
    expect(find.text('Cancelar edição'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
