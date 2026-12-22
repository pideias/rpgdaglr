import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'homedice_account_screen.dart';
import 'homedice_theme.dart';
import 'dnd_character_builder.dart';
import 'legacy_character_builds.dart';
import 'ordem_character_builder.dart';
import 'ordem_paranormal_rules.dart';
import 'sheet_import.dart';
import 'token_crop_dialog.dart';

const _pageBackground = Color(0xFF090B12);
const _pagePanel = Color(0xFF0F1320);
const _pageLine = Color(0xFF252B3A);
const _pageAccent = Color(0xFF00D2FF);
const _localCharactersStorageKey = 'homedice.standalone-characters.v1';
const _homeDiceAccountStorageKey = 'homedice_account_access';

class StandaloneCharacterCreatorScreen extends StatefulWidget {
  const StandaloneCharacterCreatorScreen({
    super.key,
    required this.apiBase,
    this.initialCharacter,
  });

  final String apiBase;
  final Map<String, dynamic>? initialCharacter;

  @override
  State<StandaloneCharacterCreatorScreen> createState() =>
      _StandaloneCharacterCreatorScreenState();
}

class _StandaloneCharacterCreatorScreenState
    extends State<StandaloneCharacterCreatorScreen> {
  final _nameController = TextEditingController();
  final _playerController = TextEditingController();
  final _classController = TextEditingController();
  final _levelController = TextEditingController(text: '1');
  final _hpController = TextEditingController(text: '10');
  final _maxHpController = TextEditingController(text: '10');
  final _customSystemController = TextEditingController();
  final _crisUrlController = TextEditingController();
  final _attributeControllers = <String, TextEditingController>{};
  final _pageScrollController = ScrollController();
  Map<String, String> _importedExtraFields = {};
  bool _showImportedFields = false;
  bool _manualOrdemMode = false;

  List<Map<String, dynamic>> _characters = [];
  Map<String, dynamic> _dndBuild = <String, dynamic>{};
  Map<String, dynamic> _ordemBuild = <String, dynamic>{};
  String? _editingClientId;
  String? _accountToken;
  String _system = 'D&D 5e';
  Uint8List? _tokenImage;
  bool _loading = true;
  bool _saving = false;
  bool _loadingLink = false;

  List<String> get _attributes => _attributesForSystem(_system);

  List<String> _attributesForSystem(String system) => switch (system) {
    'Ordem Paranormal' => const [
      'NEX',
      'Sanidade',
      'PE',
      'Defesa',
      'Deslocamento',
      'Resistências',
      'Força',
      'Agilidade',
      'Intelecto',
      'Presença',
      'Vigor',
      'Perícias',
      'Poderes',
      'Poderes paranormais',
      'Rituais',
      'Ataques / dano',
      'Proteções',
      'Inventário',
      'Patente',
      'Anotações',
    ],
    'Outro' => const [
      'Atributos',
      'Perícias',
      'Habilidades',
      'Equipamento',
      'História',
      'Anotações',
    ],
    _ => const [
      'Classe de Armadura',
      'Iniciativa',
      'Deslocamento',
      'Proficiência',
      'Força',
      'Destreza',
      'Constituição',
      'Inteligência',
      'Sabedoria',
      'Carisma',
      'Testes de resistência',
      'Perícias',
      'Ataques / dano',
      'Magias',
      'Equipamento',
      'Traços / habilidades',
      'Anotações',
    ],
  };

  @override
  void initState() {
    super.initState();
    _loadCharacters();
    final initialCharacter = widget.initialCharacter;
    if (initialCharacter != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _editCharacter(initialCharacter);
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _playerController.dispose();
    _classController.dispose();
    _levelController.dispose();
    _hpController.dispose();
    _maxHpController.dispose();
    _customSystemController.dispose();
    _crisUrlController.dispose();
    _pageScrollController.dispose();
    for (final controller in _attributeControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCharacters() async {
    var localCharacters = <Map<String, dynamic>>[];
    try {
      final preferences = await SharedPreferences.getInstance();
      localCharacters = _readLocalCharacters(
        preferences.getString(_localCharactersStorageKey),
      );
      final accountJson = preferences.getString(_homeDiceAccountStorageKey);
      final accountToken = accountJson == null
          ? null
          : (jsonDecode(accountJson) as Map<String, dynamic>)['token']
                as String?;
      if (mounted) setState(() => _accountToken = accountToken);

      if (accountToken == null) {
        if (mounted) setState(() => _characters = localCharacters);
        return;
      }

      await _migrateLocalCharacters(accountToken);
      final remoteCharacters = await _fetchAccountCharacters(accountToken);
      if (mounted) setState(() => _characters = remoteCharacters);
    } catch (error) {
      if (mounted) {
        setState(() => _characters = localCharacters);
        _showMessage(error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> _readLocalCharacters(String? raw) {
    if (raw == null) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Uri get _accountCharactersUri =>
      Uri.parse('${widget.apiBase}/accounts/characters');

  Future<List<Map<String, dynamic>>> _fetchAccountCharacters(
    String token,
  ) async {
    final response = await http.get(
      _accountCharactersUri,
      headers: {'Authorization': 'Bearer $token'},
    );
    final decoded = jsonDecode(response.body);
    if (response.statusCode >= 400) {
      final error = decoded is Map ? decoded['error'] : null;
      throw Exception(error ?? 'Não foi possível carregar as fichas da conta.');
    }
    if (decoded is! List) {
      throw const FormatException(
        'A API retornou uma lista de fichas inválida.',
      );
    }
    return decoded
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<Map<String, dynamic>> _saveAccountCharacter(
    Map<String, dynamic> character,
    String token,
  ) async {
    final clientId =
        character['clientId']?.toString() ??
        character['id']?.toString() ??
        DateTime.now().microsecondsSinceEpoch.toString();
    final response = await http.post(
      _accountCharactersUri,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'clientId': clientId,
        'name': character['name'],
        'player': character['player'] ?? '',
        'className': character['className'] ?? '',
        'level': character['level'] ?? 1,
        'hp': character['hp'] ?? 10,
        'maxHp': character['maxHp'] ?? 10,
        'sheetFields': character['sheetFields'] ?? <String, String>{},
        'system': character['system'] ?? 'D&D 5e',
        if (character['tokenImage'] is String)
          'tokenImage': character['tokenImage'],
      }),
    );
    final decoded = jsonDecode(response.body);
    if (response.statusCode >= 400) {
      final error = decoded is Map ? decoded['error'] : null;
      throw Exception(error ?? 'Não foi possível salvar na conta HomeDice.');
    }
    if (decoded is! Map) {
      throw const FormatException('A API retornou uma ficha inválida.');
    }
    return Map<String, dynamic>.from(decoded);
  }

  Future<void> _migrateLocalCharacters(String token) async {
    final preferences = await SharedPreferences.getInstance();
    final localCharacters = _readLocalCharacters(
      preferences.getString(_localCharactersStorageKey),
    );
    if (localCharacters.isEmpty) return;
    for (final character in localCharacters) {
      await _saveAccountCharacter(character, token);
    }
    await preferences.remove(_localCharactersStorageKey);
  }

  TextEditingController _attributeController(String name) =>
      _attributeControllers.putIfAbsent(name, TextEditingController.new);

  String get _selectedSystemName =>
      _system == 'Outro' ? _customSystemController.text.trim() : _system;

  String? _validate() {
    if (_nameController.text.trim().isEmpty) {
      return 'Dê um nome ao personagem.';
    }
    if (_system == 'Ordem Paranormal' && _ordemBuild.isEmpty) {
      if (_manualOrdemMode) return null;
      return 'Monte a ficha guiada de Ordem Paranormal antes de salvar.';
    }
    if (_system == 'D&D 5e' && _dndBuild.isEmpty) {
      return 'Monte a ficha guiada de D&D 5e antes de salvar.';
    }
    if (_system == 'Outro' && _customSystemController.text.trim().isEmpty) {
      return 'Informe o nome do sistema autoral.';
    }
    if ((int.tryParse(_levelController.text) ?? 0) < 1) {
      return 'O nível precisa ser pelo menos 1.';
    }
    if ((int.tryParse(_maxHpController.text) ?? 0) < 1) {
      return 'O PV máximo precisa ser pelo menos 1.';
    }
    return null;
  }

  Future<void> _saveCharacter() async {
    if (_saving) return;
    final wasEditing = _editingClientId != null;
    final validation = _validate();
    if (validation != null) {
      _showMessage(validation);
      return;
    }
    setState(() => _saving = true);
    try {
      final maxHp = int.tryParse(_maxHpController.text) ?? 10;
      final fields = <String, String>{};
      fields.addAll(_importedExtraFields);
      for (final key in _importedExtraFields.keys) {
        final value = _attributeController(key).text.trim();
        if (value.isEmpty) {
          fields.remove(key);
        } else {
          fields[key] = value;
        }
      }
      for (final attribute in _attributes) {
        fields.remove(attribute);
        final value = _attributeController(attribute).text.trim();
        if (value.isNotEmpty) fields[attribute] = value;
      }
      var className = _classController.text.trim();
      var level = (int.tryParse(_levelController.text) ?? 1)
          .clamp(1, 100)
          .toInt();
      var hp = (int.tryParse(_hpController.text) ?? maxHp)
          .clamp(0, maxHp)
          .toInt();
      var characterMaxHp = maxHp;
      if (_system == 'D&D 5e' && _dndBuild.isNotEmpty) {
        final build = Dnd5eCharacterBuild.fromJson(_dndBuild);
        fields['homedice.dnd.character.v1'] = jsonEncode(build.toJson());
        fields['Classe de Armadura'] = '${build.armorClass}';
        fields['Iniciativa'] = '${build.initiativeBonus}';
        fields['Deslocamento'] = build.speed;
        fields['Proficiência'] = '+${build.proficiencyBonus}';
        fields['Força'] = '${build.abilities['str'] ?? 10}';
        fields['Destreza'] = '${build.abilities['dex'] ?? 10}';
        fields['Constituição'] = '${build.abilities['con'] ?? 10}';
        fields['Inteligência'] = '${build.abilities['int'] ?? 10}';
        fields['Sabedoria'] = '${build.abilities['wis'] ?? 10}';
        fields['Carisma'] = '${build.abilities['cha'] ?? 10}';
        fields['Testes de resistência'] = build.savingThrowProficiencies.entries
            .where((entry) => entry.value)
            .map(
              (entry) =>
                  Dnd5eCharacterBuild.abilityNames[entry.key] ?? entry.key,
            )
            .join('\n');
        fields['Perícias'] = Dnd5eCharacterBuild.skills
            .map(
              (skill) =>
                  '${skill.name} · ${Dnd5eCharacterBuild.abilityNames[skill.ability]} · ${build.skillBonus(skill)}${build.skillProficiencies[skill.name] == true ? ' (prof.)' : ''}',
            )
            .join('\n');
        fields['Ataques / dano'] = build.notes['attacks'] ?? '';
        fields['Magias'] = build.notes['spells'] ?? '';
        fields['Equipamento'] = build.notes['equipment'] ?? '';
        fields['Traços / habilidades'] = build.notes['features'] ?? '';
        fields['Nível'] = '${build.level}';
        fields['PV'] = '${build.currentHp}/${build.maxHp}';
        fields['PV temporários'] = '${build.temporaryHp}';
        fields['Dados de vida'] = build.hitDice;
        fields['Antecedente'] = build.background;
        fields['Espécie'] = build.species;
        fields['Subclasse'] = build.subclass;
        fields['Alinhamento / conceito'] = build.alignment;
        for (final entry in build.notes.entries) {
          if (entry.value.trim().isNotEmpty) {
            fields['D&D · ${entry.key}'] = entry.value.trim();
          }
        }
        className = [
          build.className,
          if (build.subclass.isNotEmpty) build.subclass,
        ].join(' · ');
        level = build.level;
        characterMaxHp = build.maxHp.clamp(1, 100000);
        hp = build.currentHp.clamp(0, characterMaxHp);
      }
      if (_system == 'Ordem Paranormal' &&
          _ordemBuild.isNotEmpty &&
          !_manualOrdemMode) {
        fields.remove('homedice.ordem.manualMode');
        final build = OrdemCharacterBuild.fromJson(_ordemBuild);
        final savedBuild = build.toJson();
        fields['homedice.ordem.character.v1'] = jsonEncode(savedBuild);
        fields['NEX'] = '${build.effectiveNex}%';
        if (build.className == 'Sobrevivente') {
          fields['Estágio'] = '${build.level}';
        }
        fields['Sanidade'] =
            '${build.currentSan ?? build.maxSan}/${build.maxSan}';
        fields['PE'] = '${build.currentPe ?? build.maxPe}/${build.maxPe}';
        fields['Defesa'] = '${build.baseDefense}';
        fields['Deslocamento'] = build.movement;
        fields['Resistências'] = build.resistances;
        fields['Força'] = '${build.attributes['forca'] ?? 1}';
        fields['Agilidade'] = '${build.attributes['agilidade'] ?? 1}';
        fields['Intelecto'] = '${build.attributes['intelecto'] ?? 1}';
        fields['Presença'] = '${build.attributes['presenca'] ?? 1}';
        fields['Vigor'] = '${build.attributes['vigor'] ?? 1}';
        fields['Patente'] = build.className == 'Sobrevivente'
            ? 'Sem patente · equipamento limitado por categoria'
            : '${build.patent.name} · ${build.prestigePoints} PP · crédito ${build.patent.creditLimit}';
        fields['Proteções'] = build.selectedProtections.join('\n');
        fields['Perícias'] = OrdemParanormalRules.skills
            .where((skill) {
              return (build.skillTraining[skill.name] ?? 0) > 0 ||
                  (build.skillBonus[skill.name] ?? '0') != '0' ||
                  (build.skillOther[skill.name] ?? '0') != '0';
            })
            .map((skill) {
              final degree = build.skillTraining[skill.name] ?? 0;
              final bonus = build.skillBonus[skill.name] ?? '0';
              final other = build.skillOther[skill.name] ?? '0';
              final attributeKey = OrdemCharacterBuild.attributeNames.entries
                  .firstWhere((entry) => entry.value == skill.attribute)
                  .key;
              final attributeValue = build.attributes[attributeKey] ?? 1;
              return '${skill.name} · Dados: ${skill.attribute} ${attributeValue}d20 · Bônus: $bonus · Treino: +$degree · Outros: $other';
            })
            .join('\n');
        fields['Trilhas'] = build.trailName;
        fields['Poderes'] = [
          ...build.selectedPowers,
          if (build.versatilitySummary.isNotEmpty) build.versatilitySummary,
        ].join('\n');
        fields['Poderes paranormais'] = build.selectedParanormalPowers.join(
          '\n',
        );
        fields['Rituais'] = build.selectedRituals.join('\n');
        fields['Ataques / dano'] = build.selectedWeapons.join('\n');
        fields['Inventário'] = [
          ...build.selectedWeapons,
          ...build.selectedProtections,
          ...build.selectedCoreItems,
          ...build.customItems.map(
            (item) =>
                '${item['name']} ×${item['quantity']} · Cat. ${item['category']}',
          ),
          'Carga ${build.inventorySlotsUsed}/${build.maxLoad} espaços',
        ].join('\n');
        for (final section in build.description.entries) {
          if (section.value.trim().isNotEmpty) {
            fields['Descrição · ${section.key}'] = section.value.trim();
          }
        }
        className = [
          build.className,
          if (build.trailName.isNotEmpty) build.trailName,
        ].join(' · ');
        level = build.level;
        characterMaxHp = build.maxPv < 1 ? maxHp : build.maxPv;
        hp = (build.currentPv ?? characterMaxHp)
            .clamp(0, characterMaxHp)
            .toInt();
      } else if (_system == 'Ordem Paranormal' && _manualOrdemMode) {
        String text(String key) => _attributeController(key).text.trim();
        List<String> lines(String key) => text(key)
            .split('\n')
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty)
            .toList();
        final attributes = <String, int>{
          'forca': int.tryParse(text('Força')) ?? 1,
          'agilidade': int.tryParse(text('Agilidade')) ?? 1,
          'intelecto': int.tryParse(text('Intelecto')) ?? 1,
          'presenca': int.tryParse(text('Presença')) ?? 1,
          'vigor': int.tryParse(text('Vigor')) ?? 1,
        };
        final manualClass = text('Classe');
        final manualTrail = text('Trilha');
        final manualOrigin = text('Origem');
        final manualLevel = int.tryParse(_levelController.text) ?? 1;
        final manualNex = int.tryParse(text('NEX')) ?? 5;
        final manualMaxPv = int.tryParse(_maxHpController.text) ?? maxHp;
        final manualMaxPe = int.tryParse(text('PE máximo')) ?? 0;
        final manualMaxSan = int.tryParse(text('SAN máxima')) ?? 0;
        final manualBuild = OrdemCharacterBuild(
          className: manualClass,
          trailName: manualTrail,
          origin: manualOrigin,
          level: manualLevel,
          nex: manualNex,
          manualProgression: true,
          attributes: attributes,
          selectedPowers: [
            ...lines('Poderes gerais'),
            ...lines('Poderes de classe'),
          ],
          customAbilities: lines('Descrições de habilidades e poderes')
              .map((line) {
                final parts = line.split('::');
                return <String, dynamic>{
                  'name': parts.first.trim(),
                  'description': parts.skip(1).join('::').trim(),
                };
              })
              .where((ability) => (ability['name'] as String).isNotEmpty)
              .toList(),
          selectedParanormalPowers: lines('Poderes paranormais'),
          selectedRituals: lines('Rituais'),
          customRituals: lines('Rituais')
              .map((name) => <String, dynamic>{
                    'name': name,
                    'element': '',
                    'circle': 1,
                    'description': '',
                  })
              .toList(),
          manualMaxPv: manualMaxPv,
          currentPv: int.tryParse(_hpController.text) ?? manualMaxPv,
          manualMaxPe: manualMaxPe,
          currentPe: int.tryParse(text('PE atual')) ?? manualMaxPe,
          manualMaxSan: manualMaxSan,
          currentSan: int.tryParse(text('SAN atual')) ?? manualMaxSan,
          manualMaxPd: int.tryParse(text('PD máximo')),
          currentPd: int.tryParse(text('PD atual')) ?? 0,
          description: {
            'originPower': text('Poderes de origem'),
            'classAbilities': text('Habilidades de classe'),
            'trailAbilities': text('Habilidades de trilha'),
          },
        );
        for (final key in const [
          'Classe',
          'Trilha',
          'Origem',
          'NEX',
          'PE atual',
          'PE máximo',
          'SAN atual',
          'SAN máxima',
          'PD atual',
          'PD máximo',
          'Poderes de origem',
          'Poderes gerais',
          'Habilidades de classe',
          'Poderes de classe',
          'Habilidades de trilha',
          'Descrições de habilidades e poderes',
          'Poderes paranormais',
          'Rituais',
          'Perícias',
          'Itens',
          'Força',
          'Agilidade',
          'Intelecto',
          'Presença',
          'Vigor',
        ]) {
          fields[key] = text(key);
        }
        fields['homedice.ordem.character.v1'] =
            jsonEncode(manualBuild.toJson());
        fields['homedice.ordem.manualMode'] = 'true';
        className = [
          manualClass,
          if (manualTrail.isNotEmpty) manualTrail,
          if (manualOrigin.isNotEmpty) manualOrigin,
        ].where((value) => value.isNotEmpty).join(' · ');
        level = manualLevel.clamp(1, 100).toInt();
        characterMaxHp = manualMaxPv.clamp(1, 100000).toInt();
        hp = (int.tryParse(_hpController.text) ?? characterMaxHp)
            .clamp(0, characterMaxHp)
            .toInt();
      }
      final clientId =
          _editingClientId ?? DateTime.now().microsecondsSinceEpoch.toString();
      final character = <String, dynamic>{
        'id': clientId,
        'clientId': clientId,
        'name': _nameController.text.trim(),
        'player': _playerController.text.trim(),
        'className': className,
        'system': _selectedSystemName,
        'kind': 'character',
        'level': level,
        'hp': hp,
        'maxHp': characterMaxHp,
        'sheetFields': fields,
        if (_tokenImage != null) 'tokenImage': base64Encode(_tokenImage!),
      };
      final token = _accountToken ?? await _requestAccountToken();
      if (token == null) return;
      if (!mounted) return;
      setState(() => _accountToken = token);
      await _migrateLocalCharacters(token);
      await _saveAccountCharacter(character, token);
      final updated = await _fetchAccountCharacters(token);
      if (!mounted) return;
      setState(() => _characters = updated);
      _clearForm();
      _showMessage(
        wasEditing
            ? 'Ficha atualizada na sua conta HomeDice.'
            : 'Personagem salvo na sua conta HomeDice.',
      );
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<String?> _requestAccountToken() => Navigator.of(context).push<String>(
    MaterialPageRoute<String>(
      builder: (accountContext) => HomeDiceAccountScreen(
        apiBase: widget.apiBase,
        themeId: HomeDiceThemeOption.all.first.id,
        onAccess: (_) {},
        onAuthenticated: (token) async {
          if (accountContext.mounted) {
            Navigator.of(accountContext).pop(token);
          }
        },
      ),
    ),
  );

  Future<void> _connectAccount() async {
    if (_accountToken != null) return;
    try {
      final token = await _requestAccountToken();
      if (token == null || !mounted) return;
      setState(() => _accountToken = token);
      await _migrateLocalCharacters(token);
      final remoteCharacters = await _fetchAccountCharacters(token);
      if (mounted) setState(() => _characters = remoteCharacters);
      _showMessage('Personagens sincronizados com sua conta HomeDice.');
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  void _clearForm() {
    _nameController.clear();
    _playerController.clear();
    _classController.clear();
    _levelController.text = '1';
    _hpController.text = '10';
    _maxHpController.text = '10';
    _customSystemController.clear();
    _crisUrlController.clear();
    _importedExtraFields = {};
    _showImportedFields = false;
    _dndBuild = <String, dynamic>{};
      _ordemBuild = <String, dynamic>{};
      _manualOrdemMode = false;
    for (final controller in _attributeControllers.values) {
      controller.clear();
    }
    setState(() {
      _system = 'D&D 5e';
      _tokenImage = null;
      _editingClientId = null;
    });
  }

  void _editCharacter(Map<String, dynamic> character) {
    final system = character['system']?.toString() ?? 'D&D 5e';
    final selectedSystem = switch (system) {
      'D&D 5e' => 'D&D 5e',
      'Ordem Paranormal' => 'Ordem Paranormal',
      _ => 'Outro',
    };
    final fields = character['sheetFields'] is Map
        ? Map<String, dynamic>.from(character['sheetFields'] as Map)
        : <String, dynamic>{};
    final characterClassName = character['className']?.toString() ?? '';
    final characterLevel = (character['level'] as num?)?.toInt() ?? 1;
    final characterHp = (character['hp'] as num?)?.toInt() ?? 10;
    final characterMaxHp = (character['maxHp'] as num?)?.toInt() ?? 10;
    final dndBuild = selectedSystem == 'D&D 5e'
        ? readDndBuildMap(
                fields,
                force: true,
                fallbackClassName: characterClassName,
                fallbackLevel: characterLevel,
                fallbackHp: characterHp,
                fallbackMaxHp: characterMaxHp,
              ) ??
              <String, dynamic>{}
        : <String, dynamic>{};
    final ordemBuild =
        readOrdemBuildMap(
          fields,
          force: selectedSystem == 'Ordem Paranormal',
          fallbackClassName: characterClassName,
          fallbackLevel: characterLevel,
          fallbackHp: characterHp,
        ) ??
        <String, dynamic>{};
    ordemBuild['className'] =
        ordemBuild['className']?.toString().isNotEmpty == true
        ? ordemBuild['className']
        : (character['className']?.toString().split(' · ').first ?? '');
    ordemBuild['currentPv'] ??= character['hp'];
    final knownAttributes = _attributesForSystem(selectedSystem).toSet();
    for (final controller in _attributeControllers.values) {
      controller.clear();
    }
    final extraFields = <String, String>{};
    for (final entry in fields.entries) {
      final value = entry.value?.toString() ?? '';
      final attribute = _crisAttributeName(entry.key);
      if (attribute != null && knownAttributes.contains(attribute)) {
        _attributeController(attribute).text = value;
      } else {
        extraFields[entry.key] = value;
        _attributeController(entry.key).text = value;
      }
    }
    _applyCrisCoreAttributes(fields, knownAttributes);
    Uint8List? tokenImage;
    final rawTokenImage = character['tokenImage']?.toString();
    if (rawTokenImage != null && rawTokenImage.isNotEmpty) {
      try {
        tokenImage = base64Decode(rawTokenImage);
      } on FormatException {
        tokenImage = null;
      }
    }
    setState(() {
      _nameController.text = character['name']?.toString() ?? '';
      _playerController.text = character['player']?.toString() ?? '';
      _classController.text = character['className']?.toString() ?? '';
      _levelController.text = character['level']?.toString() ?? '1';
      _hpController.text = character['hp']?.toString() ?? '10';
      _maxHpController.text = character['maxHp']?.toString() ?? '10';
      _system = selectedSystem;
      _customSystemController.text = selectedSystem == 'Outro' ? system : '';
      _importedExtraFields = extraFields;
      _showImportedFields = extraFields.length <= 30 && extraFields.isNotEmpty;
      _dndBuild = dndBuild;
      _ordemBuild = ordemBuild;
      _manualOrdemMode = fields['homedice.ordem.manualMode']?.toString() == 'true';
      _tokenImage = tokenImage;
      _editingClientId =
          character['clientId']?.toString() ?? character['id']?.toString();
    });
    if (_pageScrollController.hasClients) {
      _pageScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
    _showMessage('Editando ${character['name'] ?? 'ficha'}.');
  }

  void _applyImportedCharacter(ImportedCharacter imported) {
    final importedSystem = imported.system.trim();
    final selectedSystem = switch (importedSystem) {
      'D&D 5e' => 'D&D 5e',
      'Ordem Paranormal' => 'Ordem Paranormal',
      _ => 'Outro',
    };
    final knownAttributes = _attributesForSystem(selectedSystem).toSet();
    final extraFields = <String, String>{};
    final importedFields = Map<String, dynamic>.from(imported.fields);
    final ordemBuild =
        readOrdemBuildMap(
          importedFields,
          force: importedSystem == 'Ordem Paranormal',
          fallbackClassName: imported.className,
          fallbackLevel: imported.level,
          fallbackHp: imported.hp,
        ) ??
        <String, dynamic>{};
    final dndBuild = selectedSystem == 'D&D 5e'
        ? readDndBuildMap(
                importedFields,
                force: true,
                fallbackClassName: imported.className,
                fallbackLevel: imported.level,
                fallbackHp: imported.hp,
                fallbackMaxHp: imported.maxHp,
              ) ??
              <String, dynamic>{}
        : <String, dynamic>{};
    ordemBuild['className'] =
        ordemBuild['className']?.toString().isNotEmpty == true
        ? ordemBuild['className']
        : imported.className;
    ordemBuild['currentPv'] ??= imported.hp;
    for (final controller in _attributeControllers.values) {
      controller.clear();
    }
    for (final entry in imported.fields.entries) {
      final attribute = _crisAttributeName(entry.key);
      if (attribute != null && knownAttributes.contains(attribute)) {
        _attributeController(attribute).text = entry.value;
      } else {
        extraFields[entry.key] = entry.value;
        _attributeController(entry.key).text = entry.value;
      }
    }
    _applyCrisCoreAttributes(imported.fields, knownAttributes);
    Uint8List? importedToken;
    if (imported.tokenImage != null) {
      try {
        importedToken = base64Decode(imported.tokenImage!);
      } on FormatException {
        importedToken = null;
      }
    }
    setState(() {
      _system = selectedSystem;
      _customSystemController.text = selectedSystem == 'Outro'
          ? importedSystem
          : '';
      _nameController.text = imported.name;
      _playerController.text = imported.player;
      _classController.text = imported.className;
      _levelController.text = '${imported.level}';
      _hpController.text = '${imported.hp}';
      _maxHpController.text = '${imported.maxHp}';
      _importedExtraFields = extraFields;
      _showImportedFields = extraFields.length <= 30 && extraFields.isNotEmpty;
      _dndBuild = dndBuild;
      _ordemBuild = ordemBuild;
      _tokenImage = importedToken;
    });
  }

  Future<void> _openOrdemBuilder() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute<Map<String, dynamic>>(
        builder: (_) => OrdemCharacterBuilderScreen(
          initialBuild: _ordemBuild.isEmpty ? null : _ordemBuild,
          characterName: _nameController.text.trim(),
          playerName: _playerController.text.trim(),
          tokenImage: _tokenImage,
        ),
      ),
    );
    if (result == null || !mounted) return;
    final build = OrdemCharacterBuild.fromJson(result);
    final rawTokenImage = result['tokenImage']?.toString();
    final updatedTokenImage = rawTokenImage == null || rawTokenImage.isEmpty
        ? null
        : base64Decode(rawTokenImage);
    setState(() {
      _ordemBuild = build.toJson();
      _nameController.text =
          result['characterName']?.toString() ?? _nameController.text;
      _playerController.text =
          result['playerName']?.toString() ?? _playerController.text;
      _tokenImage = updatedTokenImage;
      _classController.text = [
        build.className,
        if (build.trailName.isNotEmpty) build.trailName,
      ].join(' · ');
      _levelController.text = '${build.level}';
      _hpController.text = '${build.currentPv ?? build.maxPv}';
      _maxHpController.text = '${build.maxPv}';
      _attributeController('NEX').text = '${build.effectiveNex}%';
      _attributeController('Sanidade').text =
          '${build.currentSan ?? build.maxSan}/${build.maxSan}';
      _attributeController('PE').text =
          '${build.currentPe ?? build.maxPe}/${build.maxPe}';
      _attributeController('Defesa').text = '${build.baseDefense}';
      _attributeController('Deslocamento').text = build.movement;
      _attributeController('Resistências').text = build.resistances;
      _attributeController('Força').text = '${build.attributes['forca'] ?? 1}';
      _attributeController('Agilidade').text =
          '${build.attributes['agilidade'] ?? 1}';
      _attributeController('Intelecto').text =
          '${build.attributes['intelecto'] ?? 1}';
      _attributeController('Presença').text =
          '${build.attributes['presenca'] ?? 1}';
      _attributeController('Vigor').text = '${build.attributes['vigor'] ?? 1}';
      _attributeController('Trilhas').text = build.trailName;
      _attributeController('Poderes').text = build.selectedPowers.join('\n');
      _attributeController('Rituais').text = build.selectedRituals.join('\n');
      _attributeController('Ataques / dano').text = build.selectedWeapons.join(
        '\n',
      );
      _attributeController('Inventário').text =
          'Carga máxima: ${build.maxLoad} espaços';
    });
  }

  Future<void> _openDndBuilder() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute<Map<String, dynamic>>(
        builder: (_) => DndCharacterBuilderScreen(
          initialBuild: _dndBuild.isEmpty ? null : _dndBuild,
          characterName: _nameController.text.trim(),
          playerName: _playerController.text.trim(),
          tokenImage: _tokenImage,
        ),
      ),
    );
    if (result == null || !mounted) return;
    final build = Dnd5eCharacterBuild.fromJson(result);
    final rawTokenImage = result['tokenImage']?.toString();
    final updatedTokenImage = rawTokenImage == null || rawTokenImage.isEmpty
        ? null
        : base64Decode(rawTokenImage);
    setState(() {
      _dndBuild = build.toJson();
      _nameController.text =
          result['characterName']?.toString() ?? _nameController.text;
      _playerController.text =
          result['playerName']?.toString() ?? _playerController.text;
      _tokenImage = updatedTokenImage;
      _classController.text = [
        build.className,
        if (build.subclass.isNotEmpty) build.subclass,
      ].join(' · ');
      _levelController.text = '${build.level}';
      _hpController.text = '${build.currentHp}';
      _maxHpController.text = '${build.maxHp}';
    });
  }

  String? _crisAttributeName(String key) {
    final path = key
        .split('.')
        .map((part) => part.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), ''))
        .toSet();
    const aliases = {
      'nex': 'NEX',
      'nexstring': 'NEX',
      'currentsan': 'Sanidade',
      'currentsanity': 'Sanidade',
      'maxsan': 'Sanidade',
      'sanity': 'Sanidade',
      'sanidade': 'Sanidade',
      'currentpe': 'PE',
      'maxpe': 'PE',
      'pe': 'PE',
      'currentpd': 'Defesa',
      'maxpd': 'Defesa',
      'protectiondefense': 'Defesa',
      'defense': 'Defesa',
      'defesa': 'Defesa',
      'str': 'Força',
      'strength': 'Força',
      'forca': 'Força',
      'dex': 'Agilidade',
      'agility': 'Agilidade',
      'agilidade': 'Agilidade',
      'int': 'Intelecto',
      'intelligence': 'Intelecto',
      'intelecto': 'Intelecto',
      'pre': 'Presença',
      'presence': 'Presença',
      'presenca': 'Presença',
      'con': 'Vigor',
      'vigor': 'Vigor',
      'pericias': 'Perícias',
      'poderes': 'Poderes',
      'rituais': 'Rituais',
      'ataquesdano': 'Ataques / dano',
      'inventario': 'Inventário',
      'anotacoes': 'Anotações',
    };
    for (final segment in path) {
      final attribute = aliases[segment];
      if (attribute != null) return attribute;
    }
    return null;
  }

  void _applyCrisCoreAttributes(
    Map<String, dynamic> fields,
    Set<String> knownAttributes,
  ) {
    String firstValue(List<String> keys) {
      for (final key in keys) {
        final value = fields[key]?.toString().trim() ?? '';
        if (value.isNotEmpty) return value;
      }
      return '';
    }

    String currentAndMaximum(String currentKey, String maximumKey) {
      final current = firstValue([currentKey]);
      final maximum = firstValue([maximumKey]);
      if (current.isNotEmpty && maximum.isNotEmpty) {
        return '$current/$maximum';
      }
      return current.isNotEmpty ? current : maximum;
    }

    final canonicalValues = <String, String>{
      'NEX': firstValue(['nexString', 'nex']),
      'Sanidade': currentAndMaximum('currentSan', 'maxSan'),
      'PE': currentAndMaximum('currentPe', 'maxPe'),
      'Defesa': currentAndMaximum('currentPd', 'maxPd').isNotEmpty
          ? currentAndMaximum('currentPd', 'maxPd')
          : firstValue(['protectionDefense']),
    };
    for (final entry in canonicalValues.entries) {
      if (knownAttributes.contains(entry.key) && entry.value.isNotEmpty) {
        _attributeController(entry.key).text = entry.value;
      }
    }
    _applyCrisCollectionAttributes(fields, knownAttributes);
  }

  void _applyCrisCollectionAttributes(
    Map<String, dynamic> fields,
    Set<String> knownAttributes,
  ) {
    const groups = {
      'skills': 'Perícias',
      'powers': 'Poderes',
      'attacks': 'Ataques / dano',
      'inventory': 'Inventário',
      'rituals': 'Rituais',
    };
    for (final entry in groups.entries) {
      if (!knownAttributes.contains(entry.value)) continue;
      final rows = <int, Map<String, String>>{};
      final pattern = RegExp(
        '^${RegExp.escape(entry.key)}\\[(\\d+)\\]\\.(.+)\$',
      );
      for (final field in fields.entries) {
        final match = pattern.firstMatch(field.key);
        if (match == null) continue;
        final index = int.parse(match.group(1)!);
        final name = match.group(2)!;
        rows.putIfAbsent(index, () => {})[name] = field.value?.toString() ?? '';
      }

      final summary = rows.entries.toList()
        ..sort((left, right) => left.key.compareTo(right.key));
      final lines = summary
          .map((row) => _crisCollectionLine(entry.key, row.value))
          .where((line) => line.isNotEmpty)
          .toList();
      if (lines.isNotEmpty) {
        _attributeController(entry.value).text = lines.join('\n');
      } else if (entry.key == 'rituals' &&
          fields['cris.source']?.toString() == 'C.R.I.S.') {
        _attributeController(entry.value).text =
            'Nenhum ritual cadastrado nesta ficha.';
      }
    }
  }

  String _crisCollectionLine(String group, Map<String, String> row) {
    String value(List<String> keys) {
      for (final key in keys) {
        final found = row[key]?.trim();
        if (found != null && found.isNotEmpty) return found;
      }
      return '';
    }

    final name = value(['name', 'itemName', 'powerName', 'ritualName']);
    final details = <String>[];
    switch (group) {
      case 'skills':
        final attribute = _crisAttributeDisplay(value(['attribute']));
        if (attribute.isNotEmpty) details.add(attribute);
        final bonus = value(['bonus']);
        if (bonus.isNotEmpty) details.add('Bônus $bonus');
        final training = value(['trainingDegree']);
        if (training.isNotEmpty) details.add('Treinamento $training');
        final description = _cleanImportedText(value(['description']));
        if (description.isNotEmpty)
          details.add(_shortImportedText(description));
        break;
      case 'powers':
        final description = _cleanImportedText(value(['description']));
        if (description.isNotEmpty)
          details.add(_shortImportedText(description));
        break;
      case 'attacks':
        final damage = value(['damage']);
        if (damage.isNotEmpty) details.add('Dano $damage');
        final damageType = value(['damageType']);
        if (damageType.isNotEmpty) details.add(damageType);
        final range = value(['range']);
        if (range.isNotEmpty && range != '-') details.add('Alcance $range');
        final critical = value(['criticalRange']);
        if (critical.isNotEmpty) details.add('Crítico $critical');
        final attackBonus = value(['attackBonus']);
        if (attackBonus.isNotEmpty) details.add('Bônus $attackBonus');
        final description = _cleanImportedText(value(['description']));
        if (description.isNotEmpty)
          details.add(_shortImportedText(description));
        break;
      case 'inventory':
        final type = value(['itemType', 'type', 'tag']);
        if (type.isNotEmpty) details.add(_crisAttributeDisplay(type));
        final quantity = value(['quantity']);
        if (quantity.isNotEmpty) details.add('Quantidade $quantity');
        final slots = value(['slots']);
        if (slots.isNotEmpty) details.add('$slots espaço(s)');
        final equipped = value(['equipped']);
        if (equipped.isNotEmpty) {
          details.add(
            equipped.toLowerCase() == 'true' ? 'Equipado' : 'Não equipado',
          );
        }
        final damage = value(['damage']);
        if (damage.isNotEmpty) details.add('Dano $damage');
        final description = _cleanImportedText(value(['description']));
        if (description.isNotEmpty)
          details.add(_shortImportedText(description));
        break;
      case 'rituals':
        final description = _cleanImportedText(value(['description']));
        if (description.isNotEmpty)
          details.add(_shortImportedText(description));
        break;
    }
    if (name.isEmpty && details.isEmpty) return '';
    return '• ${name.isEmpty ? 'Sem nome' : name}'
        '${details.isEmpty ? '' : ' · ${details.join(' · ')}'}';
  }

  String _crisAttributeDisplay(String value) => switch (value.toUpperCase()) {
    'FOR' || 'STR' => 'Força',
    'AGI' || 'DEX' => 'Agilidade',
    'INT' => 'Intelecto',
    'PRE' => 'Presença',
    'VIG' || 'CON' => 'Vigor',
    'MISC' => 'Diversos',
    'WEAPON' => 'Arma',
    'AMMUNITION' => 'Munição',
    'MELEE' => 'Corpo a corpo',
    _ => value,
  };

  String _cleanImportedText(String value) => value
      .replaceAll(
        RegExp(r'<br\s*/?>|</(p|li|div)>', caseSensitive: false),
        '\n',
      )
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', '’')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  String _shortImportedText(String text) =>
      text.length <= 180 ? text : '${text.substring(0, 177)}…';

  bool _isTechnicalImportedField(String key) {
    final normalized = key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    return normalized == 'id' ||
        normalized.endsWith('id') ||
        normalized.contains('url') ||
        normalized.contains('path') ||
        normalized.contains('image') ||
        normalized.contains('picture') ||
        normalized.contains('automation') ||
        normalized == 'homediceordemcharacterv1' ||
        normalized.startsWith('cris') ||
        normalized == 'source';
  }

  bool _isStructuredImportedField(String key) => RegExp(
    r'^(skills|powers|attacks|inventory|rituals)\[\d+\]\.',
    caseSensitive: false,
  ).hasMatch(key);

  String _importedFieldLabel(String key) {
    final indexed = RegExp(r'^([a-zA-Z]+)\[(\d+)\]\.(.+)$').firstMatch(key);
    final prefix = indexed?.group(1) ?? key.split('.').first;
    final index = int.tryParse(indexed?.group(2) ?? '');
    final leaf = (indexed?.group(3) ?? key.split('.').last).split('.').last;
    const labels = {
      'str': 'Força',
      'dex': 'Agilidade',
      'int': 'Intelecto',
      'pre': 'Presença',
      'con': 'Vigor',
      'nex': 'NEX',
      'nexString': 'NEX',
      'currentPe': 'PE atual',
      'maxPe': 'PE máximo',
      'currentSan': 'Sanidade atual',
      'maxSan': 'Sanidade máxima',
      'name': 'Nome',
      'type': 'Tipo',
      'protectionDefense': 'Defesa',
      'itemName': 'Nome do item',
      'description': 'Descrição',
      'quantity': 'Quantidade',
      'equipped': 'Equipado',
    };
    final fieldLabel =
        labels[leaf] ??
        leaf
            .replaceAllMapped(
              RegExp(r'([a-z])([A-Z])'),
              (match) => '${match[1]} ${match[2]}',
            )
            .replaceAll('_', ' ')
            .replaceFirstMapped(
              RegExp(r'^[a-z]'),
              (match) => match[0]!.toUpperCase(),
            );
    const sections = {
      'attributes': 'Atributos',
      'inventory': 'Inventário',
      'powers': 'Poderes',
      'skills': 'Perícias',
      'attacks': 'Ataques',
      'rituals': 'Rituais',
    };
    final section = sections[prefix.toLowerCase()];
    if (section == null) return fieldLabel;
    if (index != null) return '$section ${index + 1} · $fieldLabel';
    return '$section · $fieldLabel';
  }

  String _importedFieldsSummary(List<String> keys) {
    final normalized = keys
        .map((key) => key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), ''))
        .toList();
    final sections = <String>[
      if (normalized.any((key) => key.contains('attributes'))) 'atributos',
      if (normalized.any((key) => key.contains('inventory'))) 'inventário',
      if (normalized.any((key) => key.contains('skills'))) 'perícias',
      if (normalized.any((key) => key.contains('attacks'))) 'ataques',
      if (normalized.any((key) => key.contains('powers'))) 'habilidades',
      if (normalized.any((key) => key.contains('ritual'))) 'rituais',
      if (normalized.any((key) => key.contains('description'))) 'descrição',
    ];
    if (sections.isEmpty) return '${keys.length} campos adicionais da ficha';
    return '${keys.length} campos · ${sections.join(' · ')}';
  }

  List<Map<String, String>> _crisRows(String group) {
    final pattern = RegExp(
      '^${RegExp.escape(group)}\\[(\\d+)\\]\\.(.+)\$',
      caseSensitive: false,
    );
    final indexed = <int, Map<String, String>>{};
    for (final entry in _importedExtraFields.entries) {
      final match = pattern.firstMatch(entry.key);
      if (match == null) continue;
      final index = int.parse(match.group(1)!);
      indexed.putIfAbsent(index, () => {})[match.group(2)!] = entry.value;
    }
    final ordered = indexed.entries.toList()
      ..sort((left, right) => left.key.compareTo(right.key));
    return ordered.map((entry) => entry.value).toList();
  }

  bool _hasStructuredCrisGroup(String attribute) {
    if (_importedExtraFields['cris.source'] != 'C.R.I.S.') return false;
    final group = switch (attribute) {
      'Perícias' => 'skills',
      'Poderes' => 'powers',
      'Ataques / dano' => 'attacks',
      'Inventário' => 'inventory',
      'Rituais' => 'rituals',
      _ => null,
    };
    return group != null && _crisRows(group).isNotEmpty;
  }

  String _crisRowValue(Map<String, String> row, List<String> keys) {
    for (final key in keys) {
      final value = row.entries
          .where((entry) => entry.key.toLowerCase() == key.toLowerCase())
          .map((entry) => entry.value.trim())
          .firstOrNull;
      if (value != null && value.isNotEmpty) return value;
    }
    return '';
  }

  String _crisRowName(String group, Map<String, String> row, int index) {
    final name = _crisRowValue(row, [
      'name',
      'itemName',
      'powerName',
      'ritualName',
      'title',
    ]);
    if (name.isNotEmpty) return name;
    return switch (group) {
      'skills' => 'Perícia ${index + 1}',
      'attacks' => 'Ataque ${index + 1}',
      'inventory' => 'Item ${index + 1}',
      'rituals' => 'Ritual ${index + 1}',
      _ => 'Habilidade ${index + 1}',
    };
  }

  String _crisRowSubtitle(String group, Map<String, String> row) {
    final details = <String>[];
    switch (group) {
      case 'skills':
        final attribute = _crisRowValue(row, ['attribute']);
        final bonus = _crisRowValue(row, ['bonus']);
        final training = _crisRowValue(row, ['trainingDegree']);
        if (attribute.isNotEmpty) {
          details.add('Atributo: ${_crisAttributeDisplay(attribute)}');
        }
        if (bonus.isNotEmpty) details.add('Bônus: $bonus');
        if (training.isNotEmpty) details.add('Treinamento: $training');
        break;
      case 'attacks':
        final damage = _crisRowValue(row, ['damage']);
        final damageType = _crisRowValue(row, ['damageType']);
        final range = _crisRowValue(row, ['range']);
        if (damage.isNotEmpty) details.add('Dano: $damage');
        if (damageType.isNotEmpty) details.add(damageType);
        if (range.isNotEmpty && range != '-') details.add('Alcance: $range');
        break;
      case 'inventory':
        final type = _crisRowValue(row, ['itemType', 'type', 'tag']);
        final slots = _crisRowValue(row, ['slots']);
        final equipped = _crisRowValue(row, ['equipped']);
        if (type.isNotEmpty) details.add(_crisAttributeDisplay(type));
        if (slots.isNotEmpty) details.add('Espaços: $slots');
        if (equipped.isNotEmpty) {
          details.add(
            equipped.toLowerCase() == 'true' ? 'Equipado' : 'Não equipado',
          );
        }
        break;
      case 'powers':
      case 'rituals':
        final cost = _crisRowValue(row, ['peCost', 'cost']);
        final circle = _crisRowValue(row, ['circle']);
        if (cost.isNotEmpty) details.add('Custo: $cost PE');
        if (circle.isNotEmpty) details.add('Círculo: $circle');
        break;
    }
    return details.join('  ·  ');
  }

  Widget _crisCollectionSection(String group, String title) {
    final rows = _crisRows(group);
    if (rows.isEmpty) {
      if (group == 'rituals' &&
          _importedExtraFields['cris.source'] == 'C.R.I.S.') {
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: _sectionTitle(
            '$title · 0',
            'Nenhum ritual cadastrado nesta ficha.',
            Icons.auto_awesome_outlined,
          ),
        );
      }
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$title · ${rows.length}',
            style: const TextStyle(
              color: _pageAccent,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: .6,
            ),
          ),
          const SizedBox(height: 5),
          for (var index = 0; index < rows.length; index++)
            Container(
              margin: const EdgeInsets.only(bottom: 2),
              decoration: BoxDecoration(
                color: const Color(0xFF0A0D15),
                border: Border.all(color: _pageLine),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Material(
                color: const Color(0xFF0A0D15),
                borderRadius: BorderRadius.circular(8),
                child: ExpansionTile(
                  key: ValueKey(
                    '$group-$index-${_crisRowName(group, rows[index], index)}',
                  ),
                  tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                  childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  title: Text(
                    _crisRowName(group, rows[index], index),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: _crisRowSubtitle(group, rows[index]).isEmpty
                      ? null
                      : Text(
                          _crisRowSubtitle(group, rows[index]),
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white54,
                          ),
                        ),
                  children: _crisRowDetails(group, index, rows[index]),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _crisRowDetails(
    String group,
    int index,
    Map<String, String> row,
  ) {
    final widgets = <Widget>[];
    final description = _crisRowValue(row, [
      'description',
      'effect',
      'details',
    ]);
    if (description.isNotEmpty) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _cleanImportedText(description),
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ),
        ),
      );
    }
    for (final entry in row.entries) {
      if (_isTechnicalImportedField(entry.key) ||
          const {
            'name',
            'itemName',
            'powerName',
            'ritualName',
            'title',
            'description',
            'effect',
            'details',
          }.contains(entry.key)) {
        continue;
      }
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: TextField(
            controller: _attributeController('$group[$index].${entry.key}'),
            decoration: InputDecoration(
              labelText: _importedFieldLabel('$group[$index].${entry.key}'),
              isDense: true,
            ),
          ),
        ),
      );
    }
    if (widgets.isEmpty) {
      widgets.add(
        const Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Sem outros detalhes.',
            style: TextStyle(color: Colors.white54, fontSize: 10),
          ),
        ),
      );
    }
    return widgets;
  }

  Widget _sheetMetric(String label, String value) => Container(
    constraints: const BoxConstraints(minWidth: 75),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFF0A0D15),
      border: Border.all(color: _pageLine),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 8,
            letterSpacing: .5,
            color: Colors.white54,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontSize: 11)),
      ],
    ),
  );

  Widget _sheetAttribute(String label, String value) => Container(
    width: 74,
    padding: const EdgeInsets.symmetric(vertical: 9),
    decoration: BoxDecoration(
      color: const Color(0xFF0A0D15),
      border: Border.all(color: _pageLine),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: _pageAccent,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 8,
            color: Colors.white60,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  );

  Widget _crisSheetPreview() {
    if (_importedExtraFields['cris.source'] != 'C.R.I.S.') {
      return const SizedBox.shrink();
    }
    String firstValue(List<String> keys) {
      for (final key in keys) {
        final value = _importedExtraFields[key]?.trim() ?? '';
        if (value.isNotEmpty) return value;
      }
      return '';
    }

    String currentAndMaximum(String current, String maximum) {
      final currentValue = firstValue([current]);
      final maximumValue = firstValue([maximum]);
      if (currentValue.isNotEmpty && maximumValue.isNotEmpty) {
        return '$currentValue/$maximumValue';
      }
      return currentValue.isNotEmpty ? currentValue : maximumValue;
    }

    final metrics = <(String, String)>[
      ('Pontos de vida', '${_hpController.text}/${_maxHpController.text}'),
      ('NEX', firstValue(['nexString', 'nex'])),
      ('PE por turno', firstValue(['peTurn'])),
      ('PE máximo', firstValue(['maxPe'])),
      ('Sanidade', currentAndMaximum('currentSan', 'maxSan')),
      ('Esquiva', firstValue(['evade'])),
      ('Defesa', currentAndMaximum('currentPd', 'maxPd')),
      ('Bônus de defesa', firstValue(['bonusDefense'])),
      ('Proficiências', firstValue(['proficiencies'])),
      ('Deslocamento', firstValue(['movement'])),
      ('Origem', firstValue(['backgroundName'])),
      ('Patente', firstValue(['patent'])),
    ].where((entry) => entry.$2.isNotEmpty).toList();
    const attributes = [
      ('Força', 'Força'),
      ('Agilidade', 'Agilidade'),
      ('Intelecto', 'Intelecto'),
      ('Presença', 'Presença'),
      ('Vigor', 'Vigor'),
    ];
    final tokenImage = _tokenImage;
    return Container(
      key: const ValueKey('cris-sheet-preview'),
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _pagePanel,
        border: Border.all(color: _pageLine),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: _pageAccent.withValues(alpha: .12),
                backgroundImage: tokenImage == null
                    ? null
                    : MemoryImage(tokenImage),
                child: tokenImage == null
                    ? const Icon(Icons.person_outline, color: _pageAccent)
                    : null,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _nameController.text.isEmpty
                          ? 'Personagem'
                          : _nameController.text,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        _system,
                        _classController.text,
                        'Nível ${_levelController.text}',
                        if (_playerController.text.isNotEmpty)
                          _playerController.text,
                      ].where((part) => part.trim().isNotEmpty).join(' · '),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white54,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (metrics.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final metric in metrics)
                  _sheetMetric(metric.$1, metric.$2),
              ],
            ),
          ],
          const SizedBox(height: 14),
          const Text(
            'ATRIBUTOS',
            style: TextStyle(
              color: _pageAccent,
              fontSize: 11,
              letterSpacing: .6,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final attribute in attributes)
                if (_attributeController(attribute.$2).text.trim().isNotEmpty)
                  _sheetAttribute(
                    attribute.$1,
                    _attributeController(attribute.$2).text.trim(),
                  ),
            ],
          ),
          _crisCollectionSection('skills', 'PERÍCIAS'),
          _crisCollectionSection('attacks', 'COMBATE'),
          _crisCollectionSection('powers', 'HABILIDADES'),
          _crisCollectionSection('rituals', 'RITUAIS'),
          _crisCollectionSection('inventory', 'INVENTÁRIO'),
          const SizedBox(height: 10),
          const Text(
            'PRÉVIA DA FICHA IMPORTADA',
            style: TextStyle(
              color: Colors.white38,
              fontSize: 8,
              letterSpacing: .8,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _importCrisLink() async {
    final link = _crisUrlController.text.trim();
    if (link.isEmpty || _loadingLink) {
      if (link.isEmpty)
        _showMessage('Cole o link público da ficha do C.R.I.S.');
      return;
    }
    setState(() => _loadingLink = true);
    try {
      final uri = Uri.parse(
        '${widget.apiBase}/session/demo/characters/import/cris-preview',
      ).replace(queryParameters: {'url': link});
      final response = await http.get(uri).timeout(const Duration(seconds: 30));
      final decoded = jsonDecode(response.body);
      if (response.statusCode >= 400) {
        final message = decoded is Map ? decoded['error'] : null;
        throw Exception(message ?? 'Não consegui importar esse link.');
      }
      if (decoded is! Map) {
        throw const FormatException('A API retornou uma ficha inválida.');
      }
      final fields = (decoded['sheetFields'] as Map? ?? const {}).map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
      if (!mounted) return;
      _applyImportedCharacter(
        ImportedCharacter(
          name: decoded['name'] as String? ?? 'Personagem importado',
          player: decoded['player'] as String? ?? '',
          className: decoded['className'] as String? ?? '',
          level: (decoded['level'] as num?)?.toInt() ?? 1,
          hp: (decoded['hp'] as num?)?.toInt() ?? 10,
          maxHp: (decoded['maxHp'] as num?)?.toInt() ?? 10,
          fields: fields,
          system: decoded['system'] as String? ?? 'Ordem Paranormal',
          tokenImage: decoded['tokenImage'] as String?,
        ),
      );
      _showMessage('Ficha importada. Revise os dados antes de salvar.');
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loadingLink = false);
    }
  }

  Future<void> _importCharacterFile() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['json', 'csv', 'txt', 'xml'],
      );
      if (file == null) return;
      final length = await file.length();
      if (length == null || length == 0) {
        throw const FormatException('O arquivo está vazio.');
      }
      if (length > 5 * 1024 * 1024) {
        throw const FormatException('O arquivo deve ter no máximo 5 MB.');
      }
      final imported = SheetImporter.parse(
        utf8.decode(await file.readAsBytes()),
      );
      if (!mounted) return;
      _applyImportedCharacter(imported);
      _showMessage('Ficha importada. Revise os campos antes de salvar.');
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString().replaceFirst('FormatException: ', ''));
      }
    }
  }

  Future<void> _chooseTokenImage() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
      );
      if (file == null) return;
      final length = await file.length();
      if (length == null || length == 0 || length > 12 * 1024 * 1024) {
        _showMessage('Escolha uma imagem de até 12 MB.');
        return;
      }
      final cropped = await showTokenCropDialog(
        context,
        await file.readAsBytes(),
      );
      if (cropped != null && mounted) setState(() => _tokenImage = cropped);
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Map<String, Object?> _campaignExport(Map<String, dynamic> character) => {
    'name': character['name'],
    'player': character['player'],
    'className': character['className'],
    'level': character['level'],
    'hp': character['hp'],
    'maxHp': character['maxHp'],
    ...Map<String, Object?>.from(character['sheetFields'] as Map? ?? const {}),
    'system': character['system'],
    if (character['tokenImage'] is String)
      'tokenImage': character['tokenImage'],
  };

  Future<void> _exportCharacter(Map<String, dynamic> character) async {
    try {
      final name = (character['name'] as String? ?? 'personagem')
          .trim()
          .replaceAll(RegExp(r'[^\w-]+'), '_');
      await FilePicker.saveFile(
        fileName: '${name.isEmpty ? 'personagem' : name}.json',
        bytes: Uint8List.fromList(
          utf8.encode(
            const JsonEncoder.withIndent('  ')
                .convert(_campaignExport(character)),
          ),
        ),
        mimeType: 'application/json',
      );
    } catch (error) {
      _showMessage(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _deleteCharacter(Map<String, dynamic> character) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _pagePanel,
        title: const Text('Excluir personagem?'),
        content: Text(
          'A ficha de ${character['name']} será removida deste navegador.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB83232),
            ),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final updated = _characters
        .where((item) => item['id'] != character['id'])
        .toList();
    try {
      final token = _accountToken;
      if (token == null) {
        final preferences = await SharedPreferences.getInstance();
        await preferences.setString(
          _localCharactersStorageKey,
          jsonEncode(updated),
        );
      } else {
        final response = await http.delete(
          _accountCharactersUri.resolve(
            '/api/accounts/characters/${Uri.encodeComponent(character['id'] as String)}',
          ),
          headers: {'Authorization': 'Bearer $token'},
        );
        if (response.statusCode >= 400) {
          final decoded = jsonDecode(response.body);
          final error = decoded is Map ? decoded['error'] : null;
          throw Exception(error ?? 'Não foi possível excluir o personagem.');
        }
      }
      if (mounted) setState(() => _characters = updated);
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _sectionTitle(String title, String subtitle, IconData icon) => Row(
    children: [
      Icon(icon, color: _pageAccent, size: 20),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ],
        ),
      ),
    ],
  );

  void _selectSystem(String? value) {
    if (value == null || value == _system) return;
    setState(() {
      _system = value;
    });
    if (value == 'Ordem Paranormal') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _system == 'Ordem Paranormal') _openOrdemBuilder();
      });
    } else if (value == 'D&D 5e') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _system == 'D&D 5e') _openDndBuilder();
      });
    }
  }

  Widget _basicFields() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: _pagePanel,
      border: Border.all(color: _pageLine),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'Identidade e combate',
          'Informações principais do personagem.',
          Icons.badge_outlined,
        ),
        const SizedBox(height: 18),
        TextField(
          key: const ValueKey('standalone-character-name'),
          controller: _nameController,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'Nome do personagem'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _playerController,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'Jogador (opcional)'),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          key: const ValueKey('standalone-character-system-selector'),
          initialValue: _system,
          decoration: const InputDecoration(labelText: 'Sistema'),
          items: const [
            DropdownMenuItem(value: 'D&D 5e', child: Text('D&D 5e')),
            DropdownMenuItem(
              value: 'Ordem Paranormal',
              child: Text('Ordem Paranormal'),
            ),
            DropdownMenuItem(value: 'Outro', child: Text('Sistema autoral')),
          ],
          onChanged: _selectSystem,
        ),
        if (_system == 'D&D 5e') ...[
          const SizedBox(height: 10),
          TextField(
            controller: _classController,
            readOnly: true,
            decoration: const InputDecoration(labelText: 'Classe e subclasse'),
          ),
        ] else if (_system != 'Ordem Paranormal') ...[
          const SizedBox(height: 10),
          TextField(
            controller: _classController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Classe, origem ou tipo',
            ),
          ),
        ] else ...[
          const SizedBox(height: 10),
          TextField(
            controller: _classController,
            readOnly: true,
            decoration: const InputDecoration(
              labelText: 'Classe, trilha e origem',
            ),
          ),
        ],
        if (_system == 'Outro') ...[
          const SizedBox(height: 10),
          TextField(
            controller: _customSystemController,
            decoration: const InputDecoration(labelText: 'Nome do sistema'),
          ),
        ],
        if (_system == 'Outro') ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _levelController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Nível / ND'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _hpController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'PV atual'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _maxHpController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'PV máximo'),
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );

  Widget _importCard() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: _pagePanel,
      border: Border.all(color: _pageLine),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'Importar ficha',
          'Link público do C.R.I.S. ou arquivo exportado por outro sistema.',
          Icons.link_outlined,
        ),
        const SizedBox(height: 14),
        TextField(
          key: const ValueKey('standalone-character-cris-url'),
          controller: _crisUrlController,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'Link público do C.R.I.S.',
            hintText: 'https://crisordemparanormal.com/agente/...',
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _loadingLink ? null : _importCrisLink,
            icon: _loadingLink
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_outlined, size: 17),
            label: Text(
              _loadingLink ? 'Importando…' : 'Importar ficha pelo link',
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _importCharacterFile,
            icon: const Icon(Icons.file_open_outlined, size: 17),
            label: const Text('Importar JSON, CSV ou XML'),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Testado com JSON do Pathbuilder e Foundry, XML genérico e JSON/CSV. Campos sem equivalente são preservados para revisão.',
          style: TextStyle(color: Colors.white54, fontSize: 10, height: 1.4),
        ),
      ],
    ),
  );

  Widget _attributesCard(double maxWidth) {
    if (_system == 'Ordem Paranormal') return _ordemBuildCard();
    if (_system == 'D&D 5e') return _dndBuildCard();
    final attributes = _attributes;
    final importedKeys = _importedExtraFields.keys
        .where(
          (key) =>
              !_isTechnicalImportedField(key) &&
              !_isStructuredImportedField(key),
        )
        .toList();
    final systemName = _system == 'Outro'
        ? (_customSystemController.text.trim().isEmpty
              ? 'sistema autoral'
              : _customSystemController.text.trim())
        : _system;
    return Container(
      key: const ValueKey('generic-character-build-summary'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _pagePanel,
        border: Border.all(color: _pageLine),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            'Ficha de $systemName',
            'Preencha os campos do seu sistema; o que ficar vazio não será exportado.',
            Icons.auto_awesome_outlined,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 4,
            children: [
              _summaryChip(
                'Nível ${_levelController.text.trim().isEmpty ? '1' : _levelController.text.trim()}',
              ),
              _summaryChip(
                'PV ${_hpController.text.trim()}/${_maxHpController.text.trim()}',
              ),
              if (_classController.text.trim().isNotEmpty)
                _summaryChip(_classController.text.trim()),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              for (final attribute in attributes)
                if (!_hasStructuredCrisGroup(attribute))
                  SizedBox(
                    width: _isMultiline(attribute)
                        ? maxWidth
                        : (maxWidth - 10) / 2,
                    child: TextField(
                      controller: _attributeController(attribute),
                      minLines: _isMultiline(attribute) ? 2 : 1,
                      maxLines: _isMultiline(attribute) ? 4 : 1,
                      decoration: InputDecoration(labelText: attribute),
                    ),
                  ),
            ],
          ),
          if (importedKeys.isNotEmpty)
            Material(
              color: _pagePanel,
              child: ExpansionTile(
                key: ValueKey(_importedExtraFields.keys.join('|')),
                initiallyExpanded: _showImportedFields,
                tilePadding: EdgeInsets.zero,
                title: const Text(
                  'Outros valores importados',
                  style: TextStyle(
                    color: _pageAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  _importedFieldsSummary(importedKeys),
                  style: const TextStyle(fontSize: 10),
                ),
                children: [
                  for (final key in importedKeys)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TextField(
                        controller: _attributeController(key),
                        minLines: _attributeController(key).text.length > 100
                            ? 2
                            : 1,
                        maxLines: _attributeController(key).text.length > 100
                            ? 5
                            : 1,
                        decoration: InputDecoration(
                          labelText: _importedFieldLabel(key),
                          isDense: true,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _chooseTokenImage,
            icon: Icon(
              _tokenImage == null
                  ? Icons.add_photo_alternate_outlined
                  : Icons.check_circle_outline,
            ),
            label: Text(
              _tokenImage == null
                  ? 'Adicionar e recortar token'
                  : 'Trocar imagem do token',
            ),
          ),
          if (_tokenImage != null) ...[
            const SizedBox(height: 10),
            Center(
              child: CircleAvatar(
                radius: 34,
                backgroundImage: MemoryImage(_tokenImage!),
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('standalone-character-save'),
              onPressed: _saving ? null : _saveCharacter,
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(
                _saving
                    ? 'Salvando…'
                    : _editingClientId == null
                    ? 'Salvar personagem'
                    : 'Atualizar ficha',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: _pageAccent,
                foregroundColor: const Color(0xFF061018),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
          if (_editingClientId != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: _saving ? null : _clearForm,
                child: const Text('Cancelar edição'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _ordemBuildCard() {
    final build = _ordemBuild.isEmpty
        ? null
        : OrdemCharacterBuild.fromJson(_ordemBuild);
    final heading = build == null
        ? _manualOrdemMode
              ? 'Ficha manual'
              : 'Sua ficha guiada ainda está vazia.'
        : [
            build.className,
            if (build.trailName.isNotEmpty) build.trailName,
            if (build.origin.isNotEmpty) build.origin,
          ].join(' · ');
    final rituals = build?.selectedRituals ?? const <String>[];
    final powers = build?.selectedPowers ?? const <String>[];
    final weapons = build?.selectedWeapons ?? const <String>[];
    return Container(
      key: const ValueKey('ordem-character-build-summary'),
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _pagePanel,
        border: Border.all(color: _pageLine),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            'Ficha de Ordem Paranormal',
            'Escolha entre montagem guiada e preenchimento manual.',
            Icons.auto_awesome_outlined,
          ),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment<bool>(
                value: false,
                label: Text('Montagem guiada'),
                icon: Icon(Icons.auto_awesome_outlined),
              ),
              ButtonSegment<bool>(
                value: true,
                label: Text('Preenchimento manual'),
                icon: Icon(Icons.edit_note_outlined),
              ),
            ],
            selected: {_manualOrdemMode},
            onSelectionChanged: (selection) {
              final manual = selection.first;
              setState(() {
                _manualOrdemMode = manual;
                if (manual && build != null) {
                  _attributeController('Classe').text = build.className;
                  _attributeController('Trilha').text = build.trailName;
                  _attributeController('Origem').text = build.origin;
                  _attributeController('NEX').text = '${build.effectiveNex}';
                  _attributeController('PE atual').text =
                      '${build.currentPe ?? build.maxPe}';
                  _attributeController('PE máximo').text = '${build.maxPe}';
                  _attributeController('SAN atual').text =
                      '${build.currentSan ?? build.maxSan}';
                  _attributeController('SAN máxima').text = '${build.maxSan}';
                  _attributeController('PD atual').text = '${build.currentPd}';
                  _attributeController('PD máximo').text = '${build.maxPd}';
                  _attributeController('Poderes gerais').text = build.selectedPowers
                      .where(OrdemParanormalRules.generalPowers.contains)
                      .join('\n');
                  _attributeController('Poderes de classe').text = build.selectedPowers
                      .where((power) => !OrdemParanormalRules.generalPowers.contains(power))
                      .join('\n');
                  _attributeController('Poderes paranormais').text =
                      build.selectedParanormalPowers.join('\n');
                  _attributeController(
                    'Descrições de habilidades e poderes',
                  ).text = build.customAbilities
                      .map(
                        (ability) =>
                            '${ability['name'] ?? ''} :: ${ability['description'] ?? ''}',
                      )
                      .join('\n');
                  _attributeController('Rituais').text =
                      build.selectedRituals.join('\n');
                  _attributeController('Força').text =
                      '${build.attributes['forca'] ?? 1}';
                  _attributeController('Agilidade').text =
                      '${build.attributes['agilidade'] ?? 1}';
                  _attributeController('Intelecto').text =
                      '${build.attributes['intelecto'] ?? 1}';
                  _attributeController('Presença').text =
                      '${build.attributes['presenca'] ?? 1}';
                  _attributeController('Vigor').text =
                      '${build.attributes['vigor'] ?? 1}';
                  _levelController.text = '${build.level}';
                  _hpController.text = '${build.currentPv ?? build.maxPv}';
                  _maxHpController.text = '${build.maxPv}';
                }
              });
            },
          ),
          const SizedBox(height: 10),
          if (_manualOrdemMode) _manualOrdemFields(),
          Text(
            heading,
            style: const TextStyle(
              color: _pageAccent,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (build != null) ...[
            const SizedBox(height: 7),
            Wrap(
              spacing: 7,
              runSpacing: 4,
              children: [
                _summaryChip(
                  build.className == 'Sobrevivente'
                      ? 'Estágio ${build.level}'
                      : build.progressionMode == OrdemProgressionMode.level
                      ? 'Nível ${build.level}'
                      : 'NEX ${build.effectiveNex}%',
                ),
                if (build.className != 'Sobrevivente')
                  _summaryChip(
                    '${build.patent.name} · ${build.prestigePoints} PP',
                  ),
                _summaryChip(
                  'PV ${build.currentPv ?? build.maxPv}/${build.maxPv}',
                ),
                _summaryChip(
                  'PE ${build.currentPe ?? build.maxPe}/${build.maxPe}',
                ),
                _summaryChip(
                  'SAN ${build.currentSan ?? build.maxSan}/${build.maxSan}',
                ),
                if (build.className == 'Ocultista')
                  _summaryChip(
                    'Rituais ${rituals.length}/${build.ritualCapacity}',
                  ),
                _summaryChip(
                  'Carga ${build.inventorySlotsUsed}/${build.maxLoad}',
                ),
              ],
            ),
            const SizedBox(height: 10),
            _ordemSummaryRows('Rituais', rituals),
            _ordemSummaryRows('Poderes', powers),
            _ordemSummaryRows('Paranormais', build.selectedParanormalPowers),
            _ordemSummaryRows('Defesa', build.selectedProtections),
            _ordemSummaryRows('Armas', weapons),
            _ordemSummaryRows('Itens', [
              ...build.selectedCoreItems,
              ...build.customItems.map(
                (item) =>
                    '${item['name']} ×${item['quantity']} · Cat. ${item['category']}',
              ),
            ]),
          ] else ...[
            const SizedBox(height: 7),
            const Text(
              'Selecione “Montar ficha guiada” para iniciar. As escolhas anteriores são preservadas ao editar.',
              style: TextStyle(
                color: Colors.white60,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (!_manualOrdemMode)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('edit-ordem-character-build'),
                onPressed: _openOrdemBuilder,
                icon: const Icon(Icons.edit_outlined),
                label: Text(
                  build == null
                      ? 'Montar ficha guiada'
                      : 'Editar ficha e escolhas',
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: _pageAccent,
                  foregroundColor: const Color(0xFF061018),
                ),
              ),
            ),
          if (build != null) ...[
            const SizedBox(height: 9),
            const Text(
              'Modo guiado e modo manual podem ser usados conforme a preferência do jogador.',
              style: TextStyle(
                color: Colors.white38,
                fontSize: 10,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('standalone-character-save'),
              onPressed: _saving ? null : _saveCharacter,
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(
                _saving
                    ? 'Salvando…'
                    : _editingClientId == null
                    ? 'Salvar personagem'
                    : 'Atualizar ficha',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: _pageAccent,
                foregroundColor: const Color(0xFF061018),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
          if (_editingClientId != null) ...[
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: _saving ? null : _clearForm,
                child: const Text('Cancelar edição'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _manualOrdemFields() {
    Widget field(String key, {int lines = 1, String? hint}) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: _attributeController(key),
        minLines: lines,
        maxLines: lines == 1 ? 1 : 5,
        keyboardType: lines == 1 ? null : TextInputType.multiline,
        decoration: InputDecoration(
          labelText: key,
          hintText: hint,
          border: const OutlineInputBorder(),
          alignLabelWithHint: lines > 1,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Preencha sem cálculos obrigatórios. As listas aceitam um item por linha.',
          style: TextStyle(color: Colors.white60, fontSize: 10),
        ),
        const SizedBox(height: 8),
        field('Classe'),
        field('Trilha'),
        field('Origem'),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _levelController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Nível',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: field('NEX')),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _hpController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'PV atual',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _maxHpController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'PV máximo',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: field('PE atual')),
            const SizedBox(width: 8),
            Expanded(child: field('PE máximo')),
          ],
        ),
        Row(
          children: [
            Expanded(child: field('SAN atual')),
            const SizedBox(width: 8),
            Expanded(child: field('SAN máxima')),
          ],
        ),
        Row(
          children: [
            Expanded(child: field('PD atual')),
            const SizedBox(width: 8),
            Expanded(child: field('PD máximo')),
          ],
        ),
        const SizedBox(height: 8),
        for (final attribute in const [
          'Força',
          'Agilidade',
          'Intelecto',
          'Presença',
          'Vigor',
        ])
          field(attribute),
        field('Perícias', lines: 3, hint: 'Perícia e bônus, uma por linha'),
        field('Poderes de origem', lines: 3),
        field('Poderes gerais', lines: 3),
        field('Habilidades de classe', lines: 3),
        field('Poderes de classe', lines: 3),
        field('Habilidades de trilha', lines: 3),
        field(
          'Descrições de habilidades e poderes',
          lines: 3,
          hint: 'Uma por linha: Nome :: descrição',
        ),
        field('Poderes paranormais', lines: 3),
        field('Rituais', lines: 3),
        field('Itens', lines: 3),
      ],
    );
  }

  Widget _dndBuildCard() {
    final build = _dndBuild.isEmpty
        ? null
        : Dnd5eCharacterBuild.fromJson(_dndBuild);
    final heading = build == null
        ? 'Sua ficha guiada de D&D 5e ainda está vazia.'
        : [
            build.className,
            if (build.subclass.isNotEmpty) build.subclass,
            if (build.species.isNotEmpty) build.species,
          ].where((value) => value.isNotEmpty).join(' · ');
    final proficientSkills = build == null
        ? const <String>[]
        : Dnd5eCharacterBuild.skills
              .where((skill) => build.skillProficiencies[skill.name] == true)
              .map(
                (skill) =>
                    '${skill.name} ${build.skillBonus(skill) >= 0 ? '+' : ''}${build.skillBonus(skill)}',
              )
              .toList();
    return Container(
      key: const ValueKey('dnd-character-build-summary'),
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _pagePanel,
        border: Border.all(color: _pageLine),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            'Ficha de D&D 5e',
            'Atributos, proficiência, perícias, magias e equipamento em um só lugar.',
            Icons.auto_awesome_outlined,
          ),
          const SizedBox(height: 12),
          Text(
            heading,
            style: const TextStyle(
              color: _pageAccent,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (build != null) ...[
            const SizedBox(height: 7),
            Wrap(
              spacing: 7,
              runSpacing: 4,
              children: [
                _summaryChip('Nível ${build.level}'),
                _summaryChip('PV ${build.currentHp}/${build.maxHp}'),
                _summaryChip('CA ${build.armorClass}'),
                _summaryChip('Prof. +${build.proficiencyBonus}'),
                _summaryChip('Deslocamento ${build.speed}'),
                if (build.spellcastingAbility.isNotEmpty)
                  _summaryChip(
                    'CD ${build.spellSaveDc} · ataque +${build.spellAttackBonus}',
                  ),
              ],
            ),
            const SizedBox(height: 10),
            _ordemSummaryRows('Perícias', proficientSkills),
            _ordemSummaryRows(
              'Traços',
              (build.notes['features'] ?? '')
                  .split('\n')
                  .map((value) => value.trim())
                  .where((value) => value.isNotEmpty)
                  .toList(),
            ),
            _ordemSummaryRows(
              'Magias',
              (build.notes['spells'] ?? '')
                  .split('\n')
                  .map((value) => value.trim())
                  .where((value) => value.isNotEmpty)
                  .toList(),
            ),
            _ordemSummaryRows(
              'Equipamento',
              (build.notes['equipment'] ?? '')
                  .split('\n')
                  .map((value) => value.trim())
                  .where((value) => value.isNotEmpty)
                  .toList(),
            ),
          ] else ...[
            const SizedBox(height: 7),
            const Text(
              'Selecione “Montar ficha guiada” para iniciar. O nível define proficiência, PV, CA e bônus das perícias automaticamente.',
              style: TextStyle(
                color: Colors.white60,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('edit-dnd-character-build'),
              onPressed: _openDndBuilder,
              icon: const Icon(Icons.edit_outlined),
              label: Text(
                build == null
                    ? 'Montar ficha guiada de D&D 5e'
                    : 'Editar ficha e escolhas',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: _pageAccent,
                foregroundColor: const Color(0xFF061018),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('standalone-character-save'),
              onPressed: _saving ? null : _saveCharacter,
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(
                _saving
                    ? 'Salvando…'
                    : _editingClientId == null
                    ? 'Salvar personagem'
                    : 'Atualizar ficha',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: _pageAccent,
                foregroundColor: const Color(0xFF061018),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
          if (_editingClientId != null) ...[
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: _saving ? null : _clearForm,
                child: const Text('Cancelar edição'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryChip(String text) => Chip(
    label: Text(text, style: const TextStyle(fontSize: 10)),
    visualDensity: VisualDensity.compact,
    backgroundColor: _pageAccent.withValues(alpha: .08),
    side: BorderSide(color: _pageAccent.withValues(alpha: .25)),
  );

  Widget _ordemSummaryRows(String title, List<String> values) {
    if (values.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 58,
            child: Text(
              '$title:',
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              values.join(' · '),
              style: const TextStyle(fontSize: 10, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  bool _isMultiline(String label) => const {
    'Testes de resistência',
    'Perícias',
    'Ataques / dano',
    'Magias',
    'Equipamento',
    'Traços / habilidades',
    'Poderes',
    'Rituais',
    'Inventário',
    'Atributos',
    'Habilidades',
    'História',
    'Anotações',
  }.contains(label);

  Widget _savedCharacters() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: _pagePanel,
      border: Border.all(color: _pageLine),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _sectionTitle(
                'Minhas fichas locais',
                _accountToken == null
                    ? 'Entre na sua conta para sincronizar suas fichas.'
                    : 'Salvas e vinculadas à sua conta HomeDice.',
                Icons.inventory_2_outlined,
              ),
            ),
            Text(
              '${_characters.length}',
              style: const TextStyle(
                color: _pageAccent,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(color: _pageAccent),
            ),
          )
        else if (_characters.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF0A0D15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Column(
              children: [
                Icon(Icons.person_outline, color: Colors.white38, size: 30),
                SizedBox(height: 8),
                Text(
                  'Nenhum personagem salvo ainda.',
                  style: TextStyle(color: Colors.white60, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          for (final character in _characters) _characterCard(character),
        if (_accountToken == null) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _connectAccount,
              icon: const Icon(Icons.cloud_sync_outlined),
              label: const Text('Entrar ou criar conta para sincronizar'),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _pageAccent.withValues(alpha: .07),
            border: Border.all(color: _pageAccent.withValues(alpha: .25)),
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Text(
            'Para usar numa campanha: exporte o JSON, entre na campanha e importe a ficha pela aba Fichas.',
            style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.5),
          ),
        ),
      ],
    ),
  );

  Widget _characterCard(Map<String, dynamic> character) {
    final name = character['name'] as String? ?? 'Personagem';
    final system = character['system'] as String? ?? 'D&D 5e';
    final className = character['className'] as String? ?? '';
    final player = character['player'] as String? ?? '';
    final level = character['level'] as int? ?? 1;
    final hp = character['hp'] as int? ?? 0;
    final maxHp = character['maxHp'] as int? ?? 0;
    final tokenImage = character['tokenImage'] as String?;
    final timelineCampaign = character['timelineCampaignName'] as String?;
    final parentCharacterId = character['parentCharacterId'] as String?;
    return Container(
      key: ValueKey('local-character-${character['id']}'),
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
      decoration: BoxDecoration(
        color: const Color(0xFF0A0D15),
        border: Border.all(color: _pageLine),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: _pageAccent.withValues(alpha: .12),
            backgroundImage: tokenImage == null
                ? null
                : MemoryImage(base64Decode(tokenImage)),
            child: tokenImage == null
                ? const Icon(Icons.person_outline, color: _pageAccent, size: 20)
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    system,
                    if (className.isNotEmpty) className,
                    'Nível $level',
                    'PV $hp/$maxHp',
                    if (player.isNotEmpty) player,
                    if (parentCharacterId != null)
                      'Clone · ${timelineCampaign ?? 'outra campanha'}'
                    else if (timelineCampaign != null)
                      'Linha do tempo · $timelineCampaign',
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white54, fontSize: 10),
                ),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('edit-character-${character['id']}'),
            tooltip: 'Editar ficha',
            onPressed: () => _editCharacter(character),
            icon: const Icon(Icons.edit_outlined, color: _pageAccent),
          ),
          IconButton(
            tooltip: 'Exportar ficha JSON',
            onPressed: () => _exportCharacter(character),
            icon: const Icon(Icons.download_outlined, color: _pageAccent),
          ),
          IconButton(
            tooltip: 'Excluir personagem',
            onPressed: () => _deleteCharacter(character),
            icon: const Icon(Icons.delete_outline, color: Colors.white54),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _pageBackground,
    appBar: AppBar(
      backgroundColor: const Color(0xFF070A11),
      title: const Text('Criador de personagens'),
      actions: [
        IconButton(
          tooltip: 'Voltar à HomeDice',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.home_outlined),
        ),
      ],
    ),
    body: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 900;
        final formWidth = compact
            ? constraints.maxWidth - 36
            : (constraints.maxWidth - 66) * .58;
        return SingleChildScrollView(
          controller: _pageScrollController,
          padding: EdgeInsets.all(compact ? 16 : 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1320),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          _pageAccent.withValues(alpha: .13),
                          const Color(0xFF0F1320),
                        ],
                      ),
                      border: Border.all(
                        color: _pageAccent.withValues(alpha: .3),
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.auto_awesome, color: _pageAccent, size: 28),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Monte sua ficha sem entrar numa campanha',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(height: 5),
                              Text(
                                'Importe um link público do C.R.I.S. ou crie sua ficha. Depois de entrar, ela fica salva na sua conta HomeDice.',
                                style: TextStyle(
                                  color: Colors.white60,
                                  fontSize: 11,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _importCard(),
                  if (_importedExtraFields['cris.source'] == 'C.R.I.S.')
                    _crisSheetPreview(),
                  const SizedBox(height: 12),
                  if (compact)
                    Column(
                      children: [
                        _basicFields(),
                        const SizedBox(height: 12),
                        _attributesCard(formWidth - 36),
                        const SizedBox(height: 12),
                        _savedCharacters(),
                      ],
                    )
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: formWidth,
                          child: Column(
                            children: [
                              _basicFields(),
                              const SizedBox(height: 12),
                              _attributesCard(formWidth - 36),
                            ],
                          ),
                        ),
                        const SizedBox(width: 18),
                        Expanded(child: _savedCharacters()),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
