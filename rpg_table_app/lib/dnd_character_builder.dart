import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'token_crop_dialog.dart';

const _dndBg = Color(0xFF090B12);
const _dndPanel = Color(0xFF0F1320);
const _dndLine = Color(0xFF252B3A);
const _dndAccent = Color(0xFF00D2FF);

class DndSkillDefinition {
  const DndSkillDefinition(this.name, this.ability, this.summary);

  final String name;
  final String ability;
  final String summary;
}

class Dnd5eCharacterBuild {
  Dnd5eCharacterBuild({
    this.className = '',
    this.subclass = '',
    this.species = '',
    this.background = '',
    this.alignment = '',
    this.level = 1,
    this.armorClass = 10,
    this.initiativeBonus = 0,
    this.speed = '30 ft',
    this.currentHp = 10,
    this.maxHp = 10,
    this.temporaryHp = 0,
    this.hitDice = '1d8',
    this.spellcastingAbility = '',
    Map<String, int>? abilities,
    Map<String, bool>? skillProficiencies,
    Map<String, bool>? savingThrowProficiencies,
    Map<String, String>? notes,
  }) : abilities = abilities ?? _defaultAbilities(),
       skillProficiencies = skillProficiencies ?? _defaultSkillProficiencies(),
       savingThrowProficiencies =
           savingThrowProficiencies ?? _defaultSavingThrowProficiencies(),
       notes = notes ?? <String, String>{};

  String className;
  String subclass;
  String species;
  String background;
  String alignment;
  int level;
  int armorClass;
  int initiativeBonus;
  String speed;
  int currentHp;
  int maxHp;
  int temporaryHp;
  String hitDice;
  String spellcastingAbility;
  Map<String, int> abilities;
  Map<String, bool> skillProficiencies;
  Map<String, bool> savingThrowProficiencies;
  Map<String, String> notes;

  static const abilityNames = <String, String>{
    'str': 'Força',
    'dex': 'Destreza',
    'con': 'Constituição',
    'int': 'Inteligência',
    'wis': 'Sabedoria',
    'cha': 'Carisma',
  };

  static Map<String, int> _defaultAbilities() => {
    for (final ability in abilityNames.keys) ability: 10,
  };

  static Map<String, bool> _defaultSkillProficiencies() => {
    for (final skill in skills) skill.name: false,
  };

  static Map<String, bool> _defaultSavingThrowProficiencies() => {
    for (final ability in abilityNames.keys) ability: false,
  };

  static const skills = <DndSkillDefinition>[
    DndSkillDefinition(
      'Acrobacia',
      'dex',
      'Equilíbrio, saltos e movimentos ágeis.',
    ),
    DndSkillDefinition(
      'Adestrar Animais',
      'wis',
      'Acalmar, conduzir ou entender animais.',
    ),
    DndSkillDefinition(
      'Arcanismo',
      'int',
      'Conhecimento sobre magia e fenômenos arcanos.',
    ),
    DndSkillDefinition(
      'Atletismo',
      'str',
      'Escalar, saltar, nadar e feitos de força.',
    ),
    DndSkillDefinition(
      'Atuação',
      'cha',
      'Música, dança, interpretação e apresentações.',
    ),
    DndSkillDefinition(
      'Enganação',
      'cha',
      'Blefar, disfarçar-se e esconder intenções.',
    ),
    DndSkillDefinition(
      'Furtividade',
      'dex',
      'Esconder-se e mover-se sem ser percebido.',
    ),
    DndSkillDefinition(
      'História',
      'int',
      'Recordar eventos, culturas e personagens históricos.',
    ),
    DndSkillDefinition(
      'Intimidação',
      'cha',
      'Ameaçar, coagir ou impor presença.',
    ),
    DndSkillDefinition(
      'Intuição',
      'wis',
      'Perceber intenções, emoções e inconsistências.',
    ),
    DndSkillDefinition(
      'Investigação',
      'int',
      'Procurar pistas e deduzir como algo aconteceu.',
    ),
    DndSkillDefinition(
      'Medicina',
      'wis',
      'Estabilizar feridos e reconhecer doenças.',
    ),
    DndSkillDefinition(
      'Natureza',
      'int',
      'Conhecimento sobre plantas, animais e ambientes naturais.',
    ),
    DndSkillDefinition(
      'Percepção',
      'wis',
      'Notar detalhes, sons e perigos ao redor.',
    ),
    DndSkillDefinition(
      'Persuasão',
      'cha',
      'Convencer por meio de diplomacia e conversa.',
    ),
    DndSkillDefinition(
      'Prestidigitação',
      'dex',
      'Truques manuais, pequenos furtos e manipulação precisa.',
    ),
    DndSkillDefinition(
      'Religião',
      'int',
      'Conhecimento sobre deuses, cultos e ritos sagrados.',
    ),
    DndSkillDefinition(
      'Sobrevivência',
      'wis',
      'Rastrear, orientar-se e sobreviver em viagem.',
    ),
  ];

  int modifier(String ability) =>
      (((abilities[ability] ?? 10) - 10) / 2).floor();

  int get proficiencyBonus => 2 + ((level.clamp(1, 20) - 1) ~/ 4);

  int skillBonus(DndSkillDefinition skill) =>
      modifier(skill.ability) +
      (skillProficiencies[skill.name] == true ? proficiencyBonus : 0);

  int get spellSaveDc {
    final ability = spellcastingAbility;
    return ability.isEmpty
        ? 8 + proficiencyBonus
        : 8 + proficiencyBonus + modifier(ability);
  }

  int get spellAttackBonus {
    final ability = spellcastingAbility;
    return ability.isEmpty
        ? proficiencyBonus
        : proficiencyBonus + modifier(ability);
  }

  factory Dnd5eCharacterBuild.fromJson(Map<String, dynamic> json) {
    Map<String, int> readIntMap(Object? raw, Map<String, int> fallback) {
      final result = Map<String, int>.from(fallback);
      if (raw is Map) {
        for (final key in result.keys) {
          final value = raw[key];
          if (value is num) result[key] = value.toInt();
        }
      }
      return result;
    }

    Map<String, bool> readBoolMap(Object? raw, Map<String, bool> fallback) {
      final result = Map<String, bool>.from(fallback);
      if (raw is Map) {
        for (final key in result.keys) {
          result[key] = raw[key] == true;
        }
      }
      return result;
    }

    final notes = <String, String>{};
    final rawNotes = json['notes'];
    if (rawNotes is Map) {
      for (final entry in rawNotes.entries) {
        notes[entry.key.toString()] = entry.value?.toString() ?? '';
      }
    }
    return Dnd5eCharacterBuild(
      className: json['className']?.toString() ?? '',
      subclass: json['subclass']?.toString() ?? '',
      species: json['species']?.toString() ?? '',
      background: json['background']?.toString() ?? '',
      alignment: json['alignment']?.toString() ?? '',
      level: ((json['level'] as num?)?.toInt() ?? 1).clamp(1, 20),
      armorClass: (json['armorClass'] as num?)?.toInt() ?? 10,
      initiativeBonus: (json['initiativeBonus'] as num?)?.toInt() ?? 0,
      speed: json['speed']?.toString() ?? '30 ft',
      currentHp: (json['currentHp'] as num?)?.toInt() ?? 10,
      maxHp: (json['maxHp'] as num?)?.toInt() ?? 10,
      temporaryHp: (json['temporaryHp'] as num?)?.toInt() ?? 0,
      hitDice: json['hitDice']?.toString() ?? '1d8',
      spellcastingAbility: json['spellcastingAbility']?.toString() ?? '',
      abilities: readIntMap(json['abilities'], _defaultAbilities()),
      skillProficiencies: readBoolMap(
        json['skillProficiencies'],
        _defaultSkillProficiencies(),
      ),
      savingThrowProficiencies: readBoolMap(
        json['savingThrowProficiencies'],
        _defaultSavingThrowProficiencies(),
      ),
      notes: notes,
    );
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': 1,
    'rulesSource': 'D&D 5e',
    'className': className,
    'subclass': subclass,
    'species': species,
    'background': background,
    'alignment': alignment,
    'level': level,
    'proficiencyBonus': proficiencyBonus,
    'armorClass': armorClass,
    'initiativeBonus': initiativeBonus,
    'speed': speed,
    'currentHp': currentHp,
    'maxHp': maxHp,
    'temporaryHp': temporaryHp,
    'hitDice': hitDice,
    'spellcastingAbility': spellcastingAbility,
    'spellSaveDc': spellSaveDc,
    'spellAttackBonus': spellAttackBonus,
    'abilities': Map<String, int>.from(abilities),
    'skillProficiencies': Map<String, bool>.from(skillProficiencies),
    'savingThrowProficiencies': Map<String, bool>.from(
      savingThrowProficiencies,
    ),
    'notes': Map<String, String>.from(notes),
  };
}

class DndCharacterBuilderScreen extends StatefulWidget {
  const DndCharacterBuilderScreen({
    super.key,
    this.initialBuild,
    this.characterName = '',
    this.playerName = '',
    this.tokenImage,
  });

  final Map<String, dynamic>? initialBuild;
  final String characterName;
  final String playerName;
  final Uint8List? tokenImage;

  @override
  State<DndCharacterBuilderScreen> createState() =>
      _DndCharacterBuilderScreenState();
}

class _DndCharacterBuilderScreenState extends State<DndCharacterBuilderScreen> {
  late Dnd5eCharacterBuild _build;
  late final TextEditingController _characterName;
  late final TextEditingController _playerName;
  late final TextEditingController _className;
  late final TextEditingController _subclass;
  late final TextEditingController _species;
  late final TextEditingController _background;
  late final TextEditingController _alignment;
  late final TextEditingController _ac;
  late final TextEditingController _initiative;
  late final TextEditingController _speed;
  late final TextEditingController _currentHp;
  late final TextEditingController _maxHp;
  late final TextEditingController _tempHp;
  late final TextEditingController _hitDice;
  late final TextEditingController _spellcastingAbility;
  late final Map<String, TextEditingController> _notes;
  Uint8List? _tokenImage;
  final _skillSearch = TextEditingController();

  @override
  void initState() {
    super.initState();
    _build = Dnd5eCharacterBuild.fromJson(widget.initialBuild ?? const {});
    _characterName = TextEditingController(text: widget.characterName);
    _playerName = TextEditingController(text: widget.playerName);
    _className = TextEditingController(text: _build.className);
    _subclass = TextEditingController(text: _build.subclass);
    _species = TextEditingController(text: _build.species);
    _background = TextEditingController(text: _build.background);
    _alignment = TextEditingController(text: _build.alignment);
    _ac = TextEditingController(text: '${_build.armorClass}');
    _initiative = TextEditingController(text: '${_build.initiativeBonus}');
    _speed = TextEditingController(text: _build.speed);
    _currentHp = TextEditingController(text: '${_build.currentHp}');
    _maxHp = TextEditingController(text: '${_build.maxHp}');
    _tempHp = TextEditingController(text: '${_build.temporaryHp}');
    _hitDice = TextEditingController(text: _build.hitDice);
    _spellcastingAbility = TextEditingController(
      text: _build.spellcastingAbility,
    );
    _notes = {
      for (final entry in const {
        'attacks': 'Ataques e manobras',
        'features': 'Traços e habilidades',
        'spells': 'Magias e truques',
        'equipment': 'Equipamento',
        'personality': 'Personalidade',
        'ideals': 'Ideais',
        'bonds': 'Vínculos',
        'flaws': 'Defeitos',
        'backstory': 'História',
      }.entries)
        entry.key: TextEditingController(text: _build.notes[entry.key] ?? ''),
    };
    _tokenImage = widget.tokenImage;
  }

  @override
  void dispose() {
    _characterName.dispose();
    _playerName.dispose();
    _className.dispose();
    _subclass.dispose();
    _species.dispose();
    _background.dispose();
    _alignment.dispose();
    _ac.dispose();
    _initiative.dispose();
    _speed.dispose();
    _currentHp.dispose();
    _maxHp.dispose();
    _tempHp.dispose();
    _hitDice.dispose();
    _spellcastingAbility.dispose();
    _skillSearch.dispose();
    for (final controller in _notes.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _finish() {
    if (_characterName.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Digite o nome do personagem.')),
      );
      return;
    }
    _syncBuildFromEditors();
    final result = _build.toJson()
      ..['characterName'] = _characterName.text.trim()
      ..['playerName'] = _playerName.text.trim()
      ..['tokenImage'] = _tokenImage == null
          ? null
          : base64Encode(_tokenImage!);
    Navigator.of(context).pop(result);
  }

  void _syncBuildFromEditors() {
    _build
      ..className = _className.text.trim()
      ..subclass = _subclass.text.trim()
      ..species = _species.text.trim()
      ..background = _background.text.trim()
      ..alignment = _alignment.text.trim()
      ..armorClass = int.tryParse(_ac.text) ?? _build.armorClass
      ..initiativeBonus = int.tryParse(_initiative.text) ?? 0
      ..speed = _speed.text.trim()
      ..currentHp = int.tryParse(_currentHp.text) ?? _build.currentHp
      ..maxHp = int.tryParse(_maxHp.text) ?? _build.maxHp
      ..temporaryHp = int.tryParse(_tempHp.text) ?? 0
      ..hitDice = _hitDice.text.trim()
      ..spellcastingAbility = _spellcastingAbility.text.trim();
    for (final entry in _notes.entries) {
      _build.notes[entry.key] = entry.value.text;
    }
  }

  Future<void> _chooseToken() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
      );
      if (file == null) return;
      final length = await file.length();
      if (length == null || length == 0 || length > 12 * 1024 * 1024) {
        _message('Escolha uma imagem de até 12 MB.');
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final cropped = await showTokenCropDialog(context, bytes);
      if (cropped != null && mounted) setState(() => _tokenImage = cropped);
    } catch (error) {
      if (mounted) _message(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _message(String value) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(value), behavior: SnackBarBehavior.floating),
  );

  Future<void> _editAbility(String ability) async {
    var score = _build.abilities[ability] ?? 10;
    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: _dndPanel,
          title: Text('${Dnd5eCharacterBuild.abilityNames[ability]}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$score  ·  ${_modifierText(score)}',
                style: const TextStyle(
                  color: _dndAccent,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Slider(
                key: ValueKey('dnd-ability-$ability'),
                min: 1,
                max: 30,
                divisions: 29,
                value: score.toDouble(),
                label: '$score',
                onChanged: (value) =>
                    setDialogState(() => score = value.round()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, score),
              child: const Text('Aplicar'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() => _build.abilities[ability] = result);
    }
  }

  String _modifierText(int score) {
    final modifier = ((score - 10) / 2).floor();
    return modifier >= 0 ? '+$modifier' : '$modifier';
  }

  Widget _panel(String title, String subtitle, IconData icon, Widget child) =>
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: const BoxDecoration(
          color: _dndPanel,
          border: Border(
            top: BorderSide(color: _dndAccent, width: 1),
            bottom: BorderSide(color: _dndLine),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 17, color: _dndAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      );

  Widget _field(
    String label,
    TextEditingController controller, {
    String? hint,
    TextInputType? keyboardType,
  }) => TextField(
    controller: controller,
    keyboardType: keyboardType,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      isDense: true,
      border: const UnderlineInputBorder(),
    ),
  );

  Widget _identityField(String label, TextEditingController controller) =>
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 8,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              TextField(
                controller: controller,
                textCapitalization: TextCapitalization.words,
                style: const TextStyle(fontSize: 13),
                decoration: const InputDecoration(
                  isDense: true,
                  border: UnderlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(vertical: 5),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _header() {
    final portrait = Tooltip(
      message: 'Escolher/recortar token',
      child: InkWell(
        key: const ValueKey('dnd-token-picker'),
        onTap: _chooseToken,
        child: CircleAvatar(
          radius: 31,
          backgroundColor: _dndAccent.withValues(alpha: .1),
          backgroundImage: _tokenImage == null
              ? null
              : MemoryImage(_tokenImage!),
          child: _tokenImage == null
              ? const Icon(Icons.person_outline, color: _dndAccent, size: 31)
              : null,
        ),
      ),
    );
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        color: Color(0xFF080A10),
        border: Border(
          top: BorderSide(color: _dndAccent, width: 2),
          bottom: BorderSide(color: _dndLine),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final identity = Column(
            children: [
              Row(
                children: [
                  _identityField('Personagem', _characterName),
                  _identityField('Jogador', _playerName),
                ],
              ),
              Row(
                children: [
                  _identityField('Espécie', _species),
                  _identityField('Classe', _className),
                  _identityField('Subclasse', _subclass),
                ],
              ),
            ],
          );
          final metrics = Wrap(
            spacing: 5,
            runSpacing: 3,
            alignment: WrapAlignment.end,
            children: [
              _chip('NÍVEL', '${_build.level}'),
              _chip('PV', '${_build.currentHp}/${_build.maxHp}'),
              _chip('CA', '${_build.armorClass}'),
              _chip('PROF', '+${_build.proficiencyBonus}'),
            ],
          );
          if (constraints.maxWidth < 850) {
            return Column(
              children: [
                Row(
                  children: [
                    portrait,
                    Expanded(child: identity),
                  ],
                ),
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerLeft, child: metrics),
              ],
            );
          }
          return Row(
            children: [
              portrait,
              const SizedBox(width: 12),
              Expanded(child: identity),
              const SizedBox(width: 10),
              SizedBox(width: 245, child: metrics),
            ],
          );
        },
      ),
    );
  }

  Widget _characterPanel() => _panel(
    'Classe e progressão',
    'Preencha a identidade. O bônus de proficiência é calculado pelo nível.',
    Icons.badge_outlined,
    Column(
      children: [
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                key: ValueKey('dnd-level-${_build.level}'),
                initialValue: _build.level,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Nível',
                  isDense: true,
                ),
                items: [
                  for (var level = 1; level <= 20; level++)
                    DropdownMenuItem(value: level, child: Text('$level')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _build.level = value);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: _field('Antecedente', _background)),
          ],
        ),
        const SizedBox(height: 8),
        _field('Alinhamento / conceito', _alignment),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Proficiência +${_build.proficiencyBonus} · ficha D&D 5e editável; confirme escolhas de classe e edição com o grupo.',
            style: const TextStyle(color: Colors.white54, fontSize: 9),
          ),
        ),
      ],
    ),
  );

  Widget _abilitiesPanel() => _panel(
    'Atributos',
    'Toque em um valor para editar; modificadores são calculados.',
    Icons.bubble_chart_outlined,
    Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in Dnd5eCharacterBuild.abilityNames.entries)
          InkWell(
            key: ValueKey('dnd-ability-node-${entry.key}'),
            onTap: () => _editAbility(entry.key),
            borderRadius: BorderRadius.circular(40),
            child: Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _dndAccent.withValues(alpha: .07),
                border: Border.all(color: _dndAccent.withValues(alpha: .65)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    entry.key.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${_build.abilities[entry.key]}',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    _modifierText(_build.abilities[entry.key] ?? 10),
                    style: const TextStyle(color: _dndAccent, fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget _resourcesPanel() => _panel(
    'Recursos',
    'PV atuais e valores de combate.',
    Icons.favorite_border,
    Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _field(
                'PV atuais',
                _currentHp,
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _field(
                'PV máximos',
                _maxHp,
                keyboardType: TextInputType.number,
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _field(
                'PV temporários',
                _tempHp,
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: _field('Dados de vida', _hitDice)),
          ],
        ),
      ],
    ),
  );

  Widget _skillsPanel() {
    final query = _skillSearch.text.trim().toLowerCase();
    final skills = Dnd5eCharacterBuild.skills
        .where((skill) => skill.name.toLowerCase().contains(query))
        .toList();
    return _panel(
      'Perícias e resistências',
      'Marque proficiência para somar o bônus de proficiência ao modificador.',
      Icons.fact_check_outlined,
      Column(
        children: [
          TextField(
            controller: _skillSearch,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: 'Pesquisar perícia',
              isDense: true,
            ),
          ),
          const SizedBox(height: 5),
          for (final skill in skills)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          backgroundColor: _dndPanel,
                          title: Text(skill.name),
                          content: Text(
                            '${skill.summary}\n\nAtributo-base: ${Dnd5eCharacterBuild.abilityNames[skill.ability]}.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialogContext),
                              child: const Text('Fechar'),
                            ),
                          ],
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Text(
                          '${skill.name} · ${Dnd5eCharacterBuild.abilityNames[skill.ability]} ${_modifierText(_build.abilities[skill.ability] ?? 10)}',
                          style: const TextStyle(fontSize: 10),
                        ),
                      ),
                    ),
                  ),
                  Text(
                    '${_build.skillBonus(skill) >= 0 ? '+' : ''}${_build.skillBonus(skill)}',
                    style: const TextStyle(
                      color: _dndAccent,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Checkbox(
                    value: _build.skillProficiencies[skill.name] ?? false,
                    onChanged: (value) => setState(
                      () => _build.skillProficiencies[skill.name] =
                          value ?? false,
                    ),
                  ),
                ],
              ),
            ),
          const Divider(color: _dndLine),
          Wrap(
            spacing: 4,
            children: [
              for (final ability in Dnd5eCharacterBuild.abilityNames.entries)
                FilterChip(
                  label: Text(
                    '${ability.key.toUpperCase()} ${_modifierText(_build.modifier(ability.key))}',
                    style: const TextStyle(fontSize: 9),
                  ),
                  selected:
                      _build.savingThrowProficiencies[ability.key] ?? false,
                  onSelected: (value) => setState(
                    () => _build.savingThrowProficiencies[ability.key] = value,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _combatPanel() => _panel(
    'Combate',
    'Classe de Armadura, iniciativa, deslocamento e ataques.',
    Icons.gavel_outlined,
    Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _field(
                'Classe de Armadura',
                _ac,
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _field(
                'Bônus de iniciativa',
                _initiative,
                keyboardType: const TextInputType.numberWithOptions(
                  signed: true,
                ),
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(child: _field('Deslocamento', _speed)),
            const SizedBox(width: 8),
            Expanded(child: _field('Dado de vida', _hitDice)),
          ],
        ),
        const SizedBox(height: 8),
        _noteField(
          'attacks',
          'Ataques e ações',
          'Arma · ataque · dano · alcance',
        ),
      ],
    ),
  );

  Widget _spellsPanel() => _panel(
    'Habilidades e magias',
    'Registre as características da classe, magias conhecidas e espaços conforme sua classe.',
    Icons.auto_awesome_outlined,
    Column(
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey('dnd-caster-${_build.spellcastingAbility}'),
          initialValue: _build.spellcastingAbility.isEmpty
              ? ''
              : _build.spellcastingAbility,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Atributo de conjuração (se houver)',
            isDense: true,
          ),
          items: [
            const DropdownMenuItem(
              value: '',
              child: Text('Não conjura / não definido'),
            ),
            for (final ability in Dnd5eCharacterBuild.abilityNames.entries)
              DropdownMenuItem(value: ability.key, child: Text(ability.value)),
          ],
          onChanged: (value) => setState(() {
            _build.spellcastingAbility = value ?? '';
            _spellcastingAbility.text = _build.spellcastingAbility;
          }),
        ),
        if (_build.spellcastingAbility.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 5,
              children: [
                _chip('CD', '${_build.spellSaveDc}'),
                _chip('Ataque mágico', '+${_build.spellAttackBonus}'),
              ],
            ),
          ),
        _noteField(
          'features',
          'Traços / habilidades',
          'Uma habilidade por linha',
        ),
        _noteField('spells', 'Magias e truques', 'Nome · círculo · notas'),
      ],
    ),
  );

  Widget _inventoryPanel() => _panel(
    'Equipamento',
    'Itens, moedas e observações; categorias dependem da mesa.',
    Icons.backpack_outlined,
    _noteField('equipment', 'Inventário', 'Um item por linha'),
  );

  Widget _descriptionPanel() => _panel(
    'Descrição e história',
    'Use estes campos para desenvolver a personagem no seu ritmo.',
    Icons.menu_book_outlined,
    Column(
      children: [
        _noteField(
          'personality',
          'Traços de personalidade',
          'Como costuma agir?',
        ),
        _noteField('ideals', 'Ideais', 'O que considera importante?'),
        _noteField(
          'bonds',
          'Vínculos',
          'Pessoas, lugares ou objetivos importantes.',
        ),
        _noteField('flaws', 'Defeitos', 'O que torna decisões difíceis?'),
        _noteField(
          'backstory',
          'História',
          'De onde veio e o que a trouxe à aventura?',
        ),
      ],
    ),
  );

  Widget _noteField(String key, String label, String hint) => Padding(
    padding: const EdgeInsets.only(top: 7),
    child: TextField(
      controller: _notes[key],
      minLines: 2,
      maxLines: 6,
      onChanged: (value) => _build.notes[key] = value,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: true,
        isDense: true,
      ),
    ),
  );

  static const _tabs = <Tab>[
    Tab(key: ValueKey('dnd-tab-sheet'), text: 'Ficha'),
    Tab(key: ValueKey('dnd-tab-combat'), text: 'Combate'),
    Tab(key: ValueKey('dnd-tab-skills'), text: 'Perícias'),
    Tab(key: ValueKey('dnd-tab-spells'), text: 'Habilidades / Magias'),
    Tab(key: ValueKey('dnd-tab-inventory'), text: 'Equipamento'),
    Tab(key: ValueKey('dnd-tab-description'), text: 'Descrição'),
  ];

  Widget _tabBar() => Material(
    color: _dndPanel,
    child: TabBar(
      tabs: _tabs,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      labelColor: _dndAccent,
      unselectedLabelColor: Colors.white60,
      indicatorColor: _dndAccent,
      dividerColor: _dndLine,
    ),
  );

  Widget _tabPage(int index, {required bool compact}) {
    final sections = switch (index) {
      0 =>
        compact
            ? [
                _characterPanel(),
                _abilitiesPanel(),
                _resourcesPanel(),
                _progressionPanel(),
              ]
            : [_overviewPanel(), _progressionPanel()],
      1 => [_combatPanel()],
      2 => [if (compact) _skillsPanel(), _savingThrowPanel()],
      3 => [_spellsPanel()],
      4 => [_inventoryPanel()],
      _ => [_descriptionPanel()],
    };
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        for (final section in sections) ...[
          section,
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _savingThrowPanel() => _panel(
    'Testes de resistência',
    'Marque proficiência de classe quando couber.',
    Icons.shield_outlined,
    Wrap(
      spacing: 5,
      children: [
        for (final ability in Dnd5eCharacterBuild.abilityNames.entries)
          FilterChip(
            label: Text(ability.value, style: const TextStyle(fontSize: 9)),
            selected: _build.savingThrowProficiencies[ability.key] ?? false,
            onSelected: (value) => setState(
              () => _build.savingThrowProficiencies[ability.key] = value,
            ),
          ),
      ],
    ),
  );

  Widget _progressionPanel() {
    const milestones = <int, int>{1: 2, 5: 3, 9: 4, 13: 5, 17: 6};
    final nextLevel = milestones.keys
        .where((level) => level > _build.level)
        .firstOrNull;
    return _panel(
      'Progressão por nível',
      'O bônus de proficiência muda nos níveis 5, 9, 13 e 17.',
      Icons.timeline_outlined,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              _chip('Nível atual', '${_build.level}'),
              _chip('Proficiência', '+${_build.proficiencyBonus}'),
              _chip(
                'Próximo marco',
                nextLevel == null
                    ? 'Nível máximo'
                    : 'Nível $nextLevel · +${milestones[nextLevel]}',
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final entry in milestones.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                children: [
                  Icon(
                    _build.level >= entry.key
                        ? Icons.check_circle_outline
                        : Icons.radio_button_unchecked,
                    size: 14,
                    color: _build.level >= entry.key
                        ? _dndAccent
                        : Colors.white38,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Nível ${entry.key} · bônus de proficiência +${entry.value}',
                      style: TextStyle(
                        fontSize: 10,
                        color: _build.level >= entry.key
                            ? Colors.white70
                            : Colors.white54,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 3),
          const Text(
            'PV por nível, dados de vida, proficiências e magias dependem da classe e da subclasse. Use as abas para registrar as escolhas feitas na mesa.',
            style: TextStyle(color: Colors.white54, fontSize: 9.5, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _overviewPanel() => _panel(
    'Resumo de progressão',
    'Bônus de proficiência é calculado automaticamente pelo nível.',
    Icons.rule_folder_outlined,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 5,
          runSpacing: 5,
          children: [
            _chip('Nível', '${_build.level}'),
            _chip('Proficiência', '+${_build.proficiencyBonus}'),
            _chip('PV', '${_build.currentHp}/${_build.maxHp}'),
            _chip('CA', '${_build.armorClass}'),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Use as abas para completar combate, proficiências, habilidades, magias e equipamento. Regras específicas de classe/subclasse dependem da edição e da mesa.',
          style: TextStyle(color: Colors.white70, fontSize: 10, height: 1.4),
        ),
      ],
    ),
  );

  Widget _chip(String label, String value) => Chip(
    label: Text('$label · $value', style: const TextStyle(fontSize: 9)),
    visualDensity: VisualDensity.compact,
    side: BorderSide(color: _dndAccent.withValues(alpha: .3)),
    backgroundColor: _dndAccent.withValues(alpha: .07),
  );

  Widget _wideBody() => Column(
    children: [
      _header(),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 320,
                child: ListView(
                  padding: const EdgeInsets.only(right: 8),
                  children: [
                    _characterPanel(),
                    const SizedBox(height: 8),
                    _abilitiesPanel(),
                    const SizedBox(height: 8),
                    _resourcesPanel(),
                  ],
                ),
              ),
              SizedBox(
                width: 350,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  children: [_skillsPanel()],
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    _tabBar(),
                    Expanded(
                      child: TabBarView(
                        children: [
                          for (var i = 0; i < _tabs.length; i++)
                            _tabPage(i, compact: false),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _compactBody() => Column(
    children: [
      _header(),
      _tabBar(),
      Expanded(
        child: TabBarView(
          children: [
            for (var i = 0; i < _tabs.length; i++) _tabPage(i, compact: true),
          ],
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: _tabs.length,
    child: Scaffold(
      backgroundColor: _dndBg,
      appBar: AppBar(
        backgroundColor: const Color(0xFF070A11),
        title: const Text('HomeDice  /  D&D 5e'),
        actions: [
          TextButton.icon(
            key: const ValueKey('dnd-builder-save'),
            onPressed: _finish,
            icon: const Icon(Icons.check),
            label: const Text('Usar ficha'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) =>
            constraints.maxWidth >= 1240 ? _wideBody() : _compactBody(),
      ),
    ),
  );
}
