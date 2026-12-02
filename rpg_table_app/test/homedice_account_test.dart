import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rpg_table_app/homedice_account_screen.dart';

void main() {
  testWidgets('a conta HomeDice abre no fluxo de entrar ou cadastrar', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: HomeDiceAccountScreen(
          apiBase: 'http://localhost:5080/api',
          themeId: 1,
          onAccess: (_) {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Entrar na HomeDice'), findsOneWidget);
    expect(find.text('E-mail'), findsOneWidget);
    expect(find.text('Primeira vez? Criar conta'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
