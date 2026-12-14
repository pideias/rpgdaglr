import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/map_editor_models.dart';
import 'package:rpg_table_app/map_editor_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('clique após pan e zoom mantém coordenadas de mundo', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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

    await tester.tap(find.text('Mover mapa'));
    await tester.pump();
    var canvas = tester.getRect(
      find.byKey(const ValueKey('map-canvas-gestures')),
    );
    final pan = await tester.startGesture(canvas.center);
    await pan.moveBy(const Offset(36, 24));
    await tester.pump(const Duration(milliseconds: 16));
    await pan.up();
    await tester.pump();

    canvas = tester.getRect(find.byKey(const ValueKey('map-canvas-gestures')));
    tester.binding.handlePointerEvent(
      PointerScrollEvent(
        position: canvas.center,
        scrollDelta: const Offset(0, -120),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Props'));
    await tester.pump();
    await tester.tap(find.text('Árvore'));
    await tester.pump();
    canvas = tester.getRect(find.byKey(const ValueKey('map-canvas-gestures')));
    await tester.tapAt(canvas.center);
    await tester.pump(const Duration(milliseconds: 800));

    final raw = (await SharedPreferences.getInstance()).getString(
      'rpgdaglr.map-editor.local-projects',
    )!;
    final projects = (jsonDecode(raw) as List)
        .map(
          (item) =>
              MapEditorProject.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
    final prop = projects.first.elements.singleWhere(
      (element) => element.kind == 'asset',
    );
    expect(prop.x, closeTo(projects.first.worldWidth / 2, 1));
    expect(prop.y, closeTo(projects.first.worldHeight / 2, 1));
    expect(tester.takeException(), isNull);
  });
}
