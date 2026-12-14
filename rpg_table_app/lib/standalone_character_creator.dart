import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'homedice_account_screen.dart';
import 'homedice_theme.dart';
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

  List<Map<String, dynamic>> _characters = [];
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
      'Força',
      'Agilidade',
      'Intelecto',
      'Presença',
      'Vigor',
      'Perícias',
      'Poderes',
      'Rituais',
      'Ataques / dano',
      'Inventário',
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
      final hp = (int.tryParse(_hpController.text) ?? maxHp)
          .clamp(0, maxHp)
          .toInt();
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
      final clientId =
          _editingClientId ?? DateTime.now().microsecondsSinceEpoch.toString();
      final character = <String, dynamic>{
        'id': clientId,
        'clientId': clientId,
        'name': _nameController.text.trim(),
        'player': _playerController.text.trim(),
        'className': _classController.text.trim(),
        'system': _selectedSystemName,
        'kind': 'character',
        'level': (int.tryParse(_levelController.text) ?? 1)
            .clamp(1, 100)
            .toInt(),
        'hp': hp,
        'maxHp': maxHp,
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
      _tokenImage = importedToken;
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
        TextField(
          controller: _classController,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Classe, origem ou tipo',
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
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
          onChanged: (value) => setState(() => _system = value ?? _system),
        ),
        if (_system == 'Outro') ...[
          const SizedBox(height: 10),
          TextField(
            controller: _customSystemController,
            decoration: const InputDecoration(labelText: 'Nome do sistema'),
          ),
        ],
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
    final attributes = _attributes;
    final importedKeys = _importedExtraFields.keys
        .where(
          (key) =>
              !_isTechnicalImportedField(key) &&
              !_isStructuredImportedField(key),
        )
        .toList();
    return Container(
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
            'Atributos e ficha',
            'Preencha o que quiser; campos vazios não serão exportados.',
            Icons.auto_awesome_outlined,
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
