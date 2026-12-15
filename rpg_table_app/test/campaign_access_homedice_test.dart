import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/campaign_access_screen.dart';

void main() {
  test('CampaignAccess lê o tempo jogado e mantém compatibilidade antiga', () {
    final access = CampaignAccess({
      'token': 'token',
      'campaignId': 'campanha',
      'campaignName': 'A Cripta',
      'inviteCode': 'ABC123',
      'participantId': 'participante',
      'displayName': 'Kaio',
      'role': 'Jogador',
      'members': 4,
      'playedSeconds': 7320,
    });
    final legacyAccess = CampaignAccess({
      'token': 'token',
      'campaignId': 'antiga',
      'campaignName': 'Campanha antiga',
      'inviteCode': 'ABC124',
      'participantId': 'participante',
      'displayName': 'Kaio',
      'role': 'Mestre',
      'members': 1,
    });

    expect(access.playedSeconds, 7320);
    expect(legacyAccess.playedSeconds, 0);
  });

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
