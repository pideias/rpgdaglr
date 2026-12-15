import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/main.dart' show ScenarioLibraryDialog;
import 'package:rpg_table_app/map_editor_models.dart';

void main() {
  testWidgets('importar cenário adiciona e ativa a cena na biblioteca', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var activationCalls = 0;
    const scenario = MapScenario(
      id: 'scenario-1',
      name: 'Ruínas antigas',
      assetId: 'asset-1',
      gridCellSize: 32,
      sizeBytes: 128,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => ScenarioLibraryDialog(
                    library: const MapScenarioLibrary(
                      scenarios: [],
                      activeScenarioId: null,
                    ),
                    assetBase: 'http://localhost:5080/assets',
                    assetHeaders: const {},
                    isMaster: true,
                    currentCellSize: 32,
                    columns: 20,
                    rows: 20,
                    onImport: () async => scenario,
                    onUse: (_) async {
                      activationCalls++;
                      return true;
                    },
                    onDelete: (_) async {},
                  ),
                ),
                child: const Text('Abrir cenários'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir cenários'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Importar Cenário'));
    await tester.pumpAndSettle();

    expect(activationCalls, 1);
    expect(find.text('Ruínas antigas'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(
      find.text('Cenário importado e aplicado ao tabuleiro.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
