import 'dart:convert';

import 'package:flutter/services.dart';

enum OrdemProgressionMode { nex, level }

class OrdemClassDefinition {
  const OrdemClassDefinition({
    required this.name,
    required this.initialPv,
    required this.pvPerAdvance,
    required this.initialPe,
    required this.pePerAdvance,
    required this.initialSan,
    required this.sanPerAdvance,
    required this.classPowers,
    required this.trails,
    required this.beginnerTip,
    required this.skillRule,
    this.isSurvivor = false,
    this.fixedFeatures = const {},
    this.addAttributePerAdvance = true,
  });

  final String name;
  final int initialPv;
  final int pvPerAdvance;
  final int initialPe;
  final int pePerAdvance;
  final int initialSan;
  final int sanPerAdvance;
  final List<String> classPowers;
  final List<OrdemTrailDefinition> trails;
  final String beginnerTip;
  final String skillRule;
  final bool isSurvivor;
  final Map<int, String> fixedFeatures;
  final bool addAttributePerAdvance;
}

class OrdemSkillDefinition {
  const OrdemSkillDefinition({
    required this.name,
    required this.attribute,
    required this.description,
    this.trainedOnly = false,
    this.loadPenalty = false,
    this.requiresKit = false,
  });

  final String name;
  final String attribute;
  final String description;
  final bool trainedOnly;
  final bool loadPenalty;
  final bool requiresKit;
}

class OrdemParanormalPowerDefinition {
  const OrdemParanormalPowerDefinition({
    required this.name,
    required this.element,
    required this.summary,
    this.minimumNex = 5,
    this.requiredElementPowers = 0,
  });

  final String name;
  final String element;
  final String summary;
  final int minimumNex;
  final int requiredElementPowers;
}

class OrdemTrailDefinition {
  const OrdemTrailDefinition({
    required this.name,
    required this.abilities,
    required this.beginnerTip,
  });

  final String name;
  final Map<int, String> abilities;
  final String beginnerTip;
}

class OrdemRitualDefinition {
  const OrdemRitualDefinition({
    required this.name,
    required this.circle,
    required this.element,
    required this.execution,
    required this.range,
    required this.target,
    required this.duration,
    required this.resistance,
    required this.summary,
    this.detailedSummary = '',
    this.discenteSummary = '',
    this.verdadeiroSummary = '',
    this.discentePeCost,
    this.verdadeiroPeCost,
    this.discenteIsSuggestion = false,
    this.verdadeiroIsSuggestion = false,
  });

  final String name;
  final int circle;
  final String element;
  final String execution;
  final String range;
  final String target;
  final String duration;
  final String resistance;
  final String summary;
  final String detailedSummary;
  final String discenteSummary;
  final String verdadeiroSummary;
  final int? discentePeCost;
  final int? verdadeiroPeCost;
  final bool discenteIsSuggestion;
  final bool verdadeiroIsSuggestion;

  factory OrdemRitualDefinition.fromJson(Map<String, dynamic> json) =>
      OrdemRitualDefinition(
        name: json['n']?.toString() ?? '',
        circle: (json['c'] as num?)?.toInt() ?? 1,
        element: json['e']?.toString() ?? '',
        execution: json['x']?.toString() ?? '',
        range: json['r']?.toString() ?? '',
        target: json['t']?.toString() ?? '',
        duration: json['d']?.toString() ?? '',
        resistance: json['s']?.toString() ?? '',
        summary: json['p']?.toString() ?? '',
        detailedSummary: json['dp']?.toString() ?? '',
        discenteSummary: json['ad']?.toString() ?? '',
        verdadeiroSummary: json['av']?.toString() ?? '',
        discentePeCost: (json['adPe'] as num?)?.toInt(),
        verdadeiroPeCost: (json['avPe'] as num?)?.toInt(),
        discenteIsSuggestion: json['adDraft'] == true,
        verdadeiroIsSuggestion: json['avDraft'] == true,
      );

  String get id => name.toLowerCase();

  int get basePeCost => switch (circle) {
    1 => 1,
    2 => 3,
    3 => 6,
    4 => 10,
    _ => circle,
  };
}

class OrdemWeaponDefinition {
  const OrdemWeaponDefinition({
    required this.name,
    required this.category,
    required this.damage,
    required this.critical,
    required this.range,
    required this.damageType,
    required this.slots,
    required this.group,
  });

  final String name;
  final String category;
  final String damage;
  final String critical;
  final String range;
  final String damageType;
  final int slots;
  final String group;

  String get attackTest =>
      group.contains('fogo') ||
          group.contains('disparo') ||
          group.contains('pesada')
      ? 'Pontaria + Agilidade'
      : 'Luta + Força (salvo efeito que altere o atributo)';
}

class OrdemProtectionDefinition {
  const OrdemProtectionDefinition({
    required this.name,
    required this.defenseBonus,
    required this.category,
    required this.slots,
    required this.description,
  });

  final String name;
  final int defenseBonus;
  final String category;
  final int slots;
  final String description;
}

class OrdemCoreItemDefinition {
  const OrdemCoreItemDefinition({
    required this.name,
    required this.category,
    required this.slots,
    required this.kind,
    required this.description,
  });

  final String name;
  final String category;
  final int slots;
  final String kind;
  final String description;
}

class OrdemPatentDefinition {
  const OrdemPatentDefinition({
    required this.name,
    required this.minimumPrestige,
    required this.creditLimit,
    required this.itemLimits,
  });

  final String name;
  final int minimumPrestige;
  final String creditLimit;
  final Map<String, int> itemLimits;
}

class OrdemCharacterBuild {
  OrdemCharacterBuild({
    this.progressionMode = OrdemProgressionMode.nex,
    this.level = 1,
    this.nex = 5,
    this.className = '',
    this.trailName = '',
    this.versatilityTrailKey = '',
    this.origin = '',
    this.movement = '9 m',
    this.resistances = '',
    Map<String, int>? attributes,
    List<String>? selectedRituals,
    List<String>? selectedPowers,
    List<String>? selectedWeapons,
    List<String>? selectedProtections,
    List<String>? selectedCoreItems,
    List<String>? selectedParanormalPowers,
    Map<String, int>? skillTraining,
    Map<String, String>? skillBonus,
    Map<String, String>? skillOther,
    List<String>? originGrantedSkills,
    Map<String, String>? description,
    List<Map<String, dynamic>>? customItems,
    List<Map<String, dynamic>>? customAbilities,
    List<Map<String, dynamic>>? customRituals,
    Map<String, String>? ritualChoices,
    Map<String, int>? ritualPeCostOverrides,
    List<Map<String, String>>? missionReports,
    this.prestigePoints = 0,
    this.manualProgression = false,
    this.manualMaxLoad,
    this.manualMaxPv,
    this.manualMaxPe,
    this.manualMaxSan,
    this.manualMaxPd,
    this.manualPePerTurnLimit,
    Map<String, int>? manualItemCategoryLimits,
    this.currentPd = 0,
    this.currentPv,
    this.currentPe,
    this.currentSan,
  }) : attributes = attributes ?? _defaultAttributes(),
       selectedRituals = selectedRituals ?? <String>[],
       selectedPowers = selectedPowers ?? <String>[],
       selectedWeapons = selectedWeapons ?? <String>[],
       selectedProtections = selectedProtections ?? <String>[],
       selectedCoreItems = selectedCoreItems ?? <String>[],
       selectedParanormalPowers = selectedParanormalPowers ?? <String>[],
       skillTraining = skillTraining ?? _defaultSkillTraining(),
       skillBonus = skillBonus ?? _defaultSkillValues(),
       skillOther = skillOther ?? _defaultSkillValues(),
       originGrantedSkills = originGrantedSkills ?? <String>[],
       description = description ?? <String, String>{},
       customItems = customItems ?? <Map<String, dynamic>>[],
       customAbilities = customAbilities ?? <Map<String, dynamic>>[],
       customRituals = customRituals ?? <Map<String, dynamic>>[],
       ritualChoices = ritualChoices ?? <String, String>{},
       ritualPeCostOverrides = ritualPeCostOverrides ?? <String, int>{},
       missionReports = missionReports ?? <Map<String, String>>[],
       manualItemCategoryLimits = manualItemCategoryLimits ?? <String, int>{};

  OrdemProgressionMode progressionMode;
  int level;
  int nex;
  String className;
  String trailName;
  String versatilityTrailKey;
  String origin;
  String movement;
  String resistances;
  Map<String, int> attributes;
  List<String> selectedRituals;
  List<String> selectedPowers;
  List<String> selectedWeapons;
  List<String> selectedProtections;
  List<String> selectedCoreItems;
  List<String> selectedParanormalPowers;
  Map<String, int> skillTraining;
  Map<String, String> skillBonus;
  Map<String, String> skillOther;
  List<String> originGrantedSkills;
  Map<String, String> description;
  List<Map<String, dynamic>> customItems;
  List<Map<String, dynamic>> customAbilities;
  List<Map<String, dynamic>> customRituals;
  Map<String, String> ritualChoices;
  Map<String, int> ritualPeCostOverrides;
  List<Map<String, String>> missionReports;
  int prestigePoints;
  bool manualProgression;
  int? manualMaxLoad;
  int? manualMaxPv;
  int? manualMaxPe;
  int? manualMaxSan;
  int? manualMaxPd;
  int? manualPePerTurnLimit;
  Map<String, int> manualItemCategoryLimits;
  int currentPd;
  int? currentPv;
  int? currentPe;
  int? currentSan;

  static const attributeNames = <String, String>{
    'forca': 'Força',
    'agilidade': 'Agilidade',
    'intelecto': 'Intelecto',
    'presenca': 'Presença',
    'vigor': 'Vigor',
  };

  static Map<String, int> _defaultAttributes() => {
    'forca': 1,
    'agilidade': 1,
    'intelecto': 1,
    'presenca': 1,
    'vigor': 1,
  };

  static Map<String, int> _defaultSkillTraining() => {
    for (final skill in OrdemParanormalRules.skills) skill.name: 0,
  };

  static Map<String, String> _defaultSkillValues() => {
    for (final skill in OrdemParanormalRules.skills) skill.name: '0',
  };

  void selectOrigin(String nextOrigin) {
    if (origin == nextOrigin) return;
    for (final skill in originGrantedSkills) {
      if (skillTraining[skill] == 5) skillTraining[skill] = 0;
    }
    originGrantedSkills.clear();
    origin = nextOrigin;
    for (final skill
        in OrdemParanormalRules.originSkillSelections[nextOrigin] ??
            const <String>[]) {
      if (skillTraining.containsKey(skill)) {
        if ((skillTraining[skill] ?? 0) == 0) skillTraining[skill] = 5;
        if ((skillTraining[skill] ?? 0) >= 5 &&
            !originGrantedSkills.contains(skill)) {
          originGrantedSkills.add(skill);
        }
      }
    }
  }

  void _restoreOriginTraining() {
    for (final skill
        in OrdemParanormalRules.originSkillSelections[origin] ??
            const <String>[]) {
      if (skillTraining.containsKey(skill) &&
          (skillTraining[skill] ?? 0) == 0) {
        skillTraining[skill] = 5;
      }
      if (skillTraining.containsKey(skill) &&
          (skillTraining[skill] ?? 0) >= 5 &&
          !originGrantedSkills.contains(skill)) {
        originGrantedSkills.add(skill);
      }
    }
  }

  factory OrdemCharacterBuild.fromJson(Map<String, dynamic> json) {
    final rawAttributes = json['attributes'];
    final attributes = _defaultAttributes();
    if (rawAttributes is Map) {
      for (final key in attributes.keys) {
        final value = rawAttributes[key];
        if (value is num) {
          attributes[key] = value.toInt().clamp(0, 5).toInt();
        }
      }
    }
    final rawSkills = json['skillTraining'];
    final skillTraining = _defaultSkillTraining();
    if (rawSkills is Map) {
      for (final skill in skillTraining.keys) {
        final value = rawSkills[skill];
        if (value is num) {
          skillTraining[skill] = value.toInt().clamp(0, 15).toInt();
        }
      }
    }
    Map<String, String> skillValuesFromJson(Object? raw) {
      final values = _defaultSkillValues();
      if (raw is Map) {
        for (final skill in values.keys) {
          final value = raw[skill];
          if (value != null) values[skill] = value.toString();
        }
      }
      return values;
    }

    final description = <String, String>{};
    final rawDescription = json['description'];
    if (rawDescription is Map) {
      for (final entry in rawDescription.entries) {
        description[entry.key.toString()] = entry.value?.toString() ?? '';
      }
    }
    final manualItemCategoryLimits = <String, int>{};
    final rawManualItemCategoryLimits = json['manualItemCategoryLimits'];
    if (rawManualItemCategoryLimits is Map) {
      for (final entry in rawManualItemCategoryLimits.entries) {
        final limit = entry.value;
        if (limit is num) {
          manualItemCategoryLimits[entry.key.toString()] = limit
              .toInt()
              .clamp(0, 1000)
              .toInt();
        }
      }
    }
    final rawCustomItems = json['customItems'];
    final customItems = rawCustomItems is List
        ? rawCustomItems
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList()
        : <Map<String, dynamic>>[];
    final rawCustomAbilities = json['customAbilities'];
    final customAbilities = rawCustomAbilities is List
        ? rawCustomAbilities
              .whereType<Map>()
              .map((ability) => Map<String, dynamic>.from(ability))
              .toList()
        : <Map<String, dynamic>>[];
    final rawCustomRituals = json['customRituals'];
    final customRituals = rawCustomRituals is List
        ? rawCustomRituals
              .whereType<Map>()
              .map((ritual) => Map<String, dynamic>.from(ritual))
              .toList()
        : <Map<String, dynamic>>[];
    final ritualChoices = <String, String>{};
    if (json['ritualChoices'] is Map) {
      (json['ritualChoices'] as Map).forEach((key, value) {
        ritualChoices[key.toString()] = value?.toString() ?? '';
      });
    }
    final ritualPeCostOverrides = <String, int>{};
    if (json['ritualPeCostOverrides'] is Map) {
      (json['ritualPeCostOverrides'] as Map).forEach((key, value) {
        if (value is num) {
          ritualPeCostOverrides[key.toString()] = value
              .toInt()
              .clamp(0, 100000)
              .toInt();
        }
      });
    }
    final rawMissionReports = json['missionReports'];
    final missionReports = rawMissionReports is List
        ? rawMissionReports.whereType<Map>().map((report) {
            return <String, String>{
              for (final entry in report.entries)
                entry.key.toString(): entry.value?.toString() ?? '',
            };
          }).toList()
        : <Map<String, String>>[];

    List<String> stringList(Object? value) => value is List
        ? value
              .map((item) => item.toString())
              .where((item) => item.isNotEmpty)
              .toList()
        : <String>[];

    final mode = json['progressionMode'] == 'level'
        ? OrdemProgressionMode.level
        : OrdemProgressionMode.nex;
    final className = json['className']?.toString() ?? '';
    final isSurvivor = className == 'Sobrevivente';
    final normalizedNex = isSurvivor
        ? 0
        : ((json['nex'] as num?)?.toInt() ?? 5).clamp(0, 100).toInt();
    final normalizedLevel =
        ((json['level'] as num?)?.toInt() ?? levelForNex(normalizedNex))
            .clamp(1, isSurvivor ? 5 : 20)
            .toInt();
    final build = OrdemCharacterBuild(
      progressionMode: isSurvivor ? OrdemProgressionMode.level : mode,
      level: normalizedLevel,
      nex: normalizedNex,
      className: className,
      trailName: json['trailName']?.toString() ?? '',
      versatilityTrailKey: json['versatilityTrailKey']?.toString() ?? '',
      origin: json['origin']?.toString() ?? '',
      movement: json['movement']?.toString() ?? '9 m',
      resistances: json['resistances']?.toString() ?? '',
      attributes: attributes,
      selectedRituals: stringList(json['selectedRituals']),
      selectedPowers: stringList(json['selectedPowers']),
      selectedWeapons: stringList(json['selectedWeapons']),
      selectedProtections: stringList(json['selectedProtections']),
      selectedCoreItems: stringList(json['selectedCoreItems']),
      selectedParanormalPowers: stringList(json['selectedParanormalPowers']),
      skillTraining: skillTraining,
      skillBonus: skillValuesFromJson(json['skillBonus']),
      skillOther: skillValuesFromJson(json['skillOther']),
      originGrantedSkills: stringList(json['originGrantedSkills']),
      description: description,
      customItems: customItems,
      customAbilities: customAbilities,
      customRituals: customRituals,
      ritualChoices: ritualChoices,
      ritualPeCostOverrides: ritualPeCostOverrides,
      missionReports: missionReports,
      prestigePoints:
          (json['prestigePoints'] as num?)?.toInt().clamp(0, 1000).toInt() ?? 0,
      manualProgression: json['manualProgression'] as bool? ?? false,
      manualMaxLoad: (json['manualMaxLoad'] as num?)
          ?.toInt()
          .clamp(0, 1000)
          .toInt(),
      manualMaxPv: (json['manualMaxPv'] as num?)
          ?.toInt()
          .clamp(0, 100000)
          .toInt(),
      manualMaxPe: (json['manualMaxPe'] as num?)
          ?.toInt()
          .clamp(0, 100000)
          .toInt(),
      manualMaxSan: (json['manualMaxSan'] as num?)
          ?.toInt()
          .clamp(0, 100000)
          .toInt(),
      manualMaxPd: (json['manualMaxPd'] as num?)
          ?.toInt()
          .clamp(0, 100000)
          .toInt(),
      manualPePerTurnLimit: (json['manualPePerTurnLimit'] as num?)
          ?.toInt()
          .clamp(0, 100000)
          .toInt(),
      manualItemCategoryLimits: manualItemCategoryLimits,
      currentPd:
          (json['currentPd'] as num?)?.toInt().clamp(0, 100000).toInt() ?? 0,
      currentPv: (json['currentPv'] as num?)?.toInt(),
      currentPe: (json['currentPe'] as num?)?.toInt(),
      currentSan: (json['currentSan'] as num?)?.toInt(),
    );
    build._restoreOriginTraining();
    return build;
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': 1,
    'rulesSource': 'Ordem Paranormal RPG v1.3',
    'progressionMode': progressionMode.name,
    'level': level,
    'nex': nex,
    'className': className,
    'trailName': trailName,
    'versatilityTrailKey': versatilityTrailKey,
    'origin': origin,
    'movement': movement,
    'resistances': resistances,
    'attributes': Map<String, int>.from(attributes),
    'selectedRituals': List<String>.from(selectedRituals),
    'selectedPowers': List<String>.from(selectedPowers),
    'selectedWeapons': List<String>.from(selectedWeapons),
    'selectedProtections': List<String>.from(selectedProtections),
    'selectedCoreItems': List<String>.from(selectedCoreItems),
    'selectedParanormalPowers': List<String>.from(selectedParanormalPowers),
    'skillTraining': Map<String, int>.from(skillTraining),
    'skillBonus': Map<String, String>.from(skillBonus),
    'skillOther': Map<String, String>.from(skillOther),
    'originGrantedSkills': List<String>.from(originGrantedSkills),
    'description': Map<String, String>.from(description),
    'customItems': customItems.map(Map<String, dynamic>.from).toList(),
    'customAbilities': customAbilities.map(Map<String, dynamic>.from).toList(),
    'customRituals': customRituals.map(Map<String, dynamic>.from).toList(),
    'ritualChoices': Map<String, String>.from(ritualChoices),
    'ritualPeCostOverrides': Map<String, int>.from(ritualPeCostOverrides),
    'missionReports': missionReports
        .map((report) => Map<String, String>.from(report))
        .toList(),
    'prestigePoints': prestigePoints,
    'manualProgression': manualProgression,
    'manualMaxLoad': manualMaxLoad,
    'manualMaxPv': manualMaxPv,
    'manualMaxPe': manualMaxPe,
    'manualMaxSan': manualMaxSan,
    'manualMaxPd': manualMaxPd,
    'manualPePerTurnLimit': manualPePerTurnLimit,
    'manualItemCategoryLimits': Map<String, int>.from(manualItemCategoryLimits),
    'currentPd': currentPd,
    'currentPv': currentPv ?? maxPv,
    'currentPe': currentPe ?? maxPe,
    'currentSan': currentSan ?? maxSan,
  };

  String encode() => jsonEncode(toJson());

  int get effectiveNex {
    if (className == 'Sobrevivente') return 0;
    if (!manualProgression && progressionMode == OrdemProgressionMode.level) {
      return levelToNex(level);
    }
    return nex;
  }

  int get advancementCount {
    if (className == 'Sobrevivente') {
      return (level - 1).clamp(0, 4).toInt();
    }
    if (manualProgression) {
      if (nex >= 99) return 19;
      return ((nex - 5) / 5).floor().clamp(0, 19).toInt();
    }
    if (progressionMode == OrdemProgressionMode.level) return level - 1;
    if (nex >= 99) return 19;
    return ((nex - 5) / 5).floor().clamp(0, 19).toInt();
  }

  int get maximumRitualCircle => className == 'Sobrevivente'
      ? manualProgression
            ? 4
            : trailName == 'Esotérico' && level >= 4
            ? 1
            : 0
      : manualProgression
      ? 4
      : className != 'Ocultista' && ritualCapacity > 0
      ? effectiveNex >= 45
            ? 2
            : 1
      : OrdemParanormalRules.circleAt(effectiveNex);

  List<MapEntry<int, String>> get unlockedClassFeatures {
    final features = selectedClassDefinition?.fixedFeatures;
    if (features == null) return const [];
    if (manualProgression) {
      return features.entries.toList()
        ..sort((left, right) => left.key.compareTo(right.key));
    }
    return features.entries.where((entry) {
      return className == 'Sobrevivente'
          ? entry.key <= level
          : entry.key <= effectiveNex;
    }).toList()..sort((a, b) => a.key.compareTo(b.key));
  }

  int get ritualCapacity {
    if (manualProgression) return 1000;
    if (className.isEmpty || className == 'Sobrevivente') {
      return trailName == 'Esotérico' && level >= 4 ? 1 : 0;
    }
    if (className != 'Ocultista') {
      final learnRitualChoices = selectedParanormalPowers
          .where((power) => power == 'Aprender Ritual')
          .length;
      return learnRitualChoices.clamp(0, attributes['intelecto'] ?? 1).toInt();
    }
    final graduateBonus =
        className == 'Ocultista' &&
            trailName == 'Graduado' &&
            effectiveNex >= 10
        ? maximumRitualCircle
        : 0;
    return 3 + advancementCount + graduateBonus;
  }

  OrdemClassDefinition? get selectedClassDefinition => OrdemParanormalRules
      .classes
      .where((definition) => definition.name == className)
      .firstOrNull;

  int get maxPv {
    if (manualMaxPv != null) return manualMaxPv!;
    final role = selectedClassDefinition;
    if (role == null) return 0;
    final vigor = attributes['vigor'] ?? 1;
    final survivorTrailBonus =
        className == 'Sobrevivente' && trailName == 'Durão'
        ? (level >= 2 ? 4 : 0) + (level >= 3 ? 2 : 0)
        : 0;
    return role.initialPv +
        vigor +
        advancementCount *
            (role.pvPerAdvance + (role.addAttributePerAdvance ? vigor : 0)) +
        survivorTrailBonus;
  }

  int get maxPe {
    if (manualMaxPe != null) return manualMaxPe!;
    final role = selectedClassDefinition;
    if (role == null) return 0;
    final presence = attributes['presenca'] ?? 1;
    return role.initialPe +
        presence +
        advancementCount *
            (role.pePerAdvance + (role.addAttributePerAdvance ? presence : 0));
  }

  int get maxSan {
    if (manualMaxSan != null) return manualMaxSan!;
    final role = selectedClassDefinition;
    if (role == null) return 0;
    return role.initialSan + advancementCount * role.sanPerAdvance;
  }

  int get maxPd => manualMaxPd ?? 0;

  int get perTurnPeLimit =>
      manualPePerTurnLimit ??
      (className == 'Sobrevivente' ? 1 : advancementCount + 1);

  int get transcenderChoices =>
      selectedPowers.where((power) => power == 'Transcender').length;

  bool get versatilityUnlocked =>
      className != 'Sobrevivente' && (manualProgression || effectiveNex >= 50);

  String get versatilitySummary {
    if (!versatilityUnlocked || versatilityTrailKey.isEmpty) return '';
    final parts = versatilityTrailKey.split('::');
    if (parts.length != 2) return '';
    final trail = OrdemParanormalRules.classes
        .where((role) => role.name == parts[0] && role.name != className)
        .expand((role) => role.trails)
        .where((item) => item.name == parts[1])
        .firstOrNull;
    if (trail == null || trail.abilities.isEmpty) return '';
    final first = trail.abilities.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return 'Versatilidade · ${parts[0]}/${parts[1]} · ${first.first.value}';
  }

  int get ritualDifficulty =>
      10 + perTurnPeLimit + (attributes['presenca'] ?? 1);

  int ritualPeCost(String name, int catalogCost) =>
      ritualPeCostOverrides[name] ?? catalogCost;

  int get protectionDefense =>
      OrdemParanormalRules.protections
          .where((protection) => selectedProtections.contains(protection.name))
          .fold<int>(
            0,
            (total, protection) => total + protection.defenseBonus,
          ) +
      customItems
          .where((item) => item['kind']?.toString() == 'Proteção')
          .fold<int>(
            0,
            (total, item) =>
                total + ((item['defenseBonus'] as num?)?.toInt() ?? 0),
          );

  int get baseDefense =>
      10 + (attributes['agilidade'] ?? 1) + protectionDefense;

  int get maxLoad {
    final strength = attributes['forca'] ?? 1;
    final intellect = attributes['intelecto'] ?? 1;
    final specialistTrailBonus =
        className == 'Especialista' &&
            trailName == 'Técnico' &&
            effectiveNex >= 10
        ? intellect
        : 0;
    final organizedInventoryBonus =
        selectedPowers.contains('Inventário Organizado') ? intellect : 0;
    final hikerBonus = selectedPowers.contains('Mochileiro') ? 5 : 0;
    final effectiveStrength = strength + specialistTrailBonus;
    final calculatedLoad =
        (effectiveStrength == 0 ? 2 : 5 * effectiveStrength) +
        organizedInventoryBonus +
        hikerBonus;
    final itemLoadBonus =
        (selectedCoreItems.contains('Mochila militar') ? 2 : 0) +
        customItems.fold<int>(
          0,
          (total, item) =>
              total +
              ((item['loadBonus'] as num?)?.toInt() ?? 0) *
                  ((item['quantity'] as num?)?.toInt() ?? 1),
        );
    return manualMaxLoad ?? calculatedLoad + itemLoadBonus;
  }

  int get maximumLoadWithOverload => maxLoad * 2;

  bool get isOverloaded => inventorySlotsUsed > maxLoad;

  bool get exceedsMaximumLoad => inventorySlotsUsed > maximumLoadWithOverload;

  OrdemPatentDefinition get patent =>
      OrdemParanormalRules.patentAt(prestigePoints);

  int itemLimit(String category) {
    final manualLimit = manualItemCategoryLimits[category];
    if (manualLimit != null) return manualLimit;
    if (className.isEmpty || className == 'Sobrevivente') {
      if (category == '0') return 1000;
      return 10 + perTurnPeLimit + (attributes['presenca'] ?? 1);
    }
    return patent.itemLimits[category] ?? 0;
  }

  int categoryUsage(String category) {
    final weaponCount = OrdemParanormalRules.weapons
        .where(
          (weapon) =>
              selectedWeapons.contains(weapon.name) &&
              weapon.category == category,
        )
        .length;
    final protectionCount = OrdemParanormalRules.protections
        .where(
          (protection) =>
              selectedProtections.contains(protection.name) &&
              protection.category == category,
        )
        .length;
    final coreItemCount = OrdemParanormalRules.coreItems
        .where(
          (item) =>
              selectedCoreItems.contains(item.name) &&
              item.category == category,
        )
        .length;
    final customCount = customItems
        .where((item) => item['category']?.toString() == category)
        .fold<int>(
          0,
          (total, item) => total + ((item['quantity'] as num?)?.toInt() ?? 1),
        );
    return weaponCount + protectionCount + coreItemCount + customCount;
  }

  int get inventorySlotsUsed {
    final weaponSlots = OrdemParanormalRules.weapons
        .where((weapon) => selectedWeapons.contains(weapon.name))
        .fold<int>(0, (total, weapon) => total + weapon.slots);
    final customSlots = customItems.fold<int>(
      0,
      (total, item) =>
          total +
          ((item['quantity'] as num?)?.toInt() ?? 1) *
              ((item['slots'] as num?)?.toInt() ?? 0),
    );
    final protectionSlots = OrdemParanormalRules.protections
        .where((protection) => selectedProtections.contains(protection.name))
        .fold<int>(0, (total, protection) => total + protection.slots);
    final coreItemSlots = OrdemParanormalRules.coreItems
        .where((item) => selectedCoreItems.contains(item.name))
        .fold<int>(0, (total, item) => total + item.slots);
    return weaponSlots + protectionSlots + coreItemSlots + customSlots;
  }

  bool ritualCircleUnlocked(int circle) => circle <= maximumRitualCircle;

  bool paranormalPowerIsUnlocked(OrdemParanormalPowerDefinition power) {
    if (manualProgression) return true;
    if (transcenderChoices == 0 || effectiveNex < power.minimumNex) {
      return false;
    }
    if (power.requiredElementPowers == 0) return true;
    final chosenInElement = selectedParanormalPowers
        .map(
          (name) => OrdemParanormalRules.paranormalPowers
              .where((definition) => definition.name == name)
              .firstOrNull,
        )
        .whereType<OrdemParanormalPowerDefinition>()
        .where((definition) => definition.element == power.element)
        .length;
    return chosenInElement >= power.requiredElementPowers;
  }

  bool ritualIsUnlocked(OrdemRitualDefinition ritual) {
    if (manualProgression) return true;
    if (className == 'Sobrevivente' && ritualCapacity == 0) return false;
    if (className != 'Sobrevivente' &&
        className != 'Ocultista' &&
        ritualCapacity == 0) {
      return false;
    }
    if (!ritualCircleUnlocked(ritual.circle)) return false;
    if (ritual.element != 'Medo') return true;
    const trailByRitual = <String, String>{
      'Canalizar o Medo': 'Conduíte',
      'Medo Tangível': 'Flagelador',
      'Conhecendo o Medo': 'Graduado',
      'Presença do Medo': 'Intuitivo',
      'Lâmina do Medo': 'Lâmina Paranormal',
    };
    return className == 'Ocultista' &&
        effectiveNex >= 99 &&
        trailName == trailByRitual[ritual.name];
  }

  List<MapEntry<int, String>> get unlockedTrailAbilities {
    final trail = selectedClassDefinition?.trails
        .where((item) => item.name == trailName)
        .firstOrNull;
    if (trail == null) return const [];
    if (className == 'Sobrevivente') {
      return trail.abilities.entries
          .where((entry) => entry.key <= level)
          .toList()
        ..sort((a, b) => a.key.compareTo(b.key));
    }
    if (effectiveNex < 10) return const [];
    return trail.abilities.entries
        .where((entry) => entry.key <= effectiveNex)
        .toList()
      ..sort((left, right) => left.key.compareTo(right.key));
  }

  static int levelToNex(int level) => level.clamp(1, 20) * 5;

  static int levelForNex(int nex) =>
      (((_normalizeNex(nex) - 5) / 5).round() + 1).clamp(1, 20);

  static int _normalizeNex(int value) {
    if (value >= 99) return 99;
    final clamped = value.clamp(5, 95);
    return ((clamped / 5).round() * 5).clamp(5, 95);
  }
}

class OrdemParanormalRules {
  static const patents = <OrdemPatentDefinition>[
    OrdemPatentDefinition(
      name: 'Recruta',
      minimumPrestige: 0,
      creditLimit: 'Baixo',
      itemLimits: {'0': 1000, 'I': 2, 'II': 0, 'III': 0, 'IV': 0},
    ),
    OrdemPatentDefinition(
      name: 'Operador',
      minimumPrestige: 20,
      creditLimit: 'Médio',
      itemLimits: {'0': 1000, 'I': 3, 'II': 1, 'III': 0, 'IV': 0},
    ),
    OrdemPatentDefinition(
      name: 'Agente Especial',
      minimumPrestige: 50,
      creditLimit: 'Médio',
      itemLimits: {'0': 1000, 'I': 3, 'II': 2, 'III': 1, 'IV': 0},
    ),
    OrdemPatentDefinition(
      name: 'Oficial de Operações',
      minimumPrestige: 100,
      creditLimit: 'Alto',
      itemLimits: {'0': 1000, 'I': 3, 'II': 3, 'III': 2, 'IV': 1},
    ),
    OrdemPatentDefinition(
      name: 'Agente de Elite',
      minimumPrestige: 200,
      creditLimit: 'Ilimitado',
      itemLimits: {'0': 1000, 'I': 3, 'II': 3, 'III': 3, 'IV': 2},
    ),
  ];

  static const officialNexSteps = <int>[
    5,
    10,
    15,
    20,
    25,
    30,
    35,
    40,
    45,
    50,
    55,
    60,
    65,
    70,
    75,
    80,
    85,
    90,
    95,
    99,
  ];

  static const classPowerNexMilestones = <int>[15, 30, 45, 60, 75, 90];
  static const attributeIncreaseNexMilestones = <int>[20, 50, 80, 95];
  static const skillTrainingNexMilestones = <int>[35, 70];
  static const trailAbilityNexMilestones = <int>[10, 40, 65, 99];
  static const ritualCircleNexMilestones = <int>[25, 55, 85];

  static OrdemPatentDefinition patentAt(int prestigePoints) =>
      patents.where((patent) => prestigePoints >= patent.minimumPrestige).last;

  static int circleAt(int nex) {
    if (nex >= 85) return 4;
    if (nex >= 55) return 3;
    if (nex >= 25) return 2;
    return 1;
  }

  static int nextCircleNex(int circle) => switch (circle) {
    1 => 25,
    2 => 55,
    3 => 85,
    _ => 101,
  };

  static int requiredNexForCircle(int circle) => switch (circle) {
    1 => 5,
    2 => 25,
    3 => 55,
    4 => 85,
    _ => 101,
  };

  /// Poderes gerais do suplemento *Sobrevivendo ao Horror*.
  /// O livro permite escolhê-los no lugar de poderes de classe.
  static const generalPowers = <String>[
    'Artista Marcial',
    'Combater com Duas Armas',
    'Saque Rápido',
    'Tiro Certeiro',
    'Acrobático',
    'Ás do Volante',
    'Atlético',
    'Atraente',
    'Dedos Ágeis',
    'Detector de Mentiras',
    'Especialista em Emergências',
    'Estigmado',
    'Foco em Perícia',
    'Inventário Organizado',
    'Informado',
    'Interrogador',
    'Mentiroso Nato',
    'Observador',
    'Pai de Pet',
    'Palavras de Devoção',
    'Parceiro',
    'Pensamento Tático',
    'Personalidade Esotérica',
    'Persuasivo',
    'Pesquisador Científico',
    'Proativo',
    'Provisões de Emergência',
    'Racionalidade Inflexível',
    'Rato de Computador',
    'Resposta Rápida',
    'Talentoso',
    'Teimosia Obstinada',
    'Tenacidade',
    'Sentidos Aguçados',
    'Sobrevivencialista',
    'Sorrateiro',
    'Vitalidade Reforçada',
    'Vontade Inabalável',
  ];

  static const classes = <OrdemClassDefinition>[
    OrdemClassDefinition(
      name: 'Combatente',
      initialPv: 20,
      pvPerAdvance: 4,
      initialPe: 2,
      pePerAdvance: 2,
      initialSan: 12,
      sanPerAdvance: 3,
      beginnerTip: 'Comece com Vigor e Agilidade ou Força. Escolha uma função clara: proteger o grupo ou causar dano.',
      skillRule: 'Escolha Luta ou Pontaria, Fortitude ou Reflexos e mais 1 + Intelecto perícias.',
      classPowers: [
        ...generalPowers,
        'Armamento Pesado',
        'Artista Marcial',
        'Ataque de Oportunidade',
        'Combater com Duas Armas',
        'Combate Defensivo',
        'Golpe Demolidor',
        'Golpe Pesado',
        'Incansável',
        'Presteza Atlética',
        'Proteção Pesada',
        'Reflexos Defensivos',
        'Saque Rápido',
        'Segurar o Gatilho',
        'Sentido Tático',
        'Tanque de Guerra',
        'Tiro Certeiro',
        'Tiro de Cobertura',
        'Transcender',
        'Treinamento em Perícia',
        'Apego Angustiado',
        'Caminho para Força',
        'Ciente das Cicatrizes',
        'Correria Desesperada',
        'Engolir o Choro',
        'Instinto de Fuga',
        'Mochileiro',
        'Paranoia Defensiva',
        'Sacrificar os Joelhos',
        'Sem Tempo, Irmão',
        'Valentão',
      ],
      trails: [
        OrdemTrailDefinition(
          name: 'Aniquilador',
          abilities: {
            10: 'A Favorita',
            40: 'Técnica Secreta',
            65: 'Técnica Sublime',
            99: 'Máquina de Matar',
          },
          beginnerTip: 'Especializa o personagem em uma arma escolhida.',
        ),
        OrdemTrailDefinition(
          name: 'Comandante de Campo',
          abilities: {
            10: 'Inspirar Confiança',
            40: 'Estrategista',
            65: 'Brecha na Guarda',
            99: 'Oficial Comandante',
          },
          beginnerTip: 'Dá ferramentas para coordenar e apoiar o grupo.',
        ),
        OrdemTrailDefinition(
          name: 'Guerreiro',
          abilities: {
            10: 'Técnica Letal',
            40: 'Revidar',
            65: 'Força Opressora',
            99: 'Potência Máxima',
          },
          beginnerTip: 'Favorece ataques corpo a corpo e resposta a ameaças.',
        ),
        OrdemTrailDefinition(
          name: 'Operações Especiais',
          abilities: {
            10: 'Iniciativa Aprimorada',
            40: 'Ataque Extra',
            65: 'Surto de Adrenalina',
            99: 'Sempre Alerta',
          },
          beginnerTip: 'Ajuda a agir cedo e manter pressão durante o combate.',
        ),
        OrdemTrailDefinition(
          name: 'Tropa de Choque',
          abilities: {
            10: 'Casca Grossa',
            40: 'Cai Dentro',
            65: 'Duro de Matar',
            99: 'Inquebrável',
          },
          beginnerTip: 'Aumenta resistência e presença na linha de frente.',
        ),
        OrdemTrailDefinition(
          name: 'Agente Secreto',
          abilities: {
            10: 'Carteirada',
            40: 'O Sorriso',
            65: 'Método Investigativo',
            99: 'Multifacetado',
          },
          beginnerTip:
              'Sobrevivendo ao Horror: contatos, disfarces e investigação.',
        ),
        OrdemTrailDefinition(
          name: 'Caçador',
          abilities: {
            10: 'Rastrear o Paranormal',
            40: 'Estudar Fraquezas',
            65: 'Atacar das Sombras',
            99: 'Estudar a Presa',
          },
          beginnerTip: 'Sobrevivendo ao Horror: rastrear e estudar criaturas.',
        ),
      ],
    ),
    OrdemClassDefinition(
      name: 'Especialista',
      initialPv: 16,
      pvPerAdvance: 3,
      initialPe: 3,
      pePerAdvance: 3,
      initialSan: 16,
      sanPerAdvance: 4,
      beginnerTip: 'Escolha uma função fora do combate e invista em Intelecto ou Agilidade, conforme suas perícias.',
      skillRule: 'Escolha 7 + Intelecto perícias treinadas; prefira as que apoiam sua função e a investigação.',
      classPowers: [
        ...generalPowers,
        'Artista Marcial',
        'Balística Avançada',
        'Conhecimento Aplicado',
        'Engenhosidade',
        'Hacker',
        'Mãos Rápidas',
        'Mochila de Utilidades',
        'Movimento Tático',
        'Na Trilha Certa',
        'Nerd',
        'Ninja Urbano',
        'Pensamento Ágil',
        'Perito em Explosivos',
        'Primeira Impressão',
        'Transcender',
        'Treinamento em Perícia',
        'Acolher o Terror',
        'Contatos Oportunos',
        'Disfarce Sutil',
        'Esconderijo Desesperado',
        'Especialista Diletante',
        'Flashback',
        'Leitura Fria',
        'Mãos Firmes',
        'Plano de Fuga',
        'Remoer Memórias',
        'Resistir à Pressão',
      ],
      trails: [
        OrdemTrailDefinition(
          name: 'Atirador de Elite',
          abilities: {
            10: 'Mira de Elite',
            40: 'Disparo Letal',
            65: 'Disparo Impactante',
            99: 'Atirar para Matar',
          },
          beginnerTip: 'Especializa ataques à distância e armas de fogo.',
        ),
        OrdemTrailDefinition(
          name: 'Infiltrador',
          abilities: {
            10: 'Ataque Furtivo',
            40: 'Gatuno',
            65: 'Assassinar',
            99: 'Sombra Fugaz',
          },
          beginnerTip: 'Favorece furtividade, preparação e ataques oportunos.',
        ),
        OrdemTrailDefinition(
          name: 'Médico de Campo',
          abilities: {
            10: 'Paramédico',
            40: 'Equipe de Trauma',
            65: 'Resgate',
            99: 'Reanimação',
          },
          beginnerTip: 'Mantém aliados em combate e ajuda a remover condições.',
        ),
        OrdemTrailDefinition(
          name: 'Negociador',
          abilities: {
            10: 'Eloquência',
            40: 'Discurso Motivador',
            65: 'Eu Conheço um Cara',
            99: 'Truque de Mestre',
          },
          beginnerTip:
              'Usa interação social e contatos para resolver situações.',
        ),
        OrdemTrailDefinition(
          name: 'Técnico',
          abilities: {
            10: 'Inventário Otimizado',
            40: 'Remendão',
            65: 'Improvisar',
            99: 'Preparado para Tudo',
          },
          beginnerTip: 'Aproveita equipamento, improvisação e manutenção.',
        ),
        OrdemTrailDefinition(
          name: 'Bibliotecário',
          abilities: {
            10: 'Conhecimento Prático',
            40: 'Leitor Contumaz',
            65: 'Rato de Biblioteca',
            99: 'A Força do Saber',
          },
          beginnerTip: 'Sobrevivendo ao Horror: transforma leitura e conhecimento em recursos.',
        ),
        OrdemTrailDefinition(
          name: 'Perseverante',
          abilities: {
            10: 'Soluções Improvisadas',
            40: 'Fuga Obstinada',
            65: 'Determinação Inquestionável',
            99: 'Só Mais um Passo...',
          },
          beginnerTip: 'Sobrevivendo ao Horror: persistência e fuga de situações extremas.',
        ),
        OrdemTrailDefinition(
          name: 'Muambeiro',
          abilities: {
            10: 'Mascate',
            40: 'Fabricação Própria',
            65: 'Laboratório de Campo',
            99: 'Achado Conveniente',
          },
          beginnerTip:
              'Sobrevivendo ao Horror: fabricação e acesso a equipamento.',
        ),
      ],
    ),
    OrdemClassDefinition(
      name: 'Ocultista',
      initialPv: 12,
      pvPerAdvance: 2,
      initialPe: 4,
      pePerAdvance: 4,
      initialSan: 20,
      sanPerAdvance: 5,
      beginnerTip: 'Presença aumenta seus recursos e a DT dos rituais; Intelecto ajuda perícias e escolhas de personagem.',
      skillRule: 'Ocultismo e Vontade são treinadas; escolha mais 3 perícias para completar a formação.',
      classPowers: [
        ...generalPowers,
        'Camuflar Ocultismo',
        'Criar Selo',
        'Envolto em Mistério',
        'Especialista em Elemento',
        'Ferramentas Paranormais',
        'Fluxo de Poder',
        'Guiado pelo Paranormal',
        'Identificação Paranormal',
        'Improvisar Componentes',
        'Intuição Paranormal',
        'Mestre em Elemento',
        'Ritual Potente',
        'Ritual Predileto',
        'Tatuagem Ritualística',
        'Transcender',
        'Treinamento em Perícia',
        'Deixe os Sussurros Guiarem',
        'Domínio Esotérico',
        'Estalos Macabros',
        'Minha Dor me Impulsiona',
        'Nos Olhos do Monstro',
        'Olhar Sinistro',
        'Sentido Premonitório',
        'Sincronia Paranormal',
        'Traçado Conjuratório',
      ],
      trails: [
        OrdemTrailDefinition(
          name: 'Conduíte',
          abilities: {
            10: 'Ampliar Ritual',
            40: 'Acelerar Ritual',
            65: 'Anular Ritual',
            99: 'Canalizar o Medo',
          },
          beginnerTip: 'Altera alcance, velocidade e defesa contra rituais.',
        ),
        OrdemTrailDefinition(
          name: 'Flagelador',
          abilities: {
            10: 'Poder do Flagelo',
            40: 'Abraçar a Dor',
            65: 'Absorver Agonia',
            99: 'Medo Tangível',
          },
          beginnerTip: 'Converte sofrimento em recursos e resistência.',
        ),
        OrdemTrailDefinition(
          name: 'Graduado',
          abilities: {
            10: 'Saber Ampliado',
            40: 'Grimório Ritualístico',
            65: 'Rituais Eficientes',
            99: 'Conhecendo o Medo',
          },
          beginnerTip: 'Aumenta opções de rituais conhecidos e sua eficácia.',
        ),
        OrdemTrailDefinition(
          name: 'Intuitivo',
          abilities: {
            10: 'Mente Sã',
            40: 'Presença Poderosa',
            65: 'Inabalável',
            99: 'Presença do Medo',
          },
          beginnerTip: 'Prioriza resistência mental e estabilidade paranormal.',
        ),
        OrdemTrailDefinition(
          name: 'Lâmina Paranormal',
          abilities: {
            10: 'Lâmina Maldita',
            40: 'Gladiador Paranormal',
            65: 'Conjuração Marcial',
            99: 'Lâmina do Medo',
          },
          beginnerTip: 'Combina conjuração de rituais com ataques de arma.',
        ),
        OrdemTrailDefinition(
          name: 'Exorcista',
          abilities: {
            10: 'Revelação do Mal',
            40: 'Poder da Fé',
            65: 'Parareligiosidade',
            99: 'Chagas da Resistência',
          },
          beginnerTip: 'Sobrevivendo ao Horror: fé e doutrina aplicadas contra o paranormal.',
        ),
        OrdemTrailDefinition(
          name: 'Possuído',
          abilities: {
            10: 'Poder Não Desejado',
            40: 'As Sombras Dentro de Mim',
            65: 'Ele Me Ensina',
            99: 'Tornamo-nos Um',
          },
          beginnerTip: 'Sobrevivendo ao Horror: poderes de uma entidade que habita o agente.',
        ),
      ],
    ),
    OrdemClassDefinition(
      name: 'Sobrevivente',
      initialPv: 8,
      pvPerAdvance: 2,
      initialPe: 2,
      pePerAdvance: 1,
      initialSan: 8,
      sanPerAdvance: 2,
      beginnerTip: 'Classe opcional de terror: uma pessoa comum que precisa fugir, improvisar e se proteger.',
      skillRule: 'Escolha 1 + Intelecto perícias treinadas.',
      isSurvivor: true,
      addAttributePerAdvance: false,
      fixedFeatures: {1: 'Empenho', 3: 'Aumento de atributo', 5: 'Cicatrizado'},
      classPowers: [],
      trails: [
        OrdemTrailDefinition(
          name: 'Durão',
          abilities: {2: 'Durão', 4: 'Pancada Forte'},
          beginnerTip: 'Prioriza resistência e proteção em momentos de perigo.',
        ),
        OrdemTrailDefinition(
          name: 'Esperto',
          abilities: {2: 'Esperto', 4: 'Entendido'},
          beginnerTip:
              'Usa conhecimento e improvisação para escapar de ameaças.',
        ),
        OrdemTrailDefinition(
          name: 'Esotérico',
          abilities: {2: 'Esotérico', 4: 'Iniciado'},
          beginnerTip: 'Tenta compreender sinais paranormais; no estágio 4 aprende um ritual.',
        ),
      ],
    ),
  ];

  static const skills = <OrdemSkillDefinition>[
    OrdemSkillDefinition(
      name: 'Acrobacia',
      attribute: 'Agilidade',
      description:
          'Equilibrar-se, amortecer quedas e fazer manobras corporais.',
      loadPenalty: true,
    ),
    OrdemSkillDefinition(
      name: 'Adestramento',
      attribute: 'Presença',
      description:
          'Acalmar, conduzir, treinar ou entender o comportamento de animais.',
      trainedOnly: true,
    ),
    OrdemSkillDefinition(
      name: 'Artes',
      attribute: 'Presença',
      description:
          'Apresentar, criar ou reconhecer trabalhos e técnicas artísticas.',
      trainedOnly: true,
    ),
    OrdemSkillDefinition(
      name: 'Atletismo',
      attribute: 'Força',
      description: 'Correr, escalar, saltar, nadar e realizar esforço físico.',
    ),
    OrdemSkillDefinition(
      name: 'Atualidades',
      attribute: 'Intelecto',
      description: 'Recordar notícias, cultura popular e fatos do mundo atual.',
    ),
    OrdemSkillDefinition(
      name: 'Ciências',
      attribute: 'Intelecto',
      description:
          'Usar conhecimento científico para explicar ou investigar fenômenos.',
      trainedOnly: true,
    ),
    OrdemSkillDefinition(
      name: 'Crime',
      attribute: 'Agilidade',
      description:
          'Arrombar, furtar, sabotar ou realizar outras ações ilícitas.',
      trainedOnly: true,
      loadPenalty: true,
      requiresKit: true,
    ),
    OrdemSkillDefinition(
      name: 'Diplomacia',
      attribute: 'Presença',
      description: 'Negociar, persuadir, obter cooperação e acalmar pessoas.',
    ),
    OrdemSkillDefinition(
      name: 'Enganação',
      attribute: 'Presença',
      description: 'Mentir, disfarçar-se, fintar ou criar uma distração.',
      requiresKit: true,
    ),
    OrdemSkillDefinition(
      name: 'Fortitude',
      attribute: 'Vigor',
      description:
          'Resistir a doenças, venenos, fadiga e outras ameaças ao corpo.',
    ),
    OrdemSkillDefinition(
      name: 'Furtividade',
      attribute: 'Agilidade',
      description: 'Esconder-se, mover-se sem ser notado ou seguir alguém discretamente.',
      loadPenalty: true,
    ),
    OrdemSkillDefinition(
      name: 'Iniciativa',
      attribute: 'Agilidade',
      description: 'Reagir rapidamente quando começa uma cena de ação.',
    ),
    OrdemSkillDefinition(
      name: 'Intimidação',
      attribute: 'Presença',
      description: 'Ameaçar, coagir ou assustar alguém.',
    ),
    OrdemSkillDefinition(
      name: 'Intuição',
      attribute: 'Presença',
      description:
          'Perceber intenções, emoções ou sinais de que algo não está certo.',
    ),
    OrdemSkillDefinition(
      name: 'Investigação',
      attribute: 'Intelecto',
      description: 'Procurar pistas, examinar evidências e ligar informações.',
    ),
    OrdemSkillDefinition(
      name: 'Luta',
      attribute: 'Força',
      description: 'Acertar ataques corpo a corpo e disputar ações físicas.',
    ),
    OrdemSkillDefinition(
      name: 'Medicina',
      attribute: 'Intelecto',
      description:
          'Prestar primeiros socorros e tratar ferimentos, doenças ou venenos.',
      requiresKit: true,
    ),
    OrdemSkillDefinition(
      name: 'Ocultismo',
      attribute: 'Intelecto',
      description:
          'Identificar rituais, criaturas, objetos e fenômenos paranormais.',
      trainedOnly: true,
    ),
    OrdemSkillDefinition(
      name: 'Percepção',
      attribute: 'Presença',
      description:
          'Notar detalhes, sons, movimentos ou ameaças usando os sentidos.',
    ),
    OrdemSkillDefinition(
      name: 'Pilotagem',
      attribute: 'Agilidade',
      description: 'Conduzir veículos e realizar manobras durante a direção.',
      trainedOnly: true,
    ),
    OrdemSkillDefinition(
      name: 'Pontaria',
      attribute: 'Agilidade',
      description:
          'Acertar ataques à distância com armas ou objetos arremessados.',
    ),
    OrdemSkillDefinition(
      name: 'Profissão',
      attribute: 'Intelecto',
      description:
          'Aplicar conhecimentos de uma profissão definida com a mesa.',
      trainedOnly: true,
    ),
    OrdemSkillDefinition(
      name: 'Reflexos',
      attribute: 'Agilidade',
      description: 'Escapar de explosões, armadilhas e efeitos que exigem reação rápida.',
    ),
    OrdemSkillDefinition(
      name: 'Religião',
      attribute: 'Presença',
      description:
          'Reconhecer crenças, ritos, símbolos e tradições religiosas.',
      trainedOnly: true,
    ),
    OrdemSkillDefinition(
      name: 'Sobrevivência',
      attribute: 'Intelecto',
      description: 'Orientar-se, rastrear, encontrar recursos e lidar com perigos naturais.',
    ),
    OrdemSkillDefinition(
      name: 'Tática',
      attribute: 'Intelecto',
      description:
          'Analisar terreno, estratégias, forças e riscos de uma situação.',
      trainedOnly: true,
    ),
    OrdemSkillDefinition(
      name: 'Tecnologia',
      attribute: 'Intelecto',
      description:
          'Usar, consertar ou entender dispositivos e sistemas tecnológicos.',
      trainedOnly: true,
      requiresKit: true,
    ),
    OrdemSkillDefinition(
      name: 'Vontade',
      attribute: 'Presença',
      description: 'Resistir a medo, pressão mental, manipulação e efeitos psicológicos.',
    ),
  ];

  static const paranormalPowers = <OrdemParanormalPowerDefinition>[
    OrdemParanormalPowerDefinition(
      name: 'Aprender Ritual',
      element: 'Geral',
      summary:
          'Aprende um ritual de 1º círculo e pode substituir um conhecido.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Resistir a Conhecimento',
      element: 'Conhecimento',
      summary: 'Recebe resistência contra efeitos de Conhecimento.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Resistir a Energia',
      element: 'Energia',
      summary: 'Recebe resistência contra efeitos de Energia.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Resistir a Morte',
      element: 'Morte',
      summary: 'Recebe resistência contra efeitos de Morte.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Resistir a Sangue',
      element: 'Sangue',
      summary: 'Recebe resistência contra efeitos de Sangue.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Expansão de Conhecimento',
      element: 'Conhecimento',
      requiredElementPowers: 1,
      summary: 'Aprende um poder de classe que não pertence à sua classe.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Percepção Paranormal',
      element: 'Conhecimento',
      requiredElementPowers: 1,
      summary: 'Ajuda a encontrar pistas durante cenas de investigação.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Precognição',
      element: 'Conhecimento',
      requiredElementPowers: 1,
      summary: 'Aumenta Defesa e resistência contra perigos iminentes.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Sensitivo',
      element: 'Conhecimento',
      summary: 'Percebe emoções e intenções de outros seres.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Visão do Oculto',
      element: 'Conhecimento',
      summary: 'Percebe manifestações paranormais e enxerga no escuro.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Afortunado',
      element: 'Energia',
      summary: 'Pode refazer resultados ruins em dados, conforme a afinidade.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Campo Protetor',
      element: 'Energia',
      requiredElementPowers: 1,
      summary: 'Canaliza Energia para fortalecer a esquiva.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Causalidade Fortuita',
      element: 'Energia',
      summary: 'Facilita encontrar pistas durante a investigação.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Golpe de Sorte',
      element: 'Energia',
      requiredElementPowers: 1,
      summary: 'Aprimora a margem ou o multiplicador de crítico dos ataques.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Manipular Entropia',
      element: 'Energia',
      requiredElementPowers: 1,
      summary: 'Interfere nos dados de perícia de outro ser.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Encarar a Morte',
      element: 'Morte',
      summary: 'Aumenta o limite de gasto de PE durante cenas de ação.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Escapar da Morte',
      element: 'Morte',
      requiredElementPowers: 1,
      summary: 'Uma vez por cena, evita cair a 0 PV em certas situações.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Potencial Aprimorado',
      element: 'Morte',
      summary: 'Aumenta a reserva máxima de PE conforme o NEX.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Potencial Reaproveitado',
      element: 'Morte',
      summary: 'Recupera PE temporários ao resistir a efeitos.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Surto Temporal',
      element: 'Morte',
      minimumNex: 5,
      requiredElementPowers: 2,
      summary: 'Permite realizar uma ação padrão adicional em uma cena.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Anatomia Insana',
      element: 'Sangue',
      requiredElementPowers: 2,
      summary: 'Reduz ou ignora efeitos adicionais de ataques críticos.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Arma de Sangue',
      element: 'Sangue',
      summary: 'Manifesta uma arma natural de Sangue para atacar.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Sangue de Ferro',
      element: 'Sangue',
      summary: 'Aumenta PV máximos conforme o NEX.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Sangue Fervente',
      element: 'Sangue',
      requiredElementPowers: 2,
      summary: 'Aprimora Força ou Agilidade enquanto estiver machucado.',
    ),
    OrdemParanormalPowerDefinition(
      name: 'Sangue Vivo',
      element: 'Sangue',
      requiredElementPowers: 1,
      summary: 'Recupera PV ao ficar machucado durante a cena.',
    ),
  ];

  static const origins = <String>[
    'Acadêmico',
    'Agente de Saúde',
    'Amnésico',
    'Artista',
    'Atleta',
    'Chef',
    'Cientista Forense',
    'Criminoso',
    'Cultista Arrependido',
    'Desgarrado',
    'Dublê',
    'Engenheiro',
    'Escritor',
    'Executivo',
    'Gaudério Abutre',
    'Ginasta',
    'Investigador',
    'Jornalista',
    'Lutador',
    'Magnata',
    'Mercenário',
    'Militar',
    'Operário',
    'Policial',
    'Professor',
    'Religioso',
    'Revoltado',
    'Servidor Público',
    'Teórico da Conspiração',
    'T.I.',
    'Trabalhador Rural',
    'Trambiqueiro',
    'Universitário',
    'Vítima',
    'Amigo dos Animais',
    'Astronauta',
    'Chef do Outro Lado',
    'Colegial',
    'Cosplayer',
    'Diplomata',
    'Explorador',
    'Experimento',
    'Fanático por Criaturas',
    'Fotógrafo',
    'Inventor Paranormal',
    'Jovem Místico',
    'Legista do Turno da Noite',
    'Mateiro',
    'Mergulhador',
    'Motorista',
    'Nerd Entusiasta',
    'Profetizado',
    'Psicólogo',
    'Repórter Investigativo',
  ];

  static const originPowers = <String, String>{
    'Acadêmico': 'Saber é Poder',
    'Agente de Saúde': 'Técnica Medicinal',
    'Amnésico': 'Vislumbres do Passado',
    'Artista': 'Magnum Opus',
    'Atleta': '110%',
    'Chef': 'Ingrediente Secreto',
    'Cientista Forense': 'Investigação Científica',
    'Criminoso': 'O Crime Compensa',
    'Cultista Arrependido': 'Traços do Outro Lado',
    'Desgarrado': 'Calejado',
    'Dublê': 'Destemido',
    'Engenheiro': 'Ferramentas Favoritas',
    'Escritor': 'Bagagem de Leitura',
    'Executivo': 'Processo Otimizado',
    'Gaudério Abutre': 'Fraternidade Gaudéria',
    'Ginasta': 'Mobilidade Acrobática',
    'Investigador': 'Faro para Pistas',
    'Jornalista': 'Fontes Confiáveis',
    'Lutador': 'Mão Pesada',
    'Magnata': 'Patrocinador da Ordem',
    'Mercenário': 'Posição de Combate',
    'Militar': 'Para Bellum',
    'Operário': 'Ferramenta de Trabalho',
    'Policial': 'Patrulha',
    'Professor': 'Aula de Campo',
    'Religioso': 'Acalentar',
    'Revoltado': 'Antes Só',
    'Servidor Público': 'Espírito Cívico',
    'Teórico da Conspiração': 'Eu Já Sabia',
    'T.I.': 'Motor de Busca',
    'Trabalhador Rural': 'Desbravador',
    'Trambiqueiro': 'Impostor',
    'Universitário': 'Dedicação',
    'Vítima': 'Cicatrizes Psicológicas',
    'Amigo dos Animais': 'Companheiro Animal',
    'Astronauta': 'Acostumado ao Extremo',
    'Chef do Outro Lado': 'Fome do Outro Lado',
    'Colegial': 'Poder da Amizade',
    'Cosplayer': 'Não É Fantasia, É Cosplay!',
    'Diplomata': 'Conexões',
    'Explorador': 'Manual do Sobrevivente',
    'Experimento': 'Mutação',
    'Fanático por Criaturas': 'Conhecimento Oculto',
    'Fotógrafo': 'Através da Lente',
    'Inventor Paranormal': 'Invenção Paranormal',
    'Jovem Místico': 'A Culpa é das Estrelas',
    'Legista do Turno da Noite': 'Luto Habitual',
    'Mateiro': 'Mapa Celeste',
    'Mergulhador': 'Fôlego de Nadador',
    'Motorista': 'Mãos no Volante',
    'Nerd Entusiasta': 'O Inteligentão',
    'Profetizado': 'Luta ou Fuga',
    'Psicólogo': 'Terapia',
    'Repórter Investigativo': 'Encontrar a Verdade',
  };

  static const originPowerDescriptions = <String, String>{
    'Acadêmico': 'Quando faz um teste usando Intelecto, pode gastar 2 PE para receber +5 nesse teste.',
    'Agente de Saúde': 'Sempre que cura um personagem, adiciona seu Intelecto ao total de PV curados.',
    'Amnésico': 'Uma vez por sessão, pode fazer um teste de Intelecto (DT 10) para reconhecer pessoas ou lugares familiares. Se passar, recebe 1d4 PE temporários e, a critério do mestre, uma informação útil.',
    'Artista': 'Uma vez por missão, pode determinar que uma pessoa envolvida em uma cena de interação reconheça sua obra. Recebe +5 em testes de Presença e perícias baseadas em Presença contra essa pessoa.',
    'Atleta': 'Quando faz um teste de perícia usando Força ou Agilidade (exceto Luta e Pontaria), pode gastar 2 PE para receber +5 no teste.',
    'Amigo dos Animais': 'Entende intenções de animais e pode usar Adestramento para mudar sua atitude. Seu animal aliado melhora os benefícios em NEX 35% e 70%; perdê-lo tem consequências graves.',
    'Astronauta': 'Ao sofrer dano de fogo, frio ou mental, pode gastar PE para reduzir o dano em 5; o custo aumenta em 1 PE a cada uso adicional na mesma cena.',
    'Chef do Outro Lado': 'Obtém ingredientes de criaturas paranormais e pode preparar pratos com efeitos de resistência ou vulnerabilidade. Comer esses pratos causa perda permanente de Sanidade.',
    'Colegial': 'Escolhe um personagem como melhor amigo; enquanto estiverem próximos e puderem se ver, recebe +2 em todos os testes de perícia.',
    'Cosplayer': 'Pode fazer testes de disfarce com Artes e recebe +2 em testes de perícia quando usa um cosplay relacionado à tarefa.',
    'Diplomata': 'Recebe +2 em Diplomacia e pode usar contatos para substituir por Diplomacia um teste de perícia ligado ao conhecimento deles.',
    'Explorador': 'Pode gastar 2 PE para receber +5 em testes de resistência contra perigos ambientais e condições adversas; descanso ruim conta como normal nos interlúdios.',
    'Experimento': 'Recebe resistência a dano 2 e +2 em uma perícia originalmente baseada em Força, Agilidade ou Vigor, mas sofre penalidade em Diplomacia.',
    'Fanático por Criaturas': 'Pode identificar criaturas paranormais com Ocultismo usando imagens, rastros ou outros indícios; ao passar, recebe +2 em testes contra a criatura até o fim da missão.',
    'Fotógrafo': 'Ao investigar ou procurar pistas através de uma câmera ou fotografias, pode gastar 2 PE para receber +5 no teste.',
    'Inventor Paranormal': 'Cria um invento de categoria 0 ligado a um ritual de 1º círculo. Ativa-o com Profissão (engenheiro), sem pagar PE; pode trocar o ritual no início de cada missão.',
    'Jovem Místico': 'Escolhe um número da sorte e pode gastar 1 PE por cena para tentar recebê-lo no d6; ao acertar, ganha +2 em testes de perícia até o fim da cena.',
    'Legista do Turno da Noite': 'Sofre metade do dano mental de cenas ligadas à rotina de legista e pode gastar 2 PE para receber +5 em Medicina para primeiros socorros ou necropsia.',
    'Mateiro': 'Desde que veja o céu, sabe os pontos cardeais e não se perde em locais já visitados. Também pode gastar 2 PE para repetir um teste de Sobrevivência e ficar com o melhor resultado.',
    'Mergulhador': 'Recebe +5 PV, prende a respiração por rodadas iguais ao dobro do Vigor e nada com deslocamento normal quando passa em Atletismo.',
    'Motorista': 'Não sofre penalidade de ataque em veículo em movimento e pode gastar 2 PE para receber +5 em Pilotagem ou em um teste de resistência enquanto pilota.',
    'Nerd Entusiasta':
        'Aumenta em um dado o bônus recebido pela ação de interlúdio ler.',
    'Profetizado': 'Recebe +2 em Vontade e, quando surge uma referência à própria premonição de morte, recebe +2 PE temporários até o fim da cena.',
    'Psicólogo': 'Pode usar Profissão (psicólogo) como Diplomacia e, uma vez por rodada, substituir um teste de resistência falho contra dano mental por um teste de Profissão.',
    'Repórter Investigativo': 'Pode usar Investigação no lugar de Diplomacia para persuadir ou mudar atitudes e gastar 2 PE para receber +5 em Investigação.',
  };

  static const classFeatureDescriptions = <String, String>{
    'Empenho': 'Quando faz um teste de perícia, pode gastar 1 PE para receber +2 nesse teste.',
  };

  static const originTrainedSkills = <String, String>{
    'Acadêmico': 'Ciências e Investigação',
    'Agente de Saúde': 'Intuição e Medicina',
    'Amnésico': 'Duas perícias à escolha do mestre',
    'Artista': 'Artes e Enganação',
    'Atleta': 'Acrobacia e Atletismo',
    'Chef': 'Fortitude e Profissão (cozinheiro)',
    'Criminoso': 'Crime e Furtividade',
    'Cultista Arrependido': 'Ocultismo e Religião',
    'Desgarrado': 'Fortitude e Sobrevivência',
    'Engenheiro': 'Profissão e Tecnologia',
    'Executivo': 'Diplomacia e Profissão',
    'Investigador': 'Investigação e Percepção',
    'Lutador': 'Luta e Reflexos',
    'Magnata': 'Diplomacia e Pilotagem',
    'Mercenário': 'Iniciativa e Intimidação',
    'Militar': 'Pontaria e Tática',
    'Operário': 'Fortitude e Profissão',
    'Policial': 'Percepção e Pontaria',
    'Religioso': 'Religião e Vontade',
    'Servidor Público': 'Intuição e Vontade',
    'Teórico da Conspiração': 'Investigação e Ocultismo',
    'T.I.': 'Investigação e Tecnologia',
    'Trabalhador Rural': 'Adestramento e Sobrevivência',
    'Trambiqueiro': 'Crime e Enganação',
    'Universitário': 'Atualidades e Investigação',
    'Vítima': 'Reflexos e Vontade',
    'Amigo dos Animais': 'Adestramento e Percepção',
    'Astronauta': 'Ciências e Fortitude',
    'Chef do Outro Lado': 'Ocultismo e Profissão (cozinheiro)',
    'Colegial': 'Atualidades e Tecnologia',
    'Cosplayer': 'Artes e Vontade',
    'Diplomata': 'Atualidades e Diplomacia',
    'Explorador': 'Fortitude e Sobrevivência',
    'Experimento': 'Atletismo e Fortitude',
    'Fanático por Criaturas': 'Investigação e Ocultismo',
    'Fotógrafo': 'Artes e Percepção',
    'Inventor Paranormal': 'Profissão (engenheiro) e Vontade',
    'Jovem Místico': 'Ocultismo e Religião',
    'Legista do Turno da Noite': 'Ciências e Medicina',
    'Mateiro': 'Percepção e Sobrevivência',
    'Mergulhador': 'Atletismo e Fortitude',
    'Motorista': 'Pilotagem e Reflexos',
    'Nerd Entusiasta': 'Ciências e Tecnologia',
    'Profetizado': 'Vontade e mais uma à escolha',
    'Psicólogo': 'Intuição e Profissão (psicólogo)',
    'Repórter Investigativo': 'Atualidades e Investigação',
  };

  static const originSkillSelections = <String, List<String>>{
    'Acadêmico': ['Ciências', 'Investigação'],
    'Agente de Saúde': ['Intuição', 'Medicina'],
    'Artista': ['Artes', 'Enganação'],
    'Atleta': ['Acrobacia', 'Atletismo'],
    'Chef': ['Fortitude', 'Profissão'],
    'Criminoso': ['Crime', 'Furtividade'],
    'Cultista Arrependido': ['Ocultismo', 'Religião'],
    'Desgarrado': ['Fortitude', 'Sobrevivência'],
    'Engenheiro': ['Profissão', 'Tecnologia'],
    'Executivo': ['Diplomacia', 'Profissão'],
    'Investigador': ['Investigação', 'Percepção'],
    'Lutador': ['Luta', 'Reflexos'],
    'Magnata': ['Diplomacia', 'Pilotagem'],
    'Mercenário': ['Iniciativa', 'Intimidação'],
    'Militar': ['Pontaria', 'Tática'],
    'Operário': ['Fortitude', 'Profissão'],
    'Policial': ['Percepção', 'Pontaria'],
    'Religioso': ['Religião', 'Vontade'],
    'Servidor Público': ['Intuição', 'Vontade'],
    'Teórico da Conspiração': ['Investigação', 'Ocultismo'],
    'T.I.': ['Investigação', 'Tecnologia'],
    'Trabalhador Rural': ['Adestramento', 'Sobrevivência'],
    'Trambiqueiro': ['Crime', 'Enganação'],
    'Universitário': ['Atualidades', 'Investigação'],
    'Vítima': ['Reflexos', 'Vontade'],
    'Amigo dos Animais': ['Adestramento', 'Percepção'],
    'Astronauta': ['Ciências', 'Fortitude'],
    'Chef do Outro Lado': ['Ocultismo', 'Profissão'],
    'Colegial': ['Atualidades', 'Tecnologia'],
    'Cosplayer': ['Artes', 'Vontade'],
    'Diplomata': ['Atualidades', 'Diplomacia'],
    'Explorador': ['Fortitude', 'Sobrevivência'],
    'Experimento': ['Atletismo', 'Fortitude'],
    'Fanático por Criaturas': ['Investigação', 'Ocultismo'],
    'Fotógrafo': ['Artes', 'Percepção'],
    'Inventor Paranormal': ['Profissão', 'Vontade'],
    'Jovem Místico': ['Ocultismo', 'Religião'],
    'Legista do Turno da Noite': ['Ciências', 'Medicina'],
    'Mateiro': ['Percepção', 'Sobrevivência'],
    'Mergulhador': ['Atletismo', 'Fortitude'],
    'Motorista': ['Pilotagem', 'Reflexos'],
    'Nerd Entusiasta': ['Ciências', 'Tecnologia'],
    'Profetizado': ['Vontade'],
    'Psicólogo': ['Intuição', 'Profissão'],
    'Repórter Investigativo': ['Atualidades', 'Investigação'],
  };

  static const protections = <OrdemProtectionDefinition>[
    OrdemProtectionDefinition(
      name: 'Proteção Leve',
      defenseBonus: 5,
      category: 'I',
      slots: 2,
      description: 'Jaqueta reforçada ou colete leve.',
    ),
    OrdemProtectionDefinition(
      name: 'Proteção Pesada',
      defenseBonus: 10,
      category: 'II',
      slots: 5,
      description: 'Proteção reforçada; também concede resistência física.',
    ),
    OrdemProtectionDefinition(
      name: 'Escudo',
      defenseBonus: 2,
      category: 'I',
      slots: 2,
      description: 'Precisa ser empunhado; soma Defesa com a proteção.',
    ),
  ];

  static const coreItems = <OrdemCoreItemDefinition>[
    OrdemCoreItemDefinition(
      name: 'Kit de perícia',
      category: '0',
      slots: 1,
      kind: 'Acessório',
      description: 'Conjunto de ferramentas que permite realizar usos específicos de certas perícias. O mestre define quais ferramentas são necessárias para cada tarefa.',
    ),
    OrdemCoreItemDefinition(
      name: 'Utensílio',
      category: 'I',
      slots: 1,
      kind: 'Acessório',
      description: 'Objeto apropriado para auxiliar uma perícia específica. Sua utilidade depende de como a ferramenta se relaciona com a tarefa.',
    ),
    OrdemCoreItemDefinition(
      name: 'Vestimenta',
      category: 'I',
      slots: 1,
      kind: 'Acessório',
      description: 'Peça de roupa adequada a uma atividade ou perícia. Defina com o mestre qual perícia ela favorece e quando o benefício se aplica.',
    ),
    OrdemCoreItemDefinition(
      name: 'Granada de atordoamento',
      category: '0',
      slots: 1,
      kind: 'Explosivo',
      description: 'Explosivo projetado para atordoar pessoas próximas ao ponto de detonação e abrir uma oportunidade para a equipe agir.',
    ),
    OrdemCoreItemDefinition(
      name: 'Granada de fragmentação',
      category: 'I',
      slots: 1,
      kind: 'Explosivo',
      description: 'Explosivo que espalha fragmentos e causa dano de perfuração na área da detonação.',
    ),
    OrdemCoreItemDefinition(
      name: 'Granada de fumaça',
      category: '0',
      slots: 1,
      kind: 'Explosivo',
      description: 'Libera uma nuvem de fumaça densa que bloqueia a visão através da área afetada.',
    ),
    OrdemCoreItemDefinition(
      name: 'Granada incendiária',
      category: 'I',
      slots: 1,
      kind: 'Explosivo',
      description: 'Explosivo incendiário que causa dano de fogo e pode deixar alvos em chamas.',
    ),
    OrdemCoreItemDefinition(
      name: 'Mina antipessoal',
      category: 'I',
      slots: 1,
      kind: 'Explosivo',
      description: 'Explosivo que pode ser instalado como armadilha e detonado remotamente quando alguém se aproxima.',
    ),
    OrdemCoreItemDefinition(
      name: 'Algemas',
      category: '0',
      slots: 1,
      kind: 'Operacional',
      description: 'Equipamento para conter uma pessoa já capturada. A aplicação e a possibilidade de escapar dependem da situação e das regras da cena.',
    ),
    OrdemCoreItemDefinition(
      name: 'Arpéu',
      category: '0',
      slots: 1,
      kind: 'Operacional',
      description: 'Gancho e corda para alcançar pontos elevados ou atravessar obstáculos. A utilização pode exigir um teste, conforme o desafio.',
    ),
    OrdemCoreItemDefinition(
      name: 'Bandoleira',
      category: 'I',
      slots: 1,
      kind: 'Operacional',
      description: 'Acessório que mantém o equipamento preso ao corpo e mais acessível durante a missão.',
    ),
    OrdemCoreItemDefinition(
      name: 'Binóculos',
      category: '0',
      slots: 1,
      kind: 'Operacional',
      description: 'Permite observar objetos ou pessoas distantes com mais clareza. Não substitui testes nem elimina obstáculos à visão.',
    ),
    OrdemCoreItemDefinition(
      name: 'Bloqueador de sinal',
      category: 'I',
      slots: 1,
      kind: 'Operacional',
      description: 'Emite interferência que pode atrapalhar comunicações e sinais na região. O alcance e os aparelhos afetados dependem da ficha do item.',
    ),
    OrdemCoreItemDefinition(
      name: 'Cicatrizante',
      category: 'I',
      slots: 1,
      kind: 'Consumível',
      description: 'Material de primeiros socorros usado para tratar ferimentos e ajudar um agente durante a missão.',
    ),
    OrdemCoreItemDefinition(
      name: 'Corda',
      category: '0',
      slots: 1,
      kind: 'Operacional',
      description: 'Corda resistente que pode servir para amarrar, escalar ou puxar objetos. A dificuldade depende do peso, da ancoragem e da situação.',
    ),
    OrdemCoreItemDefinition(
      name: 'Equipamento de sobrevivência',
      category: '0',
      slots: 2,
      kind: 'Operacional',
      description: 'Conjunto de suprimentos e ferramentas úteis para acampamento, deslocamento e outras atividades de campo.',
    ),
    OrdemCoreItemDefinition(
      name: 'Lanterna tática',
      category: 'I',
      slots: 1,
      kind: 'Operacional',
      description: 'Fonte de luz portátil para explorar locais escuros. A iluminação pode denunciar a posição do grupo ou ser bloqueada por obstáculos.',
    ),
    OrdemCoreItemDefinition(
      name: 'Máscara de gás',
      category: '0',
      slots: 1,
      kind: 'Operacional',
      description: 'Protege a respiração contra determinados gases e partículas. Não garante proteção contra todo agente ou perigo ambiental.',
    ),
    OrdemCoreItemDefinition(
      name: 'Mochila militar',
      category: 'I',
      slots: 0,
      kind: 'Operacional',
      description: 'Mochila de transporte que não ocupa espaços e aumenta em 2 espaços a capacidade de carga.',
    ),
    OrdemCoreItemDefinition(
      name: 'Óculos de visão térmica',
      category: 'I',
      slots: 1,
      kind: 'Operacional',
      description: 'Ajuda a identificar fontes de calor em condições de pouca luz. Não revela automaticamente a natureza ou identidade do que foi detectado.',
    ),
    OrdemCoreItemDefinition(
      name: 'Pé de cabra',
      category: '0',
      slots: 1,
      kind: 'Operacional',
      description: 'Ferramenta robusta usada para fazer alavanca e forçar portas ou objetos. O resultado depende da resistência do obstáculo.',
    ),
    OrdemCoreItemDefinition(
      name: 'Pistola de dardos',
      category: 'I',
      slots: 1,
      kind: 'Arma',
      description: 'Arma que dispara dardos. A munição carregada determina o efeito produzido no alvo.',
    ),
    OrdemCoreItemDefinition(
      name: 'Pistola sinalizadora',
      category: '0',
      slots: 1,
      kind: 'Arma',
      description: 'Dispara um sinalizador que pode iluminar o local ou chamar atenção. O efeito concreto depende do ambiente e da cena.',
    ),
    OrdemCoreItemDefinition(
      name: 'Soqueira',
      category: '0',
      slots: 1,
      kind: 'Arma',
      description:
          'Acessório de combate usado para reforçar golpes desarmados.',
    ),
    OrdemCoreItemDefinition(
      name: 'Spray de pimenta',
      category: 'I',
      slots: 1,
      kind: 'Operacional',
      description: 'Spray de curto alcance para tentar incapacitar um alvo. Aplique o teste e os efeitos descritos na ficha do equipamento.',
    ),
    OrdemCoreItemDefinition(
      name: 'Taser',
      category: 'I',
      slots: 1,
      kind: 'Arma',
      description: 'Dispositivo de eletrochoque usado para incapacitar um alvo atingido.',
    ),
    OrdemCoreItemDefinition(
      name: 'Traje hazmat',
      category: 'I',
      slots: 2,
      kind: 'Proteção',
      description: 'Traje de proteção destinado a reduzir a exposição a agentes químicos e riscos ambientais. Não presume imunidade a qualquer perigo.',
    ),
    OrdemCoreItemDefinition(
      name: 'Amarras de elemento',
      category: 'II',
      slots: 1,
      kind: 'Paranormal',
      description: 'Amarras de natureza paranormal associadas a um elemento, usadas para conter ou afetar alvos ligados ao Outro Lado.',
    ),
    OrdemCoreItemDefinition(
      name: 'Câmera de aura paranormal',
      category: 'II',
      slots: 1,
      kind: 'Paranormal',
      description: 'Equipamento para registrar imagens relacionadas a manifestações paranormais. A imagem obtida pode servir como evidência para investigação.',
    ),
    OrdemCoreItemDefinition(
      name: 'Componentes ritualísticos',
      category: '0',
      slots: 1,
      kind: 'Paranormal',
      description: 'Componentes empregados na conjuração de rituais. Verifique na regra do ritual se são exigidos e como interagem com a conjuração.',
    ),
    OrdemCoreItemDefinition(
      name: 'Emissor de pulsos paranormais',
      category: 'II',
      slots: 1,
      kind: 'Paranormal',
      description: 'Emite pulsos paranormais capazes de atrair ou afastar manifestações do Outro Lado.',
    ),
    OrdemCoreItemDefinition(
      name: 'Escuta de ruídos paranormais',
      category: 'II',
      slots: 1,
      kind: 'Paranormal',
      description: 'Registra ruídos paranormais para que possam ser ouvidos e analisados depois. A gravação não identifica sozinha a origem do som.',
    ),
    OrdemCoreItemDefinition(
      name: 'Medidor de estabilidade da Membrana',
      category: 'II',
      slots: 1,
      kind: 'Paranormal',
      description: 'Instrumento para avaliar a estabilidade da Membrana em uma área. A leitura auxilia a investigação, mas não explica por si só a causa da alteração.',
    ),
    OrdemCoreItemDefinition(
      name: 'Scanner de manifestação paranormal',
      category: 'II',
      slots: 1,
      kind: 'Paranormal',
      description: 'Procura manifestações paranormais ligadas ao elemento selecionado, ajudando a equipe a localizar atividade do Outro Lado.',
    ),
  ];

  static const weapons = <OrdemWeaponDefinition>[
    OrdemWeaponDefinition(
      name: 'Coronhada',
      category: '0',
      damage: '1d4/1d6',
      critical: 'x2',
      range: '—',
      damageType: 'Impacto',
      slots: 0,
      group: 'Arma simples · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Faca',
      category: '0',
      damage: '1d4',
      critical: '19',
      range: 'Curto',
      damageType: 'Corte',
      slots: 1,
      group: 'Arma simples · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Martelo',
      category: '0',
      damage: '1d6',
      critical: 'x2',
      range: '—',
      damageType: 'Impacto',
      slots: 1,
      group: 'Arma simples · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Punhal',
      category: '0',
      damage: '1d4',
      critical: 'x3',
      range: '—',
      damageType: 'Perfuração',
      slots: 1,
      group: 'Arma simples · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Machete',
      category: '0',
      damage: '1d6',
      critical: '19',
      range: '—',
      damageType: 'Corte',
      slots: 1,
      group: 'Arma simples · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Bastão',
      category: '0',
      damage: '1d6/1d8',
      critical: 'x2',
      range: '—',
      damageType: 'Impacto',
      slots: 1,
      group: 'Arma simples · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Cajado',
      category: '0',
      damage: '1d6/1d6',
      critical: 'x2',
      range: '—',
      damageType: 'Impacto',
      slots: 2,
      group: 'Arma simples · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Lança',
      category: '0',
      damage: '1d6',
      critical: 'x2',
      range: 'Curto',
      damageType: 'Perfuração',
      slots: 1,
      group: 'Arma simples · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Arco',
      category: '0',
      damage: '1d6',
      critical: 'x3',
      range: 'Médio',
      damageType: 'Perfuração',
      slots: 2,
      group: 'Arma simples · disparo',
    ),
    OrdemWeaponDefinition(
      name: 'Besta',
      category: '0',
      damage: '1d8',
      critical: '19',
      range: 'Médio',
      damageType: 'Perfuração',
      slots: 2,
      group: 'Arma simples · disparo',
    ),
    OrdemWeaponDefinition(
      name: 'Pistola',
      category: 'I',
      damage: '1d12',
      critical: '18',
      range: 'Curto',
      damageType: 'Balístico',
      slots: 1,
      group: 'Arma simples · fogo',
    ),
    OrdemWeaponDefinition(
      name: 'Revólver',
      category: 'I',
      damage: '2d6',
      critical: '19/x3',
      range: 'Curto',
      damageType: 'Balístico',
      slots: 1,
      group: 'Arma simples · fogo',
    ),
    OrdemWeaponDefinition(
      name: 'Fuzil de caça',
      category: 'I',
      damage: '2d8',
      critical: '19/x3',
      range: 'Médio',
      damageType: 'Balístico',
      slots: 2,
      group: 'Arma simples · fogo',
    ),
    OrdemWeaponDefinition(
      name: 'Machadinha',
      category: '0',
      damage: '1d6',
      critical: 'x3',
      range: 'Curto',
      damageType: 'Corte',
      slots: 1,
      group: 'Arma tática · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Nunchaku',
      category: '0',
      damage: '1d8',
      critical: 'x2',
      range: '—',
      damageType: 'Impacto',
      slots: 1,
      group: 'Arma tática · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Corrente',
      category: '0',
      damage: '1d8',
      critical: 'x2',
      range: '—',
      damageType: 'Impacto',
      slots: 1,
      group: 'Arma tática · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Espada',
      category: 'I',
      damage: '1d8/1d10',
      critical: '19',
      range: '—',
      damageType: 'Corte',
      slots: 1,
      group: 'Arma tática · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Florete',
      category: 'I',
      damage: '1d6',
      critical: '18',
      range: '—',
      damageType: 'Corte',
      slots: 1,
      group: 'Arma tática · corpo a corpo ágil',
    ),
    OrdemWeaponDefinition(
      name: 'Machado',
      category: 'I',
      damage: '1d8',
      critical: 'x3',
      range: '—',
      damageType: 'Corte',
      slots: 1,
      group: 'Arma tática · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Maça',
      category: 'I',
      damage: '2d4',
      critical: 'x2',
      range: '—',
      damageType: 'Impacto',
      slots: 1,
      group: 'Arma tática · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Acha',
      category: 'I',
      damage: '1d12',
      critical: 'x3',
      range: '—',
      damageType: 'Corte',
      slots: 2,
      group: 'Arma tática · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Gadanho',
      category: 'I',
      damage: '2d4',
      critical: 'x4',
      range: '—',
      damageType: 'Corte',
      slots: 2,
      group: 'Arma tática · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Marreta',
      category: 'I',
      damage: '3d4',
      critical: 'x2',
      range: '—',
      damageType: 'Impacto',
      slots: 2,
      group: 'Arma tática · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Montante',
      category: 'I',
      damage: '2d6',
      critical: '19',
      range: '—',
      damageType: 'Corte',
      slots: 2,
      group: 'Arma tática · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Motosserra',
      category: 'I',
      damage: '3d6',
      critical: 'x2',
      range: '—',
      damageType: 'Corte',
      slots: 2,
      group: 'Arma tática · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Arco composto',
      category: 'I',
      damage: '1d10',
      critical: 'x3',
      range: 'Médio',
      damageType: 'Perfuração',
      slots: 2,
      group: 'Arma tática · disparo',
    ),
    OrdemWeaponDefinition(
      name: 'Balestra',
      category: 'I',
      damage: '1d12',
      critical: '19',
      range: 'Médio',
      damageType: 'Perfuração',
      slots: 2,
      group: 'Arma tática · disparo',
    ),
    OrdemWeaponDefinition(
      name: 'Submetralhadora',
      category: 'I',
      damage: '2d6',
      critical: '19/x3',
      range: 'Curto',
      damageType: 'Balístico',
      slots: 1,
      group: 'Arma tática · fogo',
    ),
    OrdemWeaponDefinition(
      name: 'Katana',
      category: 'I',
      damage: '1d10',
      critical: '19',
      range: '—',
      damageType: 'Corte',
      slots: 2,
      group: 'Arma tática · corpo a corpo',
    ),
    OrdemWeaponDefinition(
      name: 'Espingarda',
      category: 'I',
      damage: '4d6',
      critical: 'x3',
      range: 'Curto',
      damageType: 'Balístico',
      slots: 2,
      group: 'Arma tática · fogo',
    ),
    OrdemWeaponDefinition(
      name: 'Fuzil de assalto',
      category: 'II',
      damage: '2d10',
      critical: '19/x3',
      range: 'Médio',
      damageType: 'Balístico',
      slots: 2,
      group: 'Arma tática · fogo',
    ),
    OrdemWeaponDefinition(
      name: 'Fuzil de precisão',
      category: 'III',
      damage: '2d10',
      critical: '19/x3',
      range: 'Longo',
      damageType: 'Balístico',
      slots: 2,
      group: 'Arma tática · fogo',
    ),
    OrdemWeaponDefinition(
      name: 'Metralhadora',
      category: 'II',
      damage: '2d12',
      critical: '19/x3',
      range: 'Médio',
      damageType: 'Balístico',
      slots: 2,
      group: 'Arma pesada · fogo',
    ),
    OrdemWeaponDefinition(
      name: 'Bazuca',
      category: 'III',
      damage: '10d8',
      critical: 'x2',
      range: 'Médio',
      damageType: 'Impacto',
      slots: 2,
      group: 'Arma pesada · fogo',
    ),
    OrdemWeaponDefinition(
      name: 'Lança-chamas',
      category: 'III',
      damage: '6d6',
      critical: 'x2',
      range: 'Curto',
      damageType: 'Fogo',
      slots: 2,
      group: 'Arma pesada · fogo',
    ),
  ];

  static Future<List<OrdemRitualDefinition>> loadCoreRituals() async {
    final source = await rootBundle.loadString(
      'assets/ordem/rituais_core_v1_3.json',
    );
    final decoded = jsonDecode(source);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map(
          (item) =>
              OrdemRitualDefinition.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }
}
