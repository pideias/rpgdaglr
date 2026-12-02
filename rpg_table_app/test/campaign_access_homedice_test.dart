import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/campaign_access_screen.dart';

void main() {
  testWidgets('acesso da campanha usa a identidade HomeDice', (tester) async {
    tester.view.physicalSize = const Size(1000, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: CampaignAccessScreen(
          apiBase: 'http://localhost:5080/api',
          initialIsMaster: true,
          themeId: 3,
          onAccess: (_) {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('ACESSO HOMEDICE'), findsOneWidget);
    expect(find.text('Crie ou retome uma campanha.'), findsOneWidget);
    expect(find.text('Criar campanha e entrar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
