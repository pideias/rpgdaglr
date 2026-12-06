import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/map_3d_scene.dart';
import 'package:rpg_table_app/map_editor_models.dart';

void main() {
  const viewport = Size(900, 600);
  const mapSize = Size(640, 480);

  MapProjection projection([MapCamera? camera]) => MapProjection(
    camera: camera ?? MapCamera.initial(mapSize),
    viewport: viewport,
    mapSize: mapSize,
  );

  test('centro do mapa aparece no centro da tela', () {
    final point = projection().projectMap(const Offset(320, 240));
    expect(point, isNotNull);
    expect(point!.screen.dx, closeTo(viewport.width / 2, 1e-6));
    expect(point.screen.dy, closeTo(viewport.height / 2, 1e-6));
  });

  test('clique no chão volta para as coordenadas do mapa', () {
    final camera = MapCamera.initial(mapSize);
    for (final local in const [
      Offset(100, 120),
      Offset(320, 240),
      Offset(600, 400),
    ]) {
      final screen = projection(camera).projectMap(local)!.screen;
      final back = projection(camera).mapPointAt(screen);
      expect(back, isNotNull);
      expect(back!.dx, closeTo(local.dx, 1e-6));
      expect(back.dy, closeTo(local.dy, 1e-6));
    }
  });

  test('objetos mais próximos da câmera têm profundidade menor', () {
    final near = projection().projectMap(const Offset(320, 470))!;
    final far = projection().projectMap(const Offset(320, 10))!;
    expect(near.depth, lessThan(far.depth));
    expect(near.screen.dy, greaterThan(far.screen.dy));
  });

  test('girar e aproximar mudam a projeção', () {
    final camera = MapCamera.initial(mapSize);
    final orbited = camera.orbit(const Offset(120, 0));
    expect(orbited.yaw, isNot(camera.yaw));
    final zoomed = camera.zoom(.5, mapSize);
    expect(zoomed.distance, lessThan(camera.distance));
    final tilted = camera.orbit(const Offset(0, 10000));
    expect(tilted.pitch, MapCamera.maxPitch);
  });

  test('câmera nunca fica abaixo do chão', () {
    final camera = MapCamera.initial(mapSize).orbit(const Offset(0, -10000));
    expect(camera.pitch, MapCamera.minPitch);
  });

  testWidgets('cena 3D aceita um mapa com tiles e props', (tester) async {
    final project = MapEditorProject(
      id: 'teste',
      name: 'Teste',
      roads: const [],
      elements: const [
        MapEditorElement(
          id: 'tile',
          kind: 'tile',
          name: 'Grama',
          assetId: 'builtin:rpgTile039.png',
          x: .25,
          y: .25,
          scale: .5,
        ),
        MapEditorElement(
          id: 'tree',
          kind: 'asset',
          name: 'Árvore',
          assetId: 'builtin:props/kenney_tree_green.png',
          x: .6,
          y: .6,
          scale: 1,
        ),
      ],
    );
    MapCamera? camera = MapCamera.initial(mapSize);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: viewport.width,
            height: viewport.height,
            child: StatefulBuilder(
              builder: (context, setState) => MapScene3D(
                project: project,
                mapSize: mapSize,
                gridSize: 32,
                camera: camera!,
                onCameraChanged: (next) => setState(() => camera = next),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
