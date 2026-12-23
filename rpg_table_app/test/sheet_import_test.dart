import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/legacy_character_builds.dart';
import 'package:rpg_table_app/sheet_import.dart';

void main() {
  group('SheetImporter', () {
    test('lê JSON em português e preserva campos que não conhece', () {
      final result = SheetImporter.parse('''
        {"ficha":{"nome":"Aria","jogador":"Nina","classe":"Ladina","nivel":4,"pv":"24/30","destreza":16}}
      ''');

      expect(result.name, 'Aria');
      expect(result.player, 'Nina');
      expect(result.className, 'Ladina');
      expect(result.level, 4);
      expect(result.hp, 24);
      expect(result.maxHp, 30);
      expect(result.fields['destreza'], '16');
    });

    test('lê CSV delimitado por ponto e vírgula com texto entre aspas', () {
      final result = SheetImporter.parse(
        'Nome;Jogador;Classe;Nível;PV;PV máximo;Força\n"Ana, a Brava";João;Bárbara;3;12;20;16',
      );

      expect(result.name, 'Ana, a Brava');
      expect(result.className, 'Bárbara');
      expect(result.level, 3);
      expect(result.hp, 12);
      expect(result.maxHp, 20);
      expect(result.fields['Força'], '16');
    });

    test('preserva itens e estruturas aninhadas de inventário do JSON', () {
      final result = SheetImporter.parse('''
        {
          "personagem": {
            "nome": "Mara",
            "inventario": [
              {"nome": "Poção de cura", "quantidade": 2},
              {"nome": "Adaga", "equipado": true}
            ]
          }
        }
      ''');

      expect(result.fields['inventario'], contains('Poção de cura'));
      expect(result.fields['inventario'], contains('"quantidade":2'));
      expect(result.fields['inventario'], contains('"equipado":true'));
    });

    test('preserva token e sistema da ficha exportada pelo criador local', () {
      final result = SheetImporter.parse('''
        {
          "name": "Elyra",
          "player": "Kaio",
          "className": "Maga",
          "level": 3,
          "hp": 18,
          "maxHp": 22,
          "system": "D&D 5e",
          "tokenImage": "iVBORw0KGgo="
        }
      ''');

      expect(result.name, 'Elyra');
      expect(result.system, 'D&D 5e');
      expect(result.tokenImage, 'iVBORw0KGgo=');
      expect(result.fields, isEmpty);
    });

    test('importa wrapper de conta HomeDice e mantém o build estruturado do Marcos', () {
      final buildJson = '''
          {
            "className": "Combatente/conjurador",
            "nex": 10,
            "level": 1,
            "currentPv": 26,
            "currentPe": 12,
            "currentSan": 18,
            "attributes": {
              "forca": 1,
              "agilidade": 2,
              "intelecto": 3,
              "presenca": 2,
              "vigor": 1
            },
            "selectedPowers": ["Empenho", "Rato de Computador"],
            "customAbilities": [
              {
                "name": "Atraído pelo Outro Lado",
                "description": "Habilidade personalizada do Marcos."
              }
            ]
          }
        ''';
      final imported = SheetImporter.parse('''
          {
            "name": "marcos (25)",
            "player": "kaio",
            "className": "Combatente/conjurador",
            "level": 1,
            "hp": 26,
            "maxHp": 26,
            "system": "Ordem Paranormal",
            "sheetFields": {
              "homedice.ordem.character.v1": ${jsonEncode(buildJson)},
              "Sanidade": "18/18",
              "PE": "12/12"
            }
          }
        ''');

      expect(imported.name, 'marcos (25)');
      expect(imported.system, 'Ordem Paranormal');
      final build = readOrdemBuildMap(
        Map<String, dynamic>.from(imported.fields),
        force: true,
        fallbackClassName: imported.className,
        fallbackLevel: imported.level,
        fallbackHp: imported.hp,
      );

      expect(build, isNotNull);
      expect(build!['currentPv'], 26);
      expect(build['currentPe'], 12);
      expect(build['currentSan'], 18);
      expect(build['selectedPowers'], contains('Empenho'));
      expect(build['selectedPowers'], contains('Rato de Computador'));
      expect(
        (build['customAbilities'] as List).single['name'],
        'Atraído pelo Outro Lado',
      );
    });

    test('importa poderes em lista JSON no formato legado do Marcos', () {
      final imported = SheetImporter.parse('''
        {
          "name": "marcos (25)",
          "system": "Ordem Paranormal",
          "className": "Combatente/conjurador",
          "nex": "10%",
          "powers": [
            {
              "name": "0% Poder de Origem: Motor de Busca",
              "description": "Descrição do poder de origem."
            },
            {
              "name": "Estágio 1: Empenho",
              "description": "Descrição do poder."
            },
            {
              "name": "Poder Paranormal: Encarar a Morte",
              "description": "Descrição paranormal."
            }
          ]
        }
      ''');
      final build = readOrdemBuildMap(
        Map<String, dynamic>.from(imported.fields),
        force: true,
        fallbackClassName: imported.className,
        fallbackLevel: imported.level,
        fallbackHp: imported.hp,
      );

      expect(build, isNotNull);
      expect(build!['description']['originPower'], 'Motor de Busca');
      expect(build['selectedPowers'], contains('Empenho'));
      expect(build['selectedParanormalPowers'], contains('Encarar a Morte'));
    });

    test('converte a forma plana do export real do Marcos para ficha rica', () {
      final imported = SheetImporter.parse('''
        {
          "name": "marcos (25)",
          "player": "kaio",
          "className": "Combatente/conjurador",
          "statsClass": "Especialista",
          "level": 1,
          "hp": 26,
          "maxHp": 26,
          "cris.source": "C.R.I.S.",
          "cris.agentId": "fixture-marcos",
          "nex": "10%",
          "currentPv": "26",
          "currentPe": "12",
          "maxPe": "12",
          "currentSan": "18",
          "maxSan": "18",
          "attributes.str": "1",
          "attributes.dex": "2",
          "attributes.int": "3",
          "attributes.pre": "2",
          "attributes.con": "1",
          "powers[0].name": "0% Poder de Origem: Motor de Busca",
          "powers[0].description": "Descrição da origem.",
          "powers[1].name": "Estágio 1: Empenho",
          "powers[1].description": "Descrição do poder.",
          "powers[2].name": "Estágio 5: Rato de Computador",
          "powers[2].description": "Descrição de Tecnologia.",
          "powers[3].name": "Poder Paranormal: Encarar a Morte",
          "powers[3].description": "Descrição paranormal.",
          "powers[4].name": "NEX 10% ATRAIDO PELO OUTRO LADO",
          "powers[4].description": "Descrição personalizada."
        }
      ''');
      final build = readOrdemBuildMap(
        Map<String, dynamic>.from(imported.fields),
        force: true,
        fallbackClassName: imported.className,
        fallbackLevel: imported.level,
        fallbackHp: imported.hp,
      );

      expect(imported.system, 'Ordem Paranormal');
      expect(
        imported.fields['powers[0].name'],
        '0% Poder de Origem: Motor de Busca',
      );
      expect(build, isNotNull);
      expect(build!['className'], 'Especialista');
      expect(build['nex'], 10);
      expect(build['currentPv'], 26);
      expect(build['currentPe'], 12);
      expect(build['currentSan'], 18);
      expect(build['description']['originPower'], 'Motor de Busca');
      expect(build['selectedPowers'], contains('Empenho'));
      expect(build['selectedPowers'], contains('Rato de Computador'));
      expect(build['selectedParanormalPowers'], contains('Encarar a Morte'));
      expect(
        build['description']['classAbilities'],
        contains('ATRAIDO PELO OUTRO LADO'),
      );
    });

    test('importa XML genérico e conserva atributos desconhecidos', () {
      final result = SheetImporter.parse('''
        <Character>
          <Name>Aria</Name>
          <Player>Nina</Player>
          <Class>Maga</Class>
          <Level>4</Level>
          <HitPoints><Current>24</Current><Maximum>30</Maximum></HitPoints>
          <System>Fantasy RPG</System>
          <Attributes><Destreza>16</Destreza><Origem>Oráculo</Origem></Attributes>
        </Character>
      ''');

      expect(result.name, 'Aria');
      expect(result.player, 'Nina');
      expect(result.className, 'Maga');
      expect(result.level, 4);
      expect(result.hp, 24);
      expect(result.maxHp, 30);
      expect(result.system, 'Fantasy RPG');
      expect(result.fields['Character.Attributes.Destreza'], '16');
    });

    test('reconhece HP e nível em JSON exportado pelo Foundry', () {
      final result = SheetImporter.parse('''
        {
          "name": "Kara",
          "type": "character",
          "system": {
            "details": {"level": 2, "class": "Guerreira"},
            "attributes": {"hp": {"value": 12, "max": 18}},
            "abilities": {"str": {"value": 14}}
          }
        }
      ''');

      expect(result.name, 'Kara');
      expect(result.className, 'Guerreira');
      expect(result.level, 2);
      expect(result.hp, 12);
      expect(result.maxHp, 18);
      expect(result.fields, contains('system.abilities.str.value'));
    });

    test('reconhece exportação JSON do Pathbuilder 2e', () {
      final result = SheetImporter.parse('''
        {
          "success": true,
          "build": {
            "name": "Glimpse",
            "class": "Gunslinger",
            "level": 12,
            "ancestry": "Goblin",
            "proficiencies": {"perception": 6},
            "feats": [["Fleet", null, "General Feat", 3]]
          }
        }
      ''');

      expect(result.name, 'Glimpse');
      expect(result.className, 'Gunslinger');
      expect(result.level, 12);
      expect(result.system, 'Pathfinder 2e');
      expect(result.fields.keys, contains('build.ancestry'));
      expect(result.fields.keys, contains('build.feats'));
    });

    test('lê estado básico de um arquivo Open Character Format', () {
      final result = SheetImporter.parse('''
        {
          "specVersion": "0.4.1",
          "id": "test-character",
          "packs": [{"id":"mothership-1e","version":"0.3.1"}],
          "values": {
            "mothership-1e:identity.name": "Nara",
            "mothership-1e:hp.current": 8,
            "mothership-1e:hp.max": 10
          }
        }
      ''');

      expect(result.name, 'Nara');
      expect(result.hp, 8);
      expect(result.maxHp, 10);
      expect(result.system, 'Mothership');
    });
  });
}
