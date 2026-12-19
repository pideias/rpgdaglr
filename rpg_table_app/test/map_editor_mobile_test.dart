import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/map_editor_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('editor de mapa mantém controles acessíveis no celular', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 780);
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

    expect(find.byKey(const ValueKey('map-canvas-gestures')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Mais ações do mapa'));
    await tester.pumpAndSettle();
    expect(find.text('Importar mapa'), findsOneWidget);
    expect(find.text('Exportar mapa'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
