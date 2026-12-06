import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/map_editor_models.dart';

void main() {
  group('MapEditorProject', () {
    test('preserva configuração de fog e rotação dos elementos no JSON', () {
      const project = MapEditorProject(
        id: 'mapa-1',
        name: 'Ruínas',
        elements: [
          MapEditorElement(
            id: 'mesa-1',
            kind: 'furniture',
            name: 'Mesa',
            x: .4,
            y: .6,
            scale: 1.4,
            rotation: 45,
          ),
        ],
        roads: [],
        fogEnabled: true,
        fogOpacity: .7,
        visionRadius: .2,
      );

      final decoded = MapEditorProject.fromJson(project.toJson());
      expect(decoded.fogEnabled, isTrue);
      expect(decoded.fogOpacity, .7);
      expect(decoded.visionRadius, .2);
      expect(decoded.elements.single.rotation, 45);
      expect(decoded.elements.single.kind, 'furniture');
      expect(decoded.elements.single.copyWith(name: 'Mesa grande').name, 'Mesa grande');
    });

    test('carrega mapas antigos sem fog nem rotação', () {
      final project = MapEditorProject.fromJson({
        'id': 'mapa-antigo',
        'name': 'Mapa antigo',
        'elements': [
          {
            'id': 'porta',
            'kind': 'door',
            'name': 'Porta',
            'x': .5,
            'y': .5,
            'scale': 1,
          },
        ],
        'roads': [],
      });

      expect(project.fogEnabled, isFalse);
      expect(project.elements.single.rotation, 0);
    });
  });
}
