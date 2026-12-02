import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/addam_chat_dialog.dart';
import 'package:rpg_table_app/campaign_access_screen.dart';

void main() {
  testWidgets('Addam mostra o aviso de testes e bloqueia os controles', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final access = CampaignAccess({
      'token': 'campaign-token',
      'campaignId': 'campaign-id',
      'campaignName': 'Campanha de teste',
      'inviteCode': 'ABC12345',
      'participantId': 'participant-id',
      'displayName': 'Jogador',
      'role': 'Jogador',
      'members': 1,
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => unawaited(
                  showAddamChat(
                    context,
                    apiBase: 'http://localhost:5080/api',
                    access: access,
                    gameSystem: 'D&D 5e',
                    onCharacterCreated: () async {},
                  ),
                ),
                child: const Text('Abrir Addam'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir Addam'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Addam está desativado durante a fase de testes'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    expect(tester.takeException(), isNull);
  });
}
