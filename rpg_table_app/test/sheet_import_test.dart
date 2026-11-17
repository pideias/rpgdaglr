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
  });
}
