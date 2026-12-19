import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/main.dart'
    show
        CampaignParticipant,
        GameCharacter,
        ScenarioAssignmentSelection,
        ScenarioLibraryDialog;
import 'package:rpg_table_app/map_editor_models.dart';

void main() {
  test('biblioteca identifica a cena atribuída a cada jogador', () {
    final library = MapScenarioLibrary.fromJson({
      'scenarios': [],
      'activeScenarioId': 'school',
      'playerScenarioIds': {'player-1': 'school', 'player-2': 'prison'},
    });

    expect(library.activeScenarioId, 'school');
    expect(library.playerScenarioIds['player-1'], 'school');
    expect(library.playerScenarioIds['player-2'], 'prison');
  });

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
                    participants: const [
                      CampaignParticipant(
                        id: 'player-1',
                        displayName: 'Jogador 1',
                        role: 'Jogador',
                      ),
                    ],
                    characters: const [],
                    initialParticipantId: null,
                    onImport: () async => scenario,
                    onUse: (scenario, selection) async {
                      activationCalls++;
                      expect(selection.allPlayers, isTrue);
                      return true;
                    },
                    onViewAsChanged: (_) async => scenario.id,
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Todos os jogadores').last);
    await tester.pump();
    await tester.tap(find.text('Aplicar cenário'));
    await tester.pumpAndSettle();

    expect(activationCalls, 1);
    expect(find.text('Ruínas antigas'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.text('Mapa, jogadores e tokens atualizados.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('atribui um mapa só ao jogador escolhido', (tester) async {
    tester.view.physicalSize = const Size(700, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const scenario = MapScenario(
      id: 'scenario-prison',
      name: 'Prisão',
      assetId: 'asset-prison',
      gridCellSize: 32,
      sizeBytes: 128,
    );
    String? assignedParticipantId;
    String? viewedParticipantId;
    String? assignedCharacterId;
    final character = GameCharacter({
      'id': 'aria',
      'name': 'Aria',
      'player': 'Jogador 2',
      'className': 'Investigadora',
      'level': 1,
      'hp': 10,
      'maxHp': 10,
      'x': 20,
      'y': 35,
      'color': '#D6A66A',
    });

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
                      scenarios: [scenario],
                      activeScenarioId: null,
                    ),
                    assetBase: 'http://localhost:5080/assets',
                    assetHeaders: const {},
                    isMaster: true,
                    currentCellSize: 32,
                    columns: 20,
                    rows: 20,
                    participants: const [
                      CampaignParticipant(
                        id: 'player-2',
                        displayName: 'Jogador 2',
                        role: 'Jogador',
                      ),
                    ],
                    characters: [character],
                    initialParticipantId: null,
                    onImport: () async => null,
                    onUse: (selectedScenario, selection) async {
                      expect(selectedScenario.id, scenario.id);
                      assignedParticipantId = selection.participantIds.single;
                      assignedCharacterId = selection.characterIds.single;
                      return true;
                    },
                    onViewAsChanged: (participantId) async {
                      viewedParticipantId = participantId;
                      return scenario.id;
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
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jogador 2 · padrão').last);
    await tester.pumpAndSettle();

    expect(viewedParticipantId, 'player-2');
    await tester.tap(find.byTooltip('Trocar cenário'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Quem vai ver este cenário?'), findsOneWidget);
    await tester.tap(find.text('Aria'));
    await tester.pump();
    await tester.tap(find.text('Aplicar cenário'));
    await tester.pumpAndSettle();
    expect(assignedParticipantId, 'player-2');
    expect(assignedCharacterId, 'aria');
    expect(tester.takeException(), isNull);
  });
}
