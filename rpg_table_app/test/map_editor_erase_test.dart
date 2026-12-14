import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/map_editor_models.dart';
import 'package:rpg_table_app/map_editor_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('borracha remove objetos e traços com undo disponível', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final project = MapEditorProject(
      id: 'mapa-para-apagar',
      name: 'Mapa para apagar',
      elements: const [
        MapEditorElement(
          id: 'mesa',
          kind: 'furniture',
          name: 'Mesa',
          x: 133,
          y: 307,
          scale: 1,
        ),
      ],
      roads: const [
        MapEditorRoad(
          id: 'parede',
          type: 'wall',
          points: [MapEditorPoint(0, 307), MapEditorPoint(1000, 307)],
          width: .01,
          color: '#343434',
        ),
      ],
    );
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'rpgdaglr.map-editor.local-projects',
      jsonEncode([project.toJson()]),
    );

    await tester.pumpWidget(
      const MaterialApp(home: MapEditorScreen.standalone()),
    );
    for (
      var attempt = 0;
      attempt < 30 &&
          find.byKey(const ValueKey('map-canvas-gestures')).evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tester.tap(find.text('Borracha'));
    await tester.pump();
    expect(find.textContaining('Arraste sobre'), findsOneWidget);
    await tester.tapAt(const Offset(200, 500));
    await tester.pump();
    await tester.tapAt(const Offset(400, 500));
    await tester.pump(const Duration(milliseconds: 800));

    final saved =
        (jsonDecode(
              preferences.getString('rpgdaglr.map-editor.local-projects')!,
            ) as List)
            .map(
              (item) => MapEditorProject.fromJson(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .single;
    expect(saved.elements, isEmpty);
    expect(saved.roads, isEmpty);
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip('Desfazer'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });
}
