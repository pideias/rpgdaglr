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

  testWidgets('selecionar Ordem Paranormal abre o montador guiado', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1280, 900);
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
    await tester.tap(
      find.byKey(const ValueKey('standalone-character-system-selector')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ordem Paranormal').last);
    await tester.pumpAndSettle();

    expect(find.text('HomeDice  /  Ordem Paranormal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('criador mostra resumo e montador guiado de D&D 5e', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1280, 900);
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

    expect(
      find.byKey(const ValueKey('dnd-character-build-summary')),
      findsOneWidget,
    );
    expect(
      find.text('Sua ficha guiada de D&D 5e ainda está vazia.'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('edit-dnd-character-build')),
      findsOneWidget,
    );
    expect(find.text('Atributos do sistema'), findsNothing);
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
    expect(
      find.byKey(const ValueKey('ordem-character-build-summary')),
      findsOneWidget,
    );
    expect(find.text('NEX 10%'), findsOneWidget);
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
    expect(find.text('Atualizar ficha'), findsOneWidget);
    expect(find.text('Cancelar edição'), findsOneWidget);
    final openBuilder = find.byKey(
      const ValueKey('edit-ordem-character-build'),
    );
    await tester.ensureVisible(openBuilder);
    await tester.tap(openBuilder);
    await tester.pumpAndSettle();
    final strengthNode = find.byKey(const ValueKey('attribute-node-forca'));
    await tester.ensureVisible(strengthNode);
    await tester.tap(strengthNode);
    await tester.pumpAndSettle();
    final strengthSliderFinder = find.byKey(
      const ValueKey('ordem-attribute-forca'),
    );
    final strengthSlider = tester.widget<Slider>(strengthSliderFinder);
    expect(strengthSlider.value, 1);
    expect(tester.takeException(), isNull);
  });
}
