import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/map_editor_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('arrastar com o pincel pinta várias células', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: MapEditorScreen.standalone()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Água'));
    await tester.pump();
    final gesture = await tester.startGesture(const Offset(200, 500));
    for (var step = 0; step < 12; step++) {
      await gesture.moveBy(const Offset(25, 4));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 800));

    final stored = (await SharedPreferences.getInstance()).getString(
      'rpgdaglr.map-editor.local-projects',
    )!;
    final tiles = RegExp('"kind":"tile"').allMatches(stored).length;
    expect(tiles, greaterThan(3));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Desfazer'));
    await tester.pump(const Duration(milliseconds: 800));
    final undone = (await SharedPreferences.getInstance()).getString(
      'rpgdaglr.map-editor.local-projects',
    )!;
    expect(RegExp('"kind":"tile"').allMatches(undone), isEmpty);

    await tester.tap(find.byTooltip('Refazer'));
    await tester.pump(const Duration(milliseconds: 800));
    final redone = (await SharedPreferences.getInstance()).getString(
      'rpgdaglr.map-editor.local-projects',
    )!;
    expect(RegExp('"kind":"tile"').allMatches(redone).length, greaterThan(3));
  });
}
