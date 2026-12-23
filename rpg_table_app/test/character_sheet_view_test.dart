import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/character_sheet_view.dart';

Widget _wrap(CharacterSheetData data, {int initialTab = 0}) => MaterialApp(
  home: Scaffold(
    backgroundColor: const Color(0xFF090B12),
    body: Center(
      child: SizedBox(
        width: 860,
        child: CharacterSheetView(
          key: ValueKey(initialTab),
          data: data,
          initialTab: initialTab,
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('ficha de Ordem mostra abas, recursos e explicação de perícia', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final build = {
      'progressionMode': 'nex',
      'nex': 25,
      'className': 'Ocultista',
      'trailName': 'Conduíte',
      'origin': 'Acadêmico',
      'selectedPowers': ['Transcender'],
      'selectedParanormalPowers': ['Aprender Ritual'],
      'selectedRituals': ['Eletrocussão'],
      'attributes': {
        'forca': 1,
        'agilidade': 2,
        'intelecto': 3,
        'presenca': 2,
        'vigor': 1,
      },
      'skillTraining': {'Ocultismo': 10, 'Investigação': 5},
      'skillBonus': {'Ocultismo': '2'},
    };
    final sheetData = CharacterSheetData(
      name: 'Helena',
      player: 'Kaio',
      system: 'Ordem Paranormal',
      kindLabel: 'Personagem',
      className: 'Ocultista · Conduíte',
      level: 5,
      hp: 30,
      maxHp: 30,
      fields: {'homedice.ordem.character.v1': jsonEncode(build)},
    );
    await tester.pumpWidget(_wrap(sheetData));
    await tester.pumpAndSettle();

    expect(find.text('Helena'), findsOneWidget);
    expect(find.textContaining('NEX 25%'), findsOneWidget);
    expect(find.text('Ficha'), findsOneWidget);
    expect(find.text('Combate'), findsOneWidget);
    expect(find.text('Perícias'), findsOneWidget);
    expect(find.text('Rituais'), findsOneWidget);
    expect(find.text('RECURSOS'), findsWidgets);

    await tester.tap(find.text('Combate'));
    await tester.pumpAndSettle();
    expect(find.byType(CustomPaint), findsWidgets);

    await tester.tap(find.text('Perícias'));
    await tester.pumpAndSettle();
    expect(find.text('PERÍCIAS TREINADAS'), findsOneWidget);
    expect(find.textContaining('Ocultismo'), findsWidgets);
    await tester.tap(find.textContaining('Ocultismo').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Atributo-base: Intelecto'), findsOneWidget);
    expect(find.textContaining('Treino: +10'), findsWidgets);
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Habilidades'));
    await tester.pumpAndSettle();
    expect(find.text('Saber é Poder'), findsOneWidget);
    expect(find.text('Transcender'), findsWidgets);

    await tester.pumpWidget(_wrap(sheetData, initialTab: 8));
    await tester.pumpAndSettle();
    expect(find.text('Ampliar Ritual'), findsOneWidget);

    await tester.pumpWidget(_wrap(sheetData, initialTab: 10));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rituais').first);
    await tester.pumpAndSettle();
    expect(find.text('RITUAIS CONHECIDOS'), findsOneWidget);
    expect(find.text('1º círculo'), findsOneWidget);
    expect(find.text('Eletrocussão'), findsNothing);
    await tester.tap(find.text('1º círculo'));
    await tester.pumpAndSettle();
    expect(find.text('Eletrocussão'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ficha de D&D mostra atributos, perícias e descrição', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final build = {
      'className': 'Guerreira',
      'subclass': 'Campeã',
      'species': 'Humana',
      'background': 'Soldada',
      'level': 5,
      'armorClass': 17,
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
      'savingThrowProficiencies': {'str': true, 'con': true},
      'notes': {
        'features': 'Segundo fôlego',
        'spells': '',
        'equipment': 'Espada longa\nEscudo',
        'backstory': 'Veio das fronteiras do norte.',
      },
    };
    await tester.pumpWidget(
      _wrap(
        CharacterSheetData(
          name: 'Aria',
          player: 'Kaio',
          system: 'D&D 5e',
          kindLabel: 'Personagem',
          className: 'Guerreira · Campeã',
          level: 5,
          hp: 44,
          maxHp: 44,
          fields: {'homedice.dnd.character.v1': jsonEncode(build)},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Aria'), findsOneWidget);
    expect(find.textContaining('NÍVEL 5'), findsOneWidget);
    expect(find.textContaining('CA 17'), findsOneWidget);
    expect(find.textContaining('PROF +3'), findsOneWidget);

    await tester.tap(find.text('Perícias'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Atletismo'), findsWidgets);
    await tester.tap(find.textContaining('Atletismo').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Escalar, saltar'), findsOneWidget);
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('História').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('fronteiras do norte'), findsOneWidget);

    await tester.tap(find.text('Equipamento'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Espada longa'), findsOneWidget);
    expect(find.text('Ficha'), findsNothing);
    expect(find.text('Rituais'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ficha de Ordem mostra poderes manuais de origem e classe', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final build = {
      'className': 'Ocultista',
      'trailName': 'Conduíte',
      'origin': 'Origem da mesa',
      'nex': 25,
      'selectedPowers': ['Poder de classe da mesa'],
      'description': {
        'originPower': 'Poder de origem da mesa',
        'classAbilities': 'Habilidade manual da classe',
        'trailAbilities': 'Habilidade manual da trilha',
      },
    };
    final data = CharacterSheetData(
      name: 'Lina',
      player: '',
      system: 'Ordem Paranormal',
      kindLabel: 'Personagem',
      className: 'Ocultista · Conduíte',
      level: 5,
      hp: 20,
      maxHp: 20,
      fields: {'homedice.ordem.character.v1': jsonEncode(build)},
    );

    await tester.pumpWidget(_wrap(data, initialTab: 4));
    await tester.pumpAndSettle();
    expect(find.text('Poder de origem da mesa'), findsOneWidget);
    await tester.pumpWidget(_wrap(data, initialTab: 7));
    await tester.pumpAndSettle();
    expect(find.text('Poder de classe da mesa'), findsOneWidget);
    await tester.pumpWidget(_wrap(data, initialTab: 6));
    await tester.pumpAndSettle();
    expect(find.text('Habilidade manual da classe'), findsOneWidget);
    await tester.pumpWidget(_wrap(data, initialTab: 8));
    await tester.pumpAndSettle();
    expect(find.text('Habilidade manual da trilha'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('importação C.R.I.S. separa poderes e mostra descrições', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fields = <String, String>{
      'cris.source': 'C.R.I.S.',
      'className': 'Combatente/conjurador',
      'nex': '10%',
      'nexString': '10%',
      'attributes.str': '1',
      'attributes.dex': '2',
      'attributes.int': '3',
      'attributes.pre': '2',
      'attributes.con': '1',
      'powers[0].name': '0% Poder de Origem: Motor de Busca',
      'powers[0].description': '<p>Descrição do poder de origem.</p>',
      'powers[1].name': 'Estágio 1: Empenho',
      'powers[1].description': '<p>Descrição do poder de classe.</p>',
      'powers[2].name': '5% Habilidade de Combatente: Ataque Especial',
      'powers[2].description': '<p>Descrição da habilidade de classe.</p>',
      'powers[3].name': 'Poder Paranormal: Encarar a Morte',
      'powers[3].description': '<p>Descrição do poder paranormal.</p>',
      'powers[4].name': 'NEX 10% ATRAIDO PELO OUTRO LADO',
      'powers[4].description': '<p>Descrição da habilidade de NEX.</p>',
    };
    final data = CharacterSheetData(
      name: 'Marcos (25)',
      player: 'Kaio',
      system: 'Ordem Paranormal',
      kindLabel: 'Personagem',
      className: 'Combatente/conjurador',
      level: 1,
      hp: 26,
      maxHp: 26,
      fields: fields,
    );

    await tester.pumpWidget(_wrap(data));
    await tester.pumpAndSettle();
    expect(find.text('Descrição do poder de classe.'), findsOneWidget);
    expect(find.text('Descrição do poder paranormal.'), findsOneWidget);

    await tester.pumpWidget(_wrap(data, initialTab: 4));
    await tester.pumpAndSettle();
    expect(find.text('Motor de Busca'), findsOneWidget);
    expect(find.text('Descrição do poder de origem.'), findsOneWidget);

    await tester.pumpWidget(_wrap(data, initialTab: 7));
    await tester.pumpAndSettle();
    expect(find.text('Empenho'), findsOneWidget);
    expect(find.text('Descrição do poder de classe.'), findsOneWidget);

    await tester.pumpWidget(_wrap(data, initialTab: 6));
    await tester.pumpAndSettle();
    expect(find.text('Ataque Especial (NEX 5%)'), findsOneWidget);
    expect(find.text('Descrição da habilidade de classe.'), findsOneWidget);
    expect(find.text('ATRAIDO PELO OUTRO LADO (NEX 10%)'), findsOneWidget);
    expect(find.text('Descrição da habilidade de NEX.'), findsOneWidget);

    await tester.pumpWidget(_wrap(data, initialTab: 9));
    await tester.pumpAndSettle();
    expect(find.text('Encarar a Morte'), findsOneWidget);
    expect(find.text('Descrição do poder paranormal.'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('ficha de criatura separa perfil, defesas e ações', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        const CharacterSheetData(
          name: 'Hikikomori',
          player: '',
          system: 'Ordem Paranormal',
          kindLabel: 'Criatura',
          className: 'Energia · Médio',
          level: 20,
          hp: 35,
          maxHp: 35,
          fields: {
            'Tipo de ameaça': 'Criatura',
            'Elemento principal': 'Energia',
            'Tamanho': 'Médio',
            'VD': '20',
            'Defesa': '16',
            'Fortitude': '2d20+5',
            'PV': '35',
            'Resistências': 'Energia 5',
            'Vulnerabilidades': 'Conhecimento',
            'Características e ações': 'Casulo voltaico',
            'Ataques': 'Disparo infectado · 2d12 eletricidade',
            'Enigma do medo': 'Desativar os aparelhos que o cobrem.',
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Perfil'), findsOneWidget);
    expect(find.textContaining('Energia'), findsWidgets);
    await tester.tap(find.text('Defesas'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Fortitude'), findsOneWidget);
    await tester.tap(find.text('Ações'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Disparo infectado'), findsOneWidget);
    await tester.tap(find.text('Descrição'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Desativar os aparelhos'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ficha de sistema autoral organiza campos nas abas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        const CharacterSheetData(
          name: 'Nova',
          player: 'Kaio',
          system: 'Sistema autoral',
          kindLabel: 'Personagem',
          className: 'Exploradora',
          level: 3,
          hp: 12,
          maxHp: 15,
          fields: {
            'Força': '14',
            'Agilidade': '12',
            'Classe de Armadura': '13',
            'Iniciativa': '+2',
            'Ataques / dano': 'Adaga · 1d4+2',
            'Perícias': 'Sobrevivência · +4\nRastrear · +2',
            'Habilidades': 'Visão no escuro',
            'Inventário': 'Corda (15 m)\nTocha ×3',
            'Anotações': 'Cresceu nas montanhas.',
            'id': 'abc-123',
            'source': 'manual',
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nova'), findsOneWidget);
    expect(find.textContaining('FORÇA'), findsOneWidget);
    expect(find.textContaining('Classe de Armadura'), findsNothing);
    expect(find.text('abc-123'), findsNothing);

    await tester.tap(find.text('Combate'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Adaga'), findsOneWidget);

    await tester.tap(find.text('Perícias'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sobrevivência'), findsOneWidget);

    await tester.tap(find.text('Poderes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Visão no escuro'), findsOneWidget);

    await tester.tap(find.text('Itens'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Corda (15 m)'), findsOneWidget);

    await tester.tap(find.text('Anotações'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Cresceu nas montanhas'), findsOneWidget);
    expect(find.text('Ficha'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'fichas legadas de D&D e Ordem são convertidas para a visão rica',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrap(
          const CharacterSheetData(
            name: 'Bram',
            player: 'Kaio',
            system: 'D&D 5e',
            kindLabel: 'Personagem',
            className: 'Bárbaro',
            level: 3,
            hp: 32,
            maxHp: 32,
            fields: {
              'Classe de Armadura': '14',
              'Iniciativa': '2',
              'Força': '16',
              'Destreza': '14',
              'Constituição': '15',
              'Ataques / dano': 'Machado grande · 1d12+3',
              'Anotações': 'Veio das tribos do norte.',
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Resumo'), findsOneWidget);
      expect(find.text('Ações'), findsOneWidget);
      expect(find.text('História'), findsOneWidget);
      expect(find.textContaining('CA 14'), findsOneWidget);
      await tester.tap(find.text('Ações'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Machado grande'), findsOneWidget);
      await tester.tap(find.text('História').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('tribos do norte'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ficha legada de Ordem com campos C.R.I.S. abre rica no tabuleiro',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const legacyData = CharacterSheetData(
        name: 'Lina',
        player: 'Kaio',
        system: 'Ordem Paranormal',
        kindLabel: 'Personagem',
        className: 'Ocultista · Conduíte',
        level: 4,
        hp: 22,
        maxHp: 30,
        fields: {
          'attributes.str.value': '1',
          'nexString': '10%',
          'currentSan': '18',
          'maxSan': '24',
          'skills[0].name': 'Ocultismo',
          'skills[0].attribute': 'INT',
          'skills[0].bonus': '5',
          'powers[0].name': 'Motor de Busca',
          'powers[0].description': '<p>Substitui um teste por Tecnologia.</p>',
          'inventory[0].name': 'Poção de cura',
          'attacks[0].name': 'Faca Tática',
          'attacks[0].damage': '1d6',
          'description.history': 'Estudou o oculto.',
        },
      );
      await tester.pumpWidget(_wrap(legacyData));
      await tester.pumpAndSettle();

      expect(find.textContaining('NEX 10%'), findsWidgets);
      await tester.tap(find.text('Perícias'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ocultismo'), findsWidgets);
      await tester.tap(find.text('Habilidades'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Motor de Busca'), findsWidgets);
      await tester.pumpWidget(_wrap(legacyData, initialTab: 11));
      await tester.pumpAndSettle();
      expect(find.textContaining('Poção de cura'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('ficha C.R.I.S. sem classe ainda usa a ficha rica de Ordem', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const imported = CharacterSheetData(
      name: 'Agente sem classe',
      player: 'Kaio',
      system: 'Ordem Paranormal',
      kindLabel: 'Personagem',
      className: '',
      level: 1,
      hp: 10,
      maxHp: 10,
      fields: {'cris.source': 'C.R.I.S.', 'cris.agentId': 'public-agent'},
    );
    await tester.pumpWidget(_wrap(imported));
    await tester.pumpAndSettle();

    expect(find.text('ATRIBUTOS'), findsWidgets);
    expect(find.text('Rituais'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
