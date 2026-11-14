import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rpg_table_app/main.dart';

void main() {
  testWidgets('exibe a tela inicial e as opções de entrada', (tester) async {
    await tester.pumpWidget(const RpgTableApp());
    expect(find.textContaining('Aventureiros'), findsOneWidget);
    expect(find.text('Criar campanha · Mestre'), findsOneWidget);
    expect(find.text('Entrar com convite · Jogador'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
