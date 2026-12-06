import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/homedice_landing.dart';

void main() {
  testWidgets('HomeDice exibe os portais reais e troca o cristal selecionado', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var selectedThemeId = 1;
    var createPressed = false;
    var joinPressed = false;
    var mapEditorPressed = false;

    Widget buildPage() => MaterialApp(
      home: HomeDiceLandingPage(
        themeId: selectedThemeId,
        onThemeChanged: (id) => selectedThemeId = id,
        onOpenSettings: () {},
        onOpenAccount: () {},
        onCreateCampaign: () => createPressed = true,
        onJoinCampaign: () => joinPressed = true,
        onOpenSyndicate: () {},
        onOpenMapEditor: () => mapEditorPressed = true,
      ),
    );

    await tester.pumpWidget(buildPage());
    await tester.pumpAndSettle();

    expect(find.text('HOMEDICE'), findsOneWidget);
    expect(find.text('Minha conta HomeDice'), findsOneWidget);
    expect(find.text('Trono do Mestre'), findsOneWidget);
    expect(find.text('Entrar com convite'), findsOneWidget);
    expect(find.text('Editor de mapa'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Criar campanha · Mestre'));
    await tester.tap(find.text('Entrar como jogador'));
    await tester.tap(find.text('Editor de mapa'));
    expect(createPressed, isTrue);
    expect(joinPressed, isTrue);
    expect(mapEditorPressed, isTrue);

    await tester.tap(find.byTooltip('02 · Índigo Abissal'));
    await tester.pumpWidget(buildPage());
    await tester.pumpAndSettle();
    expect(selectedThemeId, 2);
    expect(find.text('02 · Índigo Abissal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
