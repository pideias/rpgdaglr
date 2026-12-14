import 'dart:ui' show Offset, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/map_editor_models.dart';

void main() {
  group('MapEditorProject', () {
    test('converte tela e mundo nos dois sentidos em mapas retangulares', () {
      const project = MapEditorProject(
        id: 'mundo',
        name: 'Mundo',
        worldWidth: 1600,
        worldHeight: 900,
        elements: [],
        roads: [],
      );
      final transform = project.coordinateTransform(const Size(800, 600));
      const canvasPoint = Offset(200, 300);
      final worldPoint = transform.canvasToWorld(canvasPoint);

      expect(worldPoint, const Offset(400, 450));
      expect(transform.worldToCanvas(worldPoint), canvasPoint);
      expect(
        transform.canvasToWorld(const Offset(-10, 700)),
        const Offset(0, 900),
      );
    });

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
      expect(
        decoded.elements.single.copyWith(name: 'Mesa grande').name,
        'Mesa grande',
      );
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
            'x': .4,
            'y': .65,
            'scale': 1,
          },
        ],
        'roads': [
          {
            'id': 'parede',
            'points': [
              {'x': .2, 'y': .3},
              {'x': .8, 'y': .3},
            ],
          },
        ],
      });

      expect(project.fogEnabled, isFalse);
      expect(project.elements.single.rotation, 0);
      expect(project.worldWidth, 1000);
      expect(project.worldHeight, 1000);
      expect(project.elements.single.x, 400);
      expect(project.elements.single.y, 650);
      expect(project.roads.single.points.first.x, 200);
      expect(project.roads.single.points.first.y, 300);
      final saved = project.toJson();
      expect(saved['worldWidth'], 1000);
      expect(saved['schemaVersion'], MapEditorProject.currentSchemaVersion);
      expect(
        MapEditorProject.fromJson(saved).elements.single.x,
        project.elements.single.x,
      );
    });

    test('preserva coordenadas do mundo em mapas já migrados', () {
      final project = MapEditorProject.fromJson({
        'id': 'mapa-migrado',
        'name': 'Mapa migrado',
        'worldWidth': 1600,
        'worldHeight': 900,
        'elements': [
          {
            'id': 'porta',
            'kind': 'door',
            'name': 'Porta',
            'x': 800,
            'y': 450,
            'scale': 1,
          },
        ],
        'roads': [],
      });

      expect(project.worldWidth, 1600);
      expect(project.worldHeight, 900);
      expect(project.elements.single.x, 800);
      expect(project.elements.single.y, 450);
    });

    test('preserva e migra a semântica de paredes nos traços', () {
      final project = MapEditorProject.fromJson({
        'id': 'mapa-com-parede',
        'name': 'Mapa com parede',
        'schemaVersion': MapEditorProject.currentSchemaVersion,
        'worldWidth': 1000,
        'worldHeight': 1000,
        'elements': <Object>[],
        'roads': [
          {
            'id': 'parede-nova',
            'type': 'wall',
            'points': [
              {'x': 100, 'y': 100},
              {'x': 900, 'y': 100},
            ],
            'width': .012,
            'color': '#343434',
          },
        ],
      });
      final migrated = MapEditorRoad.fromJson({
        'id': 'parede-antiga',
        'points': [
          {'x': .1, 'y': .1},
          {'x': .9, 'y': .1},
        ],
        'width': .012,
        'color': '#343434',
      });

      expect(project.roads.single.type, 'wall');
      expect(
        MapEditorRoad.fromJson(project.roads.single.toJson()).type,
        'wall',
      );
      expect(migrated.type, 'wall');
      expect(migrated.points.first.x, .1);
    });

    test('faz round-trip do maior documento suportado', () {
      final project = MapEditorProject(
        id: 'mapa-grande',
        name: 'Mapa grande',
        elements: List.generate(
          MapEditorProject.maxElements,
          (index) => MapEditorElement(
            id: 'objeto-$index',
            kind: 'label',
            name: 'Rótulo $index',
            x: index.toDouble(),
            y: index.toDouble(),
            scale: 1,
          ),
        ),
        roads: List.generate(
          MapEditorProject.maxRoads,
          (index) => MapEditorRoad(
            id: 'traco-$index',
            points: const [MapEditorPoint(100, 100), MapEditorPoint(900, 900)],
            width: .01,
            color: '#343434',
          ),
        ),
      );
      final roundTrip = MapEditorProject.fromJson(project.toJson());

      expect(roundTrip.elements, hasLength(MapEditorProject.maxElements));
      expect(roundTrip.roads, hasLength(MapEditorProject.maxRoads));
    });

    test('recusa versões futuras sem alterar o documento recebido', () {
      final unsupported = {
        'id': 'mapa-futuro',
        'name': 'Mapa futuro',
        'schemaVersion': MapEditorProject.currentSchemaVersion + 1,
        'worldWidth': 1000,
        'worldHeight': 1000,
        'elements': <Object>[],
        'roads': <Object>[],
      };

      expect(
        () => MapEditorProject.fromJson(unsupported),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('arquivo original foi mantido'),
          ),
        ),
      );
      expect(
        unsupported['schemaVersion'],
        MapEditorProject.currentSchemaVersion + 1,
      );
    });
  });
}
