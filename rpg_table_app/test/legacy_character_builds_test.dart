import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/legacy_character_builds.dart';

void main() {
  test(
    'C.R.I.S. preserva rituais e separa poderes pela categoria explícita',
    () {
      final build = readOrdemBuildMap({
        'cris.source': 'C.R.I.S.',
        'className': 'Combatente/conjurador',
        'nexString': '10%',
        'powers[0].name': '0% Poder de Origem: Motor de Busca',
        'powers[0].description': 'Descrição do poder de origem.',
        'powers[1].name': 'Estágio 1: Empenho',
        'powers[1].description': 'Descrição do poder de classe.',
        'powers[2].name': '5% Habilidade de Combatente: Ataque Especial',
        'powers[2].description': 'Descrição da habilidade de classe.',
        'powers[3].name': 'Poder Paranormal: Encarar a Morte',
        'powers[3].description': 'Descrição do poder paranormal.',
        'powers[4].name': 'NEX 10% ATRAIDO PELO OUTRO LADO',
        'powers[4].description': 'Descrição da habilidade de NEX.',
        'rituals[0].name': 'Consumir Manancial',
        'rituals[0].circle': '1',
        'rituals[0].element': 'Morte',
        'rituals[0].description': 'Descrição importada do ritual.',
      });

      expect(build, isNotNull);
      expect(build!['description']['originPower'], 'Motor de Busca');
      expect(
        build['description']['originPowerDescription'],
        'Descrição do poder de origem.',
      );
      expect(build['selectedPowers'], contains('Empenho'));
      expect(build['selectedParanormalPowers'], contains('Encarar a Morte'));
      expect(
        build['description']['classAbilities'],
        contains('Ataque Especial'),
      );
      expect(
        build['description']['classAbilities'],
        contains('ATRAIDO PELO OUTRO LADO'),
      );
      expect(
        build['customAbilities'].map((ability) => ability['description']),
        contains('Descrição do poder paranormal.'),
      );
      expect(build['selectedRituals'], ['Consumir Manancial']);
      expect(build['customRituals'], [
        {
          'name': 'Consumir Manancial',
          'circle': '1',
          'element': 'Morte',
          'description': 'Descrição importada do ritual.',
          'execution': '',
          'range': '',
          'target': '',
          'duration': '',
        },
      ]);
    },
  );
}
