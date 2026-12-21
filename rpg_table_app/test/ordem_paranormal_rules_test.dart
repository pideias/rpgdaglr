import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/ordem_paranormal_rules.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('progressão Ordem Paranormal', () {
    test('converte nível 1–20 em NEX 5%–100%', () {
      expect(OrdemCharacterBuild.levelToNex(1), 5);
      expect(OrdemCharacterBuild.levelToNex(10), 50);
      expect(OrdemCharacterBuild.levelToNex(20), 100);
      expect(OrdemCharacterBuild.levelForNex(5), 1);
      expect(OrdemCharacterBuild.levelForNex(99), 20);
    });

    test('libera círculos nos marcos do livro', () {
      expect(OrdemParanormalRules.circleAt(5), 1);
      expect(OrdemParanormalRules.circleAt(24), 1);
      expect(OrdemParanormalRules.circleAt(25), 2);
      expect(OrdemParanormalRules.circleAt(55), 3);
      expect(OrdemParanormalRules.circleAt(85), 4);
      expect(OrdemParanormalRules.circleAt(100), 4);
    });

    test('calcula recursos iniciais e crescimento por NEX', () {
      final occultist = OrdemCharacterBuild(className: 'Ocultista');
      expect(occultist.maxPv, 13);
      expect(occultist.maxPe, 5);
      expect(occultist.maxSan, 20);
      expect(occultist.ritualDifficulty, 12);

      occultist.nex = 10;
      expect(occultist.maxPv, 16);
      expect(occultist.maxPe, 10);
      expect(occultist.maxSan, 25);
      expect(occultist.perTurnPeLimit, 2);
    });

    test('Sobrevivente progride por estágios sem NEX nem patente', () {
      final survivor = OrdemCharacterBuild(
        className: 'Sobrevivente',
        progressionMode: OrdemProgressionMode.level,
        level: 2,
        trailName: 'Durão',
      );

      expect(survivor.effectiveNex, 0);
      expect(survivor.maxPv, 15);
      expect(survivor.maxPe, 4);
      expect(survivor.maxSan, 10);
      expect(survivor.perTurnPeLimit, 1);
      expect(survivor.itemLimit('I'), 1);
      expect(survivor.itemLimit('II'), 0);
      expect(survivor.unlockedClassFeatures.map((entry) => entry.value), [
        'Empenho',
      ]);
      expect(survivor.unlockedTrailAbilities.map((entry) => entry.value), [
        'Durão',
      ]);

      survivor.level = 3;
      expect(survivor.maxPv, 19);
      expect(survivor.maxPe, 5);
      expect(survivor.maxSan, 12);
      expect(survivor.unlockedClassFeatures.map((entry) => entry.value), [
        'Empenho',
        'Aumento de atributo',
      ]);
      final restored = OrdemCharacterBuild.fromJson(survivor.toJson());
      expect(restored.className, 'Sobrevivente');
      expect(restored.level, 3);
      expect(restored.effectiveNex, 0);
    });

    test('trilha Esotérico libera um ritual no estágio 4', () {
      final survivor = OrdemCharacterBuild(
        className: 'Sobrevivente',
        progressionMode: OrdemProgressionMode.level,
        level: 4,
        trailName: 'Esotérico',
      );

      expect(survivor.maximumRitualCircle, 1);
      expect(survivor.ritualCapacity, 1);
      expect(survivor.itemLimit('I'), 1);
      expect(
        survivor.ritualIsUnlocked(
          const OrdemRitualDefinition(
            name: 'Ritual de teste',
            circle: 1,
            element: 'Conhecimento',
            execution: 'padrão',
            range: 'curto',
            target: '1 ser',
            duration: 'cena',
            resistance: 'Vontade',
            summary: 'Teste',
          ),
        ),
        isTrue,
      );
    });

    test('patente libera limites oficiais de itens por categoria', () {
      expect(OrdemParanormalRules.patentAt(0).name, 'Recruta');
      expect(OrdemParanormalRules.patentAt(20).name, 'Operador');
      expect(OrdemParanormalRules.patentAt(50).name, 'Agente Especial');
      expect(OrdemParanormalRules.patentAt(100).itemLimits['IV'], 1);
      expect(OrdemParanormalRules.patentAt(200).itemLimits['IV'], 2);
    });

    test('inventário personalizado conta categoria e espaços', () {
      final build = OrdemCharacterBuild(
        customItems: [
          {'name': 'Kit de campo', 'category': 'I', 'quantity': 1, 'slots': 2},
        ],
      );

      expect(build.categoryUsage('I'), 1);
      expect(build.inventorySlotsUsed, 2);
      expect(build.itemLimit('I'), 2);
    });

    test('perícia mantém bônus, treino e outros em campos separados', () {
      final build = OrdemCharacterBuild(
        skillTraining: {'Acrobacia': 5},
        skillBonus: {'Acrobacia': '+2'},
        skillOther: {'Acrobacia': '1d4'},
        movement: '6 m',
        resistances: 'Morte 5',
      );
      final restored = OrdemCharacterBuild.fromJson(build.toJson());

      expect(restored.skillTraining['Acrobacia'], 5);
      expect(restored.skillBonus['Acrobacia'], '+2');
      expect(restored.skillOther['Acrobacia'], '1d4');
      expect(restored.movement, '6 m');
      expect(restored.resistances, 'Morte 5');
    });

    test('origem aplica automaticamente as perícias de origem confirmadas', () {
      final build = OrdemCharacterBuild();
      build.selectOrigin('Acadêmico');

      expect(build.skillTraining['Ciências'], 5);
      expect(build.skillTraining['Investigação'], 5);
      expect(build.originGrantedSkills, ['Ciências', 'Investigação']);
    });

    test(
      'Versatilidade pode registrar a primeira habilidade de outra trilha',
      () {
        final build = OrdemCharacterBuild(
          progressionMode: OrdemProgressionMode.level,
          level: 10,
          className: 'Combatente',
          versatilityTrailKey: 'Ocultista::Conduíte',
        );
        final restored = OrdemCharacterBuild.fromJson(build.toJson());

        expect(restored.versatilityUnlocked, isTrue);
        expect(restored.versatilitySummary, contains('Ampliar Ritual'));
      },
    );

    test(
      'origem aplica as perícias treinadas conhecidas e as troca ao mudar',
      () {
        final build = OrdemCharacterBuild();
        build.selectOrigin('Acadêmico');
        expect(build.skillTraining['Ciências'], 5);
        expect(build.skillTraining['Investigação'], 5);

        build.selectOrigin('Atleta');
        expect(build.skillTraining['Ciências'], 0);
        expect(build.skillTraining['Investigação'], 0);
        expect(build.skillTraining['Acrobacia'], 5);
        expect(build.skillTraining['Atletismo'], 5);
      },
    );

    test('proteção equipada afeta Defesa e consome categoria e carga', () {
      final build = OrdemCharacterBuild(selectedProtections: ['Proteção Leve']);

      expect(build.protectionDefense, 5);
      expect(build.baseDefense, 16);
      expect(build.categoryUsage('I'), 1);
      expect(build.inventorySlotsUsed, 2);
      expect(build.itemLimit('II'), 0);
    });

    test('catálogo geral considera categoria e espaços de carga', () {
      final build = OrdemCharacterBuild(
        selectedCoreItems: ['Kit de perícia'],
        selectedWeapons: ['Faca'],
        selectedProtections: ['Proteção Leve'],
      );

      expect(build.categoryUsage('0'), 2);
      expect(build.categoryUsage('I'), 1);
      expect(build.inventorySlotsUsed, 4);
    });
  });

  group('catálogo e requisitos', () {
    test('carrega o catálogo base de rituais com campos de ficha', () async {
      final rituals = await OrdemParanormalRules.loadCoreRituals();
      expect(rituals.length, greaterThanOrEqualTo(80));

      final electrocution = rituals.firstWhere(
        (ritual) => ritual.name == 'Eletrocussão',
      );
      expect(electrocution.circle, 1);
      expect(electrocution.execution, 'padrão');
      expect(electrocution.range, 'curto');
      expect(electrocution.target, '1 ser ou objeto');
      expect(electrocution.summary, isNotEmpty);
    });

    test('ritual de círculo fica bloqueado até o NEX necessário', () async {
      final rituals = await OrdemParanormalRules.loadCoreRituals();
      final build = OrdemCharacterBuild(
        className: 'Ocultista',
        trailName: 'Conduíte',
      );
      final secondCircle = rituals.firstWhere(
        (ritual) => ritual.name == 'Aprimorar Mente',
      );

      expect(build.ritualIsUnlocked(secondCircle), isFalse);
      build.nex = 25;
      expect(build.ritualIsUnlocked(secondCircle), isTrue);
    });

    test('rituais de Medo exigem a trilha que os concede em NEX 99%', () async {
      final rituals = await OrdemParanormalRules.loadCoreRituals();
      final channelFear = rituals.firstWhere(
        (ritual) => ritual.name == 'Canalizar o Medo',
      );
      final tangibleFear = rituals.firstWhere(
        (ritual) => ritual.name == 'Medo Tangível',
      );
      final build = OrdemCharacterBuild(
        className: 'Ocultista',
        trailName: 'Conduíte',
        nex: 99,
      );

      expect(build.ritualIsUnlocked(channelFear), isTrue);
      expect(build.ritualIsUnlocked(tangibleFear), isFalse);
      build.trailName = 'Flagelador';
      expect(build.ritualIsUnlocked(tangibleFear), isTrue);
    });

    test('origens de Sobrevivendo ao Horror incluem perícias e poderes', () {
      expect(
        OrdemParanormalRules.originTrainedSkills['Amigo dos Animais'],
        'Adestramento e Percepção',
      );
      expect(
        OrdemParanormalRules.originPowers['Repórter Investigativo'],
        'Encontrar a Verdade',
      );
    });
  });
}
