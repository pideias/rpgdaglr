import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/ordem_character_builder.dart';

void main() {
  testWidgets('montador mostra a progressão e o catálogo de rituais', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: OrdemCharacterBuilderScreen(
          initialBuild: {
            'progressionMode': 'nex',
            'nex': 5,
            'className': 'Ocultista',
            'trailName': 'Conduíte',
            'selectedRituals': ['Eletrocussão'],
            'attributes': {
              'forca': 1,
              'agilidade': 1,
              'intelecto': 2,
              'presenca': 3,
              'vigor': 1,
            },
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('HomeDice  /  Ordem Paranormal'), findsOneWidget);
    expect(find.textContaining('PROGRESSÃO · NEX 5%'), findsOneWidget);
    expect(find.text('O que posso pegar agora?'), findsOneWidget);
    expect(find.textContaining('NEX 25%'), findsOneWidget);
    final acrobaticsBonus = find.byKey(const ValueKey('skill-bonus-Acrobacia'));
    expect(acrobaticsBonus, findsOneWidget);
    await tester.enterText(acrobaticsBonus, '3');
    final acrobaticsOther = find.byKey(const ValueKey('skill-other-Acrobacia'));
    await tester.enterText(acrobaticsOther, '1d4');
    final crimeInfo = find.byKey(const ValueKey('skill-info-Crime'));
    await tester.ensureVisible(crimeInfo);
    await tester.tap(crimeInfo);
    await tester.pumpAndSettle();
    expect(find.textContaining('Arrombar'), findsOneWidget);
    expect(find.text('Somente treinada'), findsOneWidget);
    await tester.tap(find.text('Voltar à lista'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ordem-tab-rituals')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ordem-tab-rituals')));
    await tester.pumpAndSettle();
    expect(find.text('Rituais'), findsWidgets);
    expect(find.byKey(const ValueKey('ritual-Eletrocussão')), findsOneWidget);
    await tester.tap(find.text('Selecionados (1)'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('selected-ritual-circle-1')),
      findsOneWidget,
    );
    expect(find.text('Eletrocussão'), findsWidgets);
    expect(find.textContaining('PV · 13/13'), findsOneWidget);
    expect(find.textContaining('PE · 7/7'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adiciona um item personalizado com categoria e descrição', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: OrdemCharacterBuilderScreen(
          initialBuild: {
            'className': 'Combatente',
            'trailName': 'Aniquilador',
            'origin': 'Acadêmico',
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('ordem-tab-inventory')));
    await tester.pumpAndSettle();
    final addItem = find.byKey(const ValueKey('add-custom-ordem-item'));
    await tester.ensureVisible(addItem);
    await tester.tap(addItem);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('custom-ordem-item-name')),
      'Medalhão da missão',
    );
    await tester.enterText(
      find.byKey(const ValueKey('custom-ordem-item-description')),
      'Lembrança feita pela equipe.',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Adicionar'));
    await tester.pumpAndSettle();

    expect(find.text('Medalhão da missão · Cat. 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sobrevivente mostra estágios, habilidades e NEX 0%', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: OrdemCharacterBuilderScreen(
          initialBuild: {
            'progressionMode': 'level',
            'level': 2,
            'nex': 0,
            'className': 'Sobrevivente',
            'trailName': 'Durão',
            'attributes': {
              'forca': 1,
              'agilidade': 1,
              'intelecto': 1,
              'presenca': 1,
              'vigor': 1,
            },
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('ordem-tab-abilities')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('PROGRESSÃO · Estágio 2 · NEX 0%'),
      findsOneWidget,
    );
    expect(find.textContaining('Estágio 2 · Durão'), findsOneWidget);
    expect(find.textContaining('NEX 0%'), findsWidgets);
    expect(find.text('Por NEX'), findsNothing);
    expect(find.textContaining('Empenho'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ficha compacta troca de seções sem erro', (tester) async {
    tester.view.physicalSize = const Size(800, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: OrdemCharacterBuilderScreen(
          initialBuild: {'className': 'Combatente', 'origin': 'Acadêmico'},
          characterName: 'Mara',
          playerName: 'Kaio',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ordem-tab-sheet')), findsOneWidget);
    expect(find.text('Classe, trilha e origem'), findsOneWidget);
    final characterName = find.byKey(const ValueKey('ordem-character-name'));
    final playerName = find.byKey(const ValueKey('ordem-player-name'));
    expect(tester.widget<TextField>(characterName).controller!.text, 'Mara');
    expect(tester.widget<TextField>(playerName).controller!.text, 'Kaio');
    expect(
      find.byKey(const ValueKey('ordem-token-image-picker')),
      findsOneWidget,
    );
    await tester.enterText(characterName, 'Mara Silva');
    expect(
      tester.widget<TextField>(characterName).controller!.text,
      'Mara Silva',
    );

    await tester.tap(find.byKey(const ValueKey('ordem-tab-inventory')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('add-custom-ordem-item')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guia converte os próximos limites para nível e NEX', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: OrdemCharacterBuilderScreen(
          initialBuild: {
            'progressionMode': 'level',
            'level': 5,
            'className': 'Ocultista',
            'trailName': 'Conduíte',
            'origin': 'Acadêmico',
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('PROGRESSÃO · Nível 5 · NEX 25%'),
      findsOneWidget,
    );
    expect(find.textContaining('NEX 30% · Nível 6'), findsOneWidget);
    expect(find.textContaining('NEX 35% · Nível 7'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Versatilidade explica e permite escolher trilha alternativa', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: OrdemCharacterBuilderScreen(
          initialBuild: {
            'progressionMode': 'level',
            'level': 10,
            'nex': 50,
            'className': 'Combatente',
            'trailName': 'Aniquilador',
            'origin': 'Acadêmico',
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('ordem-tab-abilities')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('versatility-choice-')), findsOneWidget);
    final versatilityChoice = find.byKey(const ValueKey('versatility-choice-'));
    for (var attempt = 0; attempt < 3; attempt++) {
      await tester.dragFrom(const Offset(1400, 1050), const Offset(0, -650));
      await tester.pumpAndSettle();
      if (tester.getTopLeft(versatilityChoice).dy < 1150) break;
    }
    await tester.tap(versatilityChoice);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ocultista · Conduíte — Ampliar Ritual'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Habilidade recebida: Ampliar Ritual'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('classe pesquisada sugere a trilha correspondente', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(home: OrdemCharacterBuilderScreen()));
    await tester.pumpAndSettle();

    final classField = find.byKey(const ValueKey('ordem-class-name'));
    await tester.tap(classField);
    await tester.enterText(classField, 'Ocu');
    await tester.pumpAndSettle();
    final occultistOption = find.byKey(
      const ValueKey('suggestion-Classe-Ocultista'),
    );
    expect(occultistOption, findsOneWidget);
    await tester.tap(occultistOption);
    await tester.pumpAndSettle();

    final trailField = find.byKey(const ValueKey('ordem-trail-name'));
    await tester.tap(trailField);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('suggestion-Trilha-Conduíte')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
