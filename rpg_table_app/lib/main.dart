import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart'
    show
        PointerScrollEvent,
        kMiddleMouseButton,
        kPrimaryMouseButton,
        kSecondaryMouseButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'campaign_access_screen.dart';
import 'campaign_documents_panel.dart';
import 'campaign_notebook_screen.dart';
import 'homedice_settings.dart';
import 'homedice_landing.dart';
import 'homedice_account_screen.dart';
import 'homedice_theme.dart';
import 'character_sheet_view.dart';
import 'dnd_character_builder.dart';
import 'legacy_character_builds.dart';
import 'ordem_character_builder.dart';
import 'ordem_paranormal_rules.dart';
import 'homedice_favicon_stub.dart'
    if (dart.library.js_interop) 'homedice_favicon_web.dart'
    as home_dice_favicon;
import 'addam_chat_dialog.dart';
import 'animated_fog_overlay.dart';
import 'board_viewport.dart';
import 'token_crop_dialog.dart';
import 'sheet_import.dart';
import 'standalone_character_creator.dart';
import 'voice_screen.dart';
import 'map_visuals.dart';
import 'map_editor_models.dart';
import 'board_text_color_picker.dart';
import 'dice_roller.dart';
import 'browser_context_menu_stub.dart'
    if (dart.library.js_interop) 'browser_context_menu_web.dart'
    as browser_context_menu;
import 'pdf_editor_frame_stub.dart'
    if (dart.library.js_interop) 'pdf_editor_frame_web.dart'
    as pdf_editor_frame;
import 'syndicate_frame_stub.dart'
    if (dart.library.js_interop) 'syndicate_frame_web.dart'
    as syndicate_frame;

const _bg = Color(0xFF090B12);
const _panel = Color(0xFF0F1320);
const _line = Color(0xFF252B3A);
const _accent = Color(0xFF00D2FF);
const _apiBaseOverride = String.fromEnvironment('API_BASE_URL');

String get _configuredApiBase {
  if (_apiBaseOverride.isNotEmpty) {
    return _apiBaseOverride.replaceFirst(RegExp(r'/+$'), '');
  }
  return kIsWeb ? '${Uri.base.origin}/api' : 'http://localhost:5080/api';
}

void main() => runApp(const RpgTableApp());

class RpgTableApp extends StatefulWidget {
  const RpgTableApp({super.key});

  @override
  State<RpgTableApp> createState() => _RpgTableAppState();
}

class _RpgTableAppState extends State<RpgTableApp> {
  static const _themePreference = 'homedice_theme_id';
  int _homeDiceThemeId = 1;

  @override
  void initState() {
    super.initState();
    unawaited(_restoreHomeDicePreferences());
  }

  Future<void> _restoreHomeDicePreferences() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(
        () => _homeDiceThemeId = preferences.getInt(_themePreference) ?? 1,
      );
    } catch (_) {}
    home_dice_favicon.updateHomeDiceFavicon(_homeDiceThemeId);
  }

  Future<void> _setHomeDiceTheme(int themeId) async {
    setState(() => _homeDiceThemeId = themeId);
    home_dice_favicon.updateHomeDiceFavicon(themeId);
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setInt(_themePreference, themeId);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'HomeDice',
    debugShowCheckedModeBanner: false,
    theme: _buildTheme(),
    home: HomePage(
      homeDiceThemeId: _homeDiceThemeId,
      onHomeDiceThemeChanged: _setHomeDiceTheme,
    ),
  );

  ThemeData _buildTheme() {
    final selected = HomeDiceThemeOption.byId(_homeDiceThemeId);
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF090B12),
      colorScheme: ColorScheme.fromSeed(
        seedColor: selected.primary,
        brightness: Brightness.dark,
        surface: const Color(0xFF0F1320),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStatePropertyAll(selected.primary),
        trackColor: WidgetStatePropertyAll(
          selected.primary.withValues(alpha: .35),
        ),
      ),
      fontFamily: 'Arial',
      useMaterial3: true,
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.homeDiceThemeId,
    required this.onHomeDiceThemeChanged,
  });

  final int homeDiceThemeId;
  final ValueChanged<int> onHomeDiceThemeChanged;

  String get _api => _configuredApiBase;

  void _enterRoom(BuildContext context, {required bool isMaster}) =>
      _openAccount(context, initialIsMaster: isMaster);

  void _openAccount(BuildContext context, {bool? initialIsMaster}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HomeDiceAccountScreen(
          apiBase: _api,
          themeId: homeDiceThemeId,
          initialIsMaster: initialIsMaster,
          onAccess: (access) => Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => GameRoomPage(
                access: access,
                homeDiceThemeId: homeDiceThemeId,
                onHomeDiceThemeChanged: onHomeDiceThemeChanged,
              ),
            ),
          ),
          onEditCharacter: (character) => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => StandaloneCharacterCreatorScreen(
                apiBase: _api,
                initialCharacter: character,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Configurações HomeDice')),
          body: HomeDiceSettingsView(
            selectedThemeId: homeDiceThemeId,
            onThemeChanged: onHomeDiceThemeChanged,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => HomeDiceLandingPage(
    themeId: homeDiceThemeId,
    onThemeChanged: onHomeDiceThemeChanged,
    onOpenSettings: () => _openSettings(context),
    onOpenAccount: () => _openAccount(context),
    onCreateCampaign: () => _enterRoom(context, isMaster: true),
    onJoinCampaign: () => _enterRoom(context, isMaster: false),
    onOpenCharacterCreator: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StandaloneCharacterCreatorScreen(apiBase: _api),
      ),
    ),
    onOpenSyndicate: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SyndicateStandalonePage(apiBase: _api),
      ),
    ),
  );
}

class CharacterBoardPlacement {
  CharacterBoardPlacement({
    required this.x,
    required this.y,
    required this.isVisible,
  });

  CharacterBoardPlacement.fromJson(Map<String, dynamic> json)
    : x = (json['x'] as num).toDouble(),
      y = (json['y'] as num).toDouble(),
      isVisible = json['isVisible'] != false;

  double x, y;
  bool isVisible;
}

class GameCharacter {
  GameCharacter(
    Map<String, dynamic> json, {
    MemoryImage? cachedTokenImageProvider,
  }) : id = json['id'] as String,
       name = json['name'] as String,
       player = json['player'] as String,
       className = json['className'] as String,
       system = json['system'] as String? ?? 'D&D 5e',
       kind = json['kind'] as String? ?? 'character',
       canViewSheet = json['canViewSheet'] != false,
       tokenImage = json['tokenImage'] as String?,
       tokenImageProvider =
           cachedTokenImageProvider ??
           (json['tokenImage'] is String
               ? MemoryImage(base64Decode(json['tokenImage'] as String))
               : null),
       visibleToPlayers = json['visibleToPlayers'] == true,
       visibleOnBoard = json['visibleOnBoard'] != false,
       level = json['level'] as int,
       hp = json['hp'] as int,
       maxHp = json['maxHp'] as int,
       x = (json['x'] as num).toDouble(),
       y = (json['y'] as num).toDouble(),
       tokenScale = (json['tokenScale'] as num?)?.toDouble() ?? 1,
       tokenRotation = (json['tokenRotation'] as num?)?.toDouble() ?? 0,
       color = Color(
         int.parse((json['color'] as String).replaceFirst('#', '0xFF')),
       ),
       boardPlacements =
           (json['boardPlacements'] as Map<String, dynamic>? ?? {}).map(
             (sceneId, placement) => MapEntry(
               sceneId,
               CharacterBoardPlacement.fromJson(
                 Map<String, dynamic>.from(placement as Map),
               ),
             ),
           ),
       sheetFields = (json['sheetFields'] as Map<String, dynamic>? ?? {}).map(
         (key, value) => MapEntry(key, value.toString()),
       );

  final String id, name, player, className, system, kind;
  final String? tokenImage;
  final MemoryImage? tokenImageProvider;
  final bool canViewSheet, visibleToPlayers, visibleOnBoard;
  final int level, maxHp;
  int hp;
  double x, y, tokenScale, tokenRotation;
  final Color color;
  final Map<String, CharacterBoardPlacement> boardPlacements;
  final Map<String, String> sheetFields;

  double xForScene(String sceneId) => boardPlacements[sceneId]?.x ?? x;
  double yForScene(String sceneId) => boardPlacements[sceneId]?.y ?? y;
  bool isVisibleInScene(String sceneId) =>
      boardPlacements[sceneId]?.isVisible ??
      (!sceneId.startsWith('scenario:') && visibleOnBoard);

  void setScenePlacement(
    String sceneId, {
    double? x,
    double? y,
    bool? isVisible,
  }) {
    final previous = boardPlacements[sceneId];
    boardPlacements[sceneId] = CharacterBoardPlacement(
      x: (x ?? previous?.x ?? this.x).clamp(5, 95).toDouble(),
      y: (y ?? previous?.y ?? this.y).clamp(8, 92).toDouble(),
      isVisible:
          isVisible ??
          previous?.isVisible ??
          (!sceneId.startsWith('scenario:') && visibleOnBoard),
    );
  }
}

class ActivityItem {
  ActivityItem(Map<String, dynamic> json)
    : text = json['text'] as String,
      time = json['time'] as String,
      type = json['type'] as String;
  final String text, time, type;
}

class CombatantInfo {
  const CombatantInfo({required this.characterId, required this.initiative});

  final String characterId;
  final int initiative;

  factory CombatantInfo.fromJson(Map<String, dynamic> json) => CombatantInfo(
    characterId: json['characterId'] as String,
    initiative: (json['initiative'] as num).toInt(),
  );
}

class CombatEncounterInfo {
  const CombatEncounterInfo({
    required this.id,
    required this.sceneId,
    required this.round,
    required this.activeIndex,
    required this.activeCharacterId,
    required this.combatants,
  });

  final String id, sceneId;
  final int round, activeIndex;
  final String? activeCharacterId;
  final List<CombatantInfo> combatants;

  factory CombatEncounterInfo.fromJson(Map<String, dynamic> json) =>
      CombatEncounterInfo(
        id: json['id'] as String,
        sceneId: json['sceneId'] as String? ?? 'default',
        round: (json['round'] as num?)?.toInt() ?? 1,
        activeIndex: (json['activeIndex'] as num?)?.toInt() ?? 0,
        activeCharacterId: json['activeCharacterId'] as String?,
        combatants: (json['combatants'] as List? ?? const [])
            .whereType<Map>()
            .map(
              (item) => CombatantInfo.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList(),
      );
}

class _MapPingInfo {
  _MapPingInfo(Map<String, dynamic> json)
    : id = json['id'] as String,
      characterName = json['characterName'] as String,
      x = (json['x'] as num).toDouble(),
      y = (json['y'] as num).toDouble(),
      isPermanent = json['isPermanent'] as bool,
      createdAtUtc = DateTime.parse(json['createdAtUtc'] as String).toUtc(),
      expiresAtUtc = json['expiresAtUtc'] == null
          ? null
          : DateTime.parse(json['expiresAtUtc'] as String).toUtc();

  final String id, characterName;
  final double x, y;
  final bool isPermanent;
  final DateTime createdAtUtc;
  final DateTime? expiresAtUtc;

  DateTime? get effectiveExpirationUtc => isPermanent
      ? null
      : expiresAtUtc ?? createdAtUtc.add(const Duration(seconds: 5));
}

typedef _BoardTextUpdate = Future<void> Function(
  String textId, {
  String? content,
  double? x,
  double? y,
  String? color,
  double? width,
  bool? isHidden,
  double? fontSize,
  String? fontFamily,
  String? backgroundColor,
});

class _BoardTextInfo {
  _BoardTextInfo(Map<String, dynamic> json)
    : id = json['id'] as String,
      authorId = json['authorId'] as String,
      authorName = json['authorName'] as String,
      authorRole = json['authorRole'] as String,
      content = json['content'] as String,
      x = (json['x'] as num).toDouble(),
      y = (json['y'] as num).toDouble(),
      color = json['color'] as String? ?? '#FFFFFF',
      width = (json['width'] as num?)?.toDouble() ?? 130,
      fontSize = (json['fontSize'] as num?)?.toDouble() ?? 16,
      fontFamily = json['fontFamily'] as String? ?? 'Arial',
      backgroundColor = json['backgroundColor'] as String? ?? 'transparent',
      isHidden = json['isHidden'] == true;

  final String id, authorId, authorName, authorRole;
  String content, color, fontFamily, backgroundColor;
  double x, y, width, fontSize;
  bool isHidden;
}

class _CharacterManagerScreen extends StatefulWidget {
  const _CharacterManagerScreen({
    super.key,
    required this.apiBase,
    required this.access,
    required this.campaignId,
    required this.token,
    required this.gameSystem,
    required this.systemDefinition,
    required this.displayName,
    required this.isMaster,
    required this.characters,
    required this.onImported,
  });
  final String apiBase, campaignId, token, gameSystem, displayName;
  final String? systemDefinition;
  final CampaignAccess access;
  final bool isMaster;
  final List<GameCharacter> characters;
  final Future<void> Function() onImported;

  @override
  State<_CharacterManagerScreen> createState() =>
      _CharacterManagerScreenState();
}

class _CharacterManagerScreenState extends State<_CharacterManagerScreen> {
  final _urlController = TextEditingController();
  final _characterLinkController = TextEditingController();
  final _pasteController = TextEditingController();
  final _nameController = TextEditingController();
  final _playerController = TextEditingController();
  final _classController = TextEditingController();
  ImportedCharacter? _preview;
  String _importKind = 'character';
  String? _error;
  bool _importing = false;
  bool _loadingLink = false;
  bool _loadingAccountCharacters = false;

  Map<String, dynamic>? _getSyndicateSystem() {
    try {
      final raw =
          widget.systemDefinition ??
          syndicate_frame.readSavedSyndicateSystemJson();
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  bool _isTechnicalSheetField(String key) {
    final normalized = key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    return normalized == 'id' ||
        normalized.endsWith('id') ||
        normalized.contains('url') ||
        normalized.contains('path') ||
        normalized.contains('image') ||
        normalized.contains('picture') ||
        normalized.contains('automation') ||
        normalized.startsWith('itemslimit') ||
        normalized.startsWith('cris') ||
        normalized == 'homediceordemcharacterv1' ||
        normalized == 'source' ||
        normalized == 'isnexlevelon';
  }

  String _sheetFieldLabel(String key) {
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
      'name': 'Nome',
      'description': 'Descrição',
      'itemName': 'Nome do item',
      'itemType': 'Tipo',
      'type': 'Tipo',
      'equipped': 'Equipado',
      'quantity': 'Quantidade',
      'slots': 'Espaços',
      'tag': 'Categoria',
      'damage': 'Dano',
      'damageType': 'Tipo de dano',
      'damageAttribute': 'Atributo do dano',
      'criticalRange': 'Margem de crítico',
      'criticalMult': 'Multiplicador crítico',
      'attribute': 'Atributo',
      'bonus': 'Bônus',
      'trainingDegree': 'Treinamento',
      'circle': 'Círculo',
      'execution': 'Execução',
      'range': 'Alcance',
      'duration': 'Duração',
      'physical': 'Aparência',
      'personal': 'Personalidade',
      'history': 'Histórico',
      'goal': 'Objetivo',
      'anotation': 'Anotações',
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
      'powers': 'Habilidade',
      'skills': 'Perícia',
      'attacks': 'Ataque',
      'rituals': 'Ritual',
      'description': 'Descrição',
    };
    final section = sections[prefix.toLowerCase()];
    if (section == null) return fieldLabel;
    if (index != null) return '$section ${index + 1} · $fieldLabel';
    if (prefix == 'attributes') return '$section · $fieldLabel';
    if (prefix == 'description') return fieldLabel;
    return '$section · $fieldLabel';
  }

  String _editableSheetValue(String value) => value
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
      .trim();

  String _previewSummary(Map<String, String> fields) {
    final keys = fields.keys
        .map((key) => key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), ''))
        .toList();
    final sections = <String>[];
    if (keys.any((key) => key.contains('attributes'))) {
      sections.add('atributos');
    }
    if (keys.any(
      (key) => key.contains('inventory') || key.contains('inventario'),
    )) {
      sections.add('inventário');
    }
    if (keys.any(
      (key) => key.contains('powers') || key.contains('habilidade'),
    )) {
      sections.add('habilidades');
    }
    if (keys.any((key) => key.contains('skills') || key.contains('pericia'))) {
      sections.add('perícias');
    }
    if (keys.any((key) => key.contains('ritual'))) sections.add('rituais');
    if (keys.any((key) => key.contains('attack') || key.contains('ataque'))) {
      sections.add('combate');
    }
    if (keys.any((key) => key.contains('description'))) {
      sections.add('descrição');
    }
    if (sections.isEmpty) {
      return '${fields.length} informações adicionais prontas para organizar na ficha.';
    }
    return 'Dados encontrados: ${sections.join(' · ')}.';
  }

  Future<void> _createCharacter({GameCharacter? existing}) async {
    _characterLinkController.clear();
    final name = TextEditingController(text: existing?.name ?? '');
    final player = TextEditingController(
      text: widget.isMaster ? existing?.player ?? '' : widget.displayName,
    );
    final className = TextEditingController(text: existing?.className ?? '');
    final level = TextEditingController(text: '${existing?.level ?? 1}');
    final hp = TextEditingController(text: '${existing?.hp ?? 10}');
    final maxHp = TextEditingController(text: '${existing?.maxHp ?? 10}');
    final custom = _getSyndicateSystem();
    final customName = (custom?['name'] as String?)?.trim() ?? '';
    final systems = <String>{
      'Ordem Paranormal',
      'D&D 5e',
      if (customName.isNotEmpty) customName,
      widget.gameSystem,
      if (existing != null) existing.system,
    }.toList();
    final campaignSystem =
        widget.gameSystem == 'Sistema do Sindicato' && customName.isNotEmpty
        ? customName
        : widget.gameSystem;
    var selectedSystem =
        existing?.system ??
        (systems.contains(campaignSystem) ? campaignSystem : 'D&D 5e');
    var selectedKind = existing?.kind ?? 'character';
    var manualOrdem =
        existing?.sheetFields['homedice.ordem.manualMode'] == 'true';
    var visibleToPlayers = existing?.visibleToPlayers ?? false;
    var visibleOnBoard = existing?.visibleOnBoard ?? true;
    Uint8List? tokenImage = existing?.tokenImage == null
        ? null
        : base64Decode(existing!.tokenImage!);
    final fieldControllers = <String, TextEditingController>{};

    List<String> attributesFor(String system) {
      if (system == 'Ordem Paranormal' &&
          selectedKind == 'character' &&
          manualOrdem) {
        return const [
          'Classe',
          'Trilha',
          'Origem',
          'NEX',
          'PV atual',
          'PV máximo',
          'Força',
          'Agilidade',
          'Intelecto',
          'Presença',
          'Vigor',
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
          'Anotações',
        ];
      }
      if (system == 'Ordem Paranormal' && selectedKind == 'npc') {
        return const [
          'Tipo de NPC',
          'NEX / nível',
          'PV',
          'Defesa',
          'Atributos',
          'Perícias',
          'Descrição',
          'Motivação',
          'Relações',
          'Habilidades',
          'Ações',
          'Anotações',
        ];
      }
      if (system == 'Ordem Paranormal' && selectedKind == 'creature') {
        return const [
          'Tipo de ameaça',
          'Elemento principal',
          'Elementos secundários',
          'Tamanho',
          'VD',
          'NEX',
          'Presença perturbadora',
          'Sentidos',
          'Percepção',
          'Iniciativa',
          'Defesa',
          'Fortitude',
          'Reflexos',
          'Vontade',
          'PV',
          'Machucado',
          'Imunidades',
          'Resistências',
          'Vulnerabilidades',
          'Deslocamento',
          'Atributos',
          'Perícias',
          'Descrição',
          'Características e ações',
          'Ataques',
          'Enigma do medo',
        ];
      }
      if (system == 'Ordem Paranormal') {
        return [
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
        ];
      }
      if (system == 'D&D 5e') {
        return [
          'Classe de Armadura',
          'Iniciativa',
          'Deslocamento',
          'Proficiência',
          'XP',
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
        ];
      }
      final attributes = custom?['attributes'];
      if (system == customName && attributes is List) {
        return attributes
            .whereType<Map>()
            .map((item) => item['name']?.toString() ?? '')
            .where((item) => item.isNotEmpty)
            .take(30)
            .toList();
      }
      return [];
    }

    void ensureAttributeControllers(String system) {
      for (final attribute in attributesFor(system)) {
        fieldControllers.putIfAbsent(
          attribute,
          () => TextEditingController(
            text: existing?.sheetFields[attribute] ?? '',
          ),
        );
      }
    }

    Iterable<String> manualOrdemSuggestions(String field, String query) {
      Iterable<String> values;
      if (field == 'Classe') {
        values = OrdemParanormalRules.classes.map((role) => role.name);
      } else if (field == 'Origem') {
        values = OrdemParanormalRules.origins;
      } else if (field == 'Trilha') {
        final className = fieldControllers['Classe']?.text.trim() ?? '';
        values = OrdemParanormalRules.classes
            .where((role) => role.name == className)
            .expand((role) => role.trails)
            .map((trail) => trail.name);
      } else {
        return const [];
      }
      final normalized = query.trim().toLowerCase();
      return values.where(
        (value) =>
            normalized.isEmpty || value.toLowerCase().contains(normalized),
      );
    }

    Widget manualOrdemField(String field) {
      final controller = fieldControllers[field]!;
      final multiline = const [
        'Descrição',
        'Características e ações',
        'Ataques',
        'Enigma do medo',
        'Resistências',
        'Vulnerabilidades',
        'Imunidades',
        'Perícias',
        'Itens',
        'Anotações',
        'Poderes de origem',
        'Poderes gerais',
        'Habilidades de classe',
        'Poderes de classe',
        'Habilidades de trilha',
        'Descrições de habilidades e poderes',
        'Poderes paranormais',
        'Rituais',
      ].contains(field);
      if (!const ['Classe', 'Trilha', 'Origem'].contains(field)) {
        return TextField(
          controller: controller,
          minLines: multiline ? 3 : 1,
          maxLines: multiline ? 6 : 1,
          decoration: InputDecoration(
            labelText: field,
            alignLabelWithHint: multiline,
          ),
        );
      }
      return Autocomplete<String>(
        key: ValueKey('manual-ordem-autocomplete-$field'),
        initialValue: TextEditingValue(text: controller.text),
        optionsBuilder: (value) =>
            manualOrdemSuggestions(field, value.text).take(10),
        onSelected: (value) {
          controller.text = value;
          if (field == 'Classe') {
            final selected = OrdemParanormalRules.classes
                .where((role) => role.name == value)
                .firstOrNull;
            final trailController = fieldControllers['Trilha'];
            if (selected != null &&
                trailController != null &&
                !selected.trails.any(
                  (trail) => trail.name == trailController.text.trim(),
                )) {
              trailController.clear();
            }
          }
        },
        fieldViewBuilder:
            (context, textController, focusNode, onFieldSubmitted) => TextField(
              controller: textController,
              focusNode: focusNode,
              decoration: InputDecoration(
                labelText: field,
                hintText: field == 'Trilha'
                    ? 'Escolha uma classe para ver as trilhas'
                    : null,
              ),
              onChanged: (value) {
                controller.text = value;
              },
              onSubmitted: (_) => onFieldSubmitted(),
            ),
      );
    }

    ensureAttributeControllers(selectedSystem);
    final existingFields = existing == null
        ? const <String, dynamic>{}
        : Map<String, dynamic>.from(existing.sheetFields);
    Map<String, dynamic>? ordemBuild;
    if (existing != null && existing.system == 'Ordem Paranormal') {
      ordemBuild = readOrdemBuildMap(
        existingFields,
        force: true,
        fallbackClassName: existing.className,
        fallbackLevel: existing.level,
        fallbackHp: existing.hp,
      );
    }
    Map<String, dynamic>? dndBuild;
    if (existing != null && existing.system == 'D&D 5e') {
      dndBuild = readDndBuildMap(
        existingFields,
        force: true,
        fallbackClassName: existing.className,
        fallbackLevel: existing.level,
        fallbackHp: existing.hp,
        fallbackMaxHp: existing.maxHp,
      );
    }

    Future<void> openOrdemBuilder(
      BuildContext dialogContext,
      StateSetter setDialogState,
    ) async {
      final result = await Navigator.of(dialogContext)
          .push<Map<String, dynamic>>(
            MaterialPageRoute<Map<String, dynamic>>(
              builder: (_) => OrdemCharacterBuilderScreen(
                initialBuild: ordemBuild,
                characterName: name.text.trim(),
                playerName: player.text.trim(),
                tokenImage: tokenImage,
              ),
            ),
          );
      if (result == null || !dialogContext.mounted) return;
      final build = OrdemCharacterBuild.fromJson(result);
      final rawTokenImage = result['tokenImage']?.toString();
      final updatedTokenImage = rawTokenImage == null || rawTokenImage.isEmpty
          ? null
          : base64Decode(rawTokenImage);
      setDialogState(() {
        selectedSystem = 'Ordem Paranormal';
        ensureAttributeControllers(selectedSystem);
        ordemBuild = build.toJson();
        name.text = result['characterName']?.toString() ?? name.text;
        player.text = result['playerName']?.toString() ?? player.text;
        tokenImage = updatedTokenImage;
        className.text = [
          build.className,
          if (build.trailName.isNotEmpty) build.trailName,
        ].join(' · ');
        level.text = '${build.level}';
        hp.text = '${build.currentPv ?? build.maxPv}';
        maxHp.text = '${build.maxPv}';
        fieldControllers['NEX']!.text = '${build.effectiveNex}%';
        fieldControllers['Sanidade']!.text =
            '${build.currentSan ?? build.maxSan}/${build.maxSan}';
        fieldControllers['PE']!.text =
            '${build.currentPe ?? build.maxPe}/${build.maxPe}';
        fieldControllers['Defesa']!.text = '${build.baseDefense}';
        fieldControllers['Deslocamento']!.text = build.movement;
        fieldControllers['Resistências']!.text = build.resistances;
        fieldControllers['Força']!.text = '${build.attributes['forca'] ?? 1}';
        fieldControllers['Agilidade']!.text =
            '${build.attributes['agilidade'] ?? 1}';
        fieldControllers['Intelecto']!.text =
            '${build.attributes['intelecto'] ?? 1}';
        fieldControllers['Presença']!.text =
            '${build.attributes['presenca'] ?? 1}';
        fieldControllers['Vigor']!.text = '${build.attributes['vigor'] ?? 1}';
        fieldControllers['Perícias']!.text = build.skillTraining.entries
            .where((entry) => entry.value > 0)
            .map((entry) => '${entry.key} · +${entry.value}')
            .join('\n');
        fieldControllers['Poderes']!.text = [
          ...build.selectedPowers,
          if (build.versatilitySummary.isNotEmpty) build.versatilitySummary,
        ].join('\n');
        fieldControllers['Rituais']!.text = build.selectedRituals.join('\n');
        fieldControllers['Ataques / dano']!.text = build.selectedWeapons.join(
          '\n',
        );
        fieldControllers['Proteções']!.text = build.selectedProtections.join(
          '\n',
        );
        fieldControllers['Inventário']!.text = [
          ...build.selectedWeapons,
          ...build.selectedProtections,
          ...build.customItems.map(
            (item) =>
                '${item['name']} ×${item['quantity']} · Cat. ${item['category']}',
          ),
        ].join('\n');
        fieldControllers['Anotações']!.text = build.className == 'Sobrevivente'
            ? 'Estágio ${build.level} · NEX 0% · sem patente · Carga ${build.inventorySlotsUsed}/${build.maxLoad}'
            : 'Patente ${build.patent.name} · ${build.prestigePoints} PP · crédito ${build.patent.creditLimit} · Carga ${build.inventorySlotsUsed}/${build.maxLoad}';
      });
    }

    Future<void> openDndBuilder(
      BuildContext dialogContext,
      StateSetter setDialogState,
    ) async {
      final result = await Navigator.of(dialogContext)
          .push<Map<String, dynamic>>(
            MaterialPageRoute<Map<String, dynamic>>(
              builder: (_) => DndCharacterBuilderScreen(
                initialBuild: dndBuild,
                characterName: name.text.trim(),
                playerName: player.text.trim(),
                tokenImage: tokenImage,
              ),
            ),
          );
      if (result == null || !dialogContext.mounted) return;
      final build = Dnd5eCharacterBuild.fromJson(result);
      final rawTokenImage = result['tokenImage']?.toString();
      final updatedTokenImage = rawTokenImage == null || rawTokenImage.isEmpty
          ? null
          : base64Decode(rawTokenImage);
      setDialogState(() {
        selectedSystem = 'D&D 5e';
        ensureAttributeControllers(selectedSystem);
        dndBuild = build.toJson();
        name.text = result['characterName']?.toString() ?? name.text;
        player.text = result['playerName']?.toString() ?? player.text;
        tokenImage = updatedTokenImage;
        className.text = [
          build.className,
          if (build.subclass.isNotEmpty) build.subclass,
        ].join(' · ');
        level.text = '${build.level}';
        hp.text = '${build.currentHp}';
        maxHp.text = '${build.maxHp}';
        fieldControllers['Classe de Armadura']!.text = '${build.armorClass}';
        fieldControllers['Iniciativa']!.text = '${build.initiativeBonus}';
        fieldControllers['Deslocamento']!.text = build.speed;
        fieldControllers['Proficiência']!.text = '+${build.proficiencyBonus}';
        fieldControllers['Força']!.text = '${build.abilities['str'] ?? 10}';
        fieldControllers['Destreza']!.text = '${build.abilities['dex'] ?? 10}';
        fieldControllers['Constituição']!.text =
            '${build.abilities['con'] ?? 10}';
        fieldControllers['Inteligência']!.text =
            '${build.abilities['int'] ?? 10}';
        fieldControllers['Sabedoria']!.text = '${build.abilities['wis'] ?? 10}';
        fieldControllers['Carisma']!.text = '${build.abilities['cha'] ?? 10}';
        fieldControllers['Testes de resistência']!.text = build
            .savingThrowProficiencies
            .entries
            .where((entry) => entry.value)
            .map(
              (entry) =>
                  Dnd5eCharacterBuild.abilityNames[entry.key] ?? entry.key,
            )
            .join('\n');
        fieldControllers['Perícias']!.text = Dnd5eCharacterBuild.skills
            .map(
              (skill) =>
                  '${skill.name} · ${Dnd5eCharacterBuild.abilityNames[skill.ability]} · ${build.skillBonus(skill)}${build.skillProficiencies[skill.name] == true ? ' (prof.)' : ''}',
            )
            .join('\n');
        fieldControllers['Ataques / dano']!.text = build.notes['attacks'] ?? '';
        fieldControllers['Magias']!.text = build.notes['spells'] ?? '';
        fieldControllers['Equipamento']!.text = build.notes['equipment'] ?? '';
        fieldControllers['Traços / habilidades']!.text =
            build.notes['features'] ?? '';
        fieldControllers['Anotações']!.text = build.notes['backstory'] ?? '';
      });
    }

    final importedFields = <String, String>{};
    var loadingCrisLink = false;

    List<String> otherFieldKeys() {
      final keys = <String>{
        if (existing != null) ...existing.sheetFields.keys,
        ...importedFields.keys,
      };
      return keys
          .where(
            (key) =>
                !_isTechnicalSheetField(key) &&
                !attributesFor(selectedSystem).contains(key),
          )
          .toList();
    }

    void applyImportedCharacter(
      ImportedCharacter imported,
      StateSetter setDialogState,
    ) {
      final importedSystem = imported.system.trim();
      final system = importedSystem.isEmpty ? selectedSystem : importedSystem;
      final importedOrdemBuild =
          system == 'Ordem Paranormal' && imported.kind == 'character'
          ? readOrdemBuildMap(
              Map<String, dynamic>.from(imported.fields),
              force: true,
              fallbackClassName: imported.className,
              fallbackLevel: imported.level,
              fallbackHp: imported.hp,
            )
          : null;
      final importedManualOrdem =
          imported.fields['homedice.ordem.manualMode']?.toLowerCase() == 'true';
      if (!systems.contains(system)) systems.add(system);
      ensureAttributeControllers(system);
      for (final entry in imported.fields.entries) {
        fieldControllers.putIfAbsent(entry.key, () => TextEditingController());
        fieldControllers[entry.key]!.text = entry.value;
      }
      importedFields
        ..clear()
        ..addAll(imported.fields);
      Uint8List? importedToken;
      if (imported.tokenImage != null) {
        try {
          importedToken = base64Decode(imported.tokenImage!);
        } on FormatException {
          importedToken = null;
        }
      }
      setDialogState(() {
        selectedSystem = system;
        selectedKind = imported.kind;
        if (system == 'Ordem Paranormal' && imported.kind == 'character') {
          ordemBuild = importedOrdemBuild;
          manualOrdem = importedManualOrdem;
        }
        name.text = imported.name;
        if (imported.player.isNotEmpty) player.text = imported.player;
        className.text = imported.className;
        level.text = '${imported.level}';
        hp.text = '${imported.hp}';
        maxHp.text = '${imported.maxHp}';
        if (importedToken != null) tokenImage = importedToken;
      });
    }

    Future<void> readCrisLink(
      BuildContext dialogContext,
      StateSetter setDialogState,
    ) async {
      final link = _characterLinkController.text.trim();
      if (link.isEmpty || loadingCrisLink) {
        if (link.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cole o link público do C.R.I.S.')),
          );
        }
        return;
      }
      setDialogState(() => loadingCrisLink = true);
      try {
        final uri = Uri.parse(
          '${widget.apiBase}/session/demo/characters/import/cris-preview',
        ).replace(queryParameters: {'url': link});
        final response = await http
            .get(uri)
            .timeout(const Duration(seconds: 30));
        final decoded = jsonDecode(response.body);
        if (response.statusCode >= 400) {
          final message = decoded is Map ? decoded['error'] : null;
          throw Exception(message ?? 'Não consegui importar esse link.');
        }
        if (decoded is! Map) {
          throw const FormatException('A API retornou uma ficha inválida.');
        }
        if (!dialogContext.mounted) return;
        final imported = Map<String, dynamic>.from(decoded);
        final values = (imported['sheetFields'] as Map? ?? const {}).map(
          (key, value) => MapEntry(key.toString(), value.toString()),
        );
        applyImportedCharacter(
          ImportedCharacter(
            name: imported['name'] as String? ?? 'Personagem importado',
            player: imported['player'] as String? ?? '',
            className: imported['className'] as String? ?? '',
            level: (imported['level'] as num?)?.toInt() ?? 1,
            hp: (imported['hp'] as num?)?.toInt() ?? 10,
            maxHp: (imported['maxHp'] as num?)?.toInt() ?? 10,
            fields: values,
            system: imported['system'] as String? ?? 'Ordem Paranormal',
            tokenImage: imported['tokenImage'] as String?,
          ),
          setDialogState,
        );
      } catch (error) {
        if (dialogContext.mounted) {
          ScaffoldMessenger.of(dialogContext).showSnackBar(
            SnackBar(
              content: Text(error.toString().replaceFirst('Exception: ', '')),
            ),
          );
        }
      } finally {
        if (dialogContext.mounted) {
          setDialogState(() => loadingCrisLink = false);
        }
      }
    }

    Future<void> importCharacterFile(
      BuildContext dialogContext,
      StateSetter setDialogState,
    ) async {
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
        if (!dialogContext.mounted) return;
        applyImportedCharacter(imported, setDialogState);
      } catch (error) {
        if (dialogContext.mounted) {
          ScaffoldMessenger.of(dialogContext).showSnackBar(
            SnackBar(
              content: Text(
                error.toString().replaceFirst('FormatException: ', ''),
              ),
            ),
          );
        }
      }
    }

    void importPastedCharacter(
      BuildContext dialogContext,
      StateSetter setDialogState,
    ) {
      try {
        final imported = SheetImporter.parse(_pasteController.text);
        applyImportedCharacter(imported, setDialogState);
        _pasteController.clear();
      } catch (error) {
        ScaffoldMessenger.of(dialogContext).showSnackBar(
          SnackBar(
            content: Text(
              error.toString().replaceFirst('FormatException: ', ''),
            ),
          ),
        );
      }
    }

    for (final entry
        in existing?.sheetFields.entries ??
            const <MapEntry<String, String>>[]) {
      if (_isTechnicalSheetField(entry.key)) continue;
      fieldControllers.putIfAbsent(
        entry.key,
        () => TextEditingController(text: _editableSheetValue(entry.value)),
      );
    }

    Widget summaryCard(List<String> items) => Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _accent.withValues(alpha: .07),
        border: Border.all(color: _accent.withValues(alpha: .28)),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final item in items)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: _accent.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: _accent.withValues(alpha: .3)),
              ),
              child: Text(
                item,
                style: TextStyle(
                  color: _accent,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );

    var openedGuidedBuilder = false;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          if (existing != null &&
              existing.kind == 'character' &&
              !manualOrdem &&
              !openedGuidedBuilder &&
              (selectedSystem == 'Ordem Paranormal' ||
                  selectedSystem == 'D&D 5e')) {
            openedGuidedBuilder = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!dialogContext.mounted) return;
              if (selectedSystem == 'Ordem Paranormal') {
                openOrdemBuilder(dialogContext, setDialogState);
              } else {
                openDndBuilder(dialogContext, setDialogState);
              }
            });
          }
          return AlertDialog(
            backgroundColor: _panel,
            title: Text(
              existing != null
                  ? 'Editar ficha'
                  : widget.isMaster
                  ? 'Criar ficha de combate'
                  : 'Criar personagem',
            ),
            content: SizedBox(
              width: 500,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.isMaster)
                      DropdownButtonFormField<String>(
                        initialValue: selectedKind,
                        decoration: const InputDecoration(
                          labelText: 'Tipo de ficha',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'character',
                            child: Text('Personagem'),
                          ),
                          DropdownMenuItem(value: 'npc', child: Text('NPC')),
                          DropdownMenuItem(
                            value: 'creature',
                            child: Text('Criatura / monstro'),
                          ),
                        ],
                        onChanged: (value) => setDialogState(() {
                          selectedKind = value ?? 'character';
                          ensureAttributeControllers(selectedSystem);
                        }),
                      ),
                    if (selectedKind == 'character') ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A0D15),
                          border: Border.all(color: _line),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Importar ficha por link',
                              style: TextStyle(
                                color: _accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              key: const ValueKey(
                                'campaign-character-cris-url',
                              ),
                              controller: _characterLinkController,
                              keyboardType: TextInputType.url,
                              decoration: const InputDecoration(
                                labelText: 'Link da ficha',
                                hintText: 'https://crisordemparanormal.com/agente/...',
                                isDense: true,
                              ),
                              onSubmitted: (_) =>
                                  readCrisLink(dialogContext, setDialogState),
                            ),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerRight,
                              child: OutlinedButton.icon(
                                onPressed: loadingCrisLink
                                    ? null
                                    : () => readCrisLink(
                                        dialogContext,
                                        setDialogState,
                                      ),
                                icon: loadingCrisLink
                                    ? const SizedBox.square(
                                        dimension: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.download_outlined,
                                        size: 15,
                                      ),
                                label: Text(
                                  loadingCrisLink ? 'Lendo…' : 'Ler ficha',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: () => importCharacterFile(
                                  dialogContext,
                                  setDialogState,
                                ),
                                icon: const Icon(
                                  Icons.file_open_outlined,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Importar arquivo JSON, CSV ou XML',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Links públicos compatíveis: C.R.I.S. Para outras plataformas, use o arquivo exportado JSON, CSV ou XML. Campos sem equivalente são mantidos como extras; revise antes de salvar.',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 10,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              key: const ValueKey(
                                'campaign-character-import-data',
                              ),
                              controller: _pasteController,
                              minLines: 2,
                              maxLines: 4,
                              decoration: const InputDecoration(
                                labelText: 'Ou cole JSON, CSV ou XML',
                                hintText: 'Cole os dados exportados da ficha',
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () => importPastedCharacter(
                                  dialogContext,
                                  setDialogState,
                                ),
                                icon: const Icon(Icons.content_paste, size: 15),
                                label: const Text(
                                  'Ler dados colados',
                                  style: TextStyle(fontSize: 11),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'Nome'),
                    ),
                    if (widget.isMaster)
                      TextField(
                        controller: player,
                        decoration: const InputDecoration(
                          labelText: 'Jogador responsável (opcional)',
                        ),
                      ),
                    if (selectedSystem == 'D&D 5e') ...[
                      TextField(
                        controller: className,
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText: 'Classe e subclasse',
                        ),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        key: const ValueKey('campaign-open-dnd-builder'),
                        onPressed: () =>
                            openDndBuilder(dialogContext, setDialogState),
                        icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                        label: Text(
                          dndBuild == null
                              ? 'Montar ficha guiada de D&D 5e'
                              : 'Editar ficha guiada de D&D 5e',
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: _accent,
                          foregroundColor: const Color(0xFF061018),
                        ),
                      ),
                      if (dndBuild != null) ...[
                        const SizedBox(height: 8),
                        Builder(
                          builder: (_) {
                            final build = Dnd5eCharacterBuild.fromJson(
                              dndBuild!,
                            );
                            return summaryCard([
                              'Nível ${build.level}',
                              'PV ${build.currentHp}/${build.maxHp}',
                              'CA ${build.armorClass}',
                              'Prof. +${build.proficiencyBonus}',
                              if (build.spellcastingAbility.isNotEmpty)
                                'CD ${build.spellSaveDc} · ataque +${build.spellAttackBonus}',
                            ]);
                          },
                        ),
                      ],
                    ] else if (selectedSystem != 'Ordem Paranormal')
                      TextField(
                        controller: className,
                        decoration: const InputDecoration(
                          labelText: 'Classe, origem ou tipo',
                        ),
                      )
                    else if (selectedKind != 'character') ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.only(top: 8, bottom: 6),
                          child: Text(
                            selectedKind == 'creature'
                                ? 'Ficha de criatura · preenchimento manual'
                                : 'Ficha de NPC · preenchimento manual',
                            style: TextStyle(
                              color: _accent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      for (final field in attributesFor(selectedSystem))
                        manualOrdemField(field),
                    ] else ...[
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(
                            value: false,
                            label: Text('Guiada'),
                            icon: Icon(Icons.auto_awesome_outlined),
                          ),
                          ButtonSegment(
                            value: true,
                            label: Text('Manual'),
                            icon: Icon(Icons.edit_note_outlined),
                          ),
                        ],
                        selected: {manualOrdem},
                        onSelectionChanged: (selection) => setDialogState(() {
                          manualOrdem = selection.first;
                          ensureAttributeControllers(selectedSystem);
                          if (manualOrdem && ordemBuild != null) {
                            final build = OrdemCharacterBuild.fromJson(
                              ordemBuild!,
                            );
                            for (final entry in {
                              'Classe': build.className,
                              'Trilha': build.trailName,
                              'Origem': build.origin,
                              'NEX': '${build.effectiveNex}',
                              'PV atual': '${build.currentPv ?? build.maxPv}',
                              'PV máximo': '${build.maxPv}',
                              'PE atual': '${build.currentPe ?? build.maxPe}',
                              'PE máximo': '${build.maxPe}',
                              'SAN atual':
                                  '${build.currentSan ?? build.maxSan}',
                              'SAN máxima': '${build.maxSan}',
                              'PD atual': '${build.currentPd}',
                              'PD máximo': '${build.maxPd}',
                              'Força': '${build.attributes['forca'] ?? 1}',
                              'Agilidade':
                                  '${build.attributes['agilidade'] ?? 1}',
                              'Intelecto':
                                  '${build.attributes['intelecto'] ?? 1}',
                              'Presença':
                                  '${build.attributes['presenca'] ?? 1}',
                              'Vigor': '${build.attributes['vigor'] ?? 1}',
                              'Poderes gerais': build.selectedPowers
                                  .where(
                                    OrdemParanormalRules.generalPowers.contains,
                                  )
                                  .join('\n'),
                              'Poderes de classe': build.selectedPowers
                                  .where(
                                    (power) => !OrdemParanormalRules
                                        .generalPowers
                                        .contains(power),
                                  )
                                  .join('\n'),
                              'Descrições de habilidades e poderes': build
                                  .customAbilities
                                  .map(
                                    (ability) =>
                                        '${ability['name'] ?? ''} :: ${ability['description'] ?? ''}',
                                  )
                                  .join('\n'),
                              'Poderes paranormais': build
                                  .selectedParanormalPowers
                                  .join('\n'),
                              'Rituais': build.selectedRituals.join('\n'),
                              'Perícias': build.skillTraining.entries
                                  .where((entry) => entry.value > 0)
                                  .map(
                                    (entry) => '${entry.key} · +${entry.value}',
                                  )
                                  .join('\n'),
                              'Itens': [
                                ...build.selectedWeapons,
                                ...build.selectedProtections,
                                ...build.selectedCoreItems,
                              ].join('\n'),
                            }.entries) {
                              fieldControllers[entry.key]?.text = entry.value;
                            }
                            level.text = '${build.level}';
                            hp.text = '${build.currentPv ?? build.maxPv}';
                            maxHp.text = '${build.maxPv}';
                          }
                        }),
                      ),
                      if (manualOrdem) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Preencha os campos como no C.R.I.S.; listas aceitam um item por linha.',
                          style: TextStyle(color: Colors.white60, fontSize: 10),
                        ),
                        const SizedBox(height: 8),
                        for (final field in attributesFor(selectedSystem))
                          manualOrdemField(field),
                      ] else ...[
                        TextField(
                          controller: className,
                          readOnly: true,
                          decoration: const InputDecoration(
                            labelText: 'Classe e trilha',
                          ),
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          key: const ValueKey('campaign-open-ordem-builder'),
                          onPressed: () =>
                              openOrdemBuilder(dialogContext, setDialogState),
                          icon: const Icon(
                            Icons.auto_awesome_outlined,
                            size: 16,
                          ),
                          label: Text(
                            ordemBuild == null
                                ? 'Montar ficha guiada'
                                : 'Editar ficha guiada',
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: _accent,
                            foregroundColor: const Color(0xFF061018),
                          ),
                        ),
                        if (ordemBuild != null) ...[
                          const SizedBox(height: 8),
                          Builder(
                            builder: (_) {
                              final build = OrdemCharacterBuild.fromJson(
                                ordemBuild!,
                              );
                              final progressionLabel =
                                  build.className == 'Sobrevivente'
                                  ? 'Estágio ${build.level}'
                                  : 'NEX ${build.effectiveNex}%';
                              final patentLabel =
                                  build.className == 'Sobrevivente'
                                  ? 'Sem patente'
                                  : 'Patente ${build.patent.name}';
                              return summaryCard([
                                progressionLabel,
                                'PV ${build.currentPv ?? build.maxPv}/${build.maxPv}',
                                'PE ${build.currentPe ?? build.maxPe}/${build.maxPe}',
                                'SAN ${build.currentSan ?? build.maxSan}/${build.maxSan}',
                                'Defesa ${build.baseDefense}',
                                patentLabel,
                                '${build.selectedRituals.length} rituais',
                              ]);
                            },
                          ),
                        ],
                      ],
                    ],
                    DropdownButtonFormField<String>(
                      key: const ValueKey('campaign-character-system-selector'),
                      initialValue: selectedSystem,
                      decoration: const InputDecoration(
                        labelText: 'Sistema da ficha',
                      ),
                      items: systems
                          .map(
                            (system) => DropdownMenuItem(
                              value: system,
                              child: Text(system),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        final nextSystem = value ?? selectedSystem;
                        setDialogState(() {
                          selectedSystem = nextSystem;
                          ensureAttributeControllers(selectedSystem);
                        });
                        if (nextSystem == 'Ordem Paranormal' &&
                            selectedKind == 'character' &&
                            !manualOrdem) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (dialogContext.mounted) {
                              openOrdemBuilder(dialogContext, setDialogState);
                            }
                          });
                        } else if (nextSystem == 'D&D 5e') {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (dialogContext.mounted) {
                              openDndBuilder(dialogContext, setDialogState);
                            }
                          });
                        }
                      },
                    ),
                    if (selectedSystem != 'Ordem Paranormal' &&
                        selectedSystem != 'D&D 5e')
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: level,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Nível / ND',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: hp,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'PV atual',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: maxHp,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'PV máximo',
                              ),
                            ),
                          ),
                        ],
                      ),
                    if (selectedSystem != 'Ordem Paranormal' &&
                        selectedSystem != 'D&D 5e' &&
                        attributesFor(selectedSystem).isNotEmpty) ...[
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.only(top: 12),
                          child: Text(
                            'Atributos do sistema',
                            style: TextStyle(
                              color: _accent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      ...attributesFor(selectedSystem).map(
                        (attribute) => TextField(
                          controller: fieldControllers[attribute],
                          decoration: InputDecoration(labelText: attribute),
                        ),
                      ),
                    ],
                    if (otherFieldKeys().isNotEmpty)
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: const Text(
                          'Editar outros valores da ficha',
                          style: TextStyle(
                            color: _accent,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          '${otherFieldKeys().length} campos importados',
                          style: const TextStyle(fontSize: 10),
                        ),
                        children: otherFieldKeys().map((key) {
                          final value =
                              fieldControllers[key]?.text ??
                              existing?.sheetFields[key] ??
                              '';
                          final multiline =
                              value.length > 100 ||
                              key.toLowerCase().contains('description') ||
                              key.toLowerCase().contains('anotation');
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: TextField(
                              controller: fieldControllers.putIfAbsent(
                                key,
                                () => TextEditingController(text: value),
                              ),
                              minLines: multiline ? 2 : 1,
                              maxLines: multiline ? 5 : 1,
                              decoration: InputDecoration(
                                labelText: _sheetFieldLabel(key),
                                isDense: true,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final file = await FilePicker.pickFile(
                          type: FileType.custom,
                          allowedExtensions: const [
                            'png',
                            'jpg',
                            'jpeg',
                            'webp',
                          ],
                        );
                        if (file == null) return;
                        final imageLength = await file.length();
                        if (imageLength == null ||
                            imageLength == 0 ||
                            imageLength > 12 * 1024 * 1024) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Escolha uma imagem de até 12 MB.',
                                ),
                              ),
                            );
                          }
                          return;
                        }
                        final bytes = await file.readAsBytes();
                        if (!context.mounted) return;
                        final cropped = await showTokenCropDialog(
                          context,
                          bytes,
                        );
                        if (!context.mounted) return;
                        if (cropped != null)
                          setDialogState(() => tokenImage = cropped);
                      },
                      icon: Icon(
                        tokenImage == null
                            ? Icons.add_photo_alternate_outlined
                            : Icons.check_circle_outline,
                      ),
                      label: Text(
                        tokenImage == null
                            ? 'Adicionar e recortar token'
                            : 'Trocar imagem do token',
                      ),
                    ),
                    if (tokenImage != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: CircleAvatar(
                          radius: 30,
                          backgroundImage: MemoryImage(tokenImage!),
                        ),
                      ),
                    if (widget.isMaster)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Permitir que jogadores vejam esta ficha',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: visibleToPlayers,
                        onChanged: (value) =>
                            setDialogState(() => visibleToPlayers = value),
                      ),
                    if (widget.isMaster)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Exibir por padrão em novos cenários',
                          style: TextStyle(fontSize: 12),
                        ),
                        subtitle: const Text(
                          'Cada cenário pode ter sua própria seleção e posição de tokens.',
                          style: TextStyle(fontSize: 10, color: Colors.white54),
                        ),
                        value: visibleOnBoard,
                        onChanged: (value) =>
                            setDialogState(() => visibleOnBoard = value),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              if (existing != null && widget.isMaster)
                TextButton.icon(
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: dialogContext,
                      builder: (confirmContext) => AlertDialog(
                        backgroundColor: _panel,
                        title: const Text('Excluir ficha?'),
                        content: Text(
                          'A ficha de ${existing.name} será removida permanentemente da campanha.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.pop(confirmContext, false),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton.icon(
                            onPressed: () =>
                                Navigator.pop(confirmContext, true),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFB83232),
                            ),
                            icon: const Icon(Icons.delete_forever_outlined),
                            label: const Text('Excluir ficha'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true && dialogContext.mounted) {
                      Navigator.pop(dialogContext, {'delete': true});
                    }
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFFF6666),
                  ),
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Color(0xFFFF4444),
                  ),
                  label: const Text('Excluir ficha'),
                ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancelar'),
              ),
              FilledButton.icon(
                onPressed: () {
                  if (name.text.trim().isEmpty) return;
                  if (selectedSystem == 'Ordem Paranormal' &&
                      selectedKind == 'character' &&
                      !manualOrdem &&
                      ordemBuild == null) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Monte a ficha guiada de Ordem Paranormal antes de salvar.',
                        ),
                      ),
                    );
                    return;
                  }
                  if (selectedSystem == 'D&D 5e' && dndBuild == null) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Monte a ficha guiada de D&D 5e antes de salvar.',
                        ),
                      ),
                    );
                    return;
                  }
                  final fields = Map<String, String>.from(
                    existing?.sheetFields ?? const {},
                  );
                  for (final attribute in attributesFor(selectedSystem)) {
                    final value =
                        fieldControllers[attribute]?.text.trim() ?? '';
                    if (value.isEmpty) {
                      fields.remove(attribute);
                    } else {
                      fields[attribute] = value;
                    }
                  }
                  for (final key in otherFieldKeys()) {
                    final value = fieldControllers[key]?.text.trim();
                    if (value == null || value.isEmpty) {
                      fields.remove(key);
                    } else {
                      fields[key] = value;
                    }
                  }
                  var savedClassName = className.text.trim();
                  var savedLevel = int.tryParse(level.text) ?? 1;
                  var savedHp = int.tryParse(hp.text) ?? 10;
                  var savedMaxHp = int.tryParse(maxHp.text) ?? 10;
                  if (selectedSystem == 'Ordem Paranormal' &&
                      selectedKind == 'character' &&
                      !manualOrdem &&
                      ordemBuild != null) {
                    final build = OrdemCharacterBuild.fromJson(ordemBuild!);
                    fields['homedice.ordem.character.v1'] = jsonEncode(
                      build.toJson(),
                    );
                    fields['NEX'] = '${build.effectiveNex}%';
                    if (build.className == 'Sobrevivente') {
                      fields['Estágio'] = '${build.level}';
                    }
                    fields['Sanidade'] =
                        '${build.currentSan ?? build.maxSan}/${build.maxSan}';
                    fields['PE'] =
                        '${build.currentPe ?? build.maxPe}/${build.maxPe}';
                    fields['Defesa'] = '${build.baseDefense}';
                    fields['Deslocamento'] = build.movement;
                    fields['Resistências'] = build.resistances;
                    fields['Força'] = '${build.attributes['forca'] ?? 1}';
                    fields['Agilidade'] =
                        '${build.attributes['agilidade'] ?? 1}';
                    fields['Intelecto'] =
                        '${build.attributes['intelecto'] ?? 1}';
                    fields['Presença'] = '${build.attributes['presenca'] ?? 1}';
                    fields['Vigor'] = '${build.attributes['vigor'] ?? 1}';
                    fields['Patente'] = build.className == 'Sobrevivente'
                        ? 'Sem patente · equipamento limitado por categoria'
                        : '${build.patent.name} · ${build.prestigePoints} PP · crédito ${build.patent.creditLimit}';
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
                          final attributeKey = OrdemCharacterBuild
                              .attributeNames
                              .entries
                              .firstWhere(
                                (entry) => entry.value == skill.attribute,
                              )
                              .key;
                          final attributeValue =
                              build.attributes[attributeKey] ?? 1;
                          return '${skill.name} · Dados: ${skill.attribute} ${attributeValue}d20 · Bônus: $bonus · Treino: +$degree · Outros: $other';
                        })
                        .join('\n');
                    fields['Trilhas'] = build.trailName;
                    fields['Poderes'] = [
                      ...build.selectedPowers,
                      if (build.versatilitySummary.isNotEmpty)
                        build.versatilitySummary,
                    ].join('\n');
                    fields['Poderes paranormais'] = build
                        .selectedParanormalPowers
                        .join('\n');
                    fields['Rituais'] = build.selectedRituals.join('\n');
                    fields['Ataques / dano'] = build.selectedWeapons.join('\n');
                    fields['Proteções'] = build.selectedProtections.join('\n');
                    fields['Inventário'] = [
                      ...build.selectedWeapons,
                      ...build.selectedProtections,
                      ...build.selectedCoreItems,
                      ...build.customItems.map(
                        (item) =>
                            '${item['name']} ×${item['quantity']} · Cat. ${item['category']}',
                      ),
                      'Carga ${build.inventorySlotsUsed}/${build.maxLoad}',
                    ].join('\n');
                    for (final entry in build.description.entries) {
                      if (entry.value.trim().isNotEmpty) {
                        fields['Descrição · ${entry.key}'] = entry.value.trim();
                      }
                    }
                    savedClassName = [
                      build.className,
                      if (build.trailName.isNotEmpty) build.trailName,
                    ].join(' · ');
                    savedLevel = build.level;
                    savedMaxHp = build.maxPv < 1 ? savedMaxHp : build.maxPv;
                    savedHp = (build.currentPv ?? savedMaxHp)
                        .clamp(0, savedMaxHp)
                        .toInt();
                  }
                  if (selectedSystem == 'Ordem Paranormal' && manualOrdem) {
                    String value(String key) =>
                        fieldControllers[key]?.text.trim() ?? '';
                    List<String> lines(String key) =>
                        value(key)
                            .split('\n')
                            .map((item) => item.trim())
                            .where((item) => item.isNotEmpty)
                            .toList();
                    final manualClass = value('Classe');
                    final manualTrail = value('Trilha');
                    final manualOrigin = value('Origem');
                    final manualLevel = int.tryParse(level.text) ?? 1;
                    final manualNex = int.tryParse(value('NEX')) ?? 5;
                    final manualMaxPv =
                        int.tryParse(value('PV máximo')) ??
                        int.tryParse(maxHp.text) ??
                        10;
                    final manualBuild = OrdemCharacterBuild(
                      className: manualClass,
                      trailName: manualTrail,
                      origin: manualOrigin,
                      level: manualLevel,
                      nex: manualNex,
                      manualProgression: true,
                      manualMaxPv: manualMaxPv,
                      currentPv:
                          int.tryParse(value('PV atual')) ??
                          int.tryParse(hp.text) ??
                          manualMaxPv,
                      manualMaxPe: int.tryParse(value('PE máximo')),
                      currentPe: int.tryParse(value('PE atual')),
                      manualMaxSan: int.tryParse(value('SAN máxima')),
                      currentSan: int.tryParse(value('SAN atual')),
                      manualMaxPd: int.tryParse(value('PD máximo')),
                      currentPd: int.tryParse(value('PD atual')) ?? 0,
                      attributes: {
                        'forca': int.tryParse(value('Força')) ?? 1,
                        'agilidade': int.tryParse(value('Agilidade')) ?? 1,
                        'intelecto': int.tryParse(value('Intelecto')) ?? 1,
                        'presenca': int.tryParse(value('Presença')) ?? 1,
                        'vigor': int.tryParse(value('Vigor')) ?? 1,
                      },
                      selectedPowers: [
                        ...lines('Poderes gerais'),
                        ...lines('Poderes de classe'),
                      ],
                      customAbilities:
                          lines('Descrições de habilidades e poderes')
                              .map((line) {
                                final parts = line.split('::');
                                return <String, dynamic>{
                                  'name': parts.first.trim(),
                                  'description': parts
                                      .skip(1)
                                      .join('::')
                                      .trim(),
                                };
                              })
                              .where(
                                (ability) =>
                                    (ability['name'] as String).isNotEmpty,
                              )
                              .toList(),
                      selectedParanormalPowers: lines('Poderes paranormais'),
                      selectedRituals: lines('Rituais'),
                      customRituals: lines('Rituais')
                          .map(
                            (name) => <String, dynamic>{
                              'name': name,
                              'element': '',
                              'circle': 1,
                              'description': '',
                            },
                          )
                          .toList(),
                      description: {
                        'originPower': value('Poderes de origem'),
                        'classAbilities': value('Habilidades de classe'),
                        'trailAbilities': value('Habilidades de trilha'),
                      },
                    );
                    fields['homedice.ordem.character.v1'] = jsonEncode(
                      manualBuild.toJson(),
                    );
                    fields['homedice.ordem.manualMode'] = 'true';
                    savedClassName = [
                      manualClass,
                      if (manualTrail.isNotEmpty) manualTrail,
                      if (manualOrigin.isNotEmpty) manualOrigin,
                    ].where((item) => item.isNotEmpty).join(' · ');
                    savedLevel = manualLevel.clamp(1, 100).toInt();
                    savedMaxHp = manualMaxPv.clamp(1, 100000).toInt();
                    savedHp =
                        (int.tryParse(value('PV atual')) ??
                                int.tryParse(hp.text) ??
                                savedMaxHp)
                            .clamp(0, savedMaxHp)
                            .toInt();
                  }
                  if (selectedSystem == 'D&D 5e' && dndBuild != null) {
                    final build = Dnd5eCharacterBuild.fromJson(dndBuild!);
                    fields['homedice.dnd.character.v1'] = jsonEncode(
                      build.toJson(),
                    );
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
                    fields['Testes de resistência'] = build
                        .savingThrowProficiencies
                        .entries
                        .where((entry) => entry.value)
                        .map(
                          (entry) =>
                              Dnd5eCharacterBuild.abilityNames[entry.key] ??
                              entry.key,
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
                    fields['Traços / habilidades'] =
                        build.notes['features'] ?? '';
                    fields['Nível'] = '${build.level}';
                    fields['PV'] = '${build.currentHp}/${build.maxHp}';
                    fields['PV temporários'] = '${build.temporaryHp}';
                    fields['Dados de vida'] = build.hitDice;
                    fields['Antecedente'] = build.background;
                    fields['Espécie'] = build.species;
                    fields['Subclasse'] = build.subclass;
                    fields['Alinhamento / conceito'] = build.alignment;
                    fields['Anotações'] = build.notes['backstory'] ?? '';
                    savedClassName = [
                      build.className,
                      if (build.subclass.isNotEmpty) build.subclass,
                    ].join(' · ');
                    savedLevel = build.level;
                    savedMaxHp = build.maxHp.clamp(1, 100000);
                    savedHp = build.currentHp.clamp(0, savedMaxHp);
                  }
                  Navigator.pop(dialogContext, {
                    'name': name.text.trim(),
                    'player': player.text.trim(),
                    'className': savedClassName,
                    'level': savedLevel,
                    'hp': savedHp,
                    'maxHp': savedMaxHp,
                    'sheetFields': fields,
                    'system': selectedSystem,
                    'kind': selectedKind,
                    'visibleToPlayers': visibleToPlayers,
                    'visibleOnBoard': visibleOnBoard,
                    if (tokenImage != null)
                      'tokenImage': base64Encode(tokenImage!),
                  });
                },
                icon: const Icon(Icons.auto_awesome, size: 16),
                label: Text(
                  existing == null ? 'Salvar ficha' : 'Salvar alterações',
                ),
              ),
            ],
          );
        },
      ),
    );
    name.dispose();
    player.dispose();
    className.dispose();
    level.dispose();
    hp.dispose();
    maxHp.dispose();
    for (final controller in fieldControllers.values) {
      controller.dispose();
    }
    if (result == null || !mounted) return;

    setState(() => _importing = true);
    try {
      final delete = existing != null && result['delete'] == true;
      final characterUri = Uri.parse(
        '${widget.apiBase}/campaigns/${widget.campaignId}/characters/${existing?.id ?? ''}',
      );
      final response = delete
          ? await http.delete(
              characterUri,
              headers: {'Authorization': 'Bearer ${widget.token}'},
            )
          : existing == null
          ? await http.post(
              Uri.parse(
                '${widget.apiBase}/campaigns/${widget.campaignId}/characters',
              ),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer ${widget.token}',
              },
              body: jsonEncode(result),
            )
          : await http.put(
              Uri.parse(
                '${widget.apiBase}/campaigns/${widget.campaignId}/characters/${existing.id}',
              ),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer ${widget.token}',
              },
              body: jsonEncode(result),
            );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400)
        throw Exception(body['error'] ?? 'Não foi possível salvar a ficha.');
      await widget.onImported();
      if (mounted) {
        final message = delete
            ? 'Ficha excluída da campanha.'
            : existing == null
            ? 'Ficha adicionada à campanha.'
            : 'Ficha atualizada.';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _characterLinkController.dispose();
    _pasteController.dispose();
    _nameController.dispose();
    _playerController.dispose();
    _classController.dispose();
    super.dispose();
  }

  void _parseText(String text) {
    try {
      final parsed = SheetImporter.parse(text);
      setState(() {
        _preview = parsed;
        _nameController.text = parsed.name;
        _playerController.text = parsed.player;
        _classController.text = parsed.className;
        _error = null;
      });
    } on FormatException catch (error) {
      setState(() => _error = error.message);
    } catch (_) {
      setState(() => _error = 'Não consegui ler esse arquivo de ficha.');
    }
  }

  Future<void> _chooseFile() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json', 'csv', 'txt', 'xml'],
      );
      if (file == null) return;
      final length = await file.length();
      if (length == null || length == 0)
        throw const FormatException('O arquivo está vazio.');
      if (length > 5 * 1024 * 1024)
        throw const FormatException('O arquivo deve ter no máximo 5 MB.');
      _pasteController.text = utf8.decode(await file.readAsBytes());
      _parseText(_pasteController.text);
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = error.toString().replaceFirst('FormatException: ', ''),
      );
    }
  }

  Future<void> _previewCrisLink() async {
    final link = _urlController.text.trim();
    if (link.isEmpty || _loadingLink) return;
    setState(() {
      _loadingLink = true;
      _error = null;
    });
    try {
      final uri = Uri.parse(
        '${widget.apiBase}/session/demo/characters/import/cris-preview',
      ).replace(queryParameters: {'url': link});
      final response = await http.get(uri).timeout(const Duration(seconds: 30));
      final result = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400) {
        throw Exception(
          result['error'] ?? 'Não consegui ler essa ficha pelo link.',
        );
      }
      final fields = (result['sheetFields'] as Map<String, dynamic>? ?? {}).map(
        (key, value) => MapEntry(key, value.toString()),
      );
      final imported = ImportedCharacter(
        name: result['name'] as String? ?? '',
        player: result['player'] as String? ?? '',
        className: result['className'] as String? ?? '',
        level: (result['level'] as num?)?.toInt() ?? 1,
        hp: (result['hp'] as num?)?.toInt() ?? 10,
        maxHp: (result['maxHp'] as num?)?.toInt() ?? 10,
        fields: fields,
        system: result['system'] as String? ?? 'Ordem Paranormal',
        tokenImage: result['tokenImage'] as String?,
      );
      if (!mounted) return;
      setState(() {
        _preview = imported;
        _nameController.text = imported.name;
        _playerController.text = imported.player;
        _classController.text = imported.className;
        _pasteController.clear();
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingLink = false);
    }
  }

  Future<void> _importFromAccount() async {
    if (_loadingAccountCharacters || _importing) return;
    setState(() {
      _loadingAccountCharacters = true;
      _error = null;
    });
    try {
      final response = await http.get(
        Uri.parse(
          '${widget.apiBase}/campaigns/${widget.campaignId}/account-characters',
        ),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode >= 400) {
        final message = decoded is Map ? decoded['error'] : null;
        throw Exception(message ?? 'Não foi possível carregar sua biblioteca.');
      }
      if (decoded is! List) {
        throw const FormatException('A API retornou uma biblioteca inválida.');
      }
      final characters = decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (characters.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sua conta ainda não tem personagens salvos.'),
          ),
        );
        return;
      }
      if (!mounted) return;
      final selectedId = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: _panel,
          title: const Text('Importar da conta HomeDice'),
          content: SizedBox(
            width: 440,
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: characters.length,
              separatorBuilder: (_, _) =>
                  const Divider(height: 1, color: _line),
              itemBuilder: (context, index) {
                final character = characters[index];
                final name = character['name'] as String? ?? 'Personagem';
                final subtitle = [
                  character['system'] as String? ?? '',
                  character['className'] as String? ?? '',
                  'Nível ${character['level'] ?? 1}',
                  if (character['parentCharacterId'] != null)
                    'Clone · ${character['timelineCampaignName'] ?? 'outra campanha'}'
                  else if (character['timelineCampaignName'] != null)
                    'Linha do tempo · ${character['timelineCampaignName']}',
                ].where((part) => part.trim().isNotEmpty).join(' · ');
                return ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: _line,
                    child: Icon(Icons.person_outline, color: _accent),
                  ),
                  title: Text(name),
                  subtitle: Text(subtitle),
                  onTap: () =>
                      Navigator.pop(dialogContext, character['id'] as String),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      );
      if (selectedId == null || !mounted) return;

      setState(() => _importing = true);
      final importResponse = await http.post(
        Uri.parse(
          '${widget.apiBase}/campaigns/${widget.campaignId}/characters/from-account/${Uri.encodeComponent(selectedId)}',
        ),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      final result = jsonDecode(importResponse.body);
      if (importResponse.statusCode >= 400) {
        final message = result is Map ? result['error'] : null;
        throw Exception(message ?? 'Não foi possível importar o personagem.');
      }
      await widget.onImported();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Personagem importado da sua conta.')),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loadingAccountCharacters = false;
          _importing = false;
        });
      }
    }
  }

  Future<void> _import() async {
    final source = _preview;
    if (source == null || _nameController.text.trim().isEmpty || _importing)
      return;
    setState(() {
      _importing = true;
      _error = null;
    });
    try {
      final character = ImportedCharacter(
        name: _nameController.text.trim(),
        player: _playerController.text.trim(),
        className: _classController.text.trim(),
        level: source.level,
        hp: source.hp,
        maxHp: source.maxHp,
        fields: source.fields,
        system: source.system.isEmpty ? widget.gameSystem : source.system,
        tokenImage: source.tokenImage,
      );
      final response = await http.post(
        Uri.parse(
          '${widget.apiBase}/campaigns/${widget.campaignId}/characters',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          ...character.toJson(),
          'system': character.system,
          'kind': widget.isMaster ? _importKind : 'character',
          'visibleToPlayers': false,
        }),
      );
      final result = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400)
        throw Exception(result['error'] ?? 'A importação falhou.');
      if (!mounted) return;
      setState(() {
        _preview = null;
        _pasteController.clear();
        _nameController.clear();
        _playerController.clear();
        _classController.clear();
      });
      await widget.onImported();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ficha importada para a sessão.')),
        );
      }
    } catch (error) {
      if (mounted)
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
    child: ListView(
      children: [
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFF101522),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.badge_outlined, color: _accent),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fichas da campanha',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Personagens, NPCs e criaturas do seu sistema.',
                    style: TextStyle(fontSize: 11, color: Colors.white54),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFF0F1320),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF273044)),
              ),
              child: Text(
                '${widget.characters.length} FICHAS',
                style: const TextStyle(fontSize: 9, color: Colors.white70),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _importing ? null : _createCharacter,
            icon: const Icon(Icons.add_circle_outline, size: 18),
            label: Text(
              widget.isMaster
                  ? 'Criar personagem, NPC ou criatura'
                  : 'Criar personagem',
            ),
            style: FilledButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: const Color(0xFF061018),
              padding: const EdgeInsets.symmetric(vertical: 13),
            ),
          ),
        ),
        const SizedBox(height: 7),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _importing || _loadingAccountCharacters
                ? null
                : _importFromAccount,
            icon: _loadingAccountCharacters
                ? const SizedBox.square(
                    dimension: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_download_outlined, size: 16),
            label: Text(
              _loadingAccountCharacters
                  ? 'Carregando personagens…'
                  : 'Importar da minha conta HomeDice',
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: _accent,
              side: const BorderSide(color: Color(0xFF273044)),
              padding: const EdgeInsets.symmetric(vertical: 11),
            ),
          ),
        ),
        const SizedBox(height: 7),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => showAddamChat(
              context,
              apiBase: widget.apiBase,
              access: widget.access,
              gameSystem: widget.gameSystem,
              onCharacterCreated: widget.onImported,
            ),
            icon: const Icon(Icons.auto_awesome, size: 16),
            label: Text(
              addamEnabled
                  ? 'Falar com o Addam'
                  : 'Addam · desativado nos testes',
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: _accent,
              side: const BorderSide(color: Color(0xFF273044)),
              padding: const EdgeInsets.symmetric(vertical: 11),
            ),
          ),
        ),
        if (!addamEnabled) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF221A2A),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: const Color(0xFF5C3D70)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: Color(0xFFE6C9FF), size: 17),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Addam está desativado durante a fase de testes.',
                    style: TextStyle(color: Color(0xFFE6C9FF), fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        _importPanel(),
        const SizedBox(height: 19),
        Row(
          children: [
            const Text(
              'Fichas da sessão',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const Spacer(),
            Text(
              '${widget.characters.length} personagens',
              style: const TextStyle(fontSize: 10, color: Colors.white54),
            ),
          ],
        ),
        const SizedBox(height: 9),
        if (widget.characters.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _line),
            ),
            child: const Text(
              'Ainda não há personagens nesta sessão.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
          )
        else
          ...widget.characters.map(_characterCard),
      ],
    ),
  );

  Widget _importPanel() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.file_upload_outlined, color: _accent, size: 18),
            const SizedBox(width: 8),
            const Text(
              'Importador de ficha',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Cole um link compatível ou importe JSON, CSV ou XML. A ficha é organizada em seções e os campos extras são preservados.',
          style: TextStyle(fontSize: 10, color: Colors.white54, height: 1.4),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _urlController,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            labelText: 'Link da ficha',
            hintText: 'Cole aqui o endereço da ficha',
            prefixIcon: const Icon(Icons.link, size: 18),
            filled: true,
            fillColor: const Color(0xFF090B12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(color: _line),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(color: _line),
            ),
          ),
        ),
        const SizedBox(height: 7),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _loadingLink ? null : _previewCrisLink,
            icon: _loadingLink
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_download_outlined, size: 17),
            label: Text(
              _loadingLink ? 'Lendo ficha do site…' : 'Ler ficha pelo link',
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: _accent,
              side: const BorderSide(color: Color(0xFF273044)),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _chooseFile,
            icon: const Icon(Icons.folder_open_outlined, size: 17),
            label: const Text('Escolher arquivo JSON ou CSV'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _accent,
              side: const BorderSide(color: Color(0xFF273044)),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _pasteController,
          minLines: 3,
          maxLines: 6,
          style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
          decoration: InputDecoration(
            hintText: '{ "name": "Aria", "class": "Ladina", "level": 4, "hp": 24, "maxHp": 30 }\n\nOu cole CSV com cabeçalho e uma linha.',
            hintStyle: const TextStyle(fontSize: 10, color: Colors.white30),
            filled: true,
            fillColor: const Color(0xFF090B12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(color: _line),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: const BorderSide(color: _line),
            ),
          ),
        ),
        const SizedBox(height: 7),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => _parseText(_pasteController.text),
            icon: const Icon(Icons.manage_search, size: 17),
            label: const Text('Ler dados'),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _error!,
              style: const TextStyle(color: Color(0xFFE58C7E), fontSize: 11),
            ),
          ),
        if (_preview != null) ...[
          const Divider(color: _line, height: 20),
          const Text(
            'Confira antes de importar',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 8),
          if (widget.isMaster)
            DropdownButtonFormField<String>(
              initialValue: _importKind,
              decoration: const InputDecoration(
                labelText: 'Importar como',
                isDense: true,
              ),
              items: const [
                DropdownMenuItem(value: 'character', child: Text('Personagem')),
                DropdownMenuItem(value: 'npc', child: Text('NPC')),
                DropdownMenuItem(
                  value: 'creature',
                  child: Text('Criatura / monstro'),
                ),
              ],
              onChanged: (value) =>
                  setState(() => _importKind = value ?? 'character'),
            ),
          if (widget.isMaster) const SizedBox(height: 8),
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Nome do personagem',
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _classController,
                  decoration: const InputDecoration(
                    labelText: 'Classe / tipo',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: TextField(
                  controller: _playerController,
                  decoration: const InputDecoration(
                    labelText: 'Jogador (opcional)',
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Nível ${_preview!.level} · PV ${_preview!.hp}/${_preview!.maxHp}',
            style: const TextStyle(fontSize: 10, color: Colors.white54),
          ),
          if (_preview!.fields.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              _previewSummary(_preview!.fields),
              style: const TextStyle(fontSize: 10, color: Colors.white60),
            ),
          ],
          const SizedBox(height: 9),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _importing ? null : _import,
              icon: _importing
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.person_add_alt_1, size: 17),
              label: Text(
                _importing ? 'Importando…' : 'Importar ficha para a sessão',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: const Color(0xFF061018),
              ),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _characterCard(GameCharacter character) {
    final kindLabel = switch (character.kind) {
      'npc' => 'NPC',
      'creature' => 'CRIATURA',
      _ => 'PERSONAGEM',
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: _line),
      ),
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: character.color.withValues(alpha: .2),
          child: Icon(
            character.kind == 'creature'
                ? Icons.pest_control_rodent
                : character.kind == 'npc'
                ? Icons.person_search_outlined
                : Icons.person_outline,
            color: character.color,
          ),
        ),
        title: Text(
          character.name,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
        ),
        trailing: IconButton(
          tooltip: 'Editar ficha',
          onPressed: widget.isMaster || character.player == widget.displayName
              ? () => _createCharacter(existing: character)
              : null,
          icon: const Icon(Icons.edit_outlined, size: 16),
        ),
        subtitle: Text(
          character.canViewSheet
              ? '$kindLabel · ${character.system} · ${character.className} · Nv. ${character.level} · PV ${character.hp}/${character.maxHp} · ${character.player}${character.visibleOnBoard ? '' : ' · fora do tabuleiro'}'
              : '$kindLabel · ${character.system} · Ficha privada${character.visibleOnBoard ? '' : ' · fora do tabuleiro'}',
          style: const TextStyle(fontSize: 10, color: Colors.white54),
        ),
        iconColor: _accent,
        collapsedIconColor: Colors.white54,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: !character.canViewSheet
            ? [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Ficha completa não autorizada pelo mestre.',
                    style: TextStyle(fontSize: 10, color: Colors.white38),
                  ),
                ),
              ]
            : character.sheetFields.isEmpty
            ? [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Sem campos extras.',
                    style: TextStyle(fontSize: 10, color: Colors.white38),
                  ),
                ),
              ]
            : [
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: CharacterSheetView(
                    data: CharacterSheetData(
                      name: character.name,
                      player: character.player,
                      system: character.system,
                      kindLabel: kindLabel,
                      className: character.className,
                      level: character.level,
                      hp: character.hp,
                      maxHp: character.maxHp,
                      fields: character.sheetFields,
                      tokenImage: character.tokenImageProvider,
                    ),
                    accent: _accent,
                  ),
                ),
              ],
      ),
    );
  }
}

class GameRoomPage extends StatefulWidget {
  const GameRoomPage({
    super.key,
    required this.access,
    required this.homeDiceThemeId,
    required this.onHomeDiceThemeChanged,
  });

  final CampaignAccess access;
  final int homeDiceThemeId;
  final ValueChanged<int> onHomeDiceThemeChanged;

  @override
  State<GameRoomPage> createState() => _GameRoomPageState();
}

class _GameRoomPageState extends State<GameRoomPage>
    with WidgetsBindingObserver {
  String get _api => _configuredApiBase;
  String get _campaignApi => '$_api/campaigns/${widget.access.campaignId}';
  bool get _isMaster => widget.access.isMaster;
  Map<String, String> get _authHeaders => {
    'Authorization': 'Bearer ${widget.access.token}',
  };
  Duration _serverClockOffset = Duration.zero;
  DateTime _serverNowUtc() => DateTime.now().toUtc().add(_serverClockOffset);
  final _client = http.Client();
  final _characterManagerKey = GlobalKey<_CharacterManagerScreenState>();
  WebSocketChannel? _campaignUpdates;
  StreamSubscription<dynamic>? _campaignUpdatesSubscription;
  Timer? _refreshTimer;
  Timer? _playtimeTimer;
  Future<void> _playtimeQueue = Future<void>.value();
  bool _playtimeInForeground = true;
  List<GameCharacter> _characters = [];
  List<_BoardTextInfo> _boardTexts = [];
  final Set<String> _pendingBoardTextDeletionIds = {};
  List<FogRevealMarker> _fogReveals = [];
  bool? _campaignFogEnabled;
  double? _campaignFogOpacity;
  double? _campaignVisionRadius;
  bool? _campaignFogStartsCovered;
  CombatEncounterInfo? _combatEncounter;
  List<ActivityItem> _activity = [];
  List<_MapPingInfo> _pings = [];
  bool _gridActive = true;
  int _gridCellSize = 34;
  String _roomName = 'A Cripta das Cinzas';
  String _gameSystem = 'D&D 5e · sessão de demonstração';
  String? _systemDefinition;
  int _members = 0;
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _lastRoll;
  bool _rolling = false;
  String _selectedPage = 'board';
  late int _homeDiceThemeId;
  String? _activeTokenDragId;
  String? _activeBoardTextInteractionId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _homeDiceThemeId = widget.homeDiceThemeId;
    _loadSession();
    unawaited(_connectCampaignUpdates());
    unawaited(_recordPlaytime('start'));
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _loadSession(quiet: true),
    );
    _playtimeTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_playtimeInForeground) unawaited(_recordPlaytime('heartbeat'));
    });
  }

  void _setHomeDiceTheme(int themeId) {
    setState(() => _homeDiceThemeId = themeId);
    widget.onHomeDiceThemeChanged(themeId);
  }

  Future<void> _editCharacterFromBoard(GameCharacter character) async {
    final characterManager = _characterManagerKey.currentState;
    if (characterManager != null) {
      await characterManager._createCharacter(existing: character);
      return;
    }
    if (!mounted) return;
    setState(() => _selectedPage = 'characters');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final manager = _characterManagerKey.currentState;
      if (mounted && manager != null) {
        unawaited(manager._createCharacter(existing: character));
      }
    });
  }

  Future<void> _deleteCharacterFromBoard(GameCharacter character) async {
    if (!_isMaster) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('Apagar ficha da campanha?'),
        content: Text(
          '“${character.name}” será removida da campanha e de todos os cenários. '
          'Esta ação não apaga a ficha original da conta HomeDice.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB83232),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Apagar ficha'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final response = await _client.delete(
        Uri.parse('$_campaignApi/characters/${character.id}'),
        headers: _authHeaders,
      );
      if (response.statusCode >= 400) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        throw Exception(body['error'] ?? 'Não foi possível apagar a ficha.');
      }
      await _loadSession(quiet: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'A ficha de ${character.name} foi apagada da campanha.',
            ),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    _playtimeTimer?.cancel();
    unawaited(_recordPlaytime('stop'));
    unawaited(_campaignUpdatesSubscription?.cancel() ?? Future<void>.value());
    unawaited(_campaignUpdates?.sink.close() ?? Future<void>.value());
    _client.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _playtimeInForeground = true;
      unawaited(_recordPlaytime('start'));
    } else if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _playtimeInForeground = false;
      unawaited(_recordPlaytime('stop'));
    }
  }

  Future<void> _recordPlaytime(String event) {
    _playtimeQueue = _playtimeQueue.catchError((Object _) {}).then((_) async {
      if (!mounted && event != 'stop') return;
      try {
        await http
            .post(
              Uri.parse('$_campaignApi/playtime/$event'),
              headers: _authHeaders,
            )
            .timeout(const Duration(seconds: 8));
      } catch (_) {
        // Playtime is best-effort; gameplay must not be interrupted.
      }
    });
    return _playtimeQueue;
  }

  Future<void> _connectCampaignUpdates() async {
    try {
      final response = await _client
          .post(
            Uri.parse('$_campaignApi/realtime-ticket'),
            headers: _authHeaders,
          )
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return;
      final ticket =
          (jsonDecode(response.body) as Map<String, dynamic>)['ticket']
              as String;
      final api = Uri.parse(_api);
      final socketUri = Uri(
        scheme: api.scheme == 'https' ? 'wss' : 'ws',
        host: api.host,
        port: api.hasPort ? api.port : null,
        path: '/ws/documents',
        queryParameters: {'ticket': ticket},
      );
      final channel = WebSocketChannel.connect(socketUri);
      _campaignUpdates = channel;
      await channel.ready;
      if (!mounted) {
        await channel.sink.close();
        return;
      }
      _campaignUpdatesSubscription = channel.stream.listen(
        _applyCampaignUpdate,
        onError: (_) {},
        onDone: () {},
      );
    } catch (_) {
      // The four-second session refresh remains as a fallback.
    }
  }

  void _applyCampaignUpdate(dynamic raw) {
    try {
      final text = raw is String ? raw : utf8.decode(raw as List<int>);
      final event = jsonDecode(text) as Map<String, dynamic>;
      final type = event['type'];
      if (!mounted) return;
      if (type == 'session-state-changed') {
        unawaited(_loadSession(quiet: true));
        return;
      }
      final characterId = event['characterId'] as String?;
      if (characterId == null) return;
      final character = _characters.cast<GameCharacter?>().firstWhere(
        (item) => item?.id == characterId,
        orElse: () => null,
      );
      if (character == null) return;
      if (type == 'character-moved') {
        final x = (event['x'] as num?)?.toDouble();
        final y = (event['y'] as num?)?.toDouble();
        if (x == null || y == null) return;
        final sceneId = event['sceneId'] as String?;
        if (sceneId == null) {
          setState(() {
            character.x = x.clamp(5, 95);
            character.y = y.clamp(8, 92);
          });
        } else {
          setState(
            () => character.setScenePlacement(
              sceneId,
              x: x,
              y: y,
              isVisible: event['isVisible'] as bool?,
            ),
          );
        }
      } else if (type == 'character-appearance-updated') {
        final tokenScale = (event['tokenScale'] as num?)?.toDouble();
        final tokenRotation = (event['tokenRotation'] as num?)?.toDouble();
        if (tokenScale == null || tokenRotation == null) return;
        setState(() {
          character.tokenScale = tokenScale;
          character.tokenRotation = tokenRotation;
        });
      } else if (type == 'character-hp-updated') {
        final hp = (event['hp'] as num?)?.toInt();
        if (hp == null) return;
        setState(() => character.hp = hp.clamp(0, character.maxHp));
      }
    } catch (_) {
      // Ignore malformed live events; the regular session refresh will recover.
    }
  }

  Future<void> _loadSession({bool quiet = false}) async {
    try {
      final requestStartedAt = DateTime.now().toUtc();
      final response = await _client
          .get(Uri.parse('$_campaignApi/session'), headers: _authHeaders)
          .timeout(const Duration(seconds: 4));
      final responseReceivedAt = DateTime.now().toUtc();
      if (response.statusCode != 200)
        throw Exception('A API respondeu ${response.statusCode}.');
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final previousCharacters = {
        for (final character in _characters) character.id: character,
      };
      final previousBoardTexts = {
        for (final text in _boardTexts) text.id: text,
      };
      final characters = (json['characters'] as List).map((item) {
        final data = item as Map<String, dynamic>;
        final id = data['id'] as String;
        final previous = previousCharacters[id];
        final tokenImage = data['tokenImage'] as String?;
        final character = GameCharacter(
          data,
          cachedTokenImageProvider: previous?.tokenImage == tokenImage
              ? previous?.tokenImageProvider
              : null,
        );
        if (_activeTokenDragId == id && previous != null) {
          character
            ..x = previous.x
            ..y = previous.y
            ..boardPlacements.addAll(previous.boardPlacements);
        }
        return character;
      }).toList();
      final boardTexts = (json['boardTexts'] as List? ?? const [])
          .map((item) {
            final text = _BoardTextInfo(item as Map<String, dynamic>);
            final previous = previousBoardTexts[text.id];
            if (_activeBoardTextInteractionId == text.id && previous != null) {
              text
                ..x = previous.x
                ..y = previous.y
                ..width = previous.width
                ..fontSize = previous.fontSize
                ..color = previous.color
                ..fontFamily = previous.fontFamily
                ..backgroundColor = previous.backgroundColor;
            }
            return text;
          })
          .where((text) => !_pendingBoardTextDeletionIds.contains(text.id))
          .toList();
      final serverTime = json['serverTimeUtc'];
      if (serverTime is String) {
        final midpoint = requestStartedAt.add(
          Duration(
            microseconds:
                responseReceivedAt
                    .difference(requestStartedAt)
                    .inMicroseconds ~/
                2,
          ),
        );
        _serverClockOffset = DateTime.parse(serverTime)
            .toUtc()
            .difference(midpoint);
      }
      if (!mounted) return;
      setState(() {
        _roomName = json['name'] as String;
        _gameSystem = json['gameSystem'] as String;
        _systemDefinition = json['systemDefinition'] as String?;
        _members = (json['members'] as num?)?.toInt() ?? widget.access.members;
        _characters = characters;
        _boardTexts = boardTexts;
        _fogReveals = (json['fogReveals'] as List? ?? const [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .map(FogRevealMarker.fromJson)
            .toList();
        _campaignFogEnabled = json['fogEnabled'] as bool?;
        _campaignFogOpacity = (json['fogOpacity'] as num?)?.toDouble();
        _campaignVisionRadius = (json['visionRadius'] as num?)?.toDouble();
        _campaignFogStartsCovered = json['fogStartsCovered'] as bool?;
        _combatEncounter = json['combatEncounter'] is Map<String, dynamic>
            ? CombatEncounterInfo.fromJson(
                json['combatEncounter'] as Map<String, dynamic>,
              )
            : null;
        _activity = (json['activity'] as List)
            .map((item) => ActivityItem(item as Map<String, dynamic>))
            .toList();
        _pings = (json['pings'] as List? ?? [])
            .map((item) => _MapPingInfo(item as Map<String, dynamic>))
            .toList();
        _gridActive = json['gridActive'] as bool? ?? true;
        _gridCellSize = (json['gridCellSize'] as num?)?.toInt() ?? 34;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Não consegui conectar à API local. Confira se ela está rodando em localhost:5080.';
      });
    }
  }

  Future<void> _setGridSettings(bool active, int cellSize) async {
    if (!_isMaster || (active == _gridActive && cellSize == _gridCellSize)) {
      return;
    }
    setState(() {
      _gridActive = active;
      _gridCellSize = cellSize;
    });
    try {
      final response = await _client.post(
        Uri.parse('$_campaignApi/map/grid'),
        headers: {..._authHeaders, 'Content-Type': 'application/json'},
        body: jsonEncode({
          'role': 'Mestre',
          'active': active,
          'gridCellSize': cellSize,
        }),
      );
      if (response.statusCode >= 400) {
        final message =
            (jsonDecode(response.body) as Map<String, dynamic>)['error']
                as String? ??
            'Não foi possível alterar a grade.';
        throw Exception(message);
      }
      await _loadSession(quiet: true);
    } catch (error) {
      await _loadSession(quiet: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Future<void> _createMapPing(double x, double y, bool permanent) async {
    try {
      final response = await _client.post(
        Uri.parse('$_campaignApi/map/pings'),
        headers: {..._authHeaders, 'Content-Type': 'application/json'},
        body: jsonEncode({
          'role': widget.access.role,
          'characterName': widget.access.displayName,
          'x': x,
          'y': y,
          'permanent': permanent,
        }),
      );
      if (response.statusCode >= 400) {
        final result = jsonDecode(response.body) as Map<String, dynamic>;
        throw Exception(result['error'] ?? 'Não consegui criar o ping.');
      }
      await _loadSession(quiet: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Future<void> _removeMapPing(String pingId) async {
    try {
      final response = await _client.delete(
        Uri.parse('$_campaignApi/map/pings/$pingId'),
        headers: _authHeaders,
      );
      if (response.statusCode >= 400) {
        final result = jsonDecode(response.body) as Map<String, dynamic>;
        throw Exception(result['error'] ?? 'Não consegui remover o ping.');
      }
      await _loadSession(quiet: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Future<void> _leaveCampaign() async {
    await _recordPlaytime('stop');
    try {
      await http
          .post(
            Uri.parse('$_campaignApi/logout'),
            headers: {'Authorization': 'Bearer ${widget.access.token}'},
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // A saída local continua funcionando mesmo se o servidor estiver offline.
    }
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove('rpg_campaign_access');
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _moveCharacter(
    GameCharacter character,
    double x,
    double y,
    String sceneId, {
    bool? isVisible,
  }) async {
    character.setScenePlacement(sceneId, x: x, y: y, isVisible: isVisible);
    setState(() {});
    try {
      final response = await _client.post(
        Uri.parse('$_campaignApi/characters/${character.id}/move'),
        headers: {..._authHeaders, 'Content-Type': 'application/json'},
        body: jsonEncode({
          'role': _isMaster ? 'Mestre' : 'Jogador',
          'playerName': 'Você',
          'x': character.xForScene(sceneId).round(),
          'y': character.yForScene(sceneId).round(),
          'sceneId': sceneId,
          if (isVisible != null) 'isVisible': isVisible,
        }),
      );
      if (response.statusCode >= 400 && mounted) {
        final message =
            (jsonDecode(response.body) as Map<String, dynamic>)['error']
                as String? ??
            'Movimento não permitido.';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
        await _loadSession(quiet: true);
      } else {
        await _loadSession(quiet: true);
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Falha ao atualizar o mapa.')),
        );
    }
  }

  void _setActiveTokenDrag(String? characterId) {
    _activeTokenDragId = characterId;
  }

  void _setActiveBoardTextInteraction(String? textId) {
    _activeBoardTextInteractionId = textId;
  }

  Future<void> _createBoardText(double x, double y) async {
    try {
      final response = await _client.post(
        Uri.parse('$_campaignApi/board-texts'),
        headers: {..._authHeaders, 'Content-Type': 'application/json'},
        body: jsonEncode({'x': x, 'y': y}),
      );
      if (response.statusCode >= 400) {
        final error =
            (jsonDecode(response.body) as Map<String, dynamic>)['error'];
        throw Exception(error ?? 'Não foi possível adicionar o texto.');
      }
      await _loadSession(quiet: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Future<void> _updateBoardText(
    String textId, {
    String? content,
    double? x,
    double? y,
    String? color,
    double? width,
    bool? isHidden,
    double? fontSize,
    String? fontFamily,
    String? backgroundColor,
  }) async {
    try {
      final response = await _client.put(
        Uri.parse('$_campaignApi/board-texts/$textId'),
        headers: {..._authHeaders, 'Content-Type': 'application/json'},
        body: jsonEncode({
          if (content != null) 'content': content,
          if (x != null) 'x': x,
          if (y != null) 'y': y,
          if (color != null) 'color': color,
          if (width != null) 'width': width,
          if (isHidden != null) 'isHidden': isHidden,
          if (fontSize != null) 'fontSize': fontSize,
          if (fontFamily != null) 'fontFamily': fontFamily,
          if (backgroundColor != null) 'backgroundColor': backgroundColor,
        }),
      );
      if (response.statusCode >= 400) {
        final error =
            (jsonDecode(response.body) as Map<String, dynamic>)['error'];
        throw Exception(error ?? 'Não foi possível atualizar o texto.');
      }
      await _loadSession(quiet: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Future<void> _deleteBoardText(String textId) async {
    if (!_pendingBoardTextDeletionIds.add(textId)) return;
    setState(() {
      _boardTexts.removeWhere((text) => text.id == textId);
    });
    try {
      final response = await _client.delete(
        Uri.parse('$_campaignApi/board-texts/$textId'),
        headers: _authHeaders,
      );
      if (response.statusCode >= 400) {
        final error =
            (jsonDecode(response.body) as Map<String, dynamic>)['error'];
        throw Exception(error ?? 'Não foi possível excluir o texto.');
      }
      _pendingBoardTextDeletionIds.remove(textId);
      await _loadSession(quiet: true);
    } catch (error) {
      _pendingBoardTextDeletionIds.remove(textId);
      await _loadSession(quiet: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Future<void> _updateCharacterAppearance(
    GameCharacter character,
    double tokenScale,
    double tokenRotation,
  ) async {
    character.tokenScale = tokenScale;
    character.tokenRotation = tokenRotation;
    setState(() {});
    try {
      final response = await _client.put(
        Uri.parse('$_campaignApi/characters/${character.id}/appearance'),
        headers: {..._authHeaders, 'Content-Type': 'application/json'},
        body: jsonEncode({
          'tokenScale': tokenScale,
          'tokenRotation': tokenRotation,
        }),
      );
      if (response.statusCode >= 400) {
        final message =
            (jsonDecode(response.body) as Map<String, dynamic>)['error']
                as String? ??
            'Não foi possível salvar o tamanho e a rotação do token.';
        throw Exception(message);
      }
    } catch (error) {
      await _loadSession(quiet: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Future<void> _updateCharacterHp(GameCharacter character, int hp) async {
    if (!_isMaster) return;
    final previousHp = character.hp;
    final updatedHp = hp.clamp(0, character.maxHp);
    setState(() => character.hp = updatedHp);
    try {
      final response = await _client.put(
        Uri.parse('$_campaignApi/characters/${character.id}/hp'),
        headers: {..._authHeaders, 'Content-Type': 'application/json'},
        body: jsonEncode({'hp': updatedHp}),
      );
      if (response.statusCode >= 400) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        throw Exception(body['error'] ?? 'Não foi possível ajustar os PV.');
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => character.hp = previousHp);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<Map<String, dynamic>?> _rollDice(String notation) async {
    if (_rolling) return null;
    setState(() => _rolling = true);
    try {
      final response = await _client.post(
        Uri.parse('$_campaignApi/roll'),
        headers: {..._authHeaders, 'Content-Type': 'application/json'},
        body: jsonEncode({
          'notation': notation,
          'playerName': _isMaster ? 'Mestre' : 'Você',
        }),
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400)
        throw Exception(body['error'] ?? 'Não foi possível rolar os dados.');
      if (!mounted) return body;
      setState(() => _lastRoll = body);
      await _loadSession(quiet: true);
      return body;
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
    } finally {
      if (mounted) setState(() => _rolling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading)
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: _accent)),
      );
    final viewport = MediaQuery.sizeOf(context);
    final width = viewport.width;
    final compact = width < 760;
    final showSidePanel = width >= 1240 && viewport.height >= 600;
    final sidePanelWidth = ((width - (compact ? 0 : 218)) * .27)
        .clamp(280.0, 340.0)
        .toDouble();
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (!compact)
              _NavigationRail(
                compact: false,
                selectedPage: _selectedPage,
                homeDiceThemeId: _homeDiceThemeId,
                onSelectPage: (page) => setState(() => _selectedPage = page),
              ),
            Expanded(
              child: Column(
                children: [
                  _TopBar(
                    roomName: _roomName,
                    gameSystem: _gameSystem,
                    isMaster: _isMaster,
                    displayName: widget.access.displayName,
                    inviteCode: widget.access.inviteCode,
                    members: _members == 0 ? widget.access.members : _members,
                    onLeave: _leaveCampaign,
                  ),
                  if (_error != null)
                    MaterialBanner(
                      backgroundColor: const Color(0xFF492C25),
                      content: Text(_error!),
                      actions: [
                        TextButton(
                          onPressed: _loadSession,
                          child: const Text('Tentar novamente'),
                        ),
                      ],
                    ),
                  Expanded(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        IndexedStack(
                          index: _selectedPage == 'music'
                              ? 1
                              : _selectedPage == 'characters'
                              ? 2
                              : _selectedPage == 'voice'
                              ? 3
                              : _selectedPage == 'pdf'
                              ? 4
                              : _selectedPage == 'mapEditor'
                              ? 5
                              : _selectedPage == 'settings'
                              ? 6
                              : 0,
                          children: [
                            SizedBox.expand(
                              child: compact
                                  ? _Board(
                                      characters: _characters,
                                      boardTexts: _boardTexts,
                                      fogReveals: _fogReveals,
                                      campaignFogEnabled: _campaignFogEnabled,
                                      campaignFogOpacity: _campaignFogOpacity,
                                      campaignVisionRadius:
                                          _campaignVisionRadius,
                                      campaignFogStartsCovered:
                                          _campaignFogStartsCovered,
                                      combatEncounter: _combatEncounter,
                                      onMove: _moveCharacter,
                                      onTokenDragStateChanged:
                                          _setActiveTokenDrag,
                                      onBoardTextInteractionChanged:
                                          _setActiveBoardTextInteraction,
                                      onCreateBoardText: _createBoardText,
                                      onUpdateBoardText: _updateBoardText,
                                      onDeleteBoardText: _deleteBoardText,
                                      onAppearanceChanged:
                                          _updateCharacterAppearance,
                                      onUpdateHitPoints: _updateCharacterHp,
                                      onEditCharacter: _editCharacterFromBoard,
                                      onDeleteCharacter:
                                          _deleteCharacterFromBoard,
                                      nowUtc: _serverNowUtc,
                                      pings: _pings,
                                      onPing: _createMapPing,
                                      onRemovePing: _removeMapPing,
                                      gridActive: _gridActive,
                                      gridCellSize: _gridCellSize,
                                      onGridSettingsChanged: _setGridSettings,
                                      onRefreshSession: () =>
                                          _loadSession(quiet: true),
                                      apiBase: _api,
                                      campaignId: widget.access.campaignId,
                                      participantId:
                                          widget.access.participantId,
                                      token: widget.access.token,
                                      isMaster: _isMaster,
                                      displayName: widget.access.displayName,
                                    )
                                  : Row(
                                      children: [
                                        Expanded(
                                          child: _Board(
                                            characters: _characters,
                                            boardTexts: _boardTexts,
                                            fogReveals: _fogReveals,
                                            campaignFogEnabled:
                                                _campaignFogEnabled,
                                            campaignFogOpacity:
                                                _campaignFogOpacity,
                                            campaignVisionRadius:
                                                _campaignVisionRadius,
                                            campaignFogStartsCovered:
                                                _campaignFogStartsCovered,
                                            combatEncounter: _combatEncounter,
                                            onMove: _moveCharacter,
                                            onTokenDragStateChanged:
                                                _setActiveTokenDrag,
                                            onBoardTextInteractionChanged:
                                                _setActiveBoardTextInteraction,
                                            onCreateBoardText: _createBoardText,
                                            onUpdateBoardText: _updateBoardText,
                                            onDeleteBoardText: _deleteBoardText,
                                            onAppearanceChanged:
                                                _updateCharacterAppearance,
                                            onUpdateHitPoints:
                                                _updateCharacterHp,
                                            onEditCharacter:
                                                _editCharacterFromBoard,
                                            onDeleteCharacter:
                                                _deleteCharacterFromBoard,
                                            nowUtc: _serverNowUtc,
                                            pings: _pings,
                                            onPing: _createMapPing,
                                            onRemovePing: _removeMapPing,
                                            gridActive: _gridActive,
                                            gridCellSize: _gridCellSize,
                                            onGridSettingsChanged:
                                                _setGridSettings,
                                            onRefreshSession: () =>
                                                _loadSession(quiet: true),
                                            apiBase: _api,
                                            campaignId:
                                                widget.access.campaignId,
                                            participantId:
                                                widget.access.participantId,
                                            token: widget.access.token,
                                            isMaster: _isMaster,
                                            displayName:
                                                widget.access.displayName,
                                          ),
                                        ),
                                        if (showSidePanel)
                                          SizedBox(
                                            width: sidePanelWidth,
                                            child: _RightPanel(
                                              characters: _characters,
                                              activity: _activity,
                                              lastRoll: _lastRoll,
                                              rolling: _rolling,
                                              onRoll: _rollDice,
                                            ),
                                          ),
                                      ],
                                    ),
                            ),
                            SizedBox.expand(
                              child: _MusicScreen(
                                apiBase: _api,
                                campaignId: widget.access.campaignId,
                                token: widget.access.token,
                                isMaster: _isMaster,
                              ),
                            ),
                            SizedBox.expand(
                              child: _CharacterManagerScreen(
                                key: _characterManagerKey,
                                apiBase: _api,
                                access: widget.access,
                                campaignId: widget.access.campaignId,
                                token: widget.access.token,
                                gameSystem: _gameSystem,
                                systemDefinition: _systemDefinition,
                                displayName: widget.access.displayName,
                                isMaster: _isMaster,
                                characters: _characters,
                                onImported: () => _loadSession(quiet: true),
                              ),
                            ),
                            SizedBox.expand(
                              child: VoiceScreen(
                                apiBase: _api,
                                campaignId: widget.access.campaignId,
                                token: widget.access.token,
                                displayName: widget.access.displayName,
                              ),
                            ),
                            SizedBox.expand(
                              child: _PdfEditorSessionScreen(
                                apiBase: _api,
                                access: widget.access,
                                gameSystem: _gameSystem,
                              ),
                            ),
                            const SizedBox.shrink(),
                            SizedBox.expand(
                              child: HomeDiceSettingsView(
                                selectedThemeId: _homeDiceThemeId,
                                onThemeChanged: _setHomeDiceTheme,
                              ),
                            ),
                          ],
                        ),
                        if (_selectedPage == 'board')
                          Positioned(
                            left: 12,
                            top: width < 600 ? 102 : 76,
                            child: DiceRollerDock(
                              lastRoll: _lastRoll,
                              rolling: _rolling,
                              onRoll: _rollDice,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (compact)
                    _MobileNavigationBar(
                      selectedPage: _selectedPage,
                      onSelectPage: (page) =>
                          setState(() => _selectedPage = page),
                    )
                  else
                    const _BottomBar(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavigationRail extends StatelessWidget {
  const _NavigationRail({
    required this.compact,
    required this.selectedPage,
    required this.homeDiceThemeId,
    required this.onSelectPage,
  });
  final bool compact;
  final String selectedPage;
  final int homeDiceThemeId;
  final ValueChanged<String> onSelectPage;

  @override
  Widget build(BuildContext context) {
    final theme = HomeDiceThemeOption.byId(homeDiceThemeId);
    return Container(
      width: compact ? 62 : 218,
      decoration: const BoxDecoration(
        color: Color(0xFF070A11),
        border: Border(right: BorderSide(color: _line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 13 : 20,
              vertical: 21,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 30,
                  height: 30,
                  child: Image.asset(theme.iconAsset),
                ),
                if (!compact) ...[
                  const SizedBox(width: 10),
                  const Text(
                    'HOMEDICE',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                      fontSize: 16,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!compact)
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Text(
                'CAMPANHA',
                style: TextStyle(
                  color: Colors.white38,
                  fontSize: 10,
                  letterSpacing: 1.6,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          _NavItem(
            icon: Icons.grid_view_rounded,
            label: 'Tabuleiro',
            active: selectedPage == 'board',
            compact: compact,
            onTap: () => onSelectPage('board'),
          ),
          _NavItem(
            icon: Icons.badge_outlined,
            label: 'Personagens',
            active: selectedPage == 'characters',
            compact: compact,
            onTap: () => onSelectPage('characters'),
          ),
          _NavItem(
            icon: Icons.picture_as_pdf_outlined,
            label: 'Documentos PDF',
            active: selectedPage == 'pdf',
            compact: compact,
            onTap: () => onSelectPage('pdf'),
          ),
          _NavItem(
            icon: Icons.library_music_outlined,
            label: 'Músicas',
            active: selectedPage == 'music',
            compact: compact,
            onTap: () => onSelectPage('music'),
          ),
          _NavItem(
            icon: Icons.headset_mic_outlined,
            label: 'Voz',
            active: selectedPage == 'voice',
            compact: compact,
            onTap: () => onSelectPage('voice'),
          ),
          const Spacer(),
          if (!compact)
            Container(
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: const Color(0xFF0F1320),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.primary.withValues(alpha: .35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.auto_awesome, color: theme.primary, size: 18),
                  SizedBox(height: 8),
                  Text(
                    'CRISTAL ATIVO',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 4),
                  Text(
                    theme.name,
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.primary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          _NavItem(
            icon: Icons.settings_outlined,
            label: 'Configurações',
            active: selectedPage == 'settings',
            compact: compact,
            onTap: () => onSelectPage('settings'),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

class _SyndicateStandalonePage extends StatelessWidget {
  const _SyndicateStandalonePage({required this.apiBase});

  final String apiBase;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    appBar: AppBar(
      backgroundColor: const Color(0xFF070A11),
      title: const Text('Sindicato · Criador de sistemas'),
    ),
    body: Padding(
      padding: const EdgeInsets.all(10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: syndicate_frame.buildSyndicateFrame(
          '${Uri.parse(apiBase).origin}/sindicato',
        ),
      ),
    ),
  );
}

class _PdfEditorSessionScreen extends StatefulWidget {
  const _PdfEditorSessionScreen({
    required this.access,
    required this.gameSystem,
    required this.apiBase,
  });

  final CampaignAccess access;
  final String gameSystem;
  final String apiBase;

  @override
  State<_PdfEditorSessionScreen> createState() =>
      _PdfEditorSessionScreenState();
}

class _PdfEditorSessionScreenState extends State<_PdfEditorSessionScreen> {
  final _documentsKey = GlobalKey<CampaignDocumentsPanelState>();
  bool _showPdfEditor = false;

  @override
  Widget build(BuildContext context) {
    final access = widget.access;
    final isMaster = access.isMaster;
    final role = isMaster ? 'master' : 'player';
    final apiOrigin = Uri.parse(widget.apiBase).origin;
    final url =
        '$apiOrigin/pdf-editor/editar-texto?rpgRole=$role'
        '&campaignId=${Uri.encodeComponent(access.campaignId)}'
        '&participantId=${Uri.encodeComponent(access.participantId)}'
        '&campaignName=${Uri.encodeComponent(access.campaignName)}'
        '&gameSystem=${Uri.encodeComponent(widget.gameSystem)}';
    final apiBase = widget.apiBase;
    final viewKey = '${access.campaignId}-${access.participantId}';
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          decoration: const BoxDecoration(
            color: Color(0xFF070A11),
            border: Border(bottom: BorderSide(color: _line)),
          ),
          child: Row(
            children: [
              _NavItem(
                icon: Icons.auto_stories_outlined,
                label: 'Caderno & Handouts',
                active: !_showPdfEditor,
                compact: false,
                onTap: () => setState(() => _showPdfEditor = false),
              ),
              const SizedBox(width: 8),
              _NavItem(
                icon: Icons.picture_as_pdf_outlined,
                label: 'Editor PDF',
                active: _showPdfEditor,
                compact: false,
                onTap: () => setState(() => _showPdfEditor = true),
              ),
            ],
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _showPdfEditor ? 1 : 0,
            children: [
              CampaignNotebookScreen(
                apiBase: apiBase,
                access: access,
                gameSystem: widget.gameSystem,
                onOpenPdfHandout: () => setState(() => _showPdfEditor = true),
              ),
              Column(
                children: [
                  CampaignDocumentsPanel(
                    key: _documentsKey,
                    apiBase: apiBase,
                    access: access,
                    onOpenPdf: (fileName, bytes) => pdf_editor_frame
                        .sendPdfToEditor(viewKey, fileName, bytes),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: pdf_editor_frame.buildPdfEditorFrame(
                          url,
                          isMaster: isMaster,
                          viewKey: viewKey,
                          onDeliverPdf: (fileName, bytes) async {
                            final documents = _documentsKey.currentState;
                            if (documents == null) {
                              throw StateError(
                                'A tela de documentos ainda não está pronta.',
                              );
                            }
                            await documents.deliverEditedPdf(fileName, bytes);
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    this.active = false,
    required this.compact,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final bool active, compact;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(compact ? 8 : 12, 3, compact ? 8 : 12, 3),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          color: active ? const Color(0xFF101522) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisAlignment: compact
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: [
            SizedBox(
              width: compact ? 42 : 44,
              child: Icon(
                icon,
                size: 19,
                color: active ? _accent : Colors.white54,
              ),
            ),
            if (!compact)
              Text(
                label,
                style: TextStyle(
                  color: active ? Colors.white : Colors.white60,
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _MobileNavigationBar extends StatelessWidget {
  const _MobileNavigationBar({
    required this.selectedPage,
    required this.onSelectPage,
  });

  final String selectedPage;
  final ValueChanged<String> onSelectPage;

  void _showMore(BuildContext context) {
    final items = <(String, String, IconData)>[
      ('settings', 'Configurações', Icons.settings_outlined),
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0F1320),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (page, label, icon) in items)
              ListTile(
                minTileHeight: 56,
                leading: Icon(icon, color: _accent),
                title: Text(label),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  onSelectPage(page);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final moreSelected = selectedPage == 'settings';

    Widget item(IconData icon, String label, String page) => Expanded(
      child: Semantics(
        button: true,
        label: label,
        child: InkWell(
          onTap: page == 'more'
              ? () => _showMore(context)
              : () => onSelectPage(page),
          child: SizedBox(
            height: 62,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 21,
                  color:
                      (page == selectedPage || (page == 'more' && moreSelected))
                      ? _accent
                      : Colors.white60,
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9,
                    color:
                        (page == selectedPage ||
                            (page == 'more' && moreSelected))
                        ? _accent
                        : Colors.white60,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Container(
      height: 64,
      decoration: const BoxDecoration(
        color: Color(0xFF070A11),
        border: Border(top: BorderSide(color: _line)),
      ),
      child: Row(
        children: [
          item(Icons.grid_view_rounded, 'Mesa', 'board'),
          item(Icons.badge_outlined, 'Fichas', 'characters'),
          item(Icons.picture_as_pdf_outlined, 'PDF', 'pdf'),
          item(Icons.library_music_outlined, 'Música', 'music'),
          item(Icons.headset_mic_outlined, 'Voz', 'voice'),
          item(Icons.more_horiz, 'Mais', 'more'),
        ],
      ),
    );
  }
}

class _MusicTrack {
  _MusicTrack(Map<String, dynamic> json)
    : id = json['id'] as String,
      name = json['name'] as String,
      sizeBytes = (json['sizeBytes'] as num).toInt();
  final String id, name;
  final int sizeBytes;
}

class CampaignParticipant {
  const CampaignParticipant({
    required this.id,
    required this.displayName,
    required this.role,
  });

  final String id, displayName, role;

  factory CampaignParticipant.fromJson(Map<String, dynamic> json) =>
      CampaignParticipant(
        id: json['id'] as String,
        displayName: json['displayName'] as String,
        role: json['role'] as String? ?? 'Jogador',
      );
}

class ScenarioAssignmentSelection {
  const ScenarioAssignmentSelection({
    required this.participantIds,
    required this.characterIds,
    required this.allPlayers,
  });

  final List<String> participantIds;
  final List<String> characterIds;
  final bool allPlayers;
}

class _MusicScreen extends StatefulWidget {
  const _MusicScreen({
    required this.apiBase,
    required this.campaignId,
    required this.token,
    required this.isMaster,
  });
  final String apiBase, campaignId, token;
  final bool isMaster;

  @override
  State<_MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<_MusicScreen> {
  final AudioPlayer _player = AudioPlayer();
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Timer? _syncTimer;
  List<_MusicTrack> _tracks = [];
  String? _selectedTrackId, _activeTrackId, _loadedTrackId;
  String _playbackStatus = 'stopped';
  int _revision = -1, _syncTicks = 0;
  int _syncedDurationMs = 0;
  Duration _position = Duration.zero, _duration = Duration.zero;
  double _volume = .75;
  bool _loopEnabled = false;
  bool _durationSyncPending = false;
  bool _loading = true, _uploading = false, _commandPending = false;
  bool _polling = false, _audioEnabled = false;
  String? _error;

  String get _musicApi =>
      '${widget.apiBase}/campaigns/${widget.campaignId}/music';
  Map<String, String> get _authHeaders => {
    'Authorization': 'Bearer ${widget.token}',
  };

  @override
  void initState() {
    super.initState();
    _subscriptions.add(
      _player.onPositionChanged.listen((value) {
        if (mounted) setState(() => _position = value);
      }),
    );
    _subscriptions.add(
      _player.onDurationChanged.listen((value) {
        if (mounted) setState(() => _duration = value);
        if (widget.isMaster &&
            _loopEnabled &&
            _activeTrackId != null &&
            value.inMilliseconds > 0 &&
            value.inMilliseconds != _syncedDurationMs) {
          if (_commandPending) {
            _durationSyncPending = true;
          } else {
            _sendCommand('loop', loop: true);
          }
        }
      }),
    );
    _subscriptions.add(
      _player.onPlayerComplete.listen((_) {
        if (mounted) {
          setState(() => _position = _loopEnabled ? Duration.zero : _duration);
          if (widget.isMaster && !_loopEnabled) _sendCommand('stop');
        }
      }),
    );
    _loadLibrary();
    _syncTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _syncTicks++;
      _pollPlayback();
      if (_syncTicks % 8 == 0) _loadLibrary(quiet: true);
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _loadLibrary({bool quiet = false}) async {
    try {
      final response = await http
          .get(Uri.parse(_musicApi), headers: _authHeaders)
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200)
        throw Exception('A biblioteca respondeu ${response.statusCode}.');
      final items = (jsonDecode(response.body) as List)
          .map((item) => _MusicTrack(item as Map<String, dynamic>))
          .toList();
      if (!mounted) return;
      setState(() {
        _tracks = items;
        _loading = false;
        _error = null;
        if (_selectedTrackId == null ||
            !items.any((track) => track.id == _selectedTrackId)) {
          _selectedTrackId =
              _activeTrackId != null &&
                  items.any((track) => track.id == _activeTrackId)
              ? _activeTrackId
              : (items.isEmpty ? null : items.first.id);
        }
      });
      await _pollPlayback();
    } catch (error) {
      if (!mounted || quiet) return;
      setState(() {
        _loading = false;
        _error = 'Não foi possível carregar a biblioteca de música. Confira a conexão com a mesa.';
      });
    }
  }

  Future<void> _pollPlayback({bool force = false}) async {
    if (_polling) return;
    _polling = true;
    try {
      final response = await http
          .get(Uri.parse('$_musicApi/state'), headers: _authHeaders)
          .timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        await _applyPlayback(
          jsonDecode(response.body) as Map<String, dynamic>,
          force: force,
        );
      }
    } catch (_) {
      // Keep playing the last synchronized state through brief network hiccups.
    } finally {
      _polling = false;
    }
  }

  Future<void> _applyPlayback(
    Map<String, dynamic> state, {
    bool force = false,
  }) async {
    final trackId = state['trackId'] as String?;
    final status = state['status'] as String? ?? 'stopped';
    final revision = (state['revision'] as num?)?.toInt() ?? 0;
    final positionMs = (state['positionMs'] as num?)?.toInt() ?? 0;
    final loopEnabled = state['loop'] as bool? ?? false;
    final syncedDurationMs = (state['durationMs'] as num?)?.toInt() ?? 0;
    final loopChanged = loopEnabled != _loopEnabled;
    final changed =
        force ||
        revision != _revision ||
        trackId != _activeTrackId ||
        status != _playbackStatus ||
        loopChanged;

    if (loopChanged) {
      await _player.setReleaseMode(
        loopEnabled ? ReleaseMode.loop : ReleaseMode.release,
      );
    }

    if (mounted) {
      setState(() {
        _revision = revision;
        _activeTrackId = trackId;
        _playbackStatus = status;
        _loopEnabled = loopEnabled;
        _syncedDurationMs = syncedDurationMs;
        if (status != 'stopped' && trackId != null) _selectedTrackId = trackId;
        if (changed) _position = Duration(milliseconds: positionMs);
      });
    }

    if (status == 'stopped') {
      if (changed) {
        await _player.stop();
        _loadedTrackId = null;
      }
      return;
    }
    if (trackId == null) return;

    if (changed || _loadedTrackId != trackId) {
      await _player.setSource(UrlSource('$_musicApi/$trackId/file'));
      _loadedTrackId = trackId;
      await _player.seek(Duration(milliseconds: positionMs));
    } else if (status == 'playing') {
      final drift = (_position.inMilliseconds - positionMs).abs();
      if (drift > 1800) await _player.seek(Duration(milliseconds: positionMs));
    }

    if (!_audioEnabled) return;
    if (status == 'playing') {
      if (changed) {
        await _player.setVolume(_volume);
        await _player.resume();
      }
    } else if (status == 'paused' && changed) {
      await _player.pause();
    }
  }

  Future<void> _enableAudio() async {
    try {
      // A short silent WAV primes browser autoplay from this explicit user gesture.
      await _player.setVolume(0);
      await _player.play(BytesSource(_silentWave(), mimeType: 'audio/wav'));
      await _player.stop();
      await _player.setReleaseMode(
        _loopEnabled ? ReleaseMode.loop : ReleaseMode.release,
      );
      await _player.setVolume(_volume);
      if (mounted) setState(() => _audioEnabled = true);
      await _pollPlayback(force: true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não consegui ativar o áudio. Tente novamente.'),
          ),
        );
      }
    }
  }

  Uint8List _silentWave() {
    const dataSize = 800;
    final bytes = Uint8List(44 + dataSize);
    final header = ByteData.sublistView(bytes);
    void writeText(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        bytes[offset + i] = value.codeUnitAt(i);
      }
    }

    writeText(0, 'RIFF');
    header.setUint32(4, 36 + dataSize, Endian.little);
    writeText(8, 'WAVEfmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, 1, Endian.little);
    header.setUint32(24, 8000, Endian.little);
    header.setUint32(28, 8000, Endian.little);
    header.setUint16(32, 1, Endian.little);
    header.setUint16(34, 8, Endian.little);
    writeText(36, 'data');
    header.setUint32(40, dataSize, Endian.little);
    bytes.fillRange(44, bytes.length, 128);
    return bytes;
  }

  Future<void> _chooseAndUpload() async {
    if (!widget.isMaster || _uploading) return;
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['mp3'],
      );
      if (file == null) return;
      final fileSize = await file.length();
      if (fileSize == null || fileSize == 0)
        throw Exception('Não consegui ler o arquivo selecionado.');
      if (fileSize > 50 * 1024 * 1024)
        throw Exception('O MP3 deve ter no máximo 50 MB.');
      final bytes = await file.readAsBytes();

      setState(() {
        _uploading = true;
        _error = null;
      });
      final request =
          http.MultipartRequest('POST', Uri.parse('$_musicApi/upload'))
            ..headers['Authorization'] = 'Bearer ${widget.token}'
            ..files.add(
              http.MultipartFile.fromBytes('file', bytes, filename: file.name),
            );
      final streamed = await request.send().timeout(const Duration(minutes: 2));
      final response = await http.Response.fromStream(streamed);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400) {
        throw Exception(body['error'] ?? 'Falha ao enviar a música.');
      }
      if (!mounted) return;
      setState(() => _selectedTrackId = body['id'] as String);
      await _loadLibrary();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '“${body['name']}” foi adicionada à biblioteca da sessão.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _sendCommand(
    String action, {
    int? positionMs,
    bool? loop,
  }) async {
    if (!widget.isMaster || _commandPending) return;
    final trackId = action == 'play'
        ? _selectedTrackId
        : _activeTrackId ?? _selectedTrackId;
    if (action == 'play' && trackId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Adicione ou selecione uma música primeiro.'),
        ),
      );
      return;
    }
    setState(() => _commandPending = true);
    try {
      final response = await http.post(
        Uri.parse('$_musicApi/state'),
        headers: {
          ..._authHeaders,
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          'action': action,
          'role': 'Mestre',
          'trackId': trackId,
          'positionMs': positionMs ?? _position.inMilliseconds,
          'loop': loop ?? _loopEnabled,
          'durationMs': _duration.inMilliseconds,
        }),
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400)
        throw Exception(body['error'] ?? 'Não consegui atualizar a música.');
      await _applyPlayback(body, force: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _commandPending = false);
        if (_durationSyncPending) {
          _durationSyncPending = false;
          if (_loopEnabled && _activeTrackId != null) {
            unawaited(_sendCommand('loop', loop: true));
          }
        }
      }
    }
  }

  Future<void> _togglePlayback() async {
    final action = _playbackStatus == 'playing'
        ? 'pause'
        : _playbackStatus == 'paused' && _activeTrackId == _selectedTrackId
        ? 'resume'
        : 'play';

    // If the browser has not unlocked audio yet, the first press on Play
    // activates it and starts the selected/current track instead of pausing it.
    if (!_audioEnabled) {
      await _enableAudio();
      if (!mounted || !_audioEnabled) return;
      if (_playbackStatus == 'playing') return;
    }

    await _sendCommand(action);
  }

  Future<void> _toggleLoop() => _sendCommand('loop', loop: !_loopEnabled);

  String _timeLabel(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = value.inHours;
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  String _sizeLabel(int bytes) => bytes >= 1024 * 1024
      ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
      : '${(bytes / 1024).ceil()} KB';

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 950;
    _MusicTrack? activeTrack;
    for (final track in _tracks) {
      if (track.id == _activeTrackId) {
        activeTrack = track;
        break;
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFF101522),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.graphic_eq_rounded, color: _accent),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Central de música',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'A trilha da sessão, sincronizada para todo mundo.',
                      style: TextStyle(fontSize: 11, color: Colors.white54),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1320),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF273044)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.sync, size: 14, color: _accent),
                    SizedBox(width: 6),
                    Text(
                      'HOMEDICE SINCRONIZADO',
                      style: TextStyle(
                        fontSize: 9,
                        letterSpacing: .8,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          if (!_audioEnabled)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF24231A),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF51472D)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.volume_up_outlined,
                    color: Color(0xFFE5C77C),
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Ative o áudio neste dispositivo uma vez para ouvir a sessão.',
                      style: TextStyle(fontSize: 11, color: Colors.white70),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _enableAudio,
                    icon: const Icon(Icons.play_arrow_rounded, size: 16),
                    label: const Text('Ativar áudio'),
                    style: TextButton.styleFrom(foregroundColor: _accent),
                  ),
                ],
              ),
            ),
          if (_error != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFF492C25),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(_error!, style: const TextStyle(fontSize: 11)),
                  ),
                  IconButton(
                    onPressed: () => _loadLibrary(),
                    icon: const Icon(Icons.refresh, size: 18),
                  ),
                ],
              ),
            ),
          Expanded(
            child: compact
                ? Column(
                    children: [
                      Expanded(flex: 5, child: _nowPlayingPanel(activeTrack)),
                      const SizedBox(height: 12),
                      Expanded(flex: 5, child: _libraryPanel()),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(flex: 6, child: _nowPlayingPanel(activeTrack)),
                      const SizedBox(width: 14),
                      SizedBox(width: 340, child: _libraryPanel()),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _nowPlayingPanel(_MusicTrack? activeTrack) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'TOCANDO AGORA',
              style: TextStyle(
                fontSize: 10,
                letterSpacing: 1.2,
                color: Colors.white60,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Spacer(),
            Icon(
              Icons.circle,
              size: 7,
              color: _playbackStatus == 'playing' ? _accent : Colors.white30,
            ),
            const SizedBox(width: 6),
            Text(
              _playbackStatus == 'playing'
                  ? 'AO VIVO'
                  : _playbackStatus == 'paused'
                  ? 'PAUSADA'
                  : 'PARADA',
              style: const TextStyle(
                fontSize: 9,
                color: Colors.white60,
                letterSpacing: .7,
              ),
            ),
          ],
        ),
        const Spacer(),
        Center(
          child: Container(
            width: 126,
            height: 126,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF15213A), Color(0xFF0F1320)],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFF273044)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33212A17),
                  blurRadius: 26,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Icon(
              _playbackStatus == 'playing'
                  ? Icons.graphic_eq_rounded
                  : Icons.music_note_rounded,
              color: _accent,
              size: 58,
            ),
          ),
        ),
        const SizedBox(height: 23),
        Center(
          child: Text(
            activeTrack?.name ?? 'Escolha uma faixa',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 5),
        Center(
          child: Text(
            activeTrack == null
                ? 'Sua biblioteca está pronta para a aventura'
                : 'Trilha da sessão · ${_sizeLabel(activeTrack.sizeBytes)}',
            style: const TextStyle(fontSize: 11, color: Colors.white54),
          ),
        ),
        const SizedBox(height: 16),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: Slider(
            value: _duration.inMilliseconds <= 0
                ? 0
                : _position.inMilliseconds
                      .clamp(0, _duration.inMilliseconds)
                      .toDouble(),
            max: _duration.inMilliseconds <= 0
                ? 1
                : _duration.inMilliseconds.toDouble(),
            activeColor: _accent,
            inactiveColor: const Color(0xFF252B3A),
            onChanged: widget.isMaster && activeTrack != null
                ? (value) => setState(
                    () => _position = Duration(milliseconds: value.round()),
                  )
                : null,
            onChangeEnd: widget.isMaster && activeTrack != null
                ? (value) => _sendCommand('seek', positionMs: value.round())
                : null,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Text(
                _timeLabel(_position),
                style: const TextStyle(fontSize: 10, color: Colors.white54),
              ),
              const Spacer(),
              Text(
                _timeLabel(_duration),
                style: const TextStyle(fontSize: 10, color: Colors.white54),
              ),
            ],
          ),
        ),
        const SizedBox(height: 13),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              onPressed:
                  widget.isMaster && activeTrack != null && !_commandPending
                  ? _toggleLoop
                  : null,
              icon: Icon(
                Icons.repeat_one_rounded,
                color: _loopEnabled ? _accent : Colors.white70,
              ),
              tooltip: _loopEnabled ? 'Desativar loop' : 'Repetir faixa',
              iconSize: 22,
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed:
                  widget.isMaster && activeTrack != null && !_commandPending
                  ? () => _sendCommand('stop')
                  : null,
              icon: const Icon(Icons.stop_rounded),
              tooltip: 'Parar',
              iconSize: 24,
              color: Colors.white70,
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 58,
              height: 58,
              child: FilledButton(
                onPressed: widget.isMaster && !_commandPending
                    ? _togglePlayback
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: const Color(0xFF061018),
                  shape: const CircleBorder(),
                  padding: EdgeInsets.zero,
                ),
                child: _commandPending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _playbackStatus == 'playing'
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 32,
                      ),
              ),
            ),
            const SizedBox(width: 16),
            IconButton(
              onPressed: widget.isMaster && _tracks.isNotEmpty
                  ? () => _chooseAndUpload()
                  : null,
              icon: const Icon(Icons.queue_music_rounded),
              tooltip: 'Adicionar música',
              iconSize: 23,
              color: Colors.white70,
            ),
          ],
        ),
        const Spacer(),
        Row(
          children: [
            const Icon(
              Icons.volume_down_rounded,
              size: 18,
              color: Colors.white54,
            ),
            Expanded(
              child: Slider(
                value: _volume,
                onChanged: (value) {
                  setState(() => _volume = value);
                  _player.setVolume(value);
                },
                activeColor: Colors.white70,
                inactiveColor: const Color(0xFF252B3A),
              ),
            ),
            const Icon(
              Icons.volume_up_rounded,
              size: 18,
              color: Colors.white54,
            ),
          ],
        ),
        if (!widget.isMaster)
          const Center(
            child: Text(
              'O mestre controla a reprodução para todos.',
              style: TextStyle(fontSize: 10, color: Colors.white38),
            ),
          ),
      ],
    ),
  );

  Widget _libraryPanel() => Container(
    decoration: BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _line),
    ),
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 13),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Biblioteca da sessão',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'MP3 compartilhados com a mesa',
                      style: TextStyle(fontSize: 10, color: Colors.white54),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF151B2E),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  '${_tracks.length} FAIXAS',
                  style: const TextStyle(fontSize: 9, color: Colors.white60),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: _line),
        if (widget.isMaster)
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 12, 13, 5),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _uploading ? null : _chooseAndUpload,
                icon: _uploading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.upload_rounded, size: 17),
                label: Text(_uploading ? 'Enviando MP3…' : 'Adicionar MP3'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _accent,
                  side: const BorderSide(color: Color(0xFF273044)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
        if (!widget.isMaster)
          const Padding(
            padding: EdgeInsets.fromLTRB(13, 14, 13, 4),
            child: Row(
              children: [
                Icon(Icons.lock_outline, size: 14, color: Colors.white38),
                SizedBox(width: 7),
                Text(
                  'Apenas o mestre adiciona faixas',
                  style: TextStyle(fontSize: 10, color: Colors.white54),
                ),
              ],
            ),
          ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: _accent))
              : _tracks.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.library_music_outlined,
                          size: 33,
                          color: Colors.white30,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'A biblioteca está vazia',
                          style: TextStyle(fontSize: 12, color: Colors.white70),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          widget.isMaster
                              ? 'Envie um MP3 para a mesa ouvir junto.'
                              : 'O mestre ainda não adicionou músicas.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white38,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(10),
                  itemCount: _tracks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 5),
                  itemBuilder: (context, index) {
                    final track = _tracks[index];
                    final selected = track.id == _selectedTrackId;
                    final active =
                        track.id == _activeTrackId &&
                        _playbackStatus != 'stopped';
                    return InkWell(
                      onTap: () => setState(() => _selectedTrackId = track.id),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFF10233A)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected
                                ? const Color(0xFF2F5970)
                                : Colors.transparent,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: active
                                    ? const Color(0xFF101E32)
                                    : const Color(0xFF111522),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                active && _playbackStatus == 'playing'
                                    ? Icons.graphic_eq_rounded
                                    : Icons.music_note_rounded,
                                size: 17,
                                color: active ? _accent : Colors.white54,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    track.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: selected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _sizeLabel(track.sizeBytes),
                                    style: const TextStyle(
                                      fontSize: 9,
                                      color: Colors.white38,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (active)
                              const Icon(
                                Icons.volume_up_rounded,
                                size: 15,
                                color: _accent,
                              )
                            else if (selected)
                              const Icon(
                                Icons.check_circle,
                                size: 15,
                                color: _accent,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    ),
  );
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.roomName,
    required this.gameSystem,
    required this.isMaster,
    required this.displayName,
    required this.inviteCode,
    required this.members,
    required this.onLeave,
  });
  final String roomName, gameSystem, displayName, inviteCode;
  final bool isMaster;
  final int members;
  final VoidCallback onLeave;
  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final mobile = MediaQuery.sizeOf(context).width < 600;
    Future<void> copyInviteCode() async {
      await Clipboard.setData(ClipboardData(text: inviteCode));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Código da campanha copiado.')),
        );
      }
    }

    if (mobile) {
      return Container(
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: const BoxDecoration(
          color: _bg,
          border: Border(bottom: BorderSide(color: _line)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    roomName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    gameSystem,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10, color: Colors.white54),
                  ),
                ],
              ),
            ),
            if (isMaster)
              IconButton(
                tooltip: 'Copiar convite $inviteCode',
                onPressed: copyInviteCode,
                constraints: const BoxConstraints.tightFor(
                  width: 48,
                  height: 48,
                ),
                padding: EdgeInsets.zero,
                icon: Icon(Icons.link, color: accent),
              ),
            Tooltip(
              message: isMaster ? 'Mestre' : 'Jogador',
              child: SizedBox(
                width: 30,
                height: 36,
                child: Icon(
                  isMaster ? Icons.shield_outlined : Icons.person_outline,
                  color: accent,
                  size: 19,
                ),
              ),
            ),
            const SizedBox(width: 3),
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFF101522),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                displayName.isEmpty ? '?' : displayName[0].toUpperCase(),
                style: TextStyle(fontWeight: FontWeight.bold, color: accent),
              ),
            ),
            IconButton(
              tooltip: 'Sair da campanha',
              onPressed: onLeave,
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.logout_rounded, color: Colors.white70),
            ),
          ],
        ),
      );
    }

    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: const BoxDecoration(
        color: _bg,
        border: Border(bottom: BorderSide(color: _line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  roomName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  gameSystem,
                  style: const TextStyle(fontSize: 11, color: Colors.white54),
                ),
              ],
            ),
          ),
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF101522),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF273044)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isMaster ? Icons.shield_outlined : Icons.person_outline,
                  color: accent,
                  size: 17,
                ),
                const SizedBox(width: 7),
                Text(
                  isMaster ? 'MESTRE' : 'JOGADOR',
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: .8,
                    color: accent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          if (MediaQuery.sizeOf(context).width > 820) ...[
            const SizedBox(width: 12),
            Icon(Icons.groups_2_outlined, color: Colors.white54, size: 16),
            const SizedBox(width: 5),
            Text(
              '$members na mesa',
              style: const TextStyle(fontSize: 10, color: Colors.white54),
            ),
          ],
          const SizedBox(width: 8),
          if (isMaster)
            Tooltip(
              message: 'Copiar código de convite',
              child: OutlinedButton.icon(
                onPressed: copyInviteCode,
                icon: const Icon(Icons.link, size: 15),
                label: Text(
                  inviteCode,
                  style: const TextStyle(fontSize: 10, letterSpacing: 1.1),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: accent,
                  side: const BorderSide(color: _line),
                ),
              ),
            ),
          const SizedBox(width: 10),
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF101522),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(
              displayName.isEmpty
                  ? '?'
                  : displayName.substring(0, 1).toUpperCase(),
              style: TextStyle(fontWeight: FontWeight.bold, color: accent),
            ),
          ),
          const SizedBox(width: 7),
          IconButton(
            tooltip: 'Sair da campanha',
            onPressed: onLeave,
            icon: const Icon(
              Icons.logout_rounded,
              color: Colors.white54,
              size: 18,
            ),
          ),
        ],
      ),
    );
  }
}

typedef _CharacterMove = Future<void> Function(
  GameCharacter character,
  double x,
  double y,
  String sceneId, {
  bool? isVisible,
});

class _Board extends StatefulWidget {
  const _Board({
    required this.characters,
    required this.boardTexts,
    required this.fogReveals,
    required this.campaignFogEnabled,
    required this.campaignFogOpacity,
    required this.campaignVisionRadius,
    required this.campaignFogStartsCovered,
    required this.combatEncounter,
    required this.onMove,
    required this.onTokenDragStateChanged,
    required this.onBoardTextInteractionChanged,
    required this.onCreateBoardText,
    required this.onUpdateBoardText,
    required this.onDeleteBoardText,
    required this.onAppearanceChanged,
    required this.onUpdateHitPoints,
    required this.onEditCharacter,
    required this.onDeleteCharacter,
    required this.nowUtc,
    required this.pings,
    required this.onPing,
    required this.onRemovePing,
    required this.gridActive,
    required this.gridCellSize,
    required this.onGridSettingsChanged,
    required this.onRefreshSession,
    required this.apiBase,
    required this.campaignId,
    required this.participantId,
    required this.token,
    required this.isMaster,
    required this.displayName,
  });

  final List<GameCharacter> characters;
  final List<_BoardTextInfo> boardTexts;
  final List<FogRevealMarker> fogReveals;
  final bool? campaignFogEnabled;
  final double? campaignFogOpacity;
  final double? campaignVisionRadius;
  final bool? campaignFogStartsCovered;
  final CombatEncounterInfo? combatEncounter;
  final _CharacterMove onMove;
  final ValueChanged<String?> onTokenDragStateChanged;
  final ValueChanged<String?> onBoardTextInteractionChanged;
  final Future<void> Function(double, double) onCreateBoardText;
  final _BoardTextUpdate onUpdateBoardText;
  final Future<void> Function(String) onDeleteBoardText;
  final Future<void> Function(GameCharacter, double, double)
  onAppearanceChanged;
  final Future<void> Function(GameCharacter, int) onUpdateHitPoints;
  final Future<void> Function(GameCharacter) onEditCharacter;
  final Future<void> Function(GameCharacter) onDeleteCharacter;
  final DateTime Function() nowUtc;
  final List<_MapPingInfo> pings;
  final Future<void> Function(double, double, bool) onPing;
  final Future<void> Function(String) onRemovePing;
  final bool gridActive;
  final int gridCellSize;
  final Future<void> Function(bool, int) onGridSettingsChanged;
  final Future<void> Function() onRefreshSession;
  final String apiBase, campaignId, participantId, token;
  final String displayName;
  final bool isMaster;

  @override
  State<_Board> createState() => _BoardState();
}

enum _TokenAdjustmentMode { scale, rotation }

class _TokenAdjustment {
  _TokenAdjustment({
    required this.characterId,
    required this.mode,
    required this.centerGlobal,
    required this.startGlobal,
    required this.initialScale,
    required this.initialRotation,
    required this.currentScale,
    required this.currentRotation,
    required this.screenDiameter,
    required this.lastPointerAngle,
  });

  final String characterId;
  final _TokenAdjustmentMode mode;
  final Offset centerGlobal;
  final Offset startGlobal;
  final double initialScale;
  final double initialRotation;
  double currentScale;
  double currentRotation;
  final double screenDiameter;
  double lastPointerAngle;
  double rotationDelta = 0;
}

enum _BoardTextMenuAction { color, background, font, size, visibility, delete }

class _BoardTextResizeAdjustment {
  _BoardTextResizeAdjustment({
    required this.textId,
    required this.startGlobal,
    required this.initialFontSize,
    required this.currentMapPosition,
  }) : currentFontSize = initialFontSize;

  final String textId;
  final Offset startGlobal;
  final double initialFontSize;
  Offset currentMapPosition;
  double currentFontSize;
}

class _BoardTextWidthAdjustment {
  _BoardTextWidthAdjustment({
    required this.textId,
    required this.startGlobal,
    required this.initialWidth,
  }) : currentWidth = initialWidth;

  final String textId;
  final Offset startGlobal;
  final double initialWidth;
  double currentWidth;
}

class _BoardState extends State<_Board> {
  Timer? _mapRefreshTimer;
  Timer? _contextMenuResetTimer;
  Timer? _pingExpiryTimer;
  Timer? _pingHoverTimer;
  MapEditorProject? _publishedProject;
  MapScenarioLibrary? _scenarioLibrary;
  String? _viewAsParticipantId;
  String _lastMapFingerprint = '';
  Offset? _doubleTapPosition;
  bool _toolbeltOpen = false;
  String? _orbitalCharacterId;
  String? _hoveredCharacterId;
  String? _draggingCharacterId;
  bool _addingBoardText = false;
  String? _fogBrushMode;
  String? _fogStrokeMode;
  String _fogBrushShape = 'circle';
  double _fogBrushSize = .24;
  final List<Offset> _fogStrokePoints = [];
  Offset? _lastFogBrushPosition;
  bool _penPressed = false;
  final ValueNotifier<Offset?> _penCursorPosition = ValueNotifier(null);
  final AudioPlayer _penClickPlayer = AudioPlayer();
  Timer? _penPressTimer;
  String? _draggingBoardTextId;
  String? _resizingBoardTextId;
  String? _selectedBoardTextId;
  String? _hoveredBoardTextId;
  _BoardTextResizeAdjustment? _boardTextResizeAdjustment;
  _BoardTextWidthAdjustment? _boardTextWidthAdjustment;
  _TokenAdjustment? _tokenAdjustment;
  bool _suppressNextBrowserContextMenu = false;
  bool _tokenAppearanceNeedsSave = false;
  String? _hoveredPingId;
  int? _hoveredPingSeconds;
  double _mapZoom = 1;
  double _tokenScale = 1;
  Offset _mapOffset = Offset.zero;
  Size _mapSize = Size.zero;
  final GlobalKey _mapViewportKey = GlobalKey();
  final FocusNode _boardFocusNode = FocusNode();

  bool get _fogEnabled =>
      widget.campaignFogEnabled ?? _publishedProject?.fogEnabled ?? false;
  double get _fogOpacity =>
      widget.campaignFogOpacity ?? _publishedProject?.fogOpacity ?? .82;
  double get _fogVisionRadius =>
      widget.campaignVisionRadius ?? _publishedProject?.visionRadius ?? .16;
  bool get _fogStartsCovered {
    if (_fogEnabled && widget.campaignFogStartsCovered != null) {
      return widget.campaignFogStartsCovered!;
    }
    if (_fogEnabled && _publishedProject?.fogEnabled == true) return true;
    return _fogBrushMode == 'reveal';
  }

  int get _sceneGridCellSize =>
      _scenarioLibrary?.activeScenario?.gridCellSize ?? widget.gridCellSize;

  static final Uint8List _penClickWave = _createPenClickWave();

  static Uint8List _createPenClickWave() {
    const sampleRate = 22050;
    const sampleCount = 1700;
    final bytes = Uint8List(44 + sampleCount * 2);
    final header = ByteData.sublistView(bytes);
    void writeText(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        bytes[offset + i] = value.codeUnitAt(i);
      }
    }

    writeText(0, 'RIFF');
    header.setUint32(4, 36 + sampleCount * 2, Endian.little);
    writeText(8, 'WAVEfmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, 1, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    writeText(36, 'data');
    header.setUint32(40, sampleCount * 2, Endian.little);
    for (var i = 0; i < sampleCount; i++) {
      final seconds = i / sampleRate;
      final envelope = math.exp(-seconds * 72);
      final tone =
          math.sin(2 * math.pi * 1120 * seconds) * .62 +
          math.sin(2 * math.pi * 480 * seconds) * .38;
      header.setInt16(
        44 + i * 2,
        (tone * envelope * 10500).round(),
        Endian.little,
      );
    }
    return bytes;
  }

  void _pressPen() {
    _penPressTimer?.cancel();
    setState(() => _penPressed = true);
    _penPressTimer = Timer(const Duration(milliseconds: 115), () {
      if (mounted) setState(() => _penPressed = false);
    });
    unawaited(
      _penClickPlayer
          .play(BytesSource(_penClickWave, mimeType: 'audio/wav'))
          .catchError((_) {}),
    );
  }

  Future<void> _showCharacterHpDialog(GameCharacter character) async {
    if (!widget.isMaster) return;
    final controller = TextEditingController(text: '${character.hp}');
    final updatedHp = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final parsedHp = int.tryParse(controller.text);
          final canSave =
              parsedHp != null && parsedHp >= 0 && parsedHp <= 100000;

          void adjust(int amount) {
            final current = int.tryParse(controller.text) ?? character.hp;
            final next = (current + amount).clamp(0, 100000);
            controller.value = TextEditingValue(
              text: '$next',
              selection: TextSelection.collapsed(offset: '$next'.length),
            );
            setDialogState(() {});
          }

          Widget stepButton(String label, int amount) => OutlinedButton(
            onPressed: () => adjust(amount),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(label),
          );

          return AlertDialog(
            backgroundColor: _panel,
            title: Row(
              children: [
                const Icon(Icons.favorite_outline, color: Color(0xFFE57373)),
                const SizedBox(width: 9),
                Expanded(child: Text('Pontos de vida · ${character.name}')),
              ],
            ),
            content: SizedBox(
              width: (MediaQuery.sizeOf(context).width - 72)
                  .clamp(0, 360)
                  .toDouble(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'PV atual: ${character.hp}/${character.maxHp}',
                    style: const TextStyle(color: Colors.white60),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      stepButton('−5', -5),
                      const SizedBox(width: 5),
                      stepButton('−1', -1),
                      const SizedBox(width: 5),
                      stepButton('+1', 1),
                      const SizedBox(width: 5),
                      stepButton('+5', 5),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'PV atual',
                      isDense: true,
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  if (parsedHp == null || parsedHp > 100000)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Digite um valor entre 0 e 100.000.',
                          style: TextStyle(
                            color: Color(0xFFE58C7E),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancelar'),
              ),
              FilledButton.icon(
                onPressed: canSave
                    ? () => Navigator.pop(dialogContext, parsedHp)
                    : null,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Salvar PV'),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
    if (updatedHp != null) {
      await widget.onUpdateHitPoints(character, updatedHp);
    }
  }

  Future<void> _showSceneTokenRoster() async {
    if (!widget.isMaster) return;
    final sceneId = _currentSceneId;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: _panel,
          title: Text('Tokens · $_currentSceneName'),
          content: SizedBox(
            width: (MediaQuery.sizeOf(context).width - 72)
                .clamp(0, 420)
                .toDouble(),
            height: (MediaQuery.sizeOf(context).height * .62)
                .clamp(180, 520)
                .toDouble(),
            child: widget.characters.isEmpty
                ? const Center(
                    child: Text(
                      'Ainda não há personagens nesta campanha.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Escolha quem aparece nesta cena. Arraste os tokens visíveis para salvar a formação do cenário.',
                          style: TextStyle(
                            color: Colors.white60,
                            fontSize: 11,
                            height: 1.4,
                          ),
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          children: [
                            for (final character in widget.characters)
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                secondary: CircleAvatar(
                                  backgroundColor: character.color.withValues(
                                    alpha: .2,
                                  ),
                                  child: Icon(
                                    character.kind == 'npc'
                                        ? Icons.person_search_outlined
                                        : character.kind == 'creature'
                                        ? Icons.pest_control_rodent
                                        : Icons.person_outline,
                                    color: character.color,
                                  ),
                                ),
                                title: Text(
                                  character.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  '${character.className} · PV ${character.hp}/${character.maxHp}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 10),
                                ),
                                value: character.isVisibleInScene(sceneId),
                                onChanged: (visible) async {
                                  setState(() {
                                    character.setScenePlacement(
                                      sceneId,
                                      isVisible: visible,
                                    );
                                  });
                                  setDialogState(() {});
                                  await widget.onMove(
                                    character,
                                    character.xForScene(sceneId),
                                    character.yForScene(sceneId),
                                    sceneId,
                                    isVisible: visible,
                                  );
                                  if (dialogContext.mounted) {
                                    setDialogState(() {});
                                  }
                                },
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Fechar'),
            ),
          ],
        ),
      ),
    );
  }

  void _showCharacterSheet(GameCharacter character, {int initialTab = 0}) {
    final canEdit = widget.isMaster || character.player == widget.displayName;
    if (!character.canViewSheet) {
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: const Color(0xFF0F1320),
          title: Text(character.name),
          content: const SizedBox(
            width: 360,
            child: Text(
              'O mestre ainda não autorizou você a ver esta ficha completa.',
              style: TextStyle(color: Colors.white60),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Fechar'),
            ),
          ],
        ),
      );
      return;
    }
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .7),
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: CharacterSheetView(
                  data: CharacterSheetData(
                    name: character.name,
                    player: character.player,
                    system: character.system,
                    kindLabel: _kindLabel(character.kind),
                    className: character.className,
                    level: character.level,
                    hp: character.hp,
                    maxHp: character.maxHp,
                    fields: character.sheetFields,
                    tokenImage: character.tokenImageProvider,
                  ),
                  accent: _accent,
                  initialTab: initialTab,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1320),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _line),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (canEdit) ...[
                      FilledButton.icon(
                        key: const ValueKey('board-edit-full-character-sheet'),
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) {
                              unawaited(widget.onEditCharacter(character));
                            }
                          });
                        },
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Editar e evoluir'),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (widget.isMaster) ...[
                      OutlinedButton.icon(
                        key: const ValueKey('board-delete-character'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFFF7777),
                        ),
                        onPressed: () async {
                          Navigator.pop(dialogContext);
                          await widget.onDeleteCharacter(character);
                        },
                        icon: const Icon(Icons.delete_outline, size: 16),
                        label: const Text('Apagar ficha'),
                      ),
                      const SizedBox(width: 8),
                    ],
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Fechar'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCharacterData(GameCharacter character, {required bool inventory}) {
    _showCharacterSheet(character, initialTab: inventory ? 4 : 1);
  }

  String _kindLabel(String kind) => switch (kind) {
    'npc' => 'NPC',
    'creature' => 'Criatura',
    _ => 'Personagem',
  };

  @override
  void initState() {
    super.initState();
    unawaited(_penClickPlayer.setVolume(.38));
    if (kIsWeb)
      browser_context_menu.registerTokenContextMenuHandler(
        _consumeTokenContextMenu,
      );
    _loadMap();
    _schedulePingExpiry();
    _mapRefreshTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _loadMap(quiet: true),
    );
  }

  @override
  void didUpdateWidget(covariant _Board oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_orbitalCharacterId != null &&
        !widget.characters.any(
          (character) =>
              character.id == _orbitalCharacterId &&
              character.isVisibleInScene(_currentSceneId),
        )) {
      _orbitalCharacterId = null;
    }
    if (_selectedBoardTextId != null &&
        !widget.boardTexts.any((text) => text.id == _selectedBoardTextId)) {
      _selectedBoardTextId = null;
      _resizingBoardTextId = null;
      _boardTextResizeAdjustment = null;
      _boardTextWidthAdjustment = null;
    }
    final adjustment = _tokenAdjustment;
    if (adjustment != null && _tokenAppearanceNeedsSave) {
      for (final character in widget.characters) {
        if (character.id == adjustment.characterId) {
          character.tokenScale = adjustment.currentScale;
          character.tokenRotation = adjustment.currentRotation;
          break;
        }
      }
    }
    if (!identical(oldWidget.pings, widget.pings)) {
      if (_hoveredPingId != null &&
          !widget.pings.any((ping) => ping.id == _hoveredPingId)) {
        _cancelPingHover(rebuild: false);
      }
      _schedulePingExpiry();
    }
  }

  @override
  void dispose() {
    _stopTokenAdjustment(persist: true);
    _penPressTimer?.cancel();
    _penCursorPosition.dispose();
    unawaited(_penClickPlayer.dispose());
    _boardFocusNode.dispose();
    _contextMenuResetTimer?.cancel();
    _pingExpiryTimer?.cancel();
    _pingHoverTimer?.cancel();
    if (kIsWeb) browser_context_menu.unregisterTokenContextMenuHandler();
    _mapRefreshTimer?.cancel();
    super.dispose();
  }

  bool _consumeTokenContextMenu() {
    final shouldSuppress = _suppressNextBrowserContextMenu;
    _suppressNextBrowserContextMenu = false;
    _contextMenuResetTimer?.cancel();
    _contextMenuResetTimer = null;
    return shouldSuppress;
  }

  void _armTokenContextMenuSuppression() {
    _suppressNextBrowserContextMenu = true;
    _contextMenuResetTimer?.cancel();
    _contextMenuResetTimer = Timer(const Duration(seconds: 2), () {
      _suppressNextBrowserContextMenu = false;
      _contextMenuResetTimer = null;
    });
  }

  bool _isPingActive(_MapPingInfo ping, [DateTime? now]) {
    if (ping.isPermanent) return true;
    final expiresAt = ping.effectiveExpirationUtc;
    return expiresAt == null || expiresAt.isAfter(now ?? widget.nowUtc());
  }

  int _pingRemainingSeconds(_MapPingInfo ping) {
    final expiresAt = ping.effectiveExpirationUtc;
    if (expiresAt == null) return 0;
    final milliseconds = expiresAt.difference(widget.nowUtc()).inMilliseconds;
    return (milliseconds / 1000).ceil().clamp(0, 5).toInt();
  }

  void _schedulePingExpiry() {
    _pingExpiryTimer?.cancel();
    final now = widget.nowUtc();
    DateTime? nextExpiration;
    for (final ping in widget.pings) {
      final expiration = ping.effectiveExpirationUtc;
      if (ping.isPermanent || expiration == null || !expiration.isAfter(now))
        continue;
      if (nextExpiration == null || expiration.isBefore(nextExpiration))
        nextExpiration = expiration;
    }
    if (nextExpiration == null) return;
    _pingExpiryTimer = Timer(nextExpiration.difference(now), () {
      if (!mounted) return;
      if (_hoveredPingId != null) {
        final hovered = widget.pings.where((ping) => ping.id == _hoveredPingId);
        if (hovered.isEmpty || !_isPingActive(hovered.first)) {
          _cancelPingHover(rebuild: false);
        }
      }
      setState(() {});
      _schedulePingExpiry();
    });
  }

  void _startPingHover(_MapPingInfo ping) {
    if (ping.isPermanent || !_isPingActive(ping)) return;
    _pingHoverTimer?.cancel();
    setState(() {
      _hoveredPingId = ping.id;
      _hoveredPingSeconds = _pingRemainingSeconds(ping);
    });
    _pingHoverTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || _hoveredPingId != ping.id) return;
      final current = widget.pings.where((item) => item.id == ping.id);
      if (current.isEmpty || !_isPingActive(current.first)) {
        _cancelPingHover();
        return;
      }
      final seconds = _pingRemainingSeconds(current.first);
      if (seconds != _hoveredPingSeconds) {
        setState(() => _hoveredPingSeconds = seconds);
      }
    });
  }

  void _cancelPingHover({String? pingId, bool rebuild = true}) {
    if (pingId != null && _hoveredPingId != pingId) return;
    void clear() {
      _pingHoverTimer?.cancel();
      _pingHoverTimer = null;
      _hoveredPingId = null;
      _hoveredPingSeconds = null;
    }

    if (rebuild && mounted && _hoveredPingId != null) {
      setState(clear);
    } else {
      clear();
    }
  }

  void _startTokenAdjustment(
    GameCharacter character,
    _TokenAdjustmentMode mode,
    Offset globalPosition,
  ) {
    _stopTokenAdjustment();
    final mapContext = _mapViewportKey.currentContext;
    final mapBox = mapContext?.findRenderObject();
    if (mapBox is! RenderBox || !mapBox.hasSize) return;
    final centerLocal = Offset(
      _screenMapX(_mapSize.width, character.xForScene(_currentSceneId)),
      _screenMapY(_mapSize.height, character.yForScene(_currentSceneId)),
    );
    final centerGlobal = mapBox.localToGlobal(centerLocal);
    final pointerAngle = math.atan2(
      globalPosition.dy - centerGlobal.dy,
      globalPosition.dx - centerGlobal.dx,
    );
    _tokenAdjustment = _TokenAdjustment(
      characterId: character.id,
      mode: mode,
      centerGlobal: centerGlobal,
      startGlobal: globalPosition,
      initialScale: character.tokenScale,
      initialRotation: character.tokenRotation,
      currentScale: character.tokenScale,
      currentRotation: character.tokenRotation,
      screenDiameter: math.max(46 * _tokenScale * character.tokenScale, 28.0),
      lastPointerAngle: pointerAngle,
    );
    _tokenAppearanceNeedsSave = false;
  }

  void _updateTokenAdjustment(Offset globalPosition) {
    final adjustment = _tokenAdjustment;
    if (adjustment == null || !mounted) return;
    GameCharacter? character;
    for (final candidate in widget.characters) {
      if (candidate.id == adjustment.characterId) {
        character = candidate;
        break;
      }
    }
    if (character == null) return;

    double? scale;
    double? rotation;
    if (adjustment.mode == _TokenAdjustmentMode.scale) {
      scale = BoardViewport.scaleFromRadialDrag(
        initialScale: adjustment.initialScale,
        startPosition: adjustment.startGlobal,
        currentPosition: globalPosition,
        center: adjustment.centerGlobal,
        screenDiameter: adjustment.screenDiameter,
      );
    } else {
      final pointerAngle = math.atan2(
        globalPosition.dy - adjustment.centerGlobal.dy,
        globalPosition.dx - adjustment.centerGlobal.dx,
      );
      final deltaAngle = BoardViewport.shortestAngularDelta(
        adjustment.lastPointerAngle,
        pointerAngle,
      );
      adjustment.rotationDelta += deltaAngle;
      adjustment.lastPointerAngle = pointerAngle;
      rotation = BoardViewport.rotationDegreesFromDrag(
        adjustment.initialRotation,
        adjustment.rotationDelta,
      );
    }

    if ((scale == null || scale == character.tokenScale) &&
        (rotation == null || rotation == character.tokenRotation))
      return;
    setState(() {
      if (scale != null) character!.tokenScale = scale;
      if (rotation != null) character!.tokenRotation = rotation;
    });
    adjustment.currentScale = scale ?? character.tokenScale;
    adjustment.currentRotation = rotation ?? character.tokenRotation;
    _tokenAppearanceNeedsSave = true;
  }

  void _stopTokenAdjustment({bool persist = true}) {
    final adjustment = _tokenAdjustment;
    _tokenAdjustment = null;
    if (!persist || adjustment == null || !_tokenAppearanceNeedsSave) {
      _tokenAppearanceNeedsSave = false;
      return;
    }
    for (final character in widget.characters) {
      if (character.id == adjustment.characterId) {
        character.tokenScale = adjustment.currentScale;
        character.tokenRotation = adjustment.currentRotation;
        unawaited(
          widget.onAppearanceChanged(
            character,
            character.tokenScale,
            character.tokenRotation,
          ),
        );
        break;
      }
    }
    _tokenAppearanceNeedsSave = false;
  }

  Future<void> _loadMap({bool quiet = false}) async {
    try {
      final scenariosUri = Uri.parse(
        '${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/scenarios',
      );
      final scenariosRequestUri =
          widget.isMaster && _viewAsParticipantId != null
          ? scenariosUri.replace(
              queryParameters: {'viewAs': _viewAsParticipantId!},
            )
          : scenariosUri;
      final responses = await Future.wait([
        http.get(
          Uri.parse(
            '${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/published',
          ),
          headers: {'Authorization': 'Bearer ${widget.token}'},
        ),
        http.get(
          scenariosRequestUri,
          headers: {'Authorization': 'Bearer ${widget.token}'},
        ),
      ]);
      final projectResponse = responses[0];
      final scenariosResponse = responses[1];
      final decodedProject =
          projectResponse.statusCode == 200 &&
              projectResponse.body.trim().isNotEmpty
          ? jsonDecode(projectResponse.body)
          : null;
      final project = decodedProject is Map<String, dynamic>
          ? MapEditorProject.fromJson(decodedProject)
          : null;
      if (scenariosResponse.statusCode != 200) {
        throw Exception('Não consegui carregar a biblioteca de cenários.');
      }
      final scenarioLibrary = MapScenarioLibrary.fromJson(
        jsonDecode(scenariosResponse.body) as Map<String, dynamic>,
      );
      final nextSceneId = scenarioLibrary.activeScenarioId != null
          ? 'scenario:${scenarioLibrary.activeScenarioId}'
          : project != null
          ? 'project:${project.id}'
          : 'default';
      final fingerprint =
          '${projectResponse.body}|${scenariosResponse.body}|$_viewAsParticipantId';
      if (!mounted || fingerprint == _lastMapFingerprint) return;
      _lastMapFingerprint = fingerprint;
      setState(() {
        if (_currentSceneId != nextSceneId) {
          _mapZoom = 1;
          _mapOffset = Offset.zero;
          _orbitalCharacterId = null;
        }
        _publishedProject = project;
        _scenarioLibrary = scenarioLibrary;
      });
    } catch (_) {
      if (!quiet && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não consegui carregar o mapa compartilhado.'),
          ),
        );
      }
    }
  }

  Future<void> _interactWithMapElement(MapEditorElement element) async {
    String? action;
    if (element.kind == 'door') action = 'toggle-door';
    if (element.kind == 'light' && widget.isMaster) action = 'toggle-light';
    if (action == null) return;
    try {
      final response = await http.post(
        Uri.parse(
          '${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/published/elements/${element.id}/interact',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          'role': widget.isMaster ? 'Mestre' : 'Jogador',
          'action': action,
        }),
      );
      final body = jsonDecode(response.body);
      if (response.statusCode >= 400) {
        final message = body is Map ? body['error'] as String? : null;
        throw Exception(message ?? 'Não consegui atualizar o objeto do mapa.');
      }
      if (mounted && body is Map<String, dynamic>) {
        setState(() => _publishedProject = MapEditorProject.fromJson(body));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Widget _sessionMapElement(
    MapEditorElement element,
    double width,
    double height,
  ) {
    final diameter = (element.kind == 'tile' ? 64 : 58) * element.scale;
    final worldWidth =
        _publishedProject?.worldWidth ?? MapEditorProject.defaultWorldWidth;
    final worldHeight =
        _publishedProject?.worldHeight ?? MapEditorProject.defaultWorldHeight;
    final mapPoint = MapEditorCoordinateTransform(
      worldWidth: worldWidth,
      worldHeight: worldHeight,
      canvasSize: Size(width, height),
    ).worldToCanvas(Offset(element.x, element.y));
    final isImageAsset =
        (element.kind == 'asset' || element.kind == 'tile') &&
        element.assetId != null;
    if ((element.kind == 'tile' || element.kind == 'asset') &&
        isBuiltinAsset(element.assetId)) {
      return Positioned(
        left: mapPoint.dx - diameter / 2,
        top: mapPoint.dy - diameter / 2,
        child: IgnorePointer(
          child: Transform.rotate(
            angle: element.rotation * 3.141592653589793 / 180,
            child: MapBuiltinVisual(
              assetId: element.assetId!,
              size: diameter,
              tile: element.kind == 'tile',
            ),
          ),
        ),
      );
    }
    Widget content;
    if ((element.kind == 'asset' || element.kind == 'tile') &&
        element.assetId != null) {
      content = element.assetId!.startsWith('builtin:')
          ? Image.asset(
              _mapEditorBuiltinAssetPath(element.assetId!),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.none,
              errorBuilder: (context, error, stackTrace) => const Icon(
                Icons.broken_image_outlined,
                color: Colors.white54,
              ),
            )
          : Image.network(
              '${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/assets/${element.assetId}',
              headers: {'Authorization': 'Bearer ${widget.token}'},
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => const Icon(
                Icons.broken_image_outlined,
                color: Colors.white54,
              ),
            );
    } else if (element.kind == 'door') {
      content = AnimatedRotation(
        turns: element.isOpen ? .22 : 0,
        duration: const Duration(milliseconds: 350),
        child: const Icon(
          Icons.door_front_door,
          color: Color(0xFFD2AF76),
          size: 38,
        ),
      );
    } else if (element.kind == 'light') {
      content = Icon(
        Icons.lightbulb,
        color: element.isOn ? _accent : Colors.white38,
        size: 37,
      );
    } else if (element.kind == 'furniture') {
      final icon = switch (element.name.toLowerCase()) {
        'cadeira' => Icons.chair_outlined,
        'cama' => Icons.bed_outlined,
        'estante' => Icons.inventory_2_outlined,
        'baú' => Icons.all_inbox_outlined,
        _ => Icons.table_restaurant_outlined,
      };
      content = Icon(icon, color: const Color(0xFFC7AE86), size: 36);
    } else {
      content = Icon(
        element.kind == 'tree' ? Icons.park : Icons.house,
        color: element.kind == 'tree'
            ? const Color(0xFF83A973)
            : const Color(0xFFB9A98B),
        size: 38,
      );
    }

    return Positioned(
      left: mapPoint.dx - diameter / 2,
      top: mapPoint.dy - diameter / 2,
      child: GestureDetector(
        onTap: element.kind == 'door' || element.kind == 'light'
            ? () => _interactWithMapElement(element)
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: diameter,
          height: diameter,
          padding: EdgeInsets.all(isImageAsset ? 0 : 5),
          decoration: isImageAsset
              ? const BoxDecoration()
              : BoxDecoration(
                  color: const Color(0xAA171A16),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: element.isOn ? _accent : Colors.white24,
                  ),
                  boxShadow: element.kind == 'light' && element.isOn
                      ? [
                          BoxShadow(
                            color: _accent.withValues(alpha: .7),
                            blurRadius: 28,
                            spreadRadius: 7,
                          ),
                        ]
                      : const [],
                ),
          child: Transform.rotate(
            angle: element.rotation * 3.141592653589793 / 180,
            child: content,
          ),
        ),
      ),
    );
  }

  String _mapEditorBuiltinAssetPath(String assetId) {
    final name = assetId.substring('builtin:'.length);
    return name.startsWith('props/')
        ? 'assets/map_props/${name.substring('props/'.length)}'
        : 'assets/map_tiles/$name';
  }

  Widget _sessionLightGlow(
    MapEditorElement element,
    double width,
    double height,
  ) {
    final diameter = (width < height ? width : height) * 1.2 * element.scale;
    final worldWidth =
        _publishedProject?.worldWidth ?? MapEditorProject.defaultWorldWidth;
    final worldHeight =
        _publishedProject?.worldHeight ?? MapEditorProject.defaultWorldHeight;
    final mapPoint = MapEditorCoordinateTransform(
      worldWidth: worldWidth,
      worldHeight: worldHeight,
      canvasSize: Size(width, height),
    ).worldToCanvas(Offset(element.x, element.y));
    return Positioned(
      left: mapPoint.dx - diameter / 2,
      top: mapPoint.dy - diameter / 2,
      child: IgnorePointer(
        child: Container(
          width: diameter,
          height: diameter,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                Color(0x55FFE8A0),
                Color(0x22FFE8A0),
                Colors.transparent,
              ],
              stops: [0, .48, 1],
            ),
          ),
        ),
      ),
    );
  }

  (int columns, int rows) get _currentGridResolution => (
    math.max(1, (_mapSize.width / _sceneGridCellSize).ceil()),
    math.max(1, (_mapSize.height / _sceneGridCellSize).ceil()),
  );

  Future<void> _openGridSettings() async {
    if (!widget.isMaster) return;
    final (columns, rows) = _currentGridResolution;
    final cellSize = await showDialog<int>(
      context: context,
      builder: (_) => _GridResolutionDialog(
        currentCellSize: _sceneGridCellSize,
        columns: columns,
        rows: rows,
      ),
    );
    if (cellSize != null) {
      await widget.onGridSettingsChanged(widget.gridActive, cellSize);
    }
  }

  Future<void> _openScenarioLibrary() async {
    final participants = widget.isMaster
        ? await _loadCampaignParticipants()
        : <CampaignParticipant>[];
    if (!mounted) return;
    final (columns, rows) = _currentGridResolution;
    await showDialog<void>(
      context: context,
      builder: (_) => ScenarioLibraryDialog(
        library:
            _scenarioLibrary ??
            const MapScenarioLibrary(scenarios: [], activeScenarioId: null),
        assetBase:
            '${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/assets',
        assetHeaders: {'Authorization': 'Bearer ${widget.token}'},
        isMaster: widget.isMaster,
        currentCellSize: _sceneGridCellSize,
        columns: columns,
        rows: rows,
        participants: participants,
        characters: widget.characters,
        initialParticipantId: _viewAsParticipantId,
        onImport: _importScenario,
        onUse: _useScenario,
        onViewAsChanged: _changeSceneViewer,
        onDelete: _deleteScenario,
      ),
    );
  }

  Future<void> _selectSceneViewer() async {
    if (!widget.isMaster) return;
    final participants = await _loadCampaignParticipants();
    if (!mounted) return;
    var selectedValue = _viewAsParticipantId ?? 'all';
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: _panel,
          title: const Text('Visualizar mapa como'),
          content: SizedBox(
            width: math.min(MediaQuery.sizeOf(context).width - 72, 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Isso muda somente a visualização do mestre. Cada jogador continua vendo o mapa atribuído a ele.',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: selectedValue,
                  decoration: const InputDecoration(labelText: 'Jogador'),
                  items: [
                    const DropdownMenuItem(
                      value: 'all',
                      child: Text('Mapa padrão da campanha'),
                    ),
                    for (final participant in participants)
                      DropdownMenuItem(
                        value: participant.id,
                        child: Text(
                          participant.displayName,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => selectedValue = value);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, selectedValue),
              child: const Text('Visualizar'),
            ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    await _changeSceneViewer(selected == 'all' ? null : selected);
  }

  Future<List<CampaignParticipant>> _loadCampaignParticipants() async {
    if (!widget.isMaster) return [];
    try {
      final response = await http.get(
        Uri.parse(
          '${widget.apiBase}/campaigns/${widget.campaignId}/participants',
        ),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      );
      if (response.statusCode != 200) {
        throw Exception('Não consegui carregar os jogadores da campanha.');
      }
      return (jsonDecode(response.body) as List)
          .map(
            (item) => CampaignParticipant.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .where(
            (participant) =>
                participant.role == 'Jogador' &&
                participant.id != widget.participantId,
          )
          .toList();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
      return [];
    }
  }

  Future<String?> _changeSceneViewer(String? participantId) async {
    if (!widget.isMaster) return null;
    setState(() => _viewAsParticipantId = participantId);
    await _loadMap(quiet: true);
    return _scenarioLibrary?.activeScenarioId;
  }

  Future<MapScenario?> _importScenario() async {
    if (!widget.isMaster) return null;
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'gif'],
      );
      if (file == null) return null;
      final imageBytes = await file.readAsBytes();
      if (imageBytes.isEmpty) {
        throw Exception('A imagem do cenário está vazia.');
      }
      if (imageBytes.length > 20 * 1024 * 1024) {
        throw Exception('O cenário deve ter até 20 MB.');
      }

      final extensionIndex = file.name.lastIndexOf('.');
      final defaultName = extensionIndex > 0
          ? file.name.substring(0, extensionIndex)
          : file.name;
      final (columns, rows) = _currentGridResolution;
      final details = await showDialog<_ScenarioImportDetails>(
        context: context,
        builder: (_) => _ScenarioImportDialog(
          initialName: defaultName,
          currentCellSize: _sceneGridCellSize,
          columns: columns,
          rows: rows,
        ),
      );
      if (details == null) return null;

      final request =
          http.MultipartRequest(
              'POST',
              Uri.parse(
                '${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/scenarios',
              ),
            )
            ..headers['Authorization'] = 'Bearer ${widget.token}'
            ..fields['role'] = 'Mestre'
            ..fields['name'] = details.name
            ..fields['gridCellSize'] = '${details.gridCellSize}'
            ..files.add(
              http.MultipartFile.fromBytes(
                'file',
                imageBytes,
                filename: file.name,
              ),
            );
      final response = await http.Response.fromStream(
        await request.send().timeout(const Duration(minutes: 2)),
      );
      final body = jsonDecode(response.body);
      if (response.statusCode >= 400) {
        final message = body is Map ? body['error'] as String? : null;
        throw Exception(message ?? 'Não consegui importar o cenário.');
      }
      return MapScenario.fromJson(body as Map<String, dynamic>);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
      return null;
    }
  }

  Future<bool> _useScenario(
    MapScenario scenario,
    ScenarioAssignmentSelection selection,
  ) async {
    if (!widget.isMaster) return false;
    try {
      final allPlayers = selection.allPlayers;
      final response = await http.post(
        Uri.parse(
          '${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/scenarios/${scenario.id}/${allPlayers ? 'use' : 'assign'}',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode(
          allPlayers
              ? {'role': 'Mestre'}
              : {'participantIds': selection.participantIds},
        ),
      );
      final body = jsonDecode(response.body);
      if (response.statusCode >= 400) {
        final message = body is Map ? body['error'] as String? : null;
        throw Exception(message ?? 'Não consegui selecionar o cenário.');
      }

      final sceneId = 'scenario:${scenario.id}';
      final characters = [...widget.characters];
      await widget.onRefreshSession();
      for (final character in characters) {
        final shouldBeVisible = selection.characterIds.contains(character.id);
        if (character.isVisibleInScene(sceneId) == shouldBeVisible) continue;
        await widget.onMove(
          character,
          character.xForScene(sceneId),
          character.yForScene(sceneId),
          sceneId,
          isVisible: shouldBeVisible,
        );
      }

      final viewerId = allPlayers ? null : selection.participantIds.first;
      setState(() {
        _viewAsParticipantId = viewerId;
        _mapZoom = 1;
        _mapOffset = Offset.zero;
      });
      await _loadMap(quiet: true);
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
      return false;
    }
  }

  Future<void> _deleteScenario(String id) async {
    if (!widget.isMaster) return;
    try {
      final response = await http.delete(
        Uri.parse(
          '${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/scenarios/$id',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({'role': 'Mestre'}),
      );
      if (response.statusCode >= 400) {
        final body = jsonDecode(response.body);
        final message = body is Map ? body['error'] as String? : null;
        throw Exception(message ?? 'Não consegui excluir o cenário.');
      }
      await _loadMap(quiet: true);
      await widget.onRefreshSession();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Offset _clampMapOffset(Offset value, Size size, double zoom) {
    return BoardViewport.clampOffset(value, size, zoom);
  }

  void _changeMapZoom(double value) {
    setState(() {
      _mapZoom = BoardViewport.clampZoom(value);
      _mapOffset = _clampMapOffset(_mapOffset, _mapSize, _mapZoom);
    });
  }

  void _changeMapZoomAt(double value, Offset focalPoint) {
    final nextZoom = BoardViewport.clampZoom(value);
    if (nextZoom == _mapZoom) return;

    final center = Offset(_mapSize.width / 2, _mapSize.height / 2);
    final focalOffset = focalPoint - center;
    final mapOffsetAtFocalPoint = (focalOffset - _mapOffset) / _mapZoom;

    setState(() {
      _mapZoom = nextZoom;
      _mapOffset = _clampMapOffset(
        focalOffset - mapOffsetAtFocalPoint * nextZoom,
        _mapSize,
        nextZoom,
      );
    });
  }

  void _panMap(Offset delta) {
    setState(() {
      _mapOffset = BoardViewport.pan(_mapOffset, delta, _mapSize, _mapZoom);
    });
  }

  void _placeMapPing(Offset position) {
    if (_mapSize.width == 0 || _mapSize.height == 0) return;

    final mapX =
        (_mapSize.width / 2 +
            (position.dx - _mapOffset.dx - _mapSize.width / 2) / _mapZoom) /
        _mapSize.width;
    final mapY =
        (_mapSize.height / 2 +
            (position.dy - _mapOffset.dy - _mapSize.height / 2) / _mapZoom) /
        _mapSize.height;
    unawaited(
      widget.onPing(
        mapX.clamp(0, 1).toDouble() * 100,
        mapY.clamp(0, 1).toDouble() * 100,
        HardwareKeyboard.instance.isShiftPressed,
      ),
    );
  }

  Offset _pingScreenPosition(_MapPingInfo ping, double width, double height) =>
      Offset(_screenMapX(width, ping.x), _screenMapY(height, ping.y));

  bool _isPingVisible(Offset position, double width, double height) =>
      position.dx >= 0 &&
      position.dx <= width &&
      position.dy >= 0 &&
      position.dy <= height;

  Offset _pingEdgePosition(Offset target, double width, double height) {
    final center = Offset(width / 2, height / 2);
    final direction = target - center;
    final halfWidth = math.max(0.0, width / 2 - 30);
    final halfHeight = math.max(0.0, height / 2 - 30);
    final scaleX = direction.dx.abs() < .001
        ? double.infinity
        : halfWidth / direction.dx.abs();
    final scaleY = direction.dy.abs() < .001
        ? double.infinity
        : halfHeight / direction.dy.abs();
    final scale = math
        .min(math.min(scaleX, scaleY), 1.0)
        .clamp(0.0, 1.0)
        .toDouble();
    return center + direction * scale;
  }

  double _edgePingSize(Offset target, double width, double height) {
    final center = Offset(width / 2, height / 2);
    final diagonal = Offset(width, height).distance;
    final distanceScale = ((target - center).distance / math.max(diagonal, 1))
        .clamp(0.0, 1.0)
        .toDouble();
    return 38 + distanceScale * 20;
  }

  _MapPingInfo? _pingAt(Offset position, double width, double height) {
    for (final ping in widget.pings.reversed) {
      if (!_isPingActive(ping)) continue;
      final target = _pingScreenPosition(ping, width, height);
      final isVisible = _isPingVisible(target, width, height);
      final displayPosition = isVisible
          ? target
          : _pingEdgePosition(target, width, height);
      final markerSize = isVisible
          ? 34.0
          : _edgePingSize(target, width, height);
      if ((displayPosition - position).distance <= markerSize / 2 + 8) {
        return ping;
      }
    }
    return null;
  }

  bool _isTokenAt(Offset position, double width, double height) =>
      widget.characters.any((character) {
        if (!character.isVisibleInScene(_currentSceneId)) return false;
        final center = Offset(
          _screenMapX(width, character.xForScene(_currentSceneId)),
          _screenMapY(height, character.yForScene(_currentSceneId)),
        );
        final scale = _tokenScale * character.tokenScale;
        return BoardViewport.isWithinTokenBounds(position, center, scale);
      });

  Widget _buildPingMarker(_MapPingInfo ping, double width, double height) {
    if (!_isPingActive(ping)) {
      return const Positioned(left: 0, top: 0, child: SizedBox.shrink());
    }
    final target = _pingScreenPosition(ping, width, height);
    final isVisible = _isPingVisible(target, width, height);
    final color = ping.isPermanent ? const Color(0xFFFFC857) : _accent;
    final description = ping.isPermanent
        ? '${ping.characterName} · ping permanente'
        : '${ping.characterName} · ping';
    const visibleSize = 34.0;
    final edgePosition = isVisible
        ? target
        : _pingEdgePosition(target, width, height);
    final size = isVisible ? visibleSize : _edgePingSize(target, width, height);
    final center = isVisible
        ? Offset(target.dx, target.dy - size / 2 + 3)
        : edgePosition;
    final left = (center.dx - size / 2)
        .clamp(0.0, math.max(0.0, width - size))
        .toDouble();
    final top = (center.dy - size / 2)
        .clamp(0.0, math.max(0.0, height - size))
        .toDouble();
    const labelWidth = 190.0;
    const labelHeight = 25.0;
    final labelLeft = (center.dx - labelWidth / 2)
        .clamp(4.0, math.max(4.0, width - labelWidth - 4))
        .toDouble();
    final labelTop =
        (center.dy > labelHeight + size / 2 + 8
                ? center.dy - size / 2 - labelHeight - 4
                : center.dy + size / 2 + 4)
            .clamp(4.0, math.max(4.0, height - labelHeight - 4))
            .toDouble();
    Widget marker = Icon(
      isVisible ? Icons.location_on_rounded : Icons.navigation_rounded,
      size: size,
      color: color,
    );
    if (ping.isPermanent) marker = Tooltip(message: description, child: marker);
    if (!isVisible) {
      final direction = target - Offset(width / 2, height / 2);
      marker = Transform.rotate(
        angle: math.atan2(direction.dy, direction.dx) + math.pi / 2,
        child: marker,
      );
    }
    return Positioned(
      left: left,
      top: top,
      child: MouseRegion(
        onEnter: ping.isPermanent ? null : (_) => _startPingHover(ping),
        onExit: ping.isPermanent
            ? null
            : (_) => _cancelPingHover(pingId: ping.id),
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: Center(child: marker)),
              if (!ping.isPermanent &&
                  _hoveredPingId == ping.id &&
                  _isPingActive(ping))
                Positioned(
                  left: labelLeft - left,
                  top: labelTop - top,
                  width: labelWidth,
                  height: labelHeight,
                  child: IgnorePointer(
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xF0191C18),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: _line),
                        boxShadow: const [
                          BoxShadow(color: Colors.black54, blurRadius: 8),
                        ],
                      ),
                      child: Text(
                        '${ping.characterName} • Ping • ${_hoveredPingSeconds ?? _pingRemainingSeconds(ping)}s',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  double _screenMapX(double width, double percent) =>
      width / 2 +
      (width * percent / 100 - width / 2) * _mapZoom +
      _mapOffset.dx;

  double _screenMapY(double height, double percent) =>
      height / 2 +
      (height * percent / 100 - height / 2) * _mapZoom +
      _mapOffset.dy;

  String get _currentSceneId {
    final scenarioId = _scenarioLibrary?.activeScenarioId;
    if (scenarioId != null) return 'scenario:$scenarioId';
    final projectId = _publishedProject?.id;
    if (projectId != null) return 'project:$projectId';
    return 'default';
  }

  String get _currentSceneName =>
      _scenarioLibrary?.activeScenario?.name ??
      _publishedProject?.name ??
      'Mapa padrão';

  Offset _orbitMenuCenter(
    GameCharacter character,
    double width,
    double height,
  ) {
    return Offset(
      _screenMapX(width, character.xForScene(_currentSceneId)),
      _screenMapY(height, character.yForScene(_currentSceneId)),
    );
  }

  double _tokenScreenRadius(GameCharacter character) =>
      23 * _tokenScale * character.tokenScale;

  bool _isInsideOrbitMenu(
    Offset position,
    GameCharacter character,
    double width,
    double height,
  ) {
    final menuRadius = math.max(68.0, _tokenScreenRadius(character) + 50);
    return (position - _orbitMenuCenter(character, width, height)).distance <=
        menuRadius + 32;
  }

  Widget _orbitButton({
    required IconData icon,
    required String tooltip,
    required double size,
    required VoidCallback onTap,
    bool prominent = false,
  }) => Tooltip(
    message: tooltip,
    child: Material(
      color: prominent ? const Color(0xFF101522) : const Color(0xFF070A11),
      shape: const CircleBorder(),
      elevation: 8,
      shadowColor: Colors.black87,
      child: InkWell(
        customBorder: const CircleBorder(),
        hoverColor: _accent.withValues(alpha: .24),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            size: prominent ? 20 : 17,
            color: prominent ? _accent : Colors.white70,
          ),
        ),
      ),
    ),
  );

  Widget _orbitDragButton({
    required GameCharacter character,
    required IconData icon,
    required String label,
    required _TokenAdjustmentMode mode,
  }) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onPanDown: (details) =>
        _startTokenAdjustment(character, mode, details.globalPosition),
    onPanUpdate: (details) => _updateTokenAdjustment(details.globalPosition),
    onPanEnd: (_) => _stopTokenAdjustment(),
    onPanCancel: () => _stopTokenAdjustment(),
    child: _orbitButton(
      icon: icon,
      tooltip: 'Arraste segurando para $label',
      size: 34,
      onTap: _stopTokenAdjustment,
    ),
  );

  Widget _buildTokenOrbitMenu(
    GameCharacter character,
    double width,
    double height,
  ) {
    final tokenRadius = _tokenScreenRadius(character);
    final infoRadius = math.max(52.0, tokenRadius + 23);
    final center = _orbitMenuCenter(character, width, height);
    final adjustment = _tokenAdjustment;
    final rotationAngle =
        adjustment?.characterId == character.id &&
            adjustment?.mode == _TokenAdjustmentMode.rotation
        ? adjustment!.lastPointerAngle
        : -math.pi / 2;
    Widget place(
      double angle,
      double size,
      IconData icon,
      String tooltip,
      VoidCallback action, {
      bool prominent = false,
      double? orbitRadius,
    }) {
      final ring = orbitRadius ?? infoRadius;
      final point =
          center + Offset(math.cos(angle) * ring, math.sin(angle) * ring);
      final x = point.dx
          .clamp(size / 2, math.max(size / 2, width - size / 2))
          .toDouble();
      final y = point.dy
          .clamp(size / 2, math.max(size / 2, height - size / 2))
          .toDouble();
      return Positioned(
        left: x - size / 2,
        top: y - size / 2,
        child: _orbitButton(
          icon: icon,
          tooltip: tooltip,
          size: size,
          prominent: prominent,
          onTap: action,
        ),
      );
    }

    Widget placeDrag(
      double angle,
      IconData icon,
      String label,
      _TokenAdjustmentMode mode,
    ) {
      const size = 34.0;
      final orbitRadius = tokenRadius + size / 2 - 4;
      final point =
          center +
          Offset(math.cos(angle) * orbitRadius, math.sin(angle) * orbitRadius);
      final x = point.dx
          .clamp(size / 2, math.max(size / 2, width - size / 2))
          .toDouble();
      final y = point.dy
          .clamp(size / 2, math.max(size / 2, height - size / 2))
          .toDouble();
      return Positioned(
        left: x - size / 2,
        top: y - size / 2,
        child: _orbitDragButton(
          character: character,
          icon: icon,
          label: label,
          mode: mode,
        ),
      );
    }

    void closeThen(VoidCallback action) {
      setState(() => _orbitalCharacterId = null);
      action();
    }

    return Positioned.fill(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          place(
            2.35,
            42,
            Icons.badge_outlined,
            'Abrir ficha completa',
            () => closeThen(() => _showCharacterSheet(character)),
            prominent: true,
          ),
          place(
            math.pi / 2,
            42,
            Icons.accessibility_new,
            'Ver status do personagem',
            () => closeThen(
              () => _showCharacterData(character, inventory: false),
            ),
            prominent: true,
          ),
          place(
            .79,
            42,
            Icons.backpack_outlined,
            'Abrir inventário e recursos',
            () =>
                closeThen(() => _showCharacterData(character, inventory: true)),
            prominent: true,
          ),
          if (widget.isMaster)
            place(
              3.93,
              42,
              Icons.favorite_outline,
              'Ajustar pontos de vida',
              () => closeThen(() => _showCharacterHpDialog(character)),
              prominent: true,
            ),
          placeDrag(
            rotationAngle,
            Icons.rotate_right_rounded,
            'rotacionar o token',
            _TokenAdjustmentMode.rotation,
          ),
          placeDrag(
            0,
            Icons.open_in_full_rounded,
            'ajustar a escala do token',
            _TokenAdjustmentMode.scale,
          ),
        ],
      ),
    );
  }

  bool _canManageBoardText(_BoardTextInfo text) =>
      widget.isMaster || text.authorId == widget.participantId;

  double _boardTextWidth(_BoardTextInfo text) =>
      _boardTextWidthAdjustment?.textId == text.id
      ? _boardTextWidthAdjustment!.currentWidth
      : text.width;

  double _boardTextFontSize(_BoardTextInfo text) =>
      _boardTextResizeAdjustment?.textId == text.id
      ? _boardTextResizeAdjustment!.currentFontSize
      : text.fontSize;

  Color _boardTextColor(String value) {
    try {
      return Color(int.parse(value.replaceFirst('#', '0xFF')));
    } catch (_) {
      return Colors.white;
    }
  }

  String _boardTextColorHex(Color value) =>
      '#${(value.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  Color _boardTextBackground(String value) {
    if (value == 'transparent') return Colors.transparent;
    final hex = value.replaceFirst('#', '');
    final parsed = int.tryParse(hex, radix: 16);
    if (parsed == null) return Colors.transparent;
    return Color(hex.length == 6 ? 0xFF000000 | parsed : parsed);
  }

  String _boardTextBackgroundHex(Color value) =>
      '#${value.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';

  double _mapPercentX(double width, double screenX) =>
      (((screenX - _mapOffset.dx - width / 2) / _mapZoom + width / 2) /
              width *
              100)
          .clamp(0, 100)
          .toDouble();

  double _mapPercentY(double height, double screenY) =>
      (((screenY - _mapOffset.dy - height / 2) / _mapZoom + height / 2) /
              height *
              100)
          .clamp(0, 100)
          .toDouble();

  void _placeBoardText(Offset position, double width, double height) {
    unawaited(
      widget.onCreateBoardText(
        _mapPercentX(width, position.dx),
        _mapPercentY(height, position.dy),
      ),
    );
  }

  bool _isBoardTextAt(Offset position, double width, double height) =>
      _boardTextAt(position, width, height) != null;

  _BoardTextInfo? _boardTextAt(Offset position, double width, double height) {
    for (final text in widget.boardTexts.reversed) {
      final resizing = _resizingBoardTextId == text.id;
      final showWrapHandle =
          !resizing &&
          _canManageBoardText(text) &&
          (_selectedBoardTextId == text.id || _hoveredBoardTextId == text.id);
      final left = _screenMapX(width, text.x) - (resizing ? 84 : 0);
      final top = _screenMapY(height, text.y);
      final textWidth = _boardTextWidth(text);
      final boxWidth =
          textWidth + (resizing ? 84 : 0) + (showWrapHandle ? 12 : 0);
      final fontSize = _boardTextFontSize(text);
      final lines = math.max(
        text.content.split('\n').length,
        (text.content.length * fontSize * .56 / math.max(textWidth - 8, 1))
            .ceil(),
      );
      final boxHeight = lines * fontSize * 1.25 + 8;
      if (position.dx >= left - 4 &&
          position.dx <= left + boxWidth + 24 &&
          position.dy >= top - 4 &&
          position.dy <= top + boxHeight + 4) {
        return text;
      }
    }
    return null;
  }

  Future<void> _editBoardText(_BoardTextInfo text) async {
    if (!_canManageBoardText(text)) return;
    final controller = TextEditingController(text: text.content);
    final content = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('Editar texto'),
        content: SizedBox(
          width: 420,
          child: TextField(
            controller: controller,
            autofocus: true,
            minLines: 1,
            maxLines: 6,
            decoration: const InputDecoration(
              hintText: 'Escreva o texto do tabuleiro',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (content != null && content.trim().isNotEmpty) {
      await widget.onUpdateBoardText(text.id, content: content.trim());
    }
  }

  Future<void> _showBoardTextColorPalette(_BoardTextInfo text) async {
    var selected = _boardTextColor(text.color);
    var hsv = HSVColor.fromColor(selected);
    final hexController = TextEditingController(
      text: (selected.toARGB32() & 0xFFFFFF)
          .toRadixString(16)
          .padLeft(6, '0')
          .toUpperCase(),
    );
    const presets = [
      Color(0xFFFFFFFF),
      Color(0xFFFFD166),
      Color(0xFFEF476F),
      Color(0xFF06D6A0),
      Color(0xFF4CC9F0),
    ];
    final color = await showDialog<Color>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: _panel,
          title: const Text('Definir cor do texto'),
          content: SizedBox(
            width: 290,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BoardTextSaturationSquare(
                  hue: hsv.hue,
                  saturation: hsv.saturation,
                  value: hsv.value,
                  onChanged: (saturation, value) => setDialogState(() {
                    hsv = hsv.withSaturation(saturation).withValue(value);
                    selected = hsv.toColor();
                    _syncHexField(hexController, selected);
                  }),
                ),
                const SizedBox(height: 9),
                BoardTextHuePicker(
                  hue: hsv.hue,
                  onChanged: (hue) => setDialogState(() {
                    hsv = hsv.withHue(hue);
                    selected = hsv.toColor();
                    _syncHexField(hexController, selected);
                  }),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: hexController,
                  maxLength: 6,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9a-fA-F]')),
                  ],
                  decoration: const InputDecoration(
                    prefixText: '#',
                    hintText: 'RRGGBB',
                    counterText: '',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    final normalized = value.replaceAll('#', '');
                    if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(normalized)) {
                      setDialogState(() {
                        selected = Color(
                          0xFF000000 | int.parse(normalized, radix: 16),
                        );
                        hsv = HSVColor.fromColor(selected);
                      });
                    }
                  },
                ),
                const SizedBox(height: 14),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Cores predefinidas',
                    style: TextStyle(color: Colors.white60, fontSize: 11),
                  ),
                ),
                const SizedBox(height: 9),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 11,
                  children: [
                    for (final color in presets)
                      _boardTextColorSwatch(
                        color,
                        selected,
                        () => setDialogState(() {
                          selected = color;
                          hsv = HSVColor.fromColor(color);
                          _syncHexField(hexController, selected);
                        }),
                        size: 28,
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogContext, selected),
              icon: const Icon(Icons.check_rounded),
              label: const Text('Aplicar'),
            ),
          ],
        ),
      ),
    );
    hexController.dispose();
    if (color != null) {
      await widget.onUpdateBoardText(text.id, color: _boardTextColorHex(color));
    }
  }

  Future<void> _showBoardTextFontPicker(_BoardTextInfo text) async {
    const fonts = [
      ('Arial', 'Simples'),
      ('Georgia', 'Serifada'),
      ('Trebuchet MS', 'Arredondada'),
      ('Courier New', 'Monoespaçada'),
      ('Verdana', 'Legível'),
    ];
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('Fonte do texto'),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (font, description) in fonts)
                ListTile(
                  dense: true,
                  selected: text.fontFamily == font,
                  leading: Icon(
                    text.fontFamily == font
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: text.fontFamily == font ? _accent : Colors.white54,
                  ),
                  title: Text(font, style: TextStyle(fontFamily: font)),
                  subtitle: Text(description),
                  onTap: () => Navigator.pop(dialogContext, font),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
    if (selected != null && selected != text.fontFamily) {
      text.fontFamily = selected;
      setState(() {});
      await widget.onUpdateBoardText(text.id, fontFamily: selected);
    }
  }

  Future<void> _showBoardTextBackgroundPicker(_BoardTextInfo text) async {
    const backgrounds = [
      ('Sem fundo', 'transparent'),
      ('Ébano', '#CC101522'),
      ('Pergaminho', '#D9D4BC98'),
      ('Violeta', '#CC251B35'),
      ('Verde', '#CC0E2A2F'),
    ];
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('Fundo da caixa de texto'),
        content: SizedBox(
          width: 330,
          child: Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final (label, value) in backgrounds)
                ChoiceChip(
                  selected: text.backgroundColor == value,
                  avatar: value == 'transparent'
                      ? const Icon(Icons.block, size: 15)
                      : CircleAvatar(
                          backgroundColor: _boardTextBackground(value),
                          radius: 8,
                        ),
                  label: Text(label),
                  onSelected: (_) => Navigator.pop(dialogContext, value),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
    if (selected != null && selected != text.backgroundColor) {
      text.backgroundColor = selected;
      setState(() {});
      await widget.onUpdateBoardText(text.id, backgroundColor: selected);
    }
  }

  void _syncHexField(TextEditingController controller, Color color) {
    final value = (color.toARGB32() & 0xFFFFFF)
        .toRadixString(16)
        .padLeft(6, '0')
        .toUpperCase();
    controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  Widget _boardTextColorSwatch(
    Color color,
    Color selected,
    VoidCallback onTap, {
    double size = 24,
  }) => Tooltip(
    message: _boardTextColorHex(color),
    child: InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: Border.all(
            color: color.toARGB32() == selected.toARGB32()
                ? Colors.white
                : Colors.white24,
            width: color.toARGB32() == selected.toARGB32() ? 2 : 1,
          ),
        ),
        child: color.toARGB32() == selected.toARGB32()
            ? const Icon(Icons.check, size: 13, color: Colors.black87)
            : null,
      ),
    ),
  );

  Future<void> _showBoardTextMenu(
    _BoardTextInfo text,
    Offset globalPosition,
  ) async {
    if (!_canManageBoardText(text)) return;
    final screen = MediaQuery.sizeOf(context);
    final action = await showMenu<_BoardTextMenuAction>(
      context: context,
      position: RelativeRect.fromLTRB(
        globalPosition.dx,
        globalPosition.dy,
        screen.width - globalPosition.dx,
        screen.height - globalPosition.dy,
      ),
      items: [
        const PopupMenuItem(
          value: _BoardTextMenuAction.color,
          child: Row(
            children: [
              Icon(Icons.water_drop_outlined, size: 18),
              SizedBox(width: 9),
              Text('Definir Cor'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: _BoardTextMenuAction.background,
          child: Row(
            children: [
              Icon(Icons.format_color_fill_outlined, size: 18),
              SizedBox(width: 9),
              Text('Fundo da caixa'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: _BoardTextMenuAction.font,
          child: Row(
            children: [
              Icon(Icons.font_download_outlined, size: 18),
              SizedBox(width: 9),
              Text('Fonte do texto'),
            ],
          ),
        ),
        PopupMenuItem(
          value: _BoardTextMenuAction.size,
          child: Row(
            children: [
              const Icon(Icons.format_size_rounded, size: 18),
              const SizedBox(width: 9),
              Text(
                _resizingBoardTextId == text.id
                    ? 'Concluir Alteração de Tamanho'
                    : 'Alterar Tamanho da Fonte',
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: _BoardTextMenuAction.visibility,
          child: Row(
            children: [
              Icon(
                text.isHidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 18,
              ),
              const SizedBox(width: 9),
              Text(text.isHidden ? 'Mostrar Texto' : 'Esconder Texto'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: _BoardTextMenuAction.delete,
          child: Row(
            children: [
              Icon(Icons.delete_outline, size: 18, color: Color(0xFFFF4444)),
              SizedBox(width: 9),
              Text('Excluir', style: TextStyle(color: Color(0xFFFF6666))),
            ],
          ),
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _BoardTextMenuAction.color:
        await _showBoardTextColorPalette(text);
      case _BoardTextMenuAction.background:
        await _showBoardTextBackgroundPicker(text);
      case _BoardTextMenuAction.font:
        await _showBoardTextFontPicker(text);
      case _BoardTextMenuAction.size:
        setState(() {
          _selectedBoardTextId = text.id;
          _resizingBoardTextId = _resizingBoardTextId == text.id
              ? null
              : text.id;
          _boardTextResizeAdjustment = null;
          _boardTextWidthAdjustment = null;
        });
        _boardFocusNode.requestFocus();
      case _BoardTextMenuAction.visibility:
        await widget.onUpdateBoardText(text.id, isHidden: !text.isHidden);
      case _BoardTextMenuAction.delete:
        if (_selectedBoardTextId == text.id ||
            _resizingBoardTextId == text.id) {
          setState(() {
            _selectedBoardTextId = null;
            _resizingBoardTextId = null;
            _boardTextResizeAdjustment = null;
            _boardTextWidthAdjustment = null;
          });
        }
        await widget.onDeleteBoardText(text.id);
    }
  }

  void _selectBoardText(_BoardTextInfo? text) {
    final id = text?.id;
    if (_selectedBoardTextId != id) {
      setState(() => _selectedBoardTextId = id);
    }
    if (id != null) _boardFocusNode.requestFocus();
  }

  void _deselectBoardText() {
    if (_selectedBoardTextId == null &&
        _resizingBoardTextId == null &&
        _boardTextWidthAdjustment == null) {
      return;
    }
    setState(() {
      _selectedBoardTextId = null;
      _resizingBoardTextId = null;
      _boardTextResizeAdjustment = null;
      _boardTextWidthAdjustment = null;
    });
    _boardFocusNode.unfocus();
  }

  KeyEventResult _handleBoardTextKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.backspace ||
        _selectedBoardTextId == null) {
      return KeyEventResult.ignored;
    }

    _BoardTextInfo? selectedText;
    for (final text in widget.boardTexts) {
      if (text.id == _selectedBoardTextId) {
        selectedText = text;
        break;
      }
    }
    if (selectedText == null) {
      _deselectBoardText();
      return KeyEventResult.handled;
    }
    if (_canManageBoardText(selectedText)) {
      setState(() {
        _selectedBoardTextId = null;
        _hoveredBoardTextId = null;
        _resizingBoardTextId = null;
        _boardTextResizeAdjustment = null;
        _boardTextWidthAdjustment = null;
      });
      unawaited(widget.onDeleteBoardText(selectedText.id));
    }
    return KeyEventResult.handled;
  }

  Offset _boardLocalPosition(Offset globalPosition) {
    final renderObject = _mapViewportKey.currentContext?.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize) {
      return renderObject.globalToLocal(globalPosition);
    }
    return globalPosition;
  }

  void _finishBoardTextFontResize(
    _BoardTextInfo text, {
    bool exitResize = false,
  }) {
    final resize = _boardTextResizeAdjustment;
    if (resize?.textId == text.id) {
      final fontSize = resize!.currentFontSize;
      text.fontSize = fontSize;
      setState(() {
        _boardTextResizeAdjustment = null;
        if (exitResize) _resizingBoardTextId = null;
      });
      unawaited(
        widget
            .onUpdateBoardText(text.id, fontSize: fontSize)
            .whenComplete(() => widget.onBoardTextInteractionChanged(null)),
      );
    } else if (exitResize && _resizingBoardTextId == text.id) {
      setState(() => _resizingBoardTextId = null);
    }
  }

  void _finishBoardTextWidthResize(_BoardTextInfo text) {
    final resize = _boardTextWidthAdjustment;
    if (resize?.textId != text.id) return;
    final boxWidth = resize!.currentWidth;
    text.width = boxWidth;
    setState(() => _boardTextWidthAdjustment = null);
    unawaited(
      widget
          .onUpdateBoardText(text.id, width: boxWidth)
          .whenComplete(() => widget.onBoardTextInteractionChanged(null)),
    );
  }

  void _finishBoardTextInteraction(_BoardTextInfo text) {
    if (_draggingBoardTextId == text.id) {
      final x = text.x;
      final y = text.y;
      setState(() => _draggingBoardTextId = null);
      unawaited(
        widget
            .onUpdateBoardText(text.id, x: x, y: y)
            .whenComplete(() => widget.onBoardTextInteractionChanged(null)),
      );
    }
  }

  Widget _buildBoardText(_BoardTextInfo text, double width, double height) {
    final center = Offset(
      _screenMapX(width, text.x),
      _screenMapY(height, text.y),
    );
    final boxWidth = _boardTextWidth(text);
    final resizing = _resizingBoardTextId == text.id;
    final selected = _selectedBoardTextId == text.id;
    final hovered = _hoveredBoardTextId == text.id;
    final showFrame = resizing || selected || hovered;
    final canManage = _canManageBoardText(text);
    final showWrapHandle = showFrame && !resizing && canManage;
    final resizeControlsWidth = resizing ? 84.0 : 0.0;
    final rightHandleMargin = resizing || showWrapHandle ? 12.0 : 0.0;
    final activeFontResize = _boardTextResizeAdjustment?.textId == text.id
        ? _boardTextResizeAdjustment
        : null;
    final fontHandleLeft = activeFontResize == null
        ? resizeControlsWidth + boxWidth - 12
        : activeFontResize.currentMapPosition.dx -
              (center.dx - resizeControlsWidth) -
              12;
    final fontHandleTop = activeFontResize == null
        ? 0.0
        : activeFontResize.currentMapPosition.dy - center.dy - 12;
    final textWidget = Text(
      text.content,
      softWrap: true,
      maxLines: null,
      overflow: TextOverflow.clip,
      style: TextStyle(
        color: _boardTextColor(text.color),
        fontFamily: text.fontFamily,
        fontSize: _boardTextFontSize(text),
        height: 1.25,
        shadows: const [
          Shadow(color: Colors.black87, blurRadius: 3, offset: Offset(1, 1)),
        ],
      ),
    );
    final hasBackground = text.backgroundColor != 'transparent';
    final renderedBox = showFrame || hasBackground
        ? Container(
            width: boxWidth,
            padding: EdgeInsets.all(showFrame ? 4 : 7),
            decoration: BoxDecoration(
              color: hasBackground
                  ? _boardTextBackground(text.backgroundColor)
                  : Colors.black.withValues(
                      alpha: resizing || selected ? .2 : .12,
                    ),
              border: showFrame
                  ? Border.all(
                      color: resizing || selected
                          ? _accent.withValues(alpha: .9)
                          : Colors.white38,
                    )
                  : null,
              borderRadius: BorderRadius.circular(4),
            ),
            child: textWidget,
          )
        : SizedBox(width: boxWidth, child: textWidget);
    final renderedText = Opacity(
      opacity: text.isHidden ? .32 : 1,
      child: renderedBox,
    );
    return Positioned(
      left: center.dx - resizeControlsWidth,
      top: center.dy,
      child: MouseRegion(
        cursor: canManage ? SystemMouseCursors.move : SystemMouseCursors.basic,
        onEnter: (_) {
          if (_hoveredBoardTextId != text.id) {
            setState(() => _hoveredBoardTextId = text.id);
          }
        },
        onExit: (_) {
          if (_hoveredBoardTextId == text.id) {
            setState(() => _hoveredBoardTextId = null);
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _selectBoardText(text),
          onSecondaryTapDown: canManage
              ? (details) =>
                    unawaited(_showBoardTextMenu(text, details.globalPosition))
              : null,
          onDoubleTap: canManage ? () => unawaited(_editBoardText(text)) : null,
          onPanStart: canManage
              ? (details) {
                  _selectBoardText(text);
                  widget.onBoardTextInteractionChanged(text.id);
                  setState(() {
                    _boardTextResizeAdjustment = null;
                    _boardTextWidthAdjustment = null;
                    _draggingBoardTextId = text.id;
                  });
                }
              : null,
          onPanUpdate: canManage
              ? (details) {
                  if (_draggingBoardTextId == text.id) {
                    final delta = BoardViewport.tokenDeltaFromScreen(
                      details.delta,
                      Size(width, height),
                      _mapZoom,
                    );
                    setState(() {
                      text
                        ..x = (text.x + delta.dx).clamp(0, 100).toDouble()
                        ..y = (text.y + delta.dy).clamp(0, 100).toDouble();
                    });
                  }
                }
              : null,
          onPanEnd: canManage ? (_) => _finishBoardTextInteraction(text) : null,
          onPanCancel: canManage
              ? () => _finishBoardTextInteraction(text)
              : null,
          child: SizedBox(
            width: resizeControlsWidth + boxWidth + rightHandleMargin,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (resizing)
                      SizedBox(
                        width: resizeControlsWidth,
                        height: 30,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Tooltip(
                              message: 'Concluir alteração do tamanho da fonte',
                              child: Material(
                                color: const Color(0xFF252A32),
                                borderRadius: BorderRadius.circular(16),
                                child: InkWell(
                                  onTap: () => _finishBoardTextFontResize(
                                    text,
                                    exitResize: true,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                  child: const SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: Icon(
                                      Icons.check_rounded,
                                      size: 16,
                                      color: _accent,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    SizedBox(width: boxWidth, child: renderedText),
                    if (rightHandleMargin > 0)
                      SizedBox(width: rightHandleMargin),
                  ],
                ),
                if (resizing)
                  Positioned(
                    left: fontHandleLeft,
                    top: fontHandleTop,
                    width: 24,
                    height: 24,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (details) {
                        widget.onBoardTextInteractionChanged(text.id);
                        final pointerPosition = _boardLocalPosition(
                          details.globalPosition,
                        );
                        setState(() {
                          _boardTextWidthAdjustment = null;
                          _draggingBoardTextId = null;
                          _boardTextResizeAdjustment =
                              _BoardTextResizeAdjustment(
                                textId: text.id,
                                startGlobal: details.globalPosition,
                                initialFontSize: _boardTextFontSize(text),
                                currentMapPosition: pointerPosition,
                              );
                        });
                      },
                      onPanUpdate: (details) {
                        final adjustment = _boardTextResizeAdjustment;
                        if (adjustment?.textId != text.id) return;
                        final drag =
                            details.globalPosition - adjustment!.startGlobal;
                        setState(() {
                          adjustment.currentFontSize =
                              (adjustment.initialFontSize - drag.dy * .06)
                                  .clamp(8, 72)
                                  .toDouble();
                          adjustment.currentMapPosition = _boardLocalPosition(
                            details.globalPosition,
                          );
                        });
                      },
                      onPanEnd: (_) => _finishBoardTextFontResize(text),
                      onPanCancel: () => _finishBoardTextFontResize(text),
                      child: MouseRegion(
                        cursor: SystemMouseCursors.move,
                        child: Tooltip(
                          message: 'Arraste para ajustar o tamanho da fonte',
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Color(0xFF252A32),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.open_in_full_rounded,
                              size: 15,
                              color: _accent,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (showWrapHandle)
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanStart: (details) {
                          _selectBoardText(text);
                          widget.onBoardTextInteractionChanged(text.id);
                          setState(() {
                            _boardTextResizeAdjustment = null;
                            _draggingBoardTextId = null;
                            _boardTextWidthAdjustment =
                                _BoardTextWidthAdjustment(
                                  textId: text.id,
                                  startGlobal: details.globalPosition,
                                  initialWidth: _boardTextWidth(text),
                                );
                          });
                        },
                        onPanUpdate: (details) {
                          final adjustment = _boardTextWidthAdjustment;
                          if (adjustment?.textId != text.id) return;
                          setState(() {
                            adjustment!.currentWidth =
                                (adjustment.initialWidth +
                                        details.globalPosition.dx -
                                        adjustment.startGlobal.dx)
                                    .clamp(50, 600)
                                    .toDouble();
                          });
                        },
                        onPanEnd: (_) => _finishBoardTextWidthResize(text),
                        onPanCancel: () => _finishBoardTextWidthResize(text),
                        child: MouseRegion(
                          cursor: SystemMouseCursors.resizeLeftRight,
                          child: Tooltip(
                            message: 'Arraste para ajustar a quebra de linha',
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: const BoxDecoration(
                                color: Color(0xFF252A32),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.drag_indicator_rounded,
                                size: 16,
                                color: _accent,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _scaleButton(IconData icon, String tooltip, VoidCallback? onPressed) =>
      Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(7),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: _line),
            ),
            child: Icon(
              icon,
              size: 14,
              color: onPressed == null ? Colors.white24 : Colors.white70,
            ),
          ),
        ),
      );

  Widget _scaleLabel(double scale, String tooltip, VoidCallback onTap) =>
      Tooltip(
        message: '$tooltip · toque para redefinir',
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(7),
          child: Container(
            constraints: const BoxConstraints(minWidth: 50, minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: _line),
            ),
            child: Text(
              '${(scale * 100).round()}%',
              style: const TextStyle(fontSize: 9, color: Colors.white70),
            ),
          ),
        ),
      );

  Widget _mobileMapToolbar() => Column(
    children: [
      Row(
        children: [
          const Icon(Icons.map_outlined, size: 18, color: _accent),
          const SizedBox(width: 4),
          _scaleButton(
            Icons.remove,
            'Diminuir zoom do mapa',
            _mapZoom > .5 ? () => _changeMapZoom(_mapZoom - .1) : null,
          ),
          _scaleLabel(
            _mapZoom,
            'Zoom do mapa',
            () => setState(() {
              _mapZoom = 1;
              _mapOffset = Offset.zero;
            }),
          ),
          _scaleButton(
            Icons.add,
            'Aumentar zoom do mapa',
            _mapZoom < 3 ? () => _changeMapZoom(_mapZoom + .1) : null,
          ),
          const Spacer(),
          _scaleButton(
            Icons.center_focus_strong_outlined,
            'Centralizar e redefinir escalas',
            () => setState(() {
              _mapZoom = 1;
              _tokenScale = 1;
              _mapOffset = Offset.zero;
            }),
          ),
        ],
      ),
      Row(
        children: [
          const Icon(
            Icons.person_pin_circle_outlined,
            size: 18,
            color: _accent,
          ),
          const SizedBox(width: 4),
          _scaleButton(
            Icons.remove,
            'Diminuir tamanho dos tokens',
            _tokenScale > .5
                ? () => setState(
                    () => _tokenScale = (_tokenScale - .1)
                        .clamp(.5, 2)
                        .toDouble(),
                  )
                : null,
          ),
          _scaleLabel(
            _tokenScale,
            'Escala dos tokens',
            () => setState(() => _tokenScale = 1),
          ),
          _scaleButton(
            Icons.add,
            'Aumentar tamanho dos tokens',
            _tokenScale < 2
                ? () => setState(
                    () => _tokenScale = (_tokenScale + .1)
                        .clamp(.5, 2)
                        .toDouble(),
                  )
                : null,
          ),
        ],
      ),
    ],
  );

  Widget _toolIconButton({
    required Widget icon,
    required String tooltip,
    required VoidCallback? onPressed,
    Key? key,
    Color? backgroundColor,
    Color? borderColor,
  }) => Tooltip(
    message: tooltip,
    preferBelow: false,
    waitDuration: const Duration(milliseconds: 350),
    child: Material(
      key: key,
      color: backgroundColor ?? const Color(0xCC191C18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: borderColor ?? _line),
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        hoverColor: _accent.withValues(alpha: .14),
        splashColor: _accent.withValues(alpha: .2),
        child: SizedBox(width: 48, height: 48, child: Center(child: icon)),
      ),
    ),
  );

  Future<void> _showMobileTools() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: _panel,
    builder: (sheetContext) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .72,
      minChildSize: .45,
      maxChildSize: .94,
      builder: (context, scrollController) {
        final actions = <(String, IconData, VoidCallback, bool)>[
          (
            widget.combatEncounter == null
                ? 'Iniciativa e combate'
                : 'Combate · rodada ${widget.combatEncounter!.round}',
            Icons.sports_martial_arts,
            () => unawaited(_openCombatTracker()),
            widget.combatEncounter != null,
          ),
          if (widget.isMaster) ...[
            (
              'Tokens do cenário',
              Icons.groups_2_outlined,
              () => unawaited(_showSceneTokenRoster()),
              false,
            ),
            (
              'Visualizar como jogador',
              Icons.visibility_outlined,
              () => unawaited(_selectSceneViewer()),
              _viewAsParticipantId != null,
            ),
            (
              _fogEnabled ? 'Desativar neblina' : 'Ativar neblina',
              _fogEnabled
                  ? Icons.cloud_done_outlined
                  : Icons.cloud_off_outlined,
              () => unawaited(_setCampaignFogEnabled(!_fogEnabled)),
              _fogEnabled,
            ),
            (
              'Revelar área',
              Icons.visibility_outlined,
              () => _setFogBrush('reveal'),
              _fogBrushMode == 'reveal',
            ),
            (
              'Cobrir área',
              Icons.visibility_off_outlined,
              () => _setFogBrush('hide'),
              _fogBrushMode == 'hide',
            ),
            (
              'Configurar pincel da neblina',
              _fogBrushShape == 'circle'
                  ? Icons.circle_outlined
                  : Icons.crop_square,
              _configureFogBrush,
              _fogBrushMode != null,
            ),
          ],
          ('Trocar cenário', Icons.image_outlined, _openScenarioLibrary, false),
          if (widget.isMaster)
            (
              widget.gridActive ? 'Ocultar grade' : 'Mostrar grade',
              Icons.grid_4x4,
              () => unawaited(
                widget.onGridSettingsChanged(
                  !widget.gridActive,
                  widget.gridCellSize,
                ),
              ),
              false,
            ),
          if (widget.isMaster)
            (
              'Configurações da grade',
              Icons.language_rounded,
              _openGridSettings,
              false,
            ),
          (
            _addingBoardText ? 'Parar de adicionar texto' : 'Adicionar texto',
            Icons.text_fields,
            _toggleBoardTextTool,
            _addingBoardText,
          ),
        ];

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 8, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Ferramentas da mesa',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fechar ferramentas',
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: _line),
            Expanded(
              child: ListView.builder(
                controller: scrollController,
                itemCount: actions.length,
                itemBuilder: (context, index) {
                  final (label, icon, action, active) = actions[index];
                  return ListTile(
                    minTileHeight: 60,
                    leading: Icon(
                      icon,
                      color: active ? _accent : Colors.white70,
                    ),
                    title: Text(label),
                    trailing: active
                        ? const Icon(Icons.check, color: _accent)
                        : null,
                    onTap: () {
                      Navigator.pop(sheetContext);
                      action();
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _gridStatusButton() => _toolIconButton(
    tooltip: widget.isMaster
        ? widget.gridActive
              ? 'Desativar as linhas visuais da grade'
              : 'Reativar as linhas visuais da grade'
        : 'Somente o mestre pode alterar a grade',
    onPressed: widget.isMaster
        ? () => unawaited(
            widget.onGridSettingsChanged(
              !widget.gridActive,
              widget.gridCellSize,
            ),
          )
        : null,
    icon: Icon(
      Icons.grid_4x4,
      size: 17,
      color: widget.gridActive ? _accent : const Color(0xFFFF7777),
    ),
  );

  Widget _toolbeltButton(
    IconData icon,
    String label,
    VoidCallback? onPressed, {
    bool active = false,
    Key? key,
  }) => _toolIconButton(
    tooltip: label,
    onPressed: onPressed,
    key: key,
    backgroundColor: active ? _accent.withValues(alpha: .22) : null,
    borderColor: active ? _accent : null,
    icon: Icon(icon, size: 18, color: _accent),
  );

  void _toggleBoardTextTool() => setState(() {
    _addingBoardText = !_addingBoardText;
    _orbitalCharacterId = null;
    _resizingBoardTextId = null;
    _fogBrushMode = null;
    _fogStrokeMode = null;
    _fogStrokePoints.clear();
    _lastFogBrushPosition = null;
    if (!_addingBoardText) _penCursorPosition.value = null;
  });

  void _setFogBrush(String mode) {
    setState(() {
      _fogBrushMode = _fogBrushMode == mode ? null : mode;
      _fogStrokeMode = null;
      _fogStrokePoints.clear();
      _lastFogBrushPosition = null;
      _addingBoardText = false;
      _penCursorPosition.value = null;
      _orbitalCharacterId = null;
    });
  }

  Future<void> _configureFogBrush() async {
    var selectedShape = _fogBrushShape;
    var selectedSize = _fogBrushSize;
    final result = await showDialog<(String, double)>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: _panel,
          title: const Text('Pincel de fog'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Formato do pincel'),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'circle',
                      label: Text('Redondo'),
                      icon: Icon(Icons.circle_outlined),
                    ),
                    ButtonSegment(
                      value: 'square',
                      label: Text('Quadrado'),
                      icon: Icon(Icons.crop_square),
                    ),
                  ],
                  selected: {selectedShape},
                  onSelectionChanged: (value) =>
                      setDialogState(() => selectedShape = value.first),
                ),
                const SizedBox(height: 16),
                Text(
                  'Tamanho: ${(selectedSize * 100).round()}% do lado menor do mapa',
                  style: const TextStyle(color: Colors.white70),
                ),
                Slider(
                  value: selectedSize,
                  min: .04,
                  max: .5,
                  divisions: 23,
                  activeColor: _accent,
                  label: '${(selectedSize * 100).round()}%',
                  onChanged: (value) =>
                      setDialogState(() => selectedSize = value),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, (selectedShape, selectedSize)),
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: const Color(0xFF061018),
              ),
              child: const Text('Aplicar'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _fogBrushShape = result.$1;
        _fogBrushSize = result.$2;
      });
    }
  }

  void _addFogStrokePoint(Offset position) {
    final mode = _fogBrushMode;
    final width = _mapSize.width;
    final height = _mapSize.height;
    if (!widget.isMaster || mode == null || width <= 0 || height <= 0) return;
    if (_fogStrokePoints.length >= 300) return;
    if (_fogStrokePoints.isNotEmpty && _lastFogBrushPosition != null) {
      final minimumSpacing = math.max(
        3.0,
        _mapSize.shortestSide * _fogBrushSize * _mapZoom * .35,
      );
      if ((position - _lastFogBrushPosition!).distance < minimumSpacing) return;
    }

    final normalized = BoardViewport.screenToPercent(
      position,
      _mapSize,
      _mapOffset,
      _mapZoom,
    );
    _fogStrokeMode = mode;
    _fogStrokePoints.add(
      Offset(
        normalized.dx.clamp(0, 100).toDouble(),
        normalized.dy.clamp(0, 100).toDouble(),
      ),
    );
    _lastFogBrushPosition = position;
  }

  Future<void> _commitFogStroke() async {
    final mode = _fogStrokeMode ?? _fogBrushMode;
    final points = List<Offset>.of(_fogStrokePoints);
    _fogStrokeMode = null;
    _fogStrokePoints.clear();
    _lastFogBrushPosition = null;
    if (!widget.isMaster || mode == null || points.isEmpty) return;
    try {
      final response = await http.post(
        Uri.parse(
          '${widget.apiBase}/campaigns/${widget.campaignId}/fog/reveals',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          'sceneId': _currentSceneId,
          'x': points.first.dx,
          'y': points.first.dy,
          'startsCovered': _fogStartsCovered,
          'brushShape': _fogBrushShape,
          'brushSize': _fogBrushSize,
          'points': [
            for (final point in points) {'x': point.dx, 'y': point.dy},
          ],
          'isRevealed': mode == 'reveal',
        }),
      );
      if (response.statusCode >= 400) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        throw Exception(body['error'] ?? 'Não consegui atualizar a fog.');
      }
      await widget.onRefreshSession();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              mode == 'reveal' ? 'Área revelada.' : 'Área coberta com fog.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Future<void> _setCampaignFogEnabled(bool enabled) async {
    try {
      final response = await http.post(
        Uri.parse(
          '${widget.apiBase}/campaigns/${widget.campaignId}/fog/settings',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({'enabled': enabled}),
      );
      if (response.statusCode >= 400) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        throw Exception(body['error'] ?? 'Não consegui alterar a fog.');
      }
      await widget.onRefreshSession();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Future<CombatEncounterInfo?> _requestCombat(
    String action, {
    required String method,
    Map<String, Object?>? body,
  }) async {
    final request = http.Request(
      method,
      Uri.parse(
        '${widget.apiBase}/campaigns/${widget.campaignId}/combat'
        '${action.isEmpty ? '' : '/$action'}',
      ),
    )..headers['Authorization'] = 'Bearer ${widget.token}';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    try {
      final response = await http.Response.fromStream(
        await request.send().timeout(const Duration(seconds: 8)),
      );
      if (response.statusCode >= 400) {
        final result = jsonDecode(response.body) as Map<String, dynamic>;
        throw Exception(
          result['error'] ?? 'Não foi possível atualizar o combate.',
        );
      }
      final encounter = response.statusCode == 204 || response.body.isEmpty
          ? null
          : CombatEncounterInfo.fromJson(
              jsonDecode(response.body) as Map<String, dynamic>,
            );
      await widget.onRefreshSession();
      return encounter;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
      rethrow;
    }
  }

  Future<void> _openCombatTracker() async {
    final sceneId = _currentSceneId;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => _CombatTrackerDialog(
        characters: widget.characters,
        encounter: widget.combatEncounter,
        sceneId: sceneId,
        isMaster: widget.isMaster,
        onStart: (combatants) => _requestCombat(
          'start',
          method: 'POST',
          body: {
            'sceneId': sceneId,
            'combatants': combatants
                .map(
                  (item) => {
                    'characterId': item.characterId,
                    'initiative': item.initiative,
                  },
                )
                .toList(),
          },
        ),
        onNext: () => _requestCombat('next', method: 'POST'),
        onSetInitiative: (characterId, initiative) => _requestCombat(
          'initiative',
          method: 'PUT',
          body: {'characterId': characterId, 'initiative': initiative},
        ),
        onEnd: () => _requestCombat('', method: 'DELETE'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: MediaQuery.sizeOf(context).width < 600
        ? const EdgeInsets.fromLTRB(8, 8, 8, 8)
        : const EdgeInsets.fromLTRB(18, 18, 12, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (MediaQuery.sizeOf(context).width < 600)
          _mobileMapToolbar()
        else
          Row(
            children: [
              const Icon(Icons.map_outlined, size: 17, color: _accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _scenarioLibrary?.activeScenario != null
                      ? 'MAPA · ${_scenarioLibrary!.activeScenario!.name}'
                      : _publishedProject != null
                      ? 'MAPA · ${_publishedProject!.name}'
                      : 'MAPA DA CAMPANHA',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              _scaleButton(
                Icons.remove,
                'Diminuir zoom do mapa',
                _mapZoom > .5 ? () => _changeMapZoom(_mapZoom - .1) : null,
              ),
              const SizedBox(width: 6),
              _scaleLabel(
                _mapZoom,
                'Zoom do mapa',
                () => setState(() {
                  _mapZoom = 1;
                  _mapOffset = Offset.zero;
                }),
              ),
              const SizedBox(width: 6),
              _scaleButton(
                Icons.add,
                'Aumentar zoom do mapa',
                _mapZoom < 3 ? () => _changeMapZoom(_mapZoom + .1) : null,
              ),
              const SizedBox(width: 9),
              _scaleButton(
                Icons.center_focus_strong_outlined,
                'Centralizar e redefinir escalas',
                () => setState(() {
                  _mapZoom = 1;
                  _tokenScale = 1;
                  _mapOffset = Offset.zero;
                }),
              ),
              const SizedBox(width: 7),
              const Icon(
                Icons.person_pin_circle_outlined,
                size: 15,
                color: _accent,
              ),
              _scaleButton(
                Icons.remove,
                'Diminuir tamanho dos tokens',
                _tokenScale > .5
                    ? () => setState(
                        () => _tokenScale = (_tokenScale - .1)
                            .clamp(.5, 2)
                            .toDouble(),
                      )
                    : null,
              ),
              _scaleLabel(
                _tokenScale,
                'Escala dos tokens',
                () => setState(() => _tokenScale = 1),
              ),
              _scaleButton(
                Icons.add,
                'Aumentar tamanho dos tokens',
                _tokenScale < 2
                    ? () => setState(
                        () => _tokenScale = (_tokenScale + .1)
                            .clamp(.5, 2)
                            .toDouble(),
                      )
                    : null,
              ),
            ],
          ),
        SizedBox(height: MediaQuery.sizeOf(context).width < 600 ? 6 : 12),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth, h = constraints.maxHeight;
              final sceneId = _currentSceneId;
              _mapSize = Size(w, h);
              GameCharacter? orbitalCharacter;
              for (final character in widget.characters) {
                if (character.isVisibleInScene(sceneId) &&
                    character.id == _orbitalCharacterId) {
                  orbitalCharacter = character;
                  break;
                }
              }
              final activeScenario = _scenarioLibrary?.activeScenario;
              final fogEnabled = _fogEnabled;
              final fogOpacity = _fogOpacity;
              final fogVisionRadius = _fogVisionRadius;
              final ownCharacterReveals = widget.isMaster
                  ? <FogRevealMarker>[]
                  : widget.characters
                        .where(
                          (character) =>
                              character.isVisibleInScene(sceneId) &&
                              character.player.toLowerCase() ==
                                  widget.displayName.toLowerCase(),
                        )
                        .map(
                          (character) => FogRevealMarker(
                            participantId: widget.participantId,
                            sceneId: sceneId,
                            x: character.xForScene(sceneId),
                            y: character.yForScene(sceneId),
                            isRevealed: true,
                          ),
                        )
                        .toList(growable: false);
              final backgroundAssetId =
                  activeScenario?.assetId ??
                  _publishedProject?.backgroundAssetId;
              return Listener(
                onPointerSignal: (event) {
                  if (event is! PointerScrollEvent ||
                      event.scrollDelta.dy == 0) {
                    return;
                  }
                  final zoomFactor = event.scrollDelta.dy < 0 ? 1.1 : 1 / 1.1;
                  _changeMapZoomAt(_mapZoom * zoomFactor, event.localPosition);
                },
                key: _mapViewportKey,
                onPointerDown: (event) {
                  if (_fogBrushMode != null &&
                      (event.buttons & kPrimaryMouseButton) != 0) {
                    _addFogStrokePoint(event.localPosition);
                  }
                  final selected = orbitalCharacter;
                  if (selected != null &&
                      !_isInsideOrbitMenu(
                        event.localPosition,
                        selected,
                        w,
                        h,
                      )) {
                    setState(() => _orbitalCharacterId = null);
                  }
                  if ((event.buttons & kPrimaryMouseButton) != 0 &&
                      !_isBoardTextAt(event.localPosition, w, h)) {
                    _deselectBoardText();
                  } else if ((event.buttons & kPrimaryMouseButton) != 0) {
                    _selectBoardText(_boardTextAt(event.localPosition, w, h));
                  }
                  if ((event.buttons & kMiddleMouseButton) != 0) {
                    if (HardwareKeyboard.instance.isShiftPressed) {
                      final ping = _pingAt(event.localPosition, w, h);
                      if (ping != null) {
                        unawaited(widget.onRemovePing(ping.id));
                      } else {
                        _placeMapPing(event.localPosition);
                      }
                    } else {
                      _placeMapPing(event.localPosition);
                    }
                  } else if ((event.buttons & kSecondaryMouseButton) != 0) {
                    _suppressNextBrowserContextMenu = false;
                    _contextMenuResetTimer?.cancel();
                    _contextMenuResetTimer = null;
                    if (_isTokenAt(event.localPosition, w, h) ||
                        _isBoardTextAt(event.localPosition, w, h)) {
                      _armTokenContextMenuSuppression();
                    } else if (widget.isMaster) {
                      final ping = _pingAt(event.localPosition, w, h);
                      if (ping != null) unawaited(widget.onRemovePing(ping.id));
                    }
                  }
                },
                onPointerMove: (event) {
                  if (_fogBrushMode != null &&
                      (event.buttons & kPrimaryMouseButton) != 0) {
                    _addFogStrokePoint(event.localPosition);
                  }
                },
                onPointerUp: (_) {
                  if (_fogStrokePoints.isNotEmpty) {
                    unawaited(_commitFogStroke());
                  }
                },
                onPointerCancel: (_) {
                  if (_fogStrokePoints.isNotEmpty) {
                    unawaited(_commitFogStroke());
                  }
                },
                child: Focus(
                  focusNode: _boardFocusNode,
                  onKeyEvent: _handleBoardTextKey,
                  child: MouseRegion(
                    cursor: _addingBoardText
                        ? SystemMouseCursors.none
                        : _fogBrushMode != null
                        ? SystemMouseCursors.precise
                        : SystemMouseCursors.basic,
                    onHover: _addingBoardText
                        ? (event) =>
                              _penCursorPosition.value = event.localPosition
                        : null,
                    onExit: _addingBoardText
                        ? (_) => _penCursorPosition.value = null
                        : null,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Stack(
                        children: [
                          const Positioned.fill(
                            child: ColoredBox(color: Color(0xFF070A11)),
                          ),
                          Positioned.fill(
                            child: ClipRect(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onPanStart: (_) {
                                  if (_orbitalCharacterId != null)
                                    setState(() => _orbitalCharacterId = null);
                                },
                                onPanUpdate: (details) {
                                  if (!_addingBoardText &&
                                      _fogBrushMode == null) {
                                    _panMap(details.delta);
                                  }
                                },
                                onDoubleTapDown: (details) =>
                                    _doubleTapPosition = details.localPosition,
                                onDoubleTap: () => _changeMapZoomAt(
                                  1.5,
                                  _doubleTapPosition ??
                                      Offset(
                                        _mapSize.width / 2,
                                        _mapSize.height / 2,
                                      ),
                                ),
                                child: Transform.translate(
                                  offset: _mapOffset,
                                  child: Transform.scale(
                                    scale: _mapZoom,
                                    alignment: Alignment.center,
                                    child: SizedBox(
                                      width: w,
                                      height: h,
                                      child: Stack(
                                        children: [
                                          if (backgroundAssetId != null)
                                            Positioned.fill(
                                              child: Image.network(
                                                '${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/assets/$backgroundAssetId',
                                                headers: {
                                                  'Authorization':
                                                      'Bearer ${widget.token}',
                                                },
                                                fit: BoxFit.contain,
                                                errorBuilder:
                                                    (
                                                      context,
                                                      error,
                                                      stackTrace,
                                                    ) => const ColoredBox(
                                                      color: Color(0xFF0F1320),
                                                    ),
                                              ),
                                            )
                                          else if (_publishedProject != null)
                                            const Positioned.fill(
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  image: DecorationImage(
                                                    image: AssetImage(
                                                      'assets/map_tiles/rpgTile039.png',
                                                    ),
                                                    repeat: ImageRepeat.repeat,
                                                    filterQuality:
                                                        FilterQuality.none,
                                                  ),
                                                ),
                                              ),
                                            )
                                          else
                                            const Positioned.fill(
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  gradient: RadialGradient(
                                                    center: Alignment(
                                                      -.25,
                                                      -.3,
                                                    ),
                                                    radius: 1.25,
                                                    colors: [
                                                      Color(0xFF454333),
                                                      Color(0xFF28291F),
                                                      Color(0xFF1D211C),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          if (backgroundAssetId != null)
                                            Positioned.fill(
                                              child: ColoredBox(
                                                color: Colors.black.withValues(
                                                  alpha: .12,
                                                ),
                                              ),
                                            ),
                                          ...?_publishedProject?.elements
                                              .where(
                                                (element) =>
                                                    element.kind == 'tile',
                                              )
                                              .map(
                                                (element) => _sessionMapElement(
                                                  element,
                                                  w,
                                                  h,
                                                ),
                                              ),
                                          Positioned.fill(
                                            child: CustomPaint(
                                              painter: _MapPainter(
                                                showPath:
                                                    _publishedProject == null &&
                                                    activeScenario == null,
                                                showGrid: widget.gridActive,
                                                cellSize: _sceneGridCellSize,
                                                roads:
                                                    _publishedProject?.roads ??
                                                    const [],
                                                worldWidth:
                                                    _publishedProject
                                                        ?.worldWidth ??
                                                    MapEditorProject
                                                        .defaultWorldWidth,
                                                worldHeight:
                                                    _publishedProject
                                                        ?.worldHeight ??
                                                    MapEditorProject
                                                        .defaultWorldHeight,
                                              ),
                                            ),
                                          ),
                                          ...?_publishedProject?.elements
                                              .where(
                                                (element) =>
                                                    element.kind == 'light' &&
                                                    element.isOn,
                                              )
                                              .map(
                                                (element) => _sessionLightGlow(
                                                  element,
                                                  w,
                                                  h,
                                                ),
                                              ),
                                          if (_publishedProject == null &&
                                              activeScenario == null) ...[
                                            Positioned(
                                              left: w * .07,
                                              top: h * .18,
                                              child: const _MapDecoration(
                                                icon:
                                                    Icons.account_tree_outlined,
                                                text: 'RUÍNAS ANTIGAS',
                                              ),
                                            ),
                                            Positioned(
                                              right: w * .09,
                                              bottom: h * .16,
                                              child: const _MapDecoration(
                                                icon: Icons
                                                    .local_fire_department_outlined,
                                                text: 'FOGO ETERNO',
                                              ),
                                            ),
                                            Positioned(
                                              left: w * .38,
                                              top: h * .17,
                                              child: Container(
                                                width: w * .23,
                                                height: h * .26,
                                                decoration: BoxDecoration(
                                                  color: const Color(
                                                    0x332C241A,
                                                  ),
                                                  border: Border.all(
                                                    color: const Color(
                                                      0x448F8061,
                                                    ),
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(28),
                                                ),
                                                child: const Center(
                                                  child: Icon(
                                                    Icons.blur_on,
                                                    size: 37,
                                                    color: Color(0x558F8061),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                          ...?_publishedProject?.elements
                                              .where(
                                                (element) =>
                                                    element.kind != 'tile',
                                              )
                                              .map(
                                                (element) => _sessionMapElement(
                                                  element,
                                                  w,
                                                  h,
                                                ),
                                              ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          ...widget.characters
                              .where(
                                (character) =>
                                    character.isVisibleInScene(sceneId),
                              )
                              .map((character) {
                                final center = Offset(
                                  _screenMapX(w, character.xForScene(sceneId)),
                                  _screenMapY(h, character.yForScene(sceneId)),
                                );
                                final tokenScale =
                                    _tokenScale * character.tokenScale;
                                final tokenDiameter = 46 * tokenScale;
                                final isAdjusting =
                                    _tokenAdjustment?.characterId ==
                                    character.id;
                                final animateToken =
                                    _draggingCharacterId != character.id &&
                                    !isAdjusting;
                                final animationDuration = animateToken
                                    ? const Duration(milliseconds: 320)
                                    : Duration.zero;
                                return AnimatedPositioned(
                                  key: ValueKey('token-${character.id}'),
                                  duration: animationDuration,
                                  curve: Curves.easeInOutCubic,
                                  left: center.dx - tokenDiameter / 2,
                                  top: center.dy - tokenDiameter / 2,
                                  width: tokenDiameter,
                                  height: tokenDiameter,
                                  child: MouseRegion(
                                    onEnter: (_) => setState(
                                      () => _hoveredCharacterId = character.id,
                                    ),
                                    onExit: (_) {
                                      if (_hoveredCharacterId == character.id &&
                                          _draggingCharacterId !=
                                              character.id) {
                                        setState(
                                          () => _hoveredCharacterId = null,
                                        );
                                      }
                                    },
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onSecondaryTap: () => setState(
                                        () =>
                                            _orbitalCharacterId = character.id,
                                      ),
                                      onLongPress: () => setState(
                                        () =>
                                            _orbitalCharacterId = character.id,
                                      ),
                                      onPanStart: (_) {
                                        if (_fogBrushMode != null) return;
                                        widget.onTokenDragStateChanged(
                                          character.id,
                                        );
                                        setState(() {
                                          _draggingCharacterId = character.id;
                                          _hoveredCharacterId = character.id;
                                          _orbitalCharacterId = null;
                                        });
                                      },
                                      onPanUpdate: (details) {
                                        if (_fogBrushMode != null) return;
                                        final mapDelta =
                                            BoardViewport.tokenDeltaFromScreen(
                                              details.delta,
                                              Size(w, h),
                                              _mapZoom,
                                            );
                                        setState(() {
                                          character.setScenePlacement(
                                            sceneId,
                                            x:
                                                character.xForScene(sceneId) +
                                                mapDelta.dx,
                                            y:
                                                character.yForScene(sceneId) +
                                                mapDelta.dy,
                                          );
                                        });
                                      },
                                      onPanEnd: (_) {
                                        if (_fogBrushMode != null) return;
                                        unawaited(
                                          widget
                                              .onMove(
                                                character,
                                                character.xForScene(sceneId),
                                                character.yForScene(sceneId),
                                                sceneId,
                                              )
                                              .whenComplete(
                                                () => widget
                                                    .onTokenDragStateChanged(
                                                      null,
                                                    ),
                                              ),
                                        );
                                        setState(
                                          () => _draggingCharacterId = null,
                                        );
                                      },
                                      onPanCancel: () {
                                        if (_fogBrushMode != null) return;
                                        unawaited(
                                          widget
                                              .onMove(
                                                character,
                                                character.xForScene(sceneId),
                                                character.yForScene(sceneId),
                                                sceneId,
                                              )
                                              .whenComplete(
                                                () => widget
                                                    .onTokenDragStateChanged(
                                                      null,
                                                    ),
                                              ),
                                        );
                                        setState(
                                          () => _draggingCharacterId = null,
                                        );
                                      },
                                      child: Center(
                                        child: AnimatedScale(
                                          scale: tokenScale,
                                          duration: animationDuration,
                                          curve: Curves.easeInOutCubic,
                                          child: SizedBox(
                                            width: 46,
                                            height: 46,
                                            child: Stack(
                                              alignment: Alignment.center,
                                              children: [
                                                if (widget
                                                            .combatEncounter
                                                            ?.sceneId ==
                                                        sceneId &&
                                                    widget
                                                            .combatEncounter
                                                            ?.activeCharacterId ==
                                                        character.id)
                                                  Container(
                                                    decoration: BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      border: Border.all(
                                                        color: _accent,
                                                        width: 2,
                                                      ),
                                                      boxShadow: [
                                                        BoxShadow(
                                                          color: _accent
                                                              .withValues(
                                                                alpha: .65,
                                                              ),
                                                          blurRadius: 12,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                _MapToken(
                                                  character: character,
                                                  rotation:
                                                      character.tokenRotation,
                                                  scale: 1,
                                                  showName:
                                                      _hoveredCharacterId ==
                                                          character.id ||
                                                      _draggingCharacterId ==
                                                          character.id,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                          if (fogEnabled ||
                              (widget.isMaster && _fogBrushMode != null))
                            Positioned.fill(
                              child: IgnorePointer(
                                child: Transform.translate(
                                  offset: _mapOffset,
                                  child: Transform.scale(
                                    scale: _mapZoom,
                                    alignment: Alignment.center,
                                    child: AnimatedFogOverlay(
                                      reveals: [
                                        ...ownCharacterReveals,
                                        ...widget.fogReveals,
                                      ],
                                      sceneId: sceneId,
                                      opacity: widget.isMaster
                                          ? fogOpacity * .3
                                          : fogOpacity,
                                      visionRadius: fogVisionRadius,
                                      startsCovered: _fogStartsCovered,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ...widget.pings.map(
                            (ping) => _buildPingMarker(ping, w, h),
                          ),
                          ...widget.boardTexts.map(
                            (text) => _buildBoardText(text, w, h),
                          ),
                          if (orbitalCharacter != null)
                            _buildTokenOrbitMenu(orbitalCharacter, w, h),
                          Positioned(
                            left: 12,
                            bottom: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xCC121410),
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(color: Colors.white12),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.pan_tool_alt_outlined,
                                    size: 13,
                                    color: Colors.white60,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Arraste: mover · scroll: zoom · botão direito: menu orbital',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_addingBoardText)
                            Positioned.fill(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTapDown: (_) => _pressPen(),
                                onTapUp: (details) => _placeBoardText(
                                  details.localPosition,
                                  w,
                                  h,
                                ),
                                onTapCancel: () {
                                  _penPressTimer?.cancel();
                                  if (_penPressed)
                                    setState(() => _penPressed = false);
                                },
                                child: const SizedBox.expand(),
                              ),
                            ),
                          if (_addingBoardText)
                            Positioned(
                              left: 0,
                              top: 0,
                              child: ValueListenableBuilder<Offset?>(
                                valueListenable: _penCursorPosition,
                                builder: (context, position, _) => IgnorePointer(
                                  child: Offstage(
                                    offstage: position == null,
                                    child: Transform.translate(
                                      offset:
                                          (position ?? Offset.zero) -
                                          const Offset(2, 31),
                                      child: AnimatedSwitcher(
                                        duration: const Duration(
                                          milliseconds: 75,
                                        ),
                                        transitionBuilder: (child, animation) =>
                                            FadeTransition(
                                              opacity: animation,
                                              child: ScaleTransition(
                                                scale: animation,
                                                child: child,
                                              ),
                                            ),
                                        child: Image.asset(
                                          _penPressed
                                              ? 'web/icons/board_text_pen_pressed.png'
                                              : 'web/icons/board_text_pen.png',
                                          key: ValueKey(_penPressed),
                                          width: 36,
                                          height: 36,
                                          color: _accent,
                                          colorBlendMode: BlendMode.srcIn,
                                          filterQuality: FilterQuality.high,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (_publishedProject == null &&
                              activeScenario == null)
                            const Positioned(
                              left: 12,
                              top: 12,
                              child: _MapDecoration(
                                icon: Icons.map_outlined,
                                text: 'PUBLIQUE UM MAPA NA TELA INICIAL',
                              ),
                            ),
                          Positioned(
                            right: 12,
                            top: 12,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _toolIconButton(
                                      tooltip:
                                          MediaQuery.sizeOf(context).width < 600
                                          ? 'Ferramentas da mesa'
                                          : 'Ferramentas',
                                      onPressed: () {
                                        if (MediaQuery.sizeOf(context).width <
                                            600) {
                                          unawaited(_showMobileTools());
                                        } else {
                                          setState(
                                            () =>
                                                _toolbeltOpen = !_toolbeltOpen,
                                          );
                                        }
                                      },
                                      icon: AnimatedRotation(
                                        turns: _toolbeltOpen ? .25 : 0,
                                        duration: const Duration(
                                          milliseconds: 240,
                                        ),
                                        child: const Icon(
                                          Icons.settings_rounded,
                                          size: 19,
                                          color: Colors.white70,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                ClipRect(
                                  child: AnimatedSize(
                                    duration: const Duration(milliseconds: 260),
                                    curve: Curves.easeInOut,
                                    alignment: Alignment.topRight,
                                    child:
                                        _toolbeltOpen &&
                                            MediaQuery.sizeOf(context).width >=
                                                600
                                        ? Padding(
                                            padding: const EdgeInsets.only(
                                              top: 7,
                                            ),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                _toolbeltButton(
                                                  Icons.sports_martial_arts,
                                                  widget.combatEncounter == null
                                                      ? 'Iniciativa e combate'
                                                      : 'Combate · rodada ${widget.combatEncounter!.round}',
                                                  () => unawaited(
                                                    _openCombatTracker(),
                                                  ),
                                                  active:
                                                      widget.combatEncounter !=
                                                      null,
                                                ),
                                                const SizedBox(height: 6),
                                                if (widget.isMaster) ...[
                                                  _toolbeltButton(
                                                    Icons.groups_2_outlined,
                                                    'Tokens do cenário',
                                                    () => unawaited(
                                                      _showSceneTokenRoster(),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  _toolbeltButton(
                                                    Icons.visibility_outlined,
                                                    'Visualizar como jogador',
                                                    () => unawaited(
                                                      _selectSceneViewer(),
                                                    ),
                                                    active:
                                                        _viewAsParticipantId !=
                                                        null,
                                                  ),
                                                  const SizedBox(height: 6),
                                                  _toolbeltButton(
                                                    _fogEnabled
                                                        ? Icons
                                                              .cloud_done_outlined
                                                        : Icons
                                                              .cloud_off_outlined,
                                                    _fogEnabled
                                                        ? 'Desativar fog'
                                                        : 'Ativar fog',
                                                    () => unawaited(
                                                      _setCampaignFogEnabled(
                                                        !_fogEnabled,
                                                      ),
                                                    ),
                                                    active: _fogEnabled,
                                                  ),
                                                  const SizedBox(height: 6),
                                                  _toolbeltButton(
                                                    Icons.visibility_outlined,
                                                    'Revelar área da fog',
                                                    () =>
                                                        _setFogBrush('reveal'),
                                                    active:
                                                        _fogBrushMode ==
                                                        'reveal',
                                                  ),
                                                  const SizedBox(height: 6),
                                                  _toolbeltButton(
                                                    Icons
                                                        .visibility_off_outlined,
                                                    'Cobrir área com fog',
                                                    () => _setFogBrush('hide'),
                                                    active:
                                                        _fogBrushMode == 'hide',
                                                  ),
                                                  const SizedBox(height: 6),
                                                  _toolbeltButton(
                                                    _fogBrushShape == 'circle'
                                                        ? Icons.circle_outlined
                                                        : Icons.crop_square,
                                                    'Pincel ${_fogBrushShape == 'circle' ? 'redondo' : 'quadrado'} · ${(100 * _fogBrushSize).round()}%',
                                                    _configureFogBrush,
                                                    active:
                                                        _fogBrushMode != null,
                                                  ),
                                                  const SizedBox(height: 6),
                                                ],
                                                _toolbeltButton(
                                                  Icons.image_outlined,
                                                  'Trocar cenário',
                                                  _openScenarioLibrary,
                                                ),
                                                const SizedBox(height: 6),
                                                _gridStatusButton(),
                                                const SizedBox(height: 6),
                                                _toolbeltButton(
                                                  Icons.language_rounded,
                                                  'Configurações de Grid',
                                                  widget.isMaster
                                                      ? _openGridSettings
                                                      : null,
                                                ),
                                                const SizedBox(height: 6),
                                                _toolbeltButton(
                                                  Icons.text_fields,
                                                  'Adicionar Texto',
                                                  _toggleBoardTextTool,
                                                  active: _addingBoardText,
                                                  key: const ValueKey(
                                                    'add-text-in-drawer',
                                                  ),
                                                ),
                                              ],
                                            ),
                                          )
                                        : const SizedBox(width: 34, height: 0),
                                  ),
                                ),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 260),
                                  reverseDuration: const Duration(
                                    milliseconds: 220,
                                  ),
                                  switchInCurve: Curves.easeOutCubic,
                                  switchOutCurve: Curves.easeInCubic,
                                  transitionBuilder: (child, animation) =>
                                      SizeTransition(
                                        sizeFactor: animation,
                                        axisAlignment: -1,
                                        child: FadeTransition(
                                          opacity: animation,
                                          child: SlideTransition(
                                            position: Tween<Offset>(
                                              begin: const Offset(0, -.22),
                                              end: Offset.zero,
                                            ).animate(animation),
                                            child: child,
                                          ),
                                        ),
                                      ),
                                  child: !_toolbeltOpen && _addingBoardText
                                      ? Padding(
                                          key: const ValueKey(
                                            'add-text-outside-drawer',
                                          ),
                                          padding: const EdgeInsets.only(
                                            top: 7,
                                          ),
                                          child: _toolbeltButton(
                                            Icons.text_fields,
                                            'Adicionar Texto',
                                            _toggleBoardTextTool,
                                            active: true,
                                            key: const ValueKey(
                                              'add-text-pinned',
                                            ),
                                          ),
                                        )
                                      : const SizedBox(
                                          key: ValueKey('no-pinned-add-text'),
                                          width: 34,
                                          height: 0,
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _CombatTrackerDialog extends StatefulWidget {
  const _CombatTrackerDialog({
    required this.characters,
    required this.encounter,
    required this.sceneId,
    required this.isMaster,
    required this.onStart,
    required this.onNext,
    required this.onSetInitiative,
    required this.onEnd,
  });

  final List<GameCharacter> characters;
  final CombatEncounterInfo? encounter;
  final String sceneId;
  final bool isMaster;
  final Future<CombatEncounterInfo?> Function(List<CombatantInfo>) onStart;
  final Future<CombatEncounterInfo?> Function() onNext;
  final Future<CombatEncounterInfo?> Function(String, int) onSetInitiative;
  final Future<CombatEncounterInfo?> Function() onEnd;

  @override
  State<_CombatTrackerDialog> createState() => _CombatTrackerDialogState();
}

class _CombatTrackerDialogState extends State<_CombatTrackerDialog> {
  late final Map<String, TextEditingController> _initiativeControllers;
  final Set<String> _selectedCharacterIds = {};
  late CombatEncounterInfo? _encounter;
  bool _busy = false;

  List<GameCharacter> get _sceneCharacters => widget.characters
      .where((character) => character.isVisibleInScene(widget.sceneId))
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    _encounter = widget.encounter;
    _initiativeControllers = {
      for (final character in widget.characters)
        character.id: TextEditingController(
          text: _initialInitiative(character).toString(),
        ),
    };
    _selectedCharacterIds.addAll(
      _sceneCharacters.map((character) => character.id),
    );
  }

  int _initialInitiative(GameCharacter character) {
    for (final entry in character.sheetFields.entries) {
      if (entry.key.toLowerCase().contains('initiative')) {
        return int.tryParse(entry.value.trim()) ?? 0;
      }
    }
    return 0;
  }

  @override
  void dispose() {
    for (final controller in _initiativeControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _startCombat() async {
    final combatants = <CombatantInfo>[];
    for (final character in _sceneCharacters) {
      if (!_selectedCharacterIds.contains(character.id)) continue;
      final initiative = int.tryParse(
        _initiativeControllers[character.id]!.text.trim(),
      );
      if (initiative == null || initiative < -1000 || initiative > 1000) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Informe iniciativas entre -1000 e 1000.'),
          ),
        );
        return;
      }
      combatants.add(
        CombatantInfo(characterId: character.id, initiative: initiative),
      );
    }
    if (combatants.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione ao menos um combatente.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await widget.onStart(combatants);
      if (mounted && result != null) setState(() => _encounter = result);
    } catch (_) {
      // The board already presents the API error.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _advanceTurn() async {
    setState(() => _busy = true);
    try {
      final result = await widget.onNext();
      if (mounted && result != null) setState(() => _encounter = result);
    } catch (_) {
      // The board already presents the API error.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editInitiative(CombatantInfo combatant, String name) async {
    final controller = TextEditingController(
      text: combatant.initiative.toString(),
    );
    final value = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Iniciativa · $name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          decoration: const InputDecoration(labelText: 'Valor'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = int.tryParse(controller.text.trim());
              if (parsed != null && parsed >= -1000 && parsed <= 1000) {
                Navigator.pop(context, parsed);
              }
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final result = await widget.onSetInitiative(combatant.characterId, value);
      if (mounted && result != null) setState(() => _encounter = result);
    } catch (_) {
      // The board already presents the API error.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _endCombat() async {
    setState(() => _busy = true);
    try {
      await widget.onEnd();
      if (mounted) setState(() => _encounter = null);
    } catch (_) {
      // The board already presents the API error.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final encounter = _encounter;
    final screen = MediaQuery.sizeOf(context);
    final charactersById = {
      for (final character in widget.characters) character.id: character,
    };
    final activeId = encounter?.activeCharacterId;
    return AlertDialog(
      backgroundColor: _panel,
      title: Row(
        children: [
          const Icon(Icons.sports_martial_arts, color: _accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              encounter == null
                  ? 'Iniciativa · ${_currentSceneLabel()}'
                  : 'Combate · Rodada ${encounter.round}',
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: (screen.width - 64).clamp(0, 480).toDouble(),
        height: (screen.height * .58).clamp(160, 500).toDouble(),
        child: encounter == null
            ? _buildStartRoster()
            : _buildCombatRoster(encounter, charactersById, activeId),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Fechar'),
        ),
        if (widget.isMaster && encounter == null)
          FilledButton.icon(
            onPressed: _busy || _sceneCharacters.isEmpty ? null : _startCombat,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Iniciar combate'),
          ),
        if (widget.isMaster && encounter != null) ...[
          TextButton.icon(
            onPressed: _busy ? null : _endCombat,
            icon: const Icon(Icons.stop_circle_outlined),
            label: const Text('Encerrar'),
          ),
          FilledButton.icon(
            onPressed: _busy ? null : _advanceTurn,
            icon: const Icon(Icons.skip_next),
            label: const Text('Próximo turno'),
          ),
        ],
      ],
    );
  }

  String _currentSceneLabel() =>
      _sceneCharacters.isEmpty ? 'sem combatentes' : 'cena atual';

  Widget _buildStartRoster() {
    final characters = _sceneCharacters;
    if (characters.isEmpty) {
      return const Center(
        child: Text(
          'Não há tokens visíveis nesta cena para iniciar o combate.',
          textAlign: TextAlign.center,
        ),
      );
    }
    if (!widget.isMaster) {
      return const Center(
        child: Text(
          'O mestre ainda não iniciou um combate nesta cena.',
          textAlign: TextAlign.center,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Selecione os combatentes e informe a iniciativa. Empates mantêm a ordem selecionada.',
          style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.4),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.builder(
            itemCount: characters.length,
            itemBuilder: (context, index) {
              final character = characters[index];
              return Row(
                children: [
                  Checkbox(
                    value: _selectedCharacterIds.contains(character.id),
                    onChanged: _busy
                        ? null
                        : (value) => setState(() {
                            if (value == true) {
                              _selectedCharacterIds.add(character.id);
                            } else {
                              _selectedCharacterIds.remove(character.id);
                            }
                          }),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          character.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${character.className} · ${character.player}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white54,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 76,
                    child: TextField(
                      controller: _initiativeControllers[character.id],
                      enabled:
                          _selectedCharacterIds.contains(character.id) &&
                          !_busy,
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(
                        signed: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Iniciativa',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCombatRoster(
    CombatEncounterInfo encounter,
    Map<String, GameCharacter> charactersById,
    String? activeId,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Ativo: ${charactersById[activeId]?.name ?? '—'}',
        style: const TextStyle(color: _accent, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      Expanded(
        child: ListView.builder(
          itemCount: encounter.combatants.length,
          itemBuilder: (context, index) {
            final combatant = encounter.combatants[index];
            final character = charactersById[combatant.characterId];
            final isActive = combatant.characterId == activeId;
            return ListTile(
              dense: true,
              selected: isActive,
              selectedTileColor: _accent.withValues(alpha: .12),
              leading: CircleAvatar(
                radius: 15,
                backgroundColor: isActive ? _accent : const Color(0xFF252B3A),
                child: Text('${index + 1}'),
              ),
              title: Text(character?.name ?? 'Personagem removido'),
              subtitle: Text('Iniciativa ${combatant.initiative}'),
              trailing: widget.isMaster && character != null
                  ? IconButton(
                      tooltip: 'Editar iniciativa',
                      onPressed: _busy
                          ? null
                          : () => _editInitiative(combatant, character.name),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                    )
                  : null,
            );
          },
        ),
      ),
    ],
  );
}

class _GridResolutionDialog extends StatefulWidget {
  const _GridResolutionDialog({
    required this.currentCellSize,
    required this.columns,
    required this.rows,
  });

  final int currentCellSize;
  final int columns;
  final int rows;

  @override
  State<_GridResolutionDialog> createState() => _GridResolutionDialogState();
}

class _GridResolutionDialogState extends State<_GridResolutionDialog> {
  late final TextEditingController _cellSizeController;
  bool _customResolution = false;

  @override
  void initState() {
    super.initState();
    _cellSizeController = TextEditingController(
      text: '${widget.currentCellSize}',
    );
  }

  @override
  void dispose() {
    _cellSizeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customCellSize = int.tryParse(_cellSizeController.text);
    final canSave =
        !_customResolution ||
        (customCellSize != null &&
            customCellSize >= 12 &&
            customCellSize <= 128);
    return AlertDialog(
      backgroundColor: _panel,
      title: const Row(
        children: [
          Icon(Icons.public, color: _accent, size: 21),
          SizedBox(width: 9),
          Text('Configurações de Grid'),
        ],
      ),
      content: SizedBox(
        width: 390,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RadioListTile<bool>(
              contentPadding: EdgeInsets.zero,
              value: false,
              groupValue: _customResolution,
              activeColor: _accent,
              onChanged: (_) => setState(() => _customResolution = false),
              title: const Text(
                'Resolução atual',
                style: TextStyle(fontSize: 13),
              ),
              subtitle: Text(
                '${widget.columns} × ${widget.rows} células · ${widget.currentCellSize} px por célula',
                style: const TextStyle(fontSize: 11, color: Colors.white54),
              ),
            ),
            RadioListTile<bool>(
              contentPadding: EdgeInsets.zero,
              value: true,
              groupValue: _customResolution,
              activeColor: _accent,
              onChanged: (_) => setState(() => _customResolution = true),
              title: const Text(
                'Resolução personalizada',
                style: TextStyle(fontSize: 13),
              ),
            ),
            if (_customResolution)
              Padding(
                padding: const EdgeInsets.only(left: 48, right: 12),
                child: TextField(
                  controller: _cellSizeController,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Tamanho da célula em pixels',
                    hintText: '12 a 128',
                    suffixText: 'px',
                  ),
                ),
              ),
            const SizedBox(height: 10),
            const Text(
              'As linhas cobrem todo o tabuleiro. A grade continua ativa para a mesa; esta opção controla apenas a resolução visual.',
              style: TextStyle(
                fontSize: 11,
                color: Colors.white54,
                height: 1.4,
              ),
            ),
            if (_customResolution && !canSave)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Informe um valor entre 12 e 128 pixels.',
                  style: TextStyle(color: Color(0xFFE58C7E), fontSize: 11),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: canSave
              ? () => Navigator.pop(
                  context,
                  _customResolution ? customCellSize : widget.currentCellSize,
                )
              : null,
          style: FilledButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: const Color(0xFF061018),
          ),
          child: const Text('Aplicar'),
        ),
      ],
    );
  }
}

class _ScenarioImportDetails {
  const _ScenarioImportDetails(this.name, this.gridCellSize);
  final String name;
  final int gridCellSize;
}

class _ScenarioImportDialog extends StatefulWidget {
  const _ScenarioImportDialog({
    required this.initialName,
    required this.currentCellSize,
    required this.columns,
    required this.rows,
  });

  final String initialName;
  final int currentCellSize;
  final int columns;
  final int rows;

  @override
  State<_ScenarioImportDialog> createState() => _ScenarioImportDialogState();
}

class _ScenarioImportDialogState extends State<_ScenarioImportDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _cellSizeController;
  bool _customResolution = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _cellSizeController = TextEditingController(
      text: '${widget.currentCellSize}',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _cellSizeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customCellSize = int.tryParse(_cellSizeController.text);
    final canSave =
        _nameController.text.trim().isNotEmpty &&
        (!_customResolution ||
            (customCellSize != null &&
                customCellSize >= 12 &&
                customCellSize <= 128));
    return AlertDialog(
      backgroundColor: _panel,
      title: const Text('Importar Cenário'),
      content: SizedBox(
        width: 390,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameController,
              maxLength: 100,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Nome do cenário'),
            ),
            const SizedBox(height: 8),
            const Text(
              'Resolução do cenário',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            RadioListTile<bool>(
              contentPadding: EdgeInsets.zero,
              value: false,
              groupValue: _customResolution,
              activeColor: _accent,
              onChanged: (_) => setState(() => _customResolution = false),
              title: const Text(
                'Usar resolução atual',
                style: TextStyle(fontSize: 12),
              ),
              subtitle: Text(
                '${widget.columns} × ${widget.rows} células · ${widget.currentCellSize} px por célula',
                style: const TextStyle(fontSize: 10, color: Colors.white54),
              ),
            ),
            RadioListTile<bool>(
              contentPadding: EdgeInsets.zero,
              value: true,
              groupValue: _customResolution,
              activeColor: _accent,
              onChanged: (_) => setState(() => _customResolution = true),
              title: const Text(
                'Resolução personalizada',
                style: TextStyle(fontSize: 12),
              ),
            ),
            if (_customResolution)
              Padding(
                padding: const EdgeInsets.only(left: 48, right: 12),
                child: TextField(
                  controller: _cellSizeController,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Tamanho da célula',
                    suffixText: 'px',
                  ),
                ),
              ),
            if (!canSave)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Use um nome e uma resolução entre 12 e 128 pixels.',
                  style: TextStyle(color: Color(0xFFE58C7E), fontSize: 11),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: canSave
              ? () => Navigator.pop(
                  context,
                  _ScenarioImportDetails(
                    _nameController.text.trim(),
                    _customResolution
                        ? customCellSize!
                        : widget.currentCellSize,
                  ),
                )
              : null,
          style: FilledButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: const Color(0xFF061018),
          ),
          child: const Text('Importar'),
        ),
      ],
    );
  }
}

class ScenarioAssignmentDialog extends StatefulWidget {
  const ScenarioAssignmentDialog({
    required this.scenario,
    required this.participants,
    required this.characters,
    required this.initialParticipantIds,
    required this.initialCharacterIds,
  });

  final MapScenario scenario;
  final List<CampaignParticipant> participants;
  final List<GameCharacter> characters;
  final List<String> initialParticipantIds;
  final List<String> initialCharacterIds;

  @override
  State<ScenarioAssignmentDialog> createState() =>
      _ScenarioAssignmentDialogState();
}

class _ScenarioAssignmentDialogState extends State<ScenarioAssignmentDialog> {
  late final Set<String> _selectedParticipantIds;
  late final Set<String> _selectedCharacterIds;

  bool get _allPlayersSelected =>
      widget.participants.isNotEmpty &&
      widget.participants.every(
        (participant) => _selectedParticipantIds.contains(participant.id),
      );

  bool get _allCharactersSelected =>
      widget.characters.isNotEmpty &&
      widget.characters.every(
        (character) => _selectedCharacterIds.contains(character.id),
      );

  @override
  void initState() {
    super.initState();
    _selectedParticipantIds = widget.initialParticipantIds.toSet();
    _selectedCharacterIds = widget.initialCharacterIds.toSet();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = math.min(size.width - 64, 460.0);
    final height = (size.height * .64).clamp(280.0, 500.0).toDouble();
    return AlertDialog(
      backgroundColor: _panel,
      title: Text('Trocar cenário · ${widget.scenario.name}'),
      content: SizedBox(
        width: width,
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Quem vai ver este cenário?',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Todos os jogadores'),
              value: _allPlayersSelected,
              onChanged: widget.participants.isEmpty
                  ? null
                  : (selected) => setState(() {
                      if (selected == true) {
                        _selectedParticipantIds
                          ..clear()
                          ..addAll(
                            widget.participants.map(
                              (participant) => participant.id,
                            ),
                          );
                      } else {
                        _selectedParticipantIds.clear();
                      }
                    }),
            ),
            Expanded(
              flex: 2,
              child: widget.participants.isEmpty
                  ? const Center(
                      child: Text(
                        'Ainda não há jogadores na campanha.',
                        style: TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                    )
                  : ListView(
                      padding: EdgeInsets.zero,
                      children: [
                        for (final participant in widget.participants)
                          CheckboxListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.only(left: 14),
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(
                              participant.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            value: _selectedParticipantIds.contains(
                              participant.id,
                            ),
                            onChanged: (selected) => setState(() {
                              if (selected == true) {
                                _selectedParticipantIds.add(participant.id);
                              } else {
                                _selectedParticipantIds.remove(participant.id);
                              }
                            }),
                          ),
                      ],
                    ),
            ),
            const Divider(height: 16, color: _line),
            const Text(
              'Quem vai para este cenário?',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Todos os personagens'),
              value: _allCharactersSelected,
              onChanged: widget.characters.isEmpty
                  ? null
                  : (selected) => setState(() {
                      if (selected == true) {
                        _selectedCharacterIds
                          ..clear()
                          ..addAll(
                            widget.characters.map((character) => character.id),
                          );
                      } else {
                        _selectedCharacterIds.clear();
                      }
                    }),
            ),
            Expanded(
              flex: 3,
              child: widget.characters.isEmpty
                  ? const Center(
                      child: Text(
                        'Ainda não há personagens ou tokens.',
                        style: TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                    )
                  : ListView(
                      padding: EdgeInsets.zero,
                      children: [
                        for (final character in widget.characters)
                          CheckboxListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.only(left: 14),
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(
                              character.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              character.player,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            value: _selectedCharacterIds.contains(character.id),
                            onChanged: (selected) => setState(() {
                              if (selected == true) {
                                _selectedCharacterIds.add(character.id);
                              } else {
                                _selectedCharacterIds.remove(character.id);
                              }
                            }),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _selectedParticipantIds.isEmpty
              ? null
              : () => Navigator.pop(
                  context,
                  ScenarioAssignmentSelection(
                    participantIds: _selectedParticipantIds.toList(),
                    characterIds: _selectedCharacterIds.toList(),
                    allPlayers: _allPlayersSelected,
                  ),
                ),
          icon: const Icon(Icons.check_rounded),
          label: const Text('Aplicar cenário'),
        ),
      ],
    );
  }
}

class ScenarioLibraryDialog extends StatefulWidget {
  const ScenarioLibraryDialog({
    required this.library,
    required this.assetBase,
    required this.assetHeaders,
    required this.isMaster,
    required this.currentCellSize,
    required this.columns,
    required this.rows,
    required this.participants,
    required this.characters,
    required this.initialParticipantId,
    required this.onImport,
    required this.onUse,
    required this.onViewAsChanged,
    required this.onDelete,
  });

  final MapScenarioLibrary library;
  final String assetBase;
  final Map<String, String> assetHeaders;
  final bool isMaster;
  final int currentCellSize;
  final int columns;
  final int rows;
  final List<CampaignParticipant> participants;
  final List<GameCharacter> characters;
  final String? initialParticipantId;
  final Future<MapScenario?> Function() onImport;
  final Future<bool> Function(MapScenario, ScenarioAssignmentSelection) onUse;
  final Future<String?> Function(String?) onViewAsChanged;
  final Future<void> Function(String) onDelete;

  @override
  State<ScenarioLibraryDialog> createState() => _ScenarioLibraryDialogState();
}

class _ScenarioLibraryDialogState extends State<ScenarioLibraryDialog> {
  late List<MapScenario> _scenarios;
  late String? _activeScenarioId;
  late String? _selectedParticipantId;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _scenarios = [...widget.library.scenarios];
    _activeScenarioId = widget.library.activeScenarioId;
    _selectedParticipantId = widget.initialParticipantId;
  }

  String _assignedScenarioName(String participantId) {
    final scenarioId = widget.library.playerScenarioIds[participantId];
    if (scenarioId == null) return 'padrão';
    for (final scenario in _scenarios) {
      if (scenario.id == scenarioId) return scenario.name;
    }
    return 'padrão';
  }

  Future<ScenarioAssignmentSelection?> _promptAssignment(MapScenario scenario) {
    final existingAudience = widget.library.playerScenarioIds.entries
        .where((entry) => entry.value == scenario.id)
        .where(
          (entry) => widget.participants.any(
            (participant) => participant.id == entry.key,
          ),
        )
        .map((entry) => entry.key)
        .toList();
    final initialAudience = existingAudience.isNotEmpty
        ? existingAudience
        : scenario.id == widget.library.activeScenarioId
        ? widget.participants.map((participant) => participant.id).toList()
        : _selectedParticipantId == null
        ? <String>[]
        : [_selectedParticipantId!];
    final sceneId = 'scenario:${scenario.id}';
    final initialCharacters = widget.characters
        .where((character) => character.isVisibleInScene(sceneId))
        .map((character) => character.id)
        .toList();

    return showDialog<ScenarioAssignmentSelection>(
      context: context,
      builder: (_) => ScenarioAssignmentDialog(
        scenario: scenario,
        participants: widget.participants,
        characters: widget.characters,
        initialParticipantIds: initialAudience,
        initialCharacterIds: initialCharacters,
      ),
    );
  }

  Future<bool> _chooseAndApplyScenario(MapScenario scenario) async {
    final selection = await _promptAssignment(scenario);
    if (selection == null) return false;
    final applied = await widget.onUse(scenario, selection);
    if (!applied || !mounted) return applied;
    final viewerId = selection.allPlayers
        ? null
        : selection.participantIds.first;
    final activeScenarioId = await widget.onViewAsChanged(viewerId);
    if (mounted) {
      setState(() {
        _selectedParticipantId = viewerId;
        _activeScenarioId = activeScenarioId;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mapa, jogadores e tokens atualizados.')),
      );
    }
    return true;
  }

  Future<void> _importScenario() async {
    if (_busy || !widget.isMaster) return;
    setState(() => _busy = true);
    try {
      final scenario = await widget.onImport();
      if (scenario != null && mounted) {
        setState(() {
          _scenarios = [
            scenario,
            ..._scenarios.where((item) => item.id != scenario.id),
          ];
        });
        final activated = await _chooseAndApplyScenario(scenario);
        if (mounted && !activated) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Mapa importado, mas não aplicado.')),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _useScenario(MapScenario scenario) async {
    if (_busy || !widget.isMaster) return;
    setState(() => _busy = true);
    try {
      await _chooseAndApplyScenario(scenario);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteScenario(MapScenario scenario) async {
    if (_busy || !widget.isMaster) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('Excluir cenário?'),
        content: Text('“${scenario.name}” será removido da biblioteca.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE57373),
              foregroundColor: const Color(0xFF2A1111),
            ),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await widget.onDelete(scenario.id);
      if (mounted) {
        setState(() {
          _scenarios.removeWhere((item) => item.id == scenario.id);
          if (_activeScenarioId == scenario.id) _activeScenarioId = null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.sizeOf(context);
    final width = math.min(media.width - 32, 760.0);
    final height = math.min(media.height - 48, 620.0);
    final columns = width >= 620 ? 3 : 2;
    return Dialog(
      backgroundColor: _panel,
      insetPadding: const EdgeInsets.all(16),
      child: SizedBox(
        width: width,
        height: height,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 10, 8),
              child: Row(
                children: [
                  const Icon(Icons.image_outlined, color: _accent, size: 20),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Mapas da sessão',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: widget.isMaster && !_busy
                        ? _importScenario
                        : null,
                    tooltip: 'Importar Cenário',
                    icon: const Icon(Icons.add_circle_outline, color: _accent),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Fechar',
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: _line),
            if (widget.isMaster && widget.participants.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.visibility_outlined,
                      size: 18,
                      color: _accent,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Pré-visualizar como',
                      style: TextStyle(fontSize: 11, color: Colors.white70),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _selectedParticipantId ?? 'all',
                        underline: const SizedBox.shrink(),
                        items: [
                          const DropdownMenuItem(
                            value: 'all',
                            child: Text(
                              'Todos os jogadores',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          for (final participant in widget.participants)
                            DropdownMenuItem(
                              value: participant.id,
                              child: Text(
                                '${participant.displayName} · ${_assignedScenarioName(participant.id)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: _busy
                            ? null
                            : (value) async {
                                final participantId = value == 'all'
                                    ? null
                                    : value;
                                setState(
                                  () => _selectedParticipantId = participantId,
                                );
                                setState(() => _busy = true);
                                final activeScenarioId = await widget
                                    .onViewAsChanged(participantId);
                                if (mounted) {
                                  setState(() {
                                    _activeScenarioId = activeScenarioId;
                                    _busy = false;
                                  });
                                }
                              },
                      ),
                    ),
                  ],
                ),
              ),
            if (widget.isMaster && widget.participants.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(40, 0, 14, 8),
                child: Text(
                  _selectedParticipantId == null
                      ? 'Ao trocar, escolha quem verá o mapa e quem vai para ele.'
                      : 'A prévia mostra o mapa atribuído a este jogador.',
                  style: const TextStyle(color: Colors.white54, fontSize: 10),
                ),
              ),
            Expanded(
              child: _scenarios.isEmpty
                  ? const Center(
                      child: Text(
                        'Sem cenários importados',
                        style: TextStyle(color: Colors.white54, fontSize: 13),
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.all(14),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.25,
                      ),
                      itemCount: _scenarios.length,
                      itemBuilder: (context, index) {
                        final scenario = _scenarios[index];
                        return _ScenarioCard(
                          scenario: scenario,
                          imageUrl: '${widget.assetBase}/${scenario.assetId}',
                          imageHeaders: widget.assetHeaders,
                          isActive: scenario.id == _activeScenarioId,
                          isMaster: widget.isMaster,
                          onUse: () => _useScenario(scenario),
                          onDelete: () => _deleteScenario(scenario),
                        );
                      },
                    ),
            ),
            if (_busy)
              const LinearProgressIndicator(
                minHeight: 2,
                color: _accent,
                backgroundColor: _panel,
              ),
          ],
        ),
      ),
    );
  }
}

class _ScenarioCard extends StatefulWidget {
  const _ScenarioCard({
    required this.scenario,
    required this.imageUrl,
    required this.imageHeaders,
    required this.isActive,
    required this.isMaster,
    required this.onUse,
    required this.onDelete,
  });

  final MapScenario scenario;
  final String imageUrl;
  final Map<String, String> imageHeaders;
  final bool isActive;
  final bool isMaster;
  final VoidCallback onUse;
  final VoidCallback onDelete;

  @override
  State<_ScenarioCard> createState() => _ScenarioCardState();
}

class _ScenarioCardState extends State<_ScenarioCard> {
  @override
  Widget build(BuildContext context) {
    const showActions = true;
    return ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF090B12),
          border: Border.all(
            color: widget.isActive ? _accent : _line,
            width: widget.isActive ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              widget.imageUrl,
              headers: widget.imageHeaders,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => const Center(
                child: Icon(Icons.broken_image_outlined, color: Colors.white38),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(9, 20, 9, 8),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Color(0xEE10120F)],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.scenario.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${widget.scenario.gridCellSize} px por célula',
                      style: const TextStyle(
                        fontSize: 9,
                        color: Colors.white54,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.isMaster)
              Positioned(
                left: 4,
                top: 4,
                child: IgnorePointer(
                  ignoring: !showActions,
                  child: AnimatedOpacity(
                    opacity: showActions ? 1 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: Tooltip(
                      message: 'Trocar cenário',
                      child: Material(
                        color: const Color(0xDD191C18),
                        shape: const CircleBorder(),
                        child: IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: widget.onUse,
                          icon: const Icon(
                            Icons.arrow_upward_rounded,
                            size: 18,
                            color: _accent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (widget.isActive)
              const Positioned(
                right: 7,
                bottom: 47,
                child: Icon(Icons.check_circle, color: _accent, size: 17),
              ),
            if (widget.isMaster)
              Positioned(
                right: 4,
                top: 4,
                child: IgnorePointer(
                  ignoring: !showActions,
                  child: AnimatedOpacity(
                    opacity: showActions ? 1 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: Tooltip(
                      message: 'Excluir',
                      child: Material(
                        color: const Color(0xDD321A1A),
                        shape: const CircleBorder(),
                        child: IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: widget.onDelete,
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 17,
                            color: Color(0xFFFF8D8D),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  const _MapPainter({
    this.showPath = true,
    this.showGrid = true,
    this.cellSize = 34,
    this.roads = const [],
    required this.worldWidth,
    required this.worldHeight,
  });
  final bool showPath;
  final bool showGrid;
  final int cellSize;
  final List<MapEditorRoad> roads;
  final double worldWidth;
  final double worldHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final transform = MapEditorCoordinateTransform(
      worldWidth: worldWidth,
      worldHeight: worldHeight,
      canvasSize: size,
    );
    if (showGrid) {
      final grid = Paint()
        ..color = const Color(0x16D2D4B2)
        ..strokeWidth = 1;
      for (var x = 0.0; x < size.width; x += cellSize) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
      }
      if (size.width % cellSize != 0) {
        canvas.drawLine(
          Offset(size.width, 0),
          Offset(size.width, size.height),
          grid,
        );
      }
      for (var y = 0.0; y < size.height; y += cellSize) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
      }
      if (size.height % cellSize != 0) {
        canvas.drawLine(
          Offset(0, size.height),
          Offset(size.width, size.height),
          grid,
        );
      }
    }
    if (showPath) {
      final border = Paint()
        ..color = const Color(0x445E6046)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(18, 18, size.width - 36, size.height - 36),
          const Radius.circular(10),
        ),
        border,
      );
      final pathPaint = Paint()
        ..color = const Color(0x358F8465)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round;
      final path = Path()
        ..moveTo(size.width * .1, size.height * .74)
        ..cubicTo(
          size.width * .31,
          size.height * .82,
          size.width * .39,
          size.height * .48,
          size.width * .58,
          size.height * .54,
        )
        ..cubicTo(
          size.width * .72,
          size.height * .59,
          size.width * .82,
          size.height * .35,
          size.width * .92,
          size.height * .39,
        );
      canvas.drawPath(path, pathPaint);
    }

    for (final road in roads) {
      if (road.points.length < 2) continue;
      final start = transform.worldToCanvas(
        Offset(road.points.first.x, road.points.first.y),
      );
      final path = Path()..moveTo(start.dx, start.dy);
      for (final point in road.points.skip(1)) {
        final canvasPoint = transform.worldToCanvas(Offset(point.x, point.y));
        path.lineTo(canvasPoint.dx, canvasPoint.dy);
      }
      final color = Color(int.parse(road.color.replaceFirst('#', '0xFF')));
      final roadPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.shortestSide * road.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, roadPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) =>
      oldDelegate is! _MapPainter ||
      oldDelegate.showPath != showPath ||
      oldDelegate.showGrid != showGrid ||
      oldDelegate.cellSize != cellSize ||
      oldDelegate.roads != roads ||
      oldDelegate.worldWidth != worldWidth ||
      oldDelegate.worldHeight != worldHeight;
}

class _MapDecoration extends StatelessWidget {
  const _MapDecoration({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Opacity(
    opacity: .67,
    child: Row(
      children: [
        Icon(icon, size: 13, color: const Color(0xFFD8CBA7)),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            fontSize: 8,
            letterSpacing: 1.2,
            color: Color(0xFFD8CBA7),
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  );
}

class _MapToken extends StatelessWidget {
  const _MapToken({
    required this.character,
    required this.rotation,
    required this.scale,
    required this.showName,
  });
  final GameCharacter character;
  final double rotation, scale;
  final bool showName;
  @override
  Widget build(BuildContext context) {
    final diameter = 46 * scale;
    return SizedBox(
      width: diameter,
      height: diameter,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: diameter,
            height: diameter,
            decoration: BoxDecoration(
              color: character.color,
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFFF3F6FF),
                width: 2 * scale,
              ),
              boxShadow: [
                BoxShadow(
                  color: character.color.withValues(alpha: .38),
                  blurRadius: 16 * scale,
                ),
              ],
            ),
            child: AnimatedRotation(
              turns: rotation / 360,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              child: character.tokenImageProvider != null
                  ? ClipOval(
                      child: Image(
                        image: character.tokenImageProvider!,
                        width: diameter,
                        height: diameter,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        errorBuilder: (_, __, ___) => Icon(
                          Icons.person,
                          color: const Color(0xFF211F1A),
                          size: 22 * scale,
                        ),
                      ),
                    )
                  : Icon(
                      character.id == 'aria'
                          ? Icons.visibility
                          : character.id == 'bram'
                          ? Icons.shield_outlined
                          : Icons.auto_awesome,
                      color: const Color(0xFF211F1A),
                      size: 22 * scale,
                    ),
            ),
          ),
          if (showName)
            Positioned(
              top: diameter + 4,
              left: -36,
              right: -36,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xE6121410),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Text(
                    character.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RightPanel extends StatelessWidget {
  const _RightPanel({
    required this.characters,
    required this.activity,
    required this.lastRoll,
    required this.rolling,
    required this.onRoll,
    this.compact = false,
  });
  final List<GameCharacter> characters;
  final List<ActivityItem> activity;
  final Map<String, dynamic>? lastRoll;
  final bool rolling, compact;
  final ValueChanged<String> onRoll;
  @override
  Widget build(BuildContext context) {
    final dense = MediaQuery.sizeOf(context).height < 740;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF070A11),
        border: Border(left: BorderSide(color: _line)),
      ),
      child: compact
          ? Row(
              children: [
                Expanded(
                  child: _CharacterList(characters: characters, compact: true),
                ),
                Container(width: 1, color: _line),
                Expanded(
                  child: _DicePanel(
                    lastRoll: lastRoll,
                    rolling: rolling,
                    onRoll: onRoll,
                    compact: true,
                  ),
                ),
              ],
            )
          : Column(
              children: [
                _PanelTitle(
                  title: 'PERSONAGENS',
                  trailing: '${characters.length}',
                  dense: dense,
                ),
                Expanded(
                  flex: dense ? 3 : 4,
                  child: _CharacterList(characters: characters),
                ),
                const Divider(height: 1, color: _line),
                _PanelTitle(
                  title: 'ROLAGEM RÁPIDA',
                  trailing: 'DADOS',
                  dense: dense,
                ),
                _DicePanel(
                  lastRoll: lastRoll,
                  rolling: rolling,
                  onRoll: onRoll,
                  compact: dense,
                ),
                const Divider(height: 1, color: _line),
                _PanelTitle(
                  title: 'ATIVIDADE',
                  trailing: 'AO VIVO',
                  dense: dense,
                ),
                Expanded(
                  flex: dense ? 2 : 3,
                  child: _ActivityList(activity: activity),
                ),
              ],
            ),
    );
  }
}

class _PanelTitle extends StatelessWidget {
  const _PanelTitle({
    required this.title,
    required this.trailing,
    this.dense = false,
  });
  final String title, trailing;
  final bool dense;
  @override
  Widget build(BuildContext context) => Padding(
    padding: dense
        ? const EdgeInsets.fromLTRB(12, 8, 12, 5)
        : const EdgeInsets.fromLTRB(16, 15, 15, 9),
    child: Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 10,
            letterSpacing: 1.1,
            fontWeight: FontWeight.bold,
            color: Colors.white70,
          ),
        ),
        const Spacer(),
        Text(
          trailing,
          style: const TextStyle(
            fontSize: 9,
            color: Colors.white38,
            letterSpacing: .7,
          ),
        ),
      ],
    ),
  );
}

class _CharacterList extends StatelessWidget {
  const _CharacterList({required this.characters, this.compact = false});
  final List<GameCharacter> characters;
  final bool compact;
  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(compact ? 9 : 15, 0, compact ? 9 : 15, 10),
    children: characters.map((character) {
      final ratio = character.canViewSheet && character.maxHp > 0
          ? character.hp / character.maxHp
          : 0.0;
      return Container(
        margin: const EdgeInsets.only(bottom: 7),
        padding: EdgeInsets.all(compact ? 8 : 10),
        decoration: BoxDecoration(
          color: _panel,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _line),
        ),
        child: Row(
          children: [
            Container(
              width: compact ? 32 : 36,
              height: compact ? 32 : 36,
              decoration: BoxDecoration(
                color: character.color.withValues(alpha: .2),
                borderRadius: BorderRadius.circular(9),
              ),
              child: character.tokenImage == null
                  ? Icon(Icons.person, size: 18, color: character.color)
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Image(
                        image: character.tokenImageProvider!,
                        fit: BoxFit.cover,
                      ),
                    ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    character.name,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    character.canViewSheet
                        ? 'Nv. ${character.level} · ${character.className}'
                        : 'Ficha privada',
                    style: const TextStyle(fontSize: 10, color: Colors.white54),
                  ),
                  if (character.canViewSheet) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 4,
                        backgroundColor: const Color(0xFF252B3A),
                        color: ratio < .35 ? const Color(0xFFE27D6F) : _accent,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (character.canViewSheet)
              Text(
                '${character.hp}/${character.maxHp}',
                style: const TextStyle(fontSize: 10, color: Colors.white70),
              ),
          ],
        ),
      );
    }).toList(),
  );
}

class _DicePanel extends StatefulWidget {
  const _DicePanel({
    required this.lastRoll,
    required this.rolling,
    required this.onRoll,
    this.compact = false,
  });
  final Map<String, dynamic>? lastRoll;
  final bool rolling, compact;
  final ValueChanged<String> onRoll;

  @override
  State<_DicePanel> createState() => _DicePanelState();
}

class _DicePanelState extends State<_DicePanel> {
  static const _sides = [4, 6, 8, 10, 12, 20, 100];
  int _count = 1;
  int _selectedSides = 20;

  @override
  Widget build(BuildContext context) {
    final notation = '${_count == 1 ? '' : _count}d$_selectedSides';
    return Padding(
      padding: EdgeInsets.fromLTRB(
        widget.compact ? 9 : 15,
        widget.compact ? 9 : 0,
        widget.compact ? 9 : 15,
        12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!widget.compact) const SizedBox(height: 2),
          if (widget.lastRoll != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF0F1320),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF273044)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.casino_outlined, color: _accent, size: 16),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      '${widget.lastRoll!['notation']} · ${(widget.lastRoll!['dice'] as List).join(' + ')}${(widget.lastRoll!['modifier'] as int) == 0 ? '' : ' ${widget.lastRoll!['modifier']}'}',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white70,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${widget.lastRoll!['total']}',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: _accent,
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'QUANTIDADE DE DADOS',
                  style: TextStyle(
                    fontSize: 9,
                    letterSpacing: .8,
                    color: Colors.white54,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                onPressed: _count > 1 ? () => setState(() => _count--) : null,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 30,
                ),
                icon: const Icon(Icons.remove, size: 15),
                tooltip: 'Remover um dado',
              ),
              Container(
                width: 31,
                height: 25,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF151B2E),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$_count',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              IconButton(
                onPressed: _count < 20 ? () => setState(() => _count++) : null,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 30,
                ),
                icon: const Icon(Icons.add, size: 15),
                tooltip: 'Adicionar um dado',
              ),
            ],
          ),
          const SizedBox(height: 3),
          Wrap(
            spacing: 5,
            runSpacing: 3,
            children: _sides.map((sides) {
              final selected = sides == _selectedSides;
              return ChoiceChip(
                label: Text('d$sides'),
                selected: selected,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                labelStyle: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: selected ? const Color(0xFF061018) : Colors.white70,
                ),
                backgroundColor: const Color(0xFF111522),
                selectedColor: _accent,
                side: BorderSide(color: selected ? _accent : _line),
                onSelected: (_) => setState(() => _selectedSides = sides),
              );
            }).toList(),
          ),
          const SizedBox(height: 7),
          SizedBox(
            width: double.infinity,
            height: 35,
            child: FilledButton.icon(
              onPressed: widget.rolling ? null : () => widget.onRoll(notation),
              icon: widget.rolling
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.casino_outlined, size: 16),
              label: Text(
                widget.rolling ? 'ROLANDO…' : 'Rolar $notation',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: const Color(0xFF061018),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityList extends StatelessWidget {
  const _ActivityList({required this.activity});
  final List<ActivityItem> activity;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(15, 0, 15, 9),
    children: activity.take(6).map((item) {
      final icon = item.type == 'dice'
          ? Icons.casino_outlined
          : item.type == 'person'
          ? Icons.person_add_alt
          : item.type == 'move'
          ? Icons.open_with
          : item.type == 'ping'
          ? Icons.location_on_rounded
          : Icons.auto_awesome;
      return Padding(
        padding: const EdgeInsets.only(bottom: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              size: 15,
              color: item.type == 'dice' || item.type == 'ping'
                  ? _accent
                  : Colors.white38,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                item.text,
                style: const TextStyle(
                  fontSize: 10,
                  color: Colors.white70,
                  height: 1.35,
                ),
              ),
            ),
            Text(
              item.time,
              style: const TextStyle(fontSize: 9, color: Colors.white38),
            ),
          ],
        ),
      );
    }).toList(),
  );
}

class _BottomBar extends StatelessWidget {
  const _BottomBar();
  @override
  Widget build(BuildContext context) => Container(
    height: 34,
    padding: const EdgeInsets.symmetric(horizontal: 19),
    decoration: const BoxDecoration(
      color: Color(0xFF070A11),
      border: Border(top: BorderSide(color: _line)),
    ),
    child: const Row(
      children: [
        Icon(Icons.lock_outline, size: 12, color: _accent),
        SizedBox(width: 6),
        Text(
          'SESSÃO PRIVADA',
          style: TextStyle(
            fontSize: 9,
            letterSpacing: .8,
            color: Colors.white60,
          ),
        ),
        Spacer(),
        Icon(Icons.sync, size: 12, color: _accent),
        SizedBox(width: 5),
        Text(
          'Sincronizado',
          style: TextStyle(fontSize: 9, color: Colors.white60),
        ),
      ],
    ),
  );
}
