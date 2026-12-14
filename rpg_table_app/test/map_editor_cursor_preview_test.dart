import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/map_editor_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('exibe preview de pincel e prop sob o cursor', (tester) async {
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

    final canvas = tester.getRect(
      find.byKey(const ValueKey('map-canvas-gestures')),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: canvas.center);
    await mouse.moveTo(canvas.center + const Offset(40, 30));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('map-tool-cursor-preview')),
      findsOneWidget,
    );

    await tester.tap(find.text('Props'));
    await tester.pump();
    await tester.tap(find.text('Árvore'));
    await tester.pump();
    await mouse.moveTo(canvas.center + const Offset(60, 45));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('map-tool-cursor-preview')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await mouse.removePointer();
  });
}
