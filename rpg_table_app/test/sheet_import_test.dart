import 'package:flutter_test/flutter_test.dart';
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
