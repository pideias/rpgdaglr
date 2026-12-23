import 'dart:convert';

import 'ordem_paranormal_rules.dart';

/// Converte fichas antigas/importadas (C.R.I.S. e formulários legados) no
/// mesmo JSON usado pelos montadores guiados, para que tabuleiro, criador e
/// página de personagens exibam a ficha rica em vez de campos técnicos crus.
Map<String, dynamic>? readOrdemBuildMap(
  Map<String, dynamic> fields, {
  bool force = false,
  String fallbackClassName = '',
  int fallbackLevel = 1,
  int? fallbackHp,
}) {
  final encoded = fields['homedice.ordem.character.v1']?.toString();
  if (encoded != null && encoded.isNotEmpty) {
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is Map) {
        final map = Map<String, dynamic>.from(decoded);
        if ((map['className']?.toString() ?? '').isNotEmpty ||
            fallbackClassName.isEmpty) {
          return map;
        }
      }
    } catch (_) {
      // Segue para a conversão dos campos legados.
    }
  }
  if (!force && !_looksLikeOrdemLegacy(fields)) return null;

  String firstValue(List<String> keys) {
    for (final key in keys) {
      final value = fields[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  int parseInt(List<String> keys, int fallback) {
    for (final key in keys) {
      final value = int.tryParse(
        (fields[key]?.toString() ?? '').replaceAll(RegExp(r'[^0-9-]'), ''),
      );
      if (value != null) return value;
    }
    return fallback;
  }

  int attribute(List<String> keys) => parseInt(keys, 1).clamp(0, 5).toInt();

  final rawNex = firstValue(['nexString', 'nex', 'NEX']);
  final nexDigits = int.tryParse(rawNex.replaceAll(RegExp(r'[^0-9]'), ''));
  final mode = nexDigits == null
      ? OrdemProgressionMode.level
      : OrdemProgressionMode.nex;
  final level = nexDigits == null
      ? fallbackLevel.clamp(1, 20)
      : OrdemCharacterBuild.levelForNex(nexDigits);
  final nex = nexDigits ?? OrdemCharacterBuild.levelToNex(level);
  final fallbackClassParts = fallbackClassName
      .split(' · ')
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList();
  final className = [
    firstValue(['className', 'statsClass']),
    if (fallbackClassParts.isNotEmpty) fallbackClassParts.first,
  ].firstWhere((value) => value.isNotEmpty, orElse: () => '');
  final attributes = <String, int>{
    'forca': attribute([
      'attributes.str',
      'attributes.str.value',
      'forca',
      'força',
      'Força',
    ]),
    'agilidade': attribute([
      'attributes.dex',
      'attributes.dex.value',
      'agilidade',
      'Agilidade',
    ]),
    'intelecto': attribute([
      'attributes.int',
      'attributes.int.value',
      'intelecto',
      'Intelecto',
    ]),
    'presenca': attribute([
      'attributes.pre',
      'attributes.pre.value',
      'presenca',
      'presença',
      'Presença',
    ]),
    'vigor': attribute([
      'attributes.con',
      'attributes.con.value',
      'attributes.con',
      'vigor',
      'Vigor',
    ]),
  };
  String movementValue() {
    final raw = firstValue(['movement', 'Deslocamento']);
    if (raw.isEmpty) return '9 m';
    return RegExp(r'^\d+([.,]\d+)?$').hasMatch(raw) ? '$raw m' : raw;
  }

  final patentName = firstValue(['patent', 'patente', 'Patente']);
  final prestigePoints = parseInt(['prestigePoints', 'PP', 'pp'], 0) > 0
      ? parseInt(['prestigePoints', 'PP', 'pp'], 0)
      : OrdemParanormalRules.patents
                .where(
                  (patent) =>
                      patent.name.toLowerCase() == patentName.toLowerCase() &&
                      patentName.isNotEmpty,
                )
                .map((patent) => patent.minimumPrestige)
                .firstOrNull ??
            0;

  final currentPv = parseInt(['currentPv', 'PV atual'], fallbackHp ?? 0);
  final currentPe = parseInt(['currentPe', 'PE atual'], -1);
  final currentSan = parseInt(['currentSan', 'Sanidade atual'], -1);
  final build = OrdemCharacterBuild(
    progressionMode: mode,
    level: level,
    nex: nex,
    className: className,
    movement: movementValue(),
    resistances: firstValue(['resistances', 'Resistências']),
    attributes: attributes,
    prestigePoints: prestigePoints,
    currentPv: parseInt(['currentPv', 'PV atual'], -1) >= 0 ? currentPv : null,
    currentPe: currentPe >= 0
        ? currentPe
        : parseInt(['maxPe', 'PE máximo'], -1) >= 0
        ? parseInt(['maxPe', 'PE máximo'], -1)
        : null,
    currentSan: currentSan >= 0
        ? currentSan
        : parseInt(['maxSan', 'Sanidade máxima'], -1) >= 0
        ? parseInt(['maxSan', 'Sanidade máxima'], -1)
        : null,
  );
  build.trailName = firstValue(['trailName', 'trail', 'Trilha', 'Trilhas']);
  if (build.trailName.isEmpty && fallbackClassParts.length > 1) {
    build.trailName = fallbackClassParts.sublist(1).join(' · ');
  }
  final origin = firstValue(['origin', 'statsOrigin', 'Origem']);
  if (origin.isNotEmpty) build.selectOrigin(origin);

  for (final row in _importRows(fields, 'skills')) {
    final name = row['name'] ?? '';
    if (name.isEmpty) continue;
    final degree =
        int.tryParse(row['trainingDegree'] ?? row['training'] ?? '') ?? 0;
    build.skillTraining[name] = degree >= 15
        ? 15
        : degree >= 10
        ? 10
        : degree >= 5
        ? 5
        : 0;
    build.skillBonus[name] = row['bonus'] ?? '0';
    build.skillOther[name] =
        row['otherBonus'] ?? row['other'] ?? row['others'] ?? '0';
  }

  for (final row in _importRows(fields, 'rituals')) {
    final name = (row['name'] ?? row['ritualName'] ?? '').trim();
    if (name.isNotEmpty && !build.selectedRituals.contains(name)) {
      build.selectedRituals.add(name);
    }
    if (name.isNotEmpty &&
        !build.customRituals.any((ritual) => ritual['name'] == name)) {
      build.customRituals.add({
        'name': name,
        'circle': row['circle'] ?? '1',
        'element': row['element'] ?? '',
        'description': row['description'] ?? '',
        'execution': row['execution'] ?? '',
        'range': row['range'] ?? '',
        'target': row['target'] ?? '',
        'duration': row['duration'] ?? '',
      });
    }
  }
  for (final row in _importRows(fields, 'powers')) {
    final sourceName = (row['name'] ?? row['powerName'] ?? '').trim();
    if (sourceName.isEmpty) continue;
    final description = row['description'] ?? '';
    String addCustomAbility(String name) {
      if (!build.customAbilities.any((ability) => ability['name'] == name)) {
        build.customAbilities.add({'name': name, 'description': description});
      }
      return name;
    }

    if (sourceName.startsWith('0% Poder de Origem:')) {
      build.description['originPower'] = sourceName
          .substring('0% Poder de Origem:'.length)
          .trim();
      build.description['originPowerDescription'] = description;
      continue;
    }
    if (sourceName.startsWith('Poder Paranormal:')) {
      final name = addCustomAbility(
        sourceName.substring('Poder Paranormal:'.length).trim(),
      );
      if (!build.selectedParanormalPowers.contains(name)) {
        build.selectedParanormalPowers.add(name);
      }
      continue;
    }
    if (sourceName.startsWith('5% Habilidade de Combatente:')) {
      final name = sourceName
          .substring('5% Habilidade de Combatente:'.length)
          .trim();
      final entry = '$name (NEX 5%)::$description';
      final existing = build.description['classAbilities'] ?? '';
      if (!existing.split('\n').contains(entry)) {
        build.description['classAbilities'] = [
          if (existing.isNotEmpty) existing,
          entry,
        ].join('\n');
      }
      continue;
    }
    if (sourceName.startsWith(RegExp(r'NEX\s+\d+%'))) {
      final name = sourceName
          .replaceFirst(RegExp(r'^NEX\s+\d+%\s*'), '')
          .trim();
      if (name.isEmpty) continue;
      final nexLabel = RegExp(r'^NEX\s+\d+%').firstMatch(sourceName)?.group(0);
      final entry = '$name ($nexLabel)::$description';
      final existing = build.description['classAbilities'] ?? '';
      if (!existing.split('\n').contains(entry)) {
        build.description['classAbilities'] = [
          if (existing.isNotEmpty) existing,
          entry,
        ].join('\n');
      }
      continue;
    }
    final stageMatch = RegExp(r'^Estágio\s+\d+:\s*').firstMatch(sourceName);
    final name = stageMatch == null
        ? sourceName
        : sourceName.substring(stageMatch.end).trim();
    final selectedName = addCustomAbility(name);
    if (!build.selectedPowers.contains(selectedName)) {
      build.selectedPowers.add(selectedName);
    }
  }

  for (final row in _importRows(fields, 'inventory')) {
    final name = (row['name'] ?? row['itemName'] ?? '').trim();
    if (name.isEmpty) continue;
    final type = (row['itemType'] ?? row['type'] ?? row['tag'] ?? '')
        .toLowerCase();
    final knownWeapon = OrdemParanormalRules.weapons
        .where((weapon) => weapon.name.toLowerCase() == name.toLowerCase())
        .firstOrNull;
    if (knownWeapon != null && type.contains('weapon')) {
      if (!build.selectedWeapons.contains(knownWeapon.name)) {
        build.selectedWeapons.add(knownWeapon.name);
      }
      continue;
    }
    final knownProtection = OrdemParanormalRules.protections
        .where(
          (protection) => protection.name.toLowerCase() == name.toLowerCase(),
        )
        .firstOrNull;
    if (knownProtection != null && type.contains('protection')) {
      if (!build.selectedProtections.contains(knownProtection.name)) {
        build.selectedProtections.add(knownProtection.name);
      }
      continue;
    }
    final knownCoreItem = OrdemParanormalRules.coreItems
        .where((item) => item.name.toLowerCase() == name.toLowerCase())
        .firstOrNull;
    if (knownCoreItem != null) {
      if (!build.selectedCoreItems.contains(knownCoreItem.name)) {
        build.selectedCoreItems.add(knownCoreItem.name);
      }
      continue;
    }
    final rawCategory = (row['category'] ?? row['itemCategory'] ?? '0')
        .toString()
        .toUpperCase();
    final category = const ['0', 'I', 'II', 'III', 'IV'].contains(rawCategory)
        ? rawCategory
        : '0';
    build.customItems.add({
      'id': 'legacy-inventory-${build.customItems.length}',
      'name': name,
      'kind': knownProtection != null
          ? 'Proteção'
          : type.contains('weapon')
          ? 'Arma'
          : 'Equipamento',
      'category': category,
      'quantity': int.tryParse(row['quantity'] ?? '') ?? 1,
      'slots': int.tryParse(row['slots'] ?? '') ?? 0,
      'defenseBonus':
          int.tryParse(row['defense'] ?? row['defenseBonus'] ?? '') ?? 0,
      'damage': row['damage'] ?? '',
      'range': row['range'] ?? '',
      'critical': row['criticalRange'] ?? '',
      'attackTest': row['attackBonus'] ?? row['attackTest'] ?? '',
      'description': row['description'] ?? '',
    });
  }

  for (final row in _importRows(fields, 'attacks')) {
    final name = (row['name'] ?? '').trim();
    if (name.isEmpty) continue;
    final weapon = OrdemParanormalRules.weapons
        .where((item) => item.name.toLowerCase() == name.toLowerCase())
        .firstOrNull;
    if (weapon != null) {
      if (!build.selectedWeapons.contains(weapon.name)) {
        build.selectedWeapons.add(weapon.name);
      }
    } else if (!build.customItems.any((item) => item['name'] == name)) {
      build.customItems.add({
        'id': 'legacy-attack-${build.customItems.length}',
        'name': name,
        'kind': 'Arma',
        'category': '0',
        'quantity': 1,
        'slots': 1,
        'defenseBonus': 0,
        'damage': row['damage'] ?? '',
        'range': row['range'] ?? '',
        'critical': row['criticalRange'] ?? row['critical'] ?? '',
        'attackTest': row['attackBonus'] ?? row['attackTest'] ?? '',
        'description': row['description'] ?? '',
      });
    }
  }

  for (final entry in {
    'conceito': [
      'description.anotation',
      'description.concept',
      'Descrição · conceito',
    ],
    'aparencia': [
      'description.physical',
      'description.appearance',
      'Descrição · aparencia',
    ],
    'personalidade': [
      'description.personal',
      'description.personality',
      'Descrição · personalidade',
    ],
    'historico': ['description.history', 'Descrição · historico'],
    'objetivo': ['description.goal', 'Descrição · objetivo'],
  }.entries) {
    final value = firstValue(entry.value);
    if (value.isNotEmpty) build.description[entry.key] = value;
  }
  final notes = firstValue(['Anotações', 'Anotacoes']);
  if (notes.isNotEmpty && build.description['conceito']?.isNotEmpty != true) {
    build.description['conceito'] = notes;
  }
  return build.toJson();
}

bool _looksLikeOrdemLegacy(Map<String, dynamic> fields) {
  bool hasPrefix(String prefix) => fields.keys.any(
    (key) =>
        key == prefix ||
        key.startsWith('$prefix[') ||
        key.startsWith('$prefix.'),
  );
  return fields.containsKey('attributes.str') ||
      fields.containsKey('attributes.str.value') ||
      fields.containsKey('nex') ||
      fields.containsKey('nexString') ||
      fields.containsKey('maxSan') ||
      fields.containsKey('currentPd') ||
      hasPrefix('skills') ||
      hasPrefix('powers') ||
      hasPrefix('attacks') ||
      hasPrefix('inventory') ||
      fields.keys.any((key) => key.startsWith('description.'));
}

Map<String, dynamic>? readDndBuildMap(
  Map<String, dynamic> fields, {
  bool force = false,
  String fallbackClassName = '',
  int fallbackLevel = 1,
  int fallbackHp = 10,
  int fallbackMaxHp = 10,
}) {
  final encoded = fields['homedice.dnd.character.v1']?.toString();
  if (encoded != null && encoded.isNotEmpty) {
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      // Segue para a conversão dos campos legados.
    }
  }
  final hasLegacyFields =
      fields.containsKey('Classe de Armadura') ||
      fields.containsKey('Força') ||
      fields.containsKey('Deslocamento') ||
      fields.containsKey('Ataques / dano') ||
      fields.containsKey('Traços / habilidades') ||
      fields.keys.any((key) => key.startsWith('attributes.'));
  if (!force && !hasLegacyFields) return null;

  int number(List<String> keys, int fallback) {
    for (final key in keys) {
      final value = int.tryParse(
        (fields[key]?.toString() ?? '').replaceAll(RegExp(r'[^0-9-]'), ''),
      );
      if (value != null) return value;
    }
    return fallback;
  }

  final saves = fields['Testes de resistência']?.toString() ?? '';
  bool saveProf(bool Function(String lower) test) =>
      saves.split(RegExp(r'[\n,;/]')).any((name) => test(name.toLowerCase()));

  final speedRaw = fields['Deslocamento']?.toString().trim() ?? '';
  return {
    'className': [
      fallbackClassName.split(' · ').first,
      fields['Classe']?.toString() ?? '',
    ].firstWhere((value) => value.trim().isNotEmpty, orElse: () => ''),
    'subclass': [
      fields['Subclasse']?.toString().trim() ?? '',
      if (fallbackClassName.contains(' · '))
        fallbackClassName.split(' · ').sublist(1).join(' · ').trim(),
    ].firstWhere((value) => value.isNotEmpty, orElse: () => ''),
    'species': fields['Espécie'] ?? fields['Espécie / Raça'] ?? '',
    'background': fields['Antecedente'] ?? '',
    'alignment':
        fields['Alinhamento / conceito'] ?? fields['Alinhamento'] ?? '',
    'level': fallbackLevel.clamp(1, 20),
    'armorClass': number(['Classe de Armadura', 'CA'], 10),
    'initiativeBonus': number(['Iniciativa'], 0),
    'speed': speedRaw.isEmpty ? '30 ft' : speedRaw,
    'currentHp': number(['PV atual'], fallbackHp),
    'maxHp': number(['PV máximo', 'PV maximo'], fallbackMaxHp),
    'abilities': {
      'str': number(['Força', 'attributes.str'], 10),
      'dex': number(['Destreza', 'attributes.dex'], 10),
      'con': number(['Constituição', 'attributes.con'], 10),
      'int': number(['Inteligência', 'attributes.int'], 10),
      'wis': number(['Sabedoria', 'attributes.wis'], 10),
      'cha': number(['Carisma', 'attributes.cha'], 10),
    },
    'savingThrowProficiencies': {
      'str': saveProf((name) => name.contains('força')),
      'dex': saveProf((name) => name.contains('destreza')),
      'con': saveProf((name) => name.contains('constituição')),
      'int': saveProf((name) => name.contains('inteligência')),
      'wis': saveProf((name) => name.contains('sabedoria')),
      'cha': saveProf((name) => name.contains('carisma')),
    },
    'notes': {
      'attacks': fields['Ataques / dano']?.toString() ?? '',
      'features': fields['Traços / habilidades']?.toString() ?? '',
      'spells': fields['Magias']?.toString() ?? '',
      'equipment': fields['Equipamento']?.toString() ?? '',
      'personality': fields['Traços de personalidade']?.toString() ?? '',
      'ideals': fields['Ideais']?.toString() ?? '',
      'bonds': fields['Vínculos']?.toString() ?? '',
      'flaws': fields['Defeitos']?.toString() ?? '',
      'backstory':
          fields['História']?.toString() ??
          fields['Anotações']?.toString() ??
          '',
    },
  };
}

List<Map<String, String>> _importRows(
  Map<String, dynamic> fields,
  String group,
) {
  final pattern = RegExp('^${RegExp.escape(group)}\\[(\\d+)\\]\\.(.+)\$');
  final indexed = <int, Map<String, String>>{};
  for (final entry in fields.entries) {
    final match = pattern.firstMatch(entry.key);
    if (match == null) continue;
    indexed.putIfAbsent(int.parse(match.group(1)!), () => {})[match.group(2)!] =
        entry.value?.toString() ?? '';
  }
  // Some JSON APIs export collections as an array under `powers`, `rituals`,
  // etc., rather than as indexed flat keys. SheetImporter stores those arrays
  // as JSON strings, so read both shapes here.
  final rawRows = fields[group];
  Object? decodedRows = rawRows;
  if (rawRows is String) {
    try {
      decodedRows = jsonDecode(rawRows);
    } on FormatException {
      decodedRows = null;
    }
  }
  if (decodedRows is List) {
    for (var index = 0; index < decodedRows.length; index++) {
      final value = decodedRows[index];
      if (value is! Map) continue;
      final row = indexed.putIfAbsent(index, () => {});
      for (final entry in value.entries) {
        row[entry.key.toString()] = entry.value?.toString() ?? '';
      }
    }
  }
  final rows = indexed.entries.toList()
    ..sort((left, right) => left.key.compareTo(right.key));
  return rows.map((entry) => entry.value).toList();
}
