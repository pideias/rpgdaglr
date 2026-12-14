import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/map_editor_models.dart';
import 'package:rpg_table_app/map_editor_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('oferece recuperar um rascunho local recente', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final savedProject = MapEditorProject(
      id: 'mapa-recuperacao',
      name: 'Mapa salvo',
      elements: const [],
      roads: const [],
    );
    final recoveredProject = savedProject.copyWith(
      elements: const [
        MapEditorElement(
          id: 'tile-recuperado',
          kind: 'tile',
          name: 'Grama',
          assetId: 'builtin:rpgTile039.png',
          x: 500,
          y: 500,
          scale: .5,
        ),
      ],
    );
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'rpgdaglr.map-editor.local-projects',
      jsonEncode([savedProject.toJson()]),
    );
    await preferences.setString(
      'rpgdaglr.map-editor.recovery.local.mapa-recuperacao',
      jsonEncode({
        'savedAt': DateTime.now().toUtc().toIso8601String(),
        'project': recoveredProject.toJson(),
      }),
    );

    await tester.pumpWidget(MaterialApp(home: MapEditorScreen.standalone()));
    for (
      var attempt = 0;
      attempt < 30 && find.text('Rascunho recuperável').evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('Rascunho recuperável'), findsOneWidget);
    await tester.tap(find.text('Recuperar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    final stored = preferences.getString('rpgdaglr.map-editor.local-projects')!;
    expect(stored, contains('tile-recuperado'));
    expect(tester.takeException(), isNull);
  });
}
