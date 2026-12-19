import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/main.dart';

void main() {
  group('posições de token por cenário', () {
    GameCharacter character() => GameCharacter({
      'id': 'aria',
      'name': 'Aria',
      'player': 'Nina',
      'className': 'Ladina',
      'system': 'Ordem Paranormal',
      'kind': 'character',
      'level': 4,
      'hp': 24,
      'maxHp': 30,
      'x': 20,
      'y': 35,
      'color': '#D6A66A',
      'visibleOnBoard': true,
      'sheetFields': <String, String>{},
    });

    test('cada cenário guarda posição sem alterar a posição padrão', () {
      final token = character();

      token.setScenePlacement('scenario:caverna', x: 70, y: 62);
      token.setScenePlacement('scenario:castelo', x: 30, y: 18);

      expect(token.xForScene('default'), 20);
      expect(token.yForScene('default'), 35);
      expect(token.xForScene('scenario:caverna'), 70);
      expect(token.yForScene('scenario:caverna'), 62);
      expect(token.xForScene('scenario:castelo'), 30);
      expect(token.yForScene('scenario:castelo'), 18);
    });

    test('visibilidade pode ser diferente em cada cenário', () {
      final token = character();

      token.setScenePlacement(
        'scenario:caverna',
        x: 70,
        y: 62,
        isVisible: false,
      );
      token.setScenePlacement(
        'scenario:castelo',
        x: 30,
        y: 18,
        isVisible: true,
      );

      expect(token.isVisibleInScene('default'), isTrue);
      expect(token.isVisibleInScene('scenario:caverna'), isFalse);
      expect(token.isVisibleInScene('scenario:castelo'), isTrue);
    });

    test('cena nova usa a posição padrão mas começa sem tokens visíveis', () {
      final token = character();

      token.setScenePlacement('scenario:caverna', x: 70, y: 62);

      expect(token.xForScene('scenario:ruínas'), 20);
      expect(token.yForScene('scenario:ruínas'), 35);
      expect(token.isVisibleInScene('scenario:ruínas'), isFalse);
    });
  });
}
