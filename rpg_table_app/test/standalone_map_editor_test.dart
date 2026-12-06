import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('botão da home abre o editor local sem campanha', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(homeDiceThemeId: 1, onHomeDiceThemeChanged: (_) {}),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Editor de mapa'));
    await tester.pumpAndSettle();

    expect(find.text('Editor de mapa local'), findsOneWidget);
    expect(find.text('Usar na sessão'), findsNothing);
    expect(find.text('Selecionar'), findsOneWidget);
    expect(
      SharedPreferences.getInstance().then(
        (preferences) =>
            preferences.getString('rpgdaglr.map-editor.local-projects'),
      ),
      completion(contains('Mapa sem título')),
    );

    await tester.tapAt(const Offset(720, 650));
    await tester.pump(const Duration(milliseconds: 800));
    var stored = (await SharedPreferences.getInstance()).getString(
      'rpgdaglr.map-editor.local-projects',
    );
    expect(stored, contains('"kind":"tile"'));

    await tester.tap(find.text('Props'));
    await tester.pump();
    expect(find.text('Árvore'), findsOneWidget);
    expect(find.textContaining('Nenhum prop ainda'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
