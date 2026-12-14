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
    var characterCreatorPressed = false;

    Widget buildPage() => MaterialApp(
      home: HomeDiceLandingPage(
        themeId: selectedThemeId,
        onThemeChanged: (id) => selectedThemeId = id,
        onOpenSettings: () {},
        onOpenAccount: () {},
        onCreateCampaign: () => createPressed = true,
        onJoinCampaign: () => joinPressed = true,
        onOpenCharacterCreator: () => characterCreatorPressed = true,
        onOpenSyndicate: () {},
      ),
    );

    await tester.pumpWidget(buildPage());
    await tester.pumpAndSettle();

    expect(find.text('HOMEDICE'), findsOneWidget);
    expect(find.text('Minha conta HomeDice'), findsOneWidget);
    expect(find.text('Trono do Mestre'), findsOneWidget);
    expect(find.text('Entrar com convite'), findsOneWidget);
    expect(find.text('Editor de mapa'), findsNothing);
    expect(find.text('Criar personagem'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Criar campanha · Mestre'));
    await tester.tap(find.text('Entrar como jogador'));
    await tester.tap(find.text('Criar personagem'));
    expect(createPressed, isTrue);
    expect(joinPressed, isTrue);
    expect(characterCreatorPressed, isTrue);

    await tester.tap(find.byTooltip('02 · Índigo Abissal'));
    await tester.pumpWidget(buildPage());
    await tester.pumpAndSettle();
    expect(selectedThemeId, 2);
    expect(find.text('02 · Índigo Abissal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
