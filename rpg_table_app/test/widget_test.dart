import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rpg_table_app/main.dart';

void main() {
  testWidgets('exibe estado de carregamento ao abrir a mesa', (tester) async {
    await tester.pumpWidget(const RpgTableApp());
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
