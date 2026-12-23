import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'dnd_character_builder.dart';
import 'legacy_character_builds.dart';
import 'ordem_paranormal_rules.dart';

const _sheetBg = Color(0xFF090B12);
const _sheetPanel = Color(0xFF0F1320);
const _sheetPanelSoft = Color(0xFF131829);
const _sheetLine = Color(0xFF252B3A);

/// Dados mínimos para desenhar uma ficha somente leitura no tabuleiro.
class CharacterSheetData {
  const CharacterSheetData({
    required this.name,
    required this.player,
    required this.system,
    required this.kindLabel,
    required this.className,
    required this.level,
    required this.hp,
    required this.maxHp,
    required this.fields,
    this.tokenImage,
  });

  final String name;
  final String player;
  final String system;
  final String kindLabel;
  final String className;
  final int level;
  final int hp;
  final int maxHp;
  final Map<String, String> fields;
  final ImageProvider? tokenImage;
}

enum _SheetSystem { ordem, dnd, generic, creature }

class _PentagramPainter extends CustomPainter {
  const _PentagramPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * .45;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15;
    canvas.drawCircle(center, radius, paint);
    final points = List.generate(5, (index) {
      final angle = -math.pi / 2 + index * math.pi * 2 / 5;
      return Offset(
        center.dx + math.cos(angle) * radius * .76,
        center.dy + math.sin(angle) * radius * .76,
      );
    });
    final path = Path()..moveTo(points[0].dx, points[0].dy);
    for (final index in const [2, 4, 1, 3, 0]) {
      path.lineTo(points[index].dx, points[index].dy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _PentagramPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _SpinningPentagram extends StatelessWidget {
  const _SpinningPentagram({required this.color, this.size = 62});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 1400),
    curve: Curves.linear,
    child: CustomPaint(
      size: Size.square(size),
      painter: _PentagramPainter(color.withValues(alpha: .8)),
    ),
    builder: (context, turns, child) =>
        Transform.rotate(angle: turns * math.pi * 2, child: child),
  );
}

class CharacterSheetView extends StatefulWidget {
  const CharacterSheetView({
    super.key,
    required this.data,
    this.accent = const Color(0xFF00D2FF),
    this.initialTab = 0,
  });

  final CharacterSheetData data;
  final Color accent;
  final int initialTab;

  @override
  State<CharacterSheetView> createState() => _CharacterSheetViewState();
}

class _CharacterSheetViewState extends State<CharacterSheetView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late final _SheetSystem _kind;
  OrdemCharacterBuild? _ordem;
  Dnd5eCharacterBuild? _dnd;
  late final Future<List<OrdemRitualDefinition>>? _ritualCatalog;

  List<String> get _tabLabels => switch (_kind) {
    _SheetSystem.creature => const ['Perfil', 'Defesas', 'Ações', 'Descrição'],
    _SheetSystem.ordem => const [
      'Ficha',
      'Combate',
      'Perícias',
      'Habilidades',
      'Poder de Origem',
      'Poderes Gerais',
      'Habilidades de Classe',
      'Poderes de Classe',
      'Habilidades de Trilha',
      'Poderes Paranormais',
      'Rituais',
      'Inventário',
      'Descrição',
    ],
    _SheetSystem.dnd => const [
      'Resumo',
      'Ações',
      'Perícias',
      'Magias',
      'Equipamento',
      'História',
    ],
    _SheetSystem.generic => const [
      'Resumo',
      'Combate',
      'Perícias',
      'Poderes',
      'Itens',
      'Anotações',
    ],
  };

  List<IconData> get _tabIcons => switch (_kind) {
    _SheetSystem.creature => const [
      Icons.pest_control_outlined,
      Icons.shield_outlined,
      Icons.gavel_outlined,
      Icons.menu_book_outlined,
    ],
    _SheetSystem.ordem => const [
      Icons.badge_outlined,
      Icons.gavel_outlined,
      Icons.fact_check_outlined,
      Icons.auto_awesome_outlined,
      Icons.history_edu_outlined,
      Icons.auto_awesome_outlined,
      Icons.shield_outlined,
      Icons.bolt_outlined,
      Icons.route_outlined,
      Icons.blur_on_outlined,
      Icons.auto_fix_high_outlined,
      Icons.backpack_outlined,
      Icons.menu_book_outlined,
    ],
    _SheetSystem.dnd => const [
      Icons.badge_outlined,
      Icons.gavel_outlined,
      Icons.fact_check_outlined,
      Icons.auto_awesome_outlined,
      Icons.backpack_outlined,
      Icons.history_edu_outlined,
    ],
    _SheetSystem.generic => const [
      Icons.dashboard_outlined,
      Icons.gavel_outlined,
      Icons.fact_check_outlined,
      Icons.bolt_outlined,
      Icons.inventory_2_outlined,
      Icons.notes_outlined,
    ],
  };

  Map<String, String> get _fields => widget.data.fields;

  @override
  void initState() {
    super.initState();
    final kindLabel = widget.data.kindLabel.toLowerCase();
    final isCreature = kindLabel.contains('criatura');
    final isNpc =
        kindLabel == 'npc' || kindLabel.contains('personagem não jogador');
    _ordem = isCreature || isNpc ? null : _readOrdemBuild();
    _dnd = _readDndBuild();
    _kind = isCreature
        ? _SheetSystem.creature
        : isNpc
        ? _SheetSystem.generic
        : _ordem != null
        ? _SheetSystem.ordem
        : _dnd != null
        ? _SheetSystem.dnd
        : _SheetSystem.generic;
    _ritualCatalog = _kind == _SheetSystem.ordem
        ? OrdemParanormalRules.loadCoreRituals()
        : null;
    _tabs = TabController(
      length: _tabLabels.length,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, _tabLabels.length - 1),
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  bool get _isOrdemSystem => widget.data.system.toLowerCase().contains('ordem');

  bool get _isDndSystem {
    final system = widget.data.system.toLowerCase();
    return system.contains('d&d') ||
        system.contains('dnd') ||
        system.contains('5e');
  }

  OrdemCharacterBuild? _readOrdemBuild() {
    final raw = _fields['homedice.ordem.character.v1'];
    final hasEncoded = raw != null && raw.trim().isNotEmpty;
    if (!hasEncoded && !_isOrdemSystem) return null;
    final parsed = readOrdemBuildMap(
      _fields,
      force: _isOrdemSystem,
      fallbackClassName: widget.data.className,
      fallbackLevel: widget.data.level,
      fallbackHp: widget.data.hp,
    );
    if (parsed == null) return null;
    final build = OrdemCharacterBuild.fromJson(parsed);
    if (build.className.isEmpty && _fields['cris.source'] != 'C.R.I.S.') {
      return null;
    }
    return build;
  }

  Dnd5eCharacterBuild? _readDndBuild() {
    final raw = _fields['homedice.dnd.character.v1'];
    final hasEncoded = raw != null && raw.trim().isNotEmpty;
    if (!hasEncoded && !_isDndSystem) return null;
    final parsed = readDndBuildMap(
      _fields,
      force: _isDndSystem,
      fallbackClassName: widget.data.className,
      fallbackLevel: widget.data.level,
      fallbackHp: widget.data.hp,
      fallbackMaxHp: widget.data.maxHp,
    );
    if (parsed == null) return null;
    return Dnd5eCharacterBuild.fromJson(parsed);
  }

  String _plain(Object? value) => (value?.toString() ?? '')
      .replaceAll(
        RegExp(r'<br\s*/?>|</(p|li|div)>', caseSensitive: false),
        '\n',
      )
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', '’')
      .replaceAll(RegExp(r'[ \t]+'), ' ')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();

  String _field(String key) => _plain(_fields[key]);

  bool _isTechnical(String key) {
    final lower = key.toLowerCase();
    final normalized = lower.replaceAll(RegExp(r'[^a-z0-9]'), '');
    return normalized == 'id' ||
        normalized.endsWith('id') ||
        normalized == 'uid' ||
        normalized == 'homediceordemcharacterv1' ||
        normalized == 'homedicedndcharacterv1' ||
        normalized.startsWith('homedice') ||
        normalized.startsWith('cris') ||
        normalized.contains('url') ||
        normalized.contains('path') ||
        normalized.contains('image') ||
        normalized.contains('picture') ||
        normalized.contains('automation') ||
        normalized.startsWith('itemslimit') ||
        normalized == 'source' ||
        normalized == 'schemaversion' ||
        normalized == 'rulessource' ||
        RegExp(
          r'^(skills|powers|attacks|inventory|rituals)\[\d+\]\.',
          caseSensitive: false,
        ).hasMatch(key) ||
        RegExp(r'^(attacks|inventory|powers|rituals)\[\d+\]').hasMatch(lower);
  }

  bool _isDescriptionKey(String key) {
    final lower = key.toLowerCase();
    return lower.startsWith('descrição') ||
        lower.startsWith('descricao') ||
        lower.startsWith('description.') ||
        lower.startsWith('descricao.') ||
        lower.contains('anota') ||
        lower.contains('história') ||
        lower.contains('historia') ||
        lower.contains('aparência') ||
        lower.contains('aparencia') ||
        lower.contains('personalidade') ||
        lower.contains('objetivo') ||
        lower.contains('backstory') ||
        lower.contains('conceito');
  }

  bool _isCombatKey(String key) {
    final lower = key.toLowerCase();
    return lower.contains('pv') ||
        lower.contains('hp') ||
        lower.contains('vida') ||
        lower.contains('defesa') ||
        lower.contains('armadura') ||
        lower == 'ca' ||
        lower.contains('iniciativa') ||
        lower.contains('deslocamento') ||
        lower.contains('velocidade') ||
        lower.contains('resist') ||
        lower.contains('profici') ||
        lower.contains('xp') ||
        lower.contains('nível') ||
        lower.contains('nivel') ||
        lower.contains('ataque') ||
        lower.contains('attack') ||
        lower.contains('dano') ||
        lower.contains('damage') ||
        lower.contains('sanidade') ||
        lower == 'pe' ||
        lower.startsWith('pe ') ||
        lower.contains('pontos de esfor') ||
        lower == 'nex';
  }

  bool _isSkillKey(String key) {
    final lower = key.toLowerCase();
    return lower.contains('perícia') ||
        lower.contains('pericia') ||
        lower.contains('skill') ||
        lower.contains('treinamento');
  }

  bool _isAbilityKey(String key) {
    final lower = key.toLowerCase();
    return lower.contains('poder') ||
        lower.contains('power') ||
        lower.contains('habilidade') ||
        lower.contains('ability') ||
        lower.contains('feature') ||
        lower.contains('magia') ||
        lower.contains('spell') ||
        lower.contains('ritual') ||
        lower.contains('traço') ||
        lower.contains('traco') ||
        lower.contains('feitiço') ||
        lower.contains('feitico') ||
        lower.contains('talento');
  }

  bool _isInventoryKey(String key) {
    final lower = key.toLowerCase();
    return lower.contains('invent') ||
        lower.contains('equipament') ||
        lower.contains('equipment') ||
        lower.contains('item') ||
        lower.contains('arma') ||
        lower.contains('weapon') ||
        lower.contains('proteç') ||
        lower.contains('protec') ||
        lower.contains('carga') ||
        lower.contains('moeda');
  }

  static const _attributeLabels = {
    'força': 'Força',
    'forca': 'Força',
    'str': 'Força',
    'strength': 'Força',
    'destreza': 'Destreza',
    'dex': 'Destreza',
    'dexterity': 'Destreza',
    'agilidade': 'Agilidade',
    'constituição': 'Constituição',
    'constituicao': 'Constituição',
    'con': 'Constituição',
    'constitution': 'Constituição',
    'inteligência': 'Inteligência',
    'inteligencia': 'Inteligência',
    'int': 'Inteligência',
    'intelligence': 'Inteligência',
    'intelecto': 'Intelecto',
    'sabedoria': 'Sabedoria',
    'wis': 'Sabedoria',
    'wisdom': 'Sabedoria',
    'presença': 'Presença',
    'presenca': 'Presença',
    'pre': 'Presença',
    'presence': 'Presença',
    'carisma': 'Carisma',
    'cha': 'Carisma',
    'charisma': 'Carisma',
    'vigor': 'Vigor',
    'vig': 'Vigor',
  };

  String? _attributeToken(String key) {
    for (final segment in key.toLowerCase().split('.')) {
      final token = segment.trim();
      if (_attributeLabels.containsKey(token)) return token;
    }
    return null;
  }

  bool _isAttributeKey(String key) => _attributeToken(key) != null;

  String _attributeLabel(String key) {
    final token = _attributeToken(key);
    return token == null ? key : _attributeLabels[token]!;
  }

  List<String> _lines(String value) => value
      .split(RegExp(r'\n|;'))
      .map((line) => line.replaceFirst(RegExp(r'^[-•*]\s*'), '').trim())
      .where((line) => line.isNotEmpty)
      .toList();

  List<String> _fieldLines(List<String> keys) {
    for (final key in keys) {
      final value = _field(key);
      if (value.isNotEmpty) return _lines(value);
    }
    return const [];
  }

  List<Map<String, dynamic>> _structuredList(String name) {
    final raw = _fields[name];
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
    } catch (_) {}
    final pattern = RegExp(
      '^${RegExp.escape(name)}\\[(\\d+)\\]\\.(.+)\$',
      caseSensitive: false,
    );
    final indexed = <int, Map<String, dynamic>>{};
    for (final entry in _fields.entries) {
      final match = pattern.firstMatch(entry.key);
      if (match == null) continue;
      indexed.putIfAbsent(
        int.parse(match.group(1)!),
        () => {},
      )[match.group(2)!] = entry.value;
    }
    final ordered = indexed.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return ordered.map((entry) => entry.value).toList();
  }

  String _itemName(Map<String, dynamic> item) {
    for (final key in const [
      'name',
      'itemName',
      'title',
      'powerName',
      'ritualName',
    ]) {
      final value = _plain(item[key]);
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  String _itemDetail(Map<String, dynamic> item) {
    for (final key in const ['description', 'effect', 'details', 'summary']) {
      final value = _plain(item[key]);
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    return Container(
      decoration: BoxDecoration(
        color: _sheetBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _sheetLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _header(accent),
          Material(
            color: _sheetPanel,
            child: TabBar(
              controller: _tabs,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: accent,
              unselectedLabelColor: Colors.white54,
              indicatorColor: accent,
              dividerColor: _sheetLine,
              tabs: [
                for (var index = 0; index < _tabLabels.length; index++)
                  Tab(
                    height: 42,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_tabIcons[index], size: 15),
                        const SizedBox(width: 6),
                        Text(
                          _tabLabels[index],
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: (MediaQuery.sizeOf(context).height - 250).clamp(
              200.0,
              520.0,
            ),
            child: TabBarView(controller: _tabs, children: _tabContent(accent)),
          ),
        ],
      ),
    );
  }

  List<Widget> _tabContent(Color accent) {
    if (_kind == _SheetSystem.creature) {
      return [
        _creatureProfileTab(accent),
        _creatureDefensesTab(accent),
        _creatureActionsTab(accent),
        _creatureDescriptionTab(accent),
      ];
    }
    final common = <Widget>[
      _sheetTab(accent),
      _combatTab(accent),
      _skillsTab(accent),
      _abilitiesTab(accent),
    ];
    if (_kind == _SheetSystem.ordem) {
      return [
        ...common,
        for (final category in const [
          'Poder de Origem',
          'Poderes Gerais',
          'Habilidades de Classe',
          'Poderes de Classe',
          'Habilidades de Trilha',
          'Poderes Paranormais',
        ])
          _ordemAbilityCategoryTab(category, accent),
        _rituaisTab(accent),
        _inventoryTab(accent),
        _descriptionTab(accent),
      ];
    }
    return [...common, _inventoryTab(accent), _descriptionTab(accent)];
  }

  String _creatureValue(List<String> keys) => _fieldAny(keys);

  Widget _creatureProfileTab(Color accent) => _tabBody([
    _panel(
      'Identificação e presença',
      Icons.pest_control_outlined,
      accent,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _infoRow('Tipo', _creatureValue(['Tipo de ameaça', 'Tipo'])),
          _infoRow(
            'Elemento principal',
            _creatureValue(['Elemento principal', 'Elemento']),
          ),
          _infoRow(
            'Elementos secundários',
            _creatureValue(['Elementos secundários']),
          ),
          _infoRow('Tamanho', _creatureValue(['Tamanho'])),
          _infoRow('VD', _creatureValue(['VD', 'Nível de ameaça'])),
          _infoRow('NEX', _creatureValue(['NEX'])),
          _infoRow(
            'Presença perturbadora',
            _creatureValue(['Presença perturbadora']),
          ),
          _infoRow('Sentidos', _creatureValue(['Sentidos'])),
          _infoRow('Percepção', _creatureValue(['Percepção'])),
          _infoRow('Iniciativa', _creatureValue(['Iniciativa'])),
          _infoRow('Deslocamento', _creatureValue(['Deslocamento'])),
          _infoRow('Atributos', _creatureValue(['Atributos'])),
        ],
      ),
    ),
  ]);

  Widget _creatureDefensesTab(Color accent) => _tabBody([
    _panel(
      'Combate e resistências',
      Icons.shield_outlined,
      accent,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _infoRow('Defesa', _creatureValue(['Defesa'])),
          _infoRow('PV', _creatureValue(['PV', 'Pontos de vida'])),
          _infoRow('Machucado', _creatureValue(['Machucado'])),
          _infoRow('Fortitude', _creatureValue(['Fortitude'])),
          _infoRow('Reflexos', _creatureValue(['Reflexos'])),
          _infoRow('Vontade', _creatureValue(['Vontade'])),
          _infoRow('Imunidades', _creatureValue(['Imunidades'])),
          _infoRow('Resistências', _creatureValue(['Resistências'])),
          _infoRow('Vulnerabilidades', _creatureValue(['Vulnerabilidades'])),
        ],
      ),
    ),
  ]);

  Widget _creatureActionsTab(Color accent) => _tabBody([
    _panel(
      'Características e ações',
      Icons.gavel_outlined,
      accent,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _infoRow('Perícias', _creatureValue(['Perícias'])),
          _infoRow(
            'Características',
            _creatureValue(['Características e ações', 'Habilidades']),
          ),
          _infoRow('Ataques', _creatureValue(['Ataques'])),
        ],
      ),
    ),
  ]);

  Widget _creatureDescriptionTab(Color accent) => _tabBody([
    _panel(
      'Descrição e enigma',
      Icons.menu_book_outlined,
      accent,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _infoRow('Descrição', _creatureValue(['Descrição'])),
          _infoRow('Enigma do medo', _creatureValue(['Enigma do medo'])),
        ],
      ),
    ),
  ]);

  Widget _ordemAbilityCategoryTab(String category, Color accent) {
    final build = _ordem!;
    final originPower =
        OrdemParanormalRules.originPowers[build.origin] ??
        build.description['originPower']?.trim();
    final trail = build.selectedClassDefinition?.trails
        .where((entry) => entry.name == build.trailName)
        .firstOrNull;
    String customAbilityDescription(String name) =>
        build.customAbilities
            .where((ability) => ability['name'] == name)
            .map((ability) => ability['description']?.toString() ?? '')
            .firstOrNull ??
        '';
    List<({String name, String description})> manualEntries(String key) =>
        (build.description[key] ?? '')
            .split('\n')
            .map((line) => line.trim())
            .where((line) => line.isNotEmpty)
            .map((line) {
              final separator = line.indexOf('::');
              return (
                name: separator < 0
                    ? line
                    : line.substring(0, separator).trim(),
                description: separator < 0
                    ? ''
                    : line.substring(separator + 2).trim(),
              );
            })
            .where((entry) => entry.name.isNotEmpty)
            .toList();
    final cards = <Widget>[];
    if (category == 'Poder de Origem' && originPower != null) {
      cards.add(
        _card(
          title: originPower,
          subtitle:
              OrdemParanormalRules.originPowerDescriptions[build.origin] ??
              build.description['originPowerDescription'] ??
              '',
          accent: accent,
        ),
      );
    } else if (category == 'Poderes Gerais') {
      cards.addAll(
        build.selectedPowers
            .where(OrdemParanormalRules.generalPowers.contains)
            .map(
              (name) => _card(
                title: name,
                subtitle: customAbilityDescription(name),
                accent: accent,
              ),
            ),
      );
    } else if (category == 'Poderes de Classe') {
      cards.addAll(
        build.selectedPowers
            .where((name) => !OrdemParanormalRules.generalPowers.contains(name))
            .map(
              (name) => _card(
                title: name,
                subtitle: customAbilityDescription(name),
                accent: accent,
              ),
            ),
      );
      cards.addAll(
        manualEntries('classPowers').map(
          (entry) => _card(
            title: entry.name,
            subtitle: entry.description,
            accent: accent,
          ),
        ),
      );
    } else if (category == 'Habilidades de Classe') {
      cards.addAll(
        build.unlockedClassFeatures.map(
          (entry) => _card(
            title: entry.value,
            detail: build.className == 'Sobrevivente'
                ? 'Estágio ${entry.key}'
                : 'NEX ${entry.key}%',
            subtitle:
                OrdemParanormalRules.classFeatureDescriptions[entry.value] ??
                '',
            accent: accent,
          ),
        ),
      );
      cards.addAll(
        manualEntries('classAbilities').map(
          (entry) => _card(
            title: entry.name,
            subtitle: entry.description,
            accent: accent,
          ),
        ),
      );
    } else if (category == 'Habilidades de Trilha' && trail != null) {
      cards.addAll(
        trail.abilities.entries.map(
          (entry) => _card(
            title: entry.value,
            detail: build.className == 'Sobrevivente'
                ? 'Estágio ${entry.key}'
                : 'NEX ${entry.key}%',
            subtitle:
                build.customAbilities
                    .where((ability) => ability['name'] == entry.value)
                    .map((ability) => ability['description']?.toString() ?? '')
                    .firstOrNull ??
                '',
            accent: accent,
          ),
        ),
      );
      cards.addAll(
        manualEntries('trailAbilities').map(
          (entry) => _card(
            title: entry.name,
            subtitle: entry.description,
            accent: accent,
          ),
        ),
      );
    } else if (category == 'Habilidades de Trilha') {
      cards.addAll(
        manualEntries('trailAbilities').map(
          (entry) => _card(
            title: entry.name,
            subtitle: entry.description,
            accent: accent,
          ),
        ),
      );
    } else if (category == 'Poderes Paranormais') {
      cards.addAll(
        build.selectedParanormalPowers.map(
          (name) => _card(
            title: name,
            subtitle: customAbilityDescription(name).isNotEmpty
                ? customAbilityDescription(name)
                : OrdemParanormalRules.paranormalPowers
                          .where((power) => power.name == name)
                          .map((power) => power.summary)
                          .firstOrNull ??
                      '',
            accent: accent,
          ),
        ),
      );
    }
    return _tabBody([
      _panel(
        category,
        Icons.auto_awesome_outlined,
        accent,
        cards.isEmpty
            ? _empty('Nenhuma opção registrada nesta seção.')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: cards,
              ),
      ),
    ]);
  }

  Widget _header(Color accent) {
    final data = widget.data;
    final identity = <String>[
      if (data.player.isNotEmpty) 'Jogador: ${data.player}',
      data.system,
      if (data.className.isNotEmpty) data.className,
      data.kindLabel,
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF080A10),
        border: Border(
          top: BorderSide(color: accent, width: 2),
          bottom: BorderSide(color: _sheetLine),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final portrait = CircleAvatar(
            radius: 29,
            backgroundColor: accent.withValues(alpha: .12),
            backgroundImage: data.tokenImage,
            child: data.tokenImage == null
                ? Icon(Icons.person_outline, color: accent, size: 28)
                : null,
          );
          final nameBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                data.name.isEmpty ? 'Ficha sem nome' : data.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFF3F6FF),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                identity.join('  ·  '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, color: Colors.white54),
              ),
            ],
          );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              portrait,
              const SizedBox(width: 12),
              Expanded(child: nameBlock),
              if (constraints.maxWidth >= 520)
                SizedBox(
                  width: 250,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 5,
                    runSpacing: 5,
                    children: _headerChips(accent),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _headerChips(Color accent) {
    final chips = <Widget>[];
    if (_kind == _SheetSystem.ordem) {
      final build = _ordem!;
      final progression = build.className == 'Sobrevivente'
          ? 'ESTÁGIO ${build.level}'
          : 'NEX ${build.effectiveNex}%';
      chips
        ..add(_chip(progression, accent))
        ..add(_chip('NÍVEL ${build.level}', accent))
        ..add(
          _chip('PV ${build.currentPv ?? build.maxPv}/${build.maxPv}', accent),
        )
        ..add(
          _chip('PE ${build.currentPe ?? build.maxPe}/${build.maxPe}', accent),
        )
        ..add(
          _chip(
            'SAN ${build.currentSan ?? build.maxSan}/${build.maxSan}',
            accent,
          ),
        );
      if (build.maxPd > 0 || build.currentPd > 0) {
        chips.add(_chip('PD ${build.currentPd}/${build.maxPd}', accent));
      }
      chips..add(_chip('DEFESA ${build.baseDefense}', accent));
    } else if (_kind == _SheetSystem.dnd) {
      final build = _dnd!;
      chips
        ..add(_chip('NÍVEL ${build.level}', accent))
        ..add(_chip('PV ${build.currentHp}/${build.maxHp}', accent))
        ..add(_chip('CA ${build.armorClass}', accent))
        ..add(_chip('PROF +${build.proficiencyBonus}', accent));
    } else {
      final data = widget.data;
      chips
        ..add(_chip('NÍVEL ${data.level}', accent))
        ..add(_chip('PV ${data.hp}/${data.maxHp}', accent));
      final ca = _fieldAny(const [
        'Classe de Armadura',
        'Defesa',
        'CA',
        'Proteção',
      ]);
      if (ca.isNotEmpty) chips.add(_chip('DEFESA $ca', accent));
      final initiative = _fieldAny(const ['Iniciativa', 'Iniciativa bônus']);
      if (initiative.isNotEmpty) {
        chips.add(_chip('INICIATIVA $initiative', accent));
      }
      final sanity = _fieldAny(const ['Sanidade', 'SAN']);
      if (sanity.isNotEmpty) chips.add(_chip('SAN $sanity', accent));
      final energy = _fieldAny(const ['PE', 'Mana', 'Energia']);
      if (energy.isNotEmpty) chips.add(_chip('ENERGIA $energy', accent));
    }
    return chips;
  }

  String _fieldAny(List<String> keys) {
    final byLower = <String, String>{
      for (final entry in _fields.entries)
        entry.key.trim().toLowerCase(): _plain(entry.value),
    };
    for (final key in keys) {
      final value = byLower[key.trim().toLowerCase()] ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  Widget _chip(String text, Color accent) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: accent.withValues(alpha: .09),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: accent.withValues(alpha: .28)),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 8.5,
        fontWeight: FontWeight.w800,
        letterSpacing: .4,
        color: accent,
      ),
    ),
  );

  Widget _tabBody(List<Widget> children) => ListView(
    padding: const EdgeInsets.all(12),
    children: [
      for (final child in children) ...[child, const SizedBox(height: 10)],
    ],
  );

  Widget _sectionTitle(String title, IconData icon, Color accent) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      children: [
        Icon(icon, size: 14, color: accent),
        const SizedBox(width: 6),
        Text(
          title.toUpperCase(),
          style: TextStyle(
            fontSize: 9,
            letterSpacing: .9,
            fontWeight: FontWeight.w800,
            color: accent,
          ),
        ),
      ],
    ),
  );

  Widget _panel(String title, IconData icon, Color accent, Widget child) =>
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _sheetPanel,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _sheetLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [_sectionTitle(title, icon, accent), child],
        ),
      );

  Widget _empty(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: 11, color: Colors.white54, height: 1.4),
    ),
  );

  Widget _stat(String label, String value, Color accent) => Container(
    width: 86,
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
    decoration: BoxDecoration(
      color: _sheetPanelSoft,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: _sheetLine),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 7.5,
            letterSpacing: .6,
            fontWeight: FontWeight.w800,
            color: Colors.white54,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: accent,
          ),
        ),
      ],
    ),
  );

  Widget _statWrap(List<Widget> stats) =>
      Wrap(spacing: 6, runSpacing: 6, children: stats);

  Widget _infoRow(String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: Colors.white54,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 10.5,
                color: Colors.white70,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({
    required String title,
    String subtitle = '',
    String detail = '',
    String trailing = '',
    Widget? trailingWidget,
    Color? accent,
    VoidCallback? onTap,
  }) {
    final visibleSubtitle = _plain(subtitle);
    final body = Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _sheetPanelSoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _sheetLine),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.isEmpty ? 'Sem nome' : title,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                if (visibleSubtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    visibleSubtitle,
                    style: const TextStyle(
                      fontSize: 9,
                      color: Colors.white54,
                      height: 1.35,
                    ),
                  ),
                ],
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    detail,
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: Colors.white70,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailingWidget != null || trailing.isNotEmpty) ...[
            const SizedBox(width: 8),
            if (trailingWidget != null)
              trailingWidget
            else
              Text(
                trailing,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: accent ?? widget.accent,
                ),
              ),
          ],
        ],
      ),
    );
    if (onTap == null) return body;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: body,
    );
  }

  Widget _bullets(List<String> values, Color accent) {
    if (values.isEmpty) return _empty('Nada registrado nesta seção.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final value in values) _card(title: value, accent: accent),
      ],
    );
  }

  // ---------------------------------------------------------------- Ficha

  Widget _sheetTab(Color accent) {
    if (_kind == _SheetSystem.ordem) return _ordemSheetTab(accent);
    if (_kind == _SheetSystem.dnd) return _dndSheetTab(accent);
    return _genericSheetTab(accent);
  }

  Widget _ordemSheetTab(Color accent) => LayoutBuilder(
    builder: (context, constraints) => constraints.maxWidth >= 780
        ? _ordemWideSheet(accent)
        : _ordemCompactSheet(accent),
  );

  Widget _attributeSigil(OrdemCharacterBuild build, Color accent) {
    Widget node(String key, String label, String abbreviation) {
      final value = build.attributes[key] ?? 1;
      return SizedBox(
        width: 74,
        height: 74,
        child: Semantics(
          label: '$label $value',
          child: Stack(
            alignment: Alignment.center,
            children: [
              _SpinningPentagram(color: accent, size: 70),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: _sheetBg.withValues(alpha: .84),
                  shape: BoxShape.circle,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$value',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      abbreviation,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 8,
                        letterSpacing: .4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      width: 250,
      height: 224,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _sheetPanelSoft,
              border: Border.all(color: accent.withValues(alpha: .7)),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: .12),
                  blurRadius: 18,
                  spreadRadius: 2,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              'ATRIBUTOS',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w900,
                fontSize: 9,
                letterSpacing: 1,
              ),
            ),
          ),
          Positioned(top: 0, child: node('agilidade', 'Agilidade', 'AGI')),
          Positioned(left: 0, top: 52, child: node('forca', 'Força', 'FOR')),
          Positioned(
            right: 0,
            top: 52,
            child: node('intelecto', 'Intelecto', 'INT'),
          ),
          Positioned(
            left: 35,
            bottom: 0,
            child: node('presenca', 'Presença', 'PRE'),
          ),
          Positioned(
            right: 35,
            bottom: 0,
            child: node('vigor', 'Vigor', 'VIG'),
          ),
        ],
      ),
    );
  }

  Widget _ritualSigil(int circle, Color color) => SizedBox(
    width: 42,
    height: 42,
    child: Stack(
      alignment: Alignment.center,
      children: [
        _SpinningPentagram(color: color, size: 42),
        Text(
          '$circle',
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );

  Widget _ritualCircleGroup({
    required int circle,
    required int count,
    required Color accent,
    required String keyPrefix,
    required List<Widget> children,
  }) => Container(
    key: ValueKey('$keyPrefix-$circle'),
    margin: const EdgeInsets.only(bottom: 7),
    decoration: BoxDecoration(
      color: _sheetPanelSoft,
      border: Border.all(color: _sheetLine),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Material(
      color: Colors.transparent,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 10),
        childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        leading: _ritualSigil(circle, accent),
        title: Text(
          '$circleº círculo',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
        ),
        subtitle: Text(
          '$count ${count == 1 ? 'ritual' : 'rituais'}',
          style: const TextStyle(color: Colors.white54, fontSize: 10),
        ),
        children: children,
      ),
    ),
  );

  Widget _selectedRitualsPreview(
    OrdemCharacterBuild build,
    Color accent,
  ) => FutureBuilder<List<OrdemRitualDefinition>>(
    future: _ritualCatalog,
    builder: (context, snapshot) {
      final catalog = snapshot.data ?? const <OrdemRitualDefinition>[];
      final custom = {
        for (final ritual in build.customRituals)
          ritual['name']?.toString() ?? '': ritual,
      };
      int circleFor(String name) {
        final definition = catalog
            .where((ritual) => ritual.name == name)
            .firstOrNull;
        final customDefinition = custom[name];
        return definition?.circle ??
            int.tryParse(customDefinition?['circle']?.toString() ?? '1') ??
            1;
      }

      final circles = build.selectedRituals.map(circleFor).toSet().toList()
        ..sort();
      return _panel(
        'Rituais',
        Icons.auto_fix_high_outlined,
        accent,
        build.selectedRituals.isEmpty
            ? _empty('Nenhum ritual selecionado.')
            : Column(
                children: [
                  for (final circle in circles)
                    _ritualCircleGroup(
                      circle: circle,
                      count: build.selectedRituals
                          .where((name) => circleFor(name) == circle)
                          .length,
                      accent: accent,
                      keyPrefix: 'summary-ritual-circle',
                      children: [
                        for (final name in build.selectedRituals)
                          if (circleFor(name) == circle)
                            Builder(
                              builder: (context) {
                                final definition = catalog
                                    .where((ritual) => ritual.name == name)
                                    .firstOrNull;
                                final customDefinition = custom[name];
                                return _card(
                                  title: name,
                                  subtitle:
                                      definition?.detailedSummary ??
                                      customDefinition?['description']
                                          ?.toString() ??
                                      '',
                                  detail: definition == null
                                      ? '${customDefinition?['element'] ?? ''} · $circleº círculo'
                                      : '${definition.element} · $circleº círculo · ${definition.basePeCost} PE',
                                  accent: accent,
                                );
                              },
                            ),
                      ],
                    ),
                ],
              ),
      );
    },
  );

  Widget _ordemWideSheet(Color accent) {
    final build = _ordem!;
    final originPower =
        OrdemParanormalRules.originPowers[build.origin] ??
        build.description['originPower']?.trim();
    String abilityDescription(String name) {
      final imported = build.customAbilities
          .where((ability) => ability['name'] == name)
          .map((ability) => ability['description']?.toString() ?? '')
          .firstOrNull;
      if (imported?.isNotEmpty == true) return imported!;
      return OrdemParanormalRules.paranormalPowers
              .where((power) => power.name == name)
              .map((power) => power.summary)
              .firstOrNull ??
          '';
    }

    final classPowers = [
      ...build.selectedPowers,
      ...build.selectedParanormalPowers,
    ];
    final skillRows = OrdemParanormalRules.skills.where((skill) {
      return (build.skillTraining[skill.name] ?? 0) > 0 ||
          (build.skillBonus[skill.name] ?? '0') != '0' ||
          (build.skillOther[skill.name] ?? '0') != '0';
    });
    final selectedTrail = build.selectedClassDefinition?.trails
        .where((trail) => trail.name == build.trailName)
        .firstOrNull;
    final resourcePanel = _panel(
      'Recursos',
      Icons.favorite_border,
      accent,
      _statWrap([
        _stat('PV', '${build.currentPv ?? build.maxPv}/${build.maxPv}', accent),
        _stat('PE', '${build.currentPe ?? build.maxPe}/${build.maxPe}', accent),
        _stat(
          'SAN',
          '${build.currentSan ?? build.maxSan}/${build.maxSan}',
          accent,
        ),
        _stat('Defesa', '${build.baseDefense}', accent),
        _stat(
          build.className == 'Sobrevivente' ? 'Estágio' : 'NEX',
          build.className == 'Sobrevivente'
              ? '${build.level}'
              : '${build.effectiveNex}%',
          accent,
        ),
      ]),
    );
    final identityPanel = _panel(
      'Identidade',
      Icons.badge_outlined,
      accent,
      Column(
        children: [
          _infoRow('Classe', build.className),
          _infoRow('Trilha', build.trailName),
          _infoRow('Versatilidade', build.versatilitySummary),
          _infoRow('Origem', build.origin),
          _infoRow(
            'Patente',
            build.className == 'Sobrevivente'
                ? 'Sem patente'
                : build.patent.name,
          ),
          _infoRow('Deslocamento', build.movement),
          _infoRow('Resistências', build.resistances),
          _infoRow(
            'Carga',
            '${build.inventorySlotsUsed}/${build.maxLoad} espaços',
          ),
          _infoRow('DT de rituais', '${build.ritualDifficulty}'),
        ],
      ),
    );
    final skillsPanel = _panel(
      'Perícias',
      Icons.fact_check_outlined,
      accent,
      skillRows.isEmpty
          ? _empty('Nenhuma perícia treinada.')
          : Column(
              children: [
                for (final skill in skillRows)
                  _ordemSkillRow(build, skill, accent),
              ],
            ),
    );
    final rightPanels = <Widget>[
      _panel(
        'Poder de origem',
        Icons.history_edu_outlined,
        accent,
        originPower == null
            ? _empty('Origem não selecionada.')
            : _card(
                title: originPower,
                subtitle:
                    OrdemParanormalRules.originPowerDescriptions[build
                        .origin] ??
                    build.description['originPowerDescription'] ??
                    '',
                accent: accent,
              ),
      ),
      _panel(
        'Poderes e habilidades',
        Icons.auto_awesome_outlined,
        accent,
        classPowers.isEmpty
            ? _empty('Nenhum poder escolhido.')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final power in classPowers)
                    _card(
                      title: power,
                      subtitle: abilityDescription(power),
                      accent: accent,
                    ),
                ],
              ),
      ),
      if (build.unlockedClassFeatures.isNotEmpty)
        _panel(
          'Características de classe',
          Icons.workspace_premium_outlined,
          accent,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final feature in build.unlockedClassFeatures)
                _card(title: feature.value, accent: accent),
            ],
          ),
        ),
      if (build.description['classPowers']?.trim().isNotEmpty == true ||
          build.description['classAbilities']?.trim().isNotEmpty == true)
        _panel(
          'Detalhes manuais',
          Icons.menu_book_outlined,
          accent,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final key in const ['classPowers', 'classAbilities'])
                for (final line in (build.description[key] ?? '').split('\n'))
                  if (line.trim().isNotEmpty)
                    _card(
                      title: line.contains('::')
                          ? line.split('::').first.trim()
                          : line.trim(),
                      subtitle: line.contains('::')
                          ? line.substring(line.indexOf('::') + 2).trim()
                          : '',
                      accent: accent,
                    ),
            ],
          ),
        ),
      if (selectedTrail != null)
        _panel(
          'Trilha · ${selectedTrail.name}',
          Icons.route_outlined,
          accent,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final entry
                  in selectedTrail.abilities.entries.toList()
                    ..sort((a, b) => a.key.compareTo(b.key)))
                _card(
                  title: entry.value,
                  detail:
                      '${build.className == 'Sobrevivente' ? 'Estágio' : 'NEX'} ${entry.key}${build.className == 'Sobrevivente' ? '' : '%'}',
                  accent: accent,
                ),
            ],
          ),
        ),
      _selectedRitualsPreview(build, accent),
    ];
    return _tabBody([
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 12,
            child: Column(
              children: [
                _panel(
                  'Atributos',
                  Icons.hub_outlined,
                  accent,
                  Center(child: _attributeSigil(build, accent)),
                ),
                resourcePanel,
                identityPanel,
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(flex: 9, child: Column(children: [skillsPanel])),
          const SizedBox(width: 8),
          Expanded(
            flex: 11,
            child: Column(children: [for (final panel in rightPanels) panel]),
          ),
        ],
      ),
    ]);
  }

  Widget _ordemCompactSheet(Color accent) {
    final build = _ordem!;
    final classDef = build.selectedClassDefinition;
    final originPower =
        OrdemParanormalRules.originPowers[build.origin] ??
        build.description['originPower']?.trim();
    final chosenPowers = [
      ...build.selectedPowers,
      ...build.selectedParanormalPowers,
    ];
    String abilityDescription(String name) {
      final imported = build.customAbilities
          .where((ability) => ability['name'] == name)
          .map((ability) => ability['description']?.toString() ?? '')
          .firstOrNull;
      if (imported?.isNotEmpty == true) return imported!;
      return OrdemParanormalRules.paranormalPowers
              .where((power) => power.name == name)
              .map((power) => power.summary)
              .firstOrNull ??
          '';
    }

    final features = build.unlockedClassFeatures
        .map((entry) => entry.value)
        .where((value) => value.trim().isNotEmpty)
        .toList();
    return _tabBody([
      _panel(
        'Recursos',
        Icons.favorite_border,
        accent,
        _statWrap([
          _stat(
            'PV',
            '${build.currentPv ?? build.maxPv}/${build.maxPv}',
            accent,
          ),
          _stat(
            'PE',
            '${build.currentPe ?? build.maxPe}/${build.maxPe}',
            accent,
          ),
          _stat(
            'Sanidade',
            '${build.currentSan ?? build.maxSan}/${build.maxSan}',
            accent,
          ),
          _stat('Defesa', '${build.baseDefense}', accent),
          _stat('Deslocamento', build.movement, accent),
          _stat(
            build.className == 'Sobrevivente' ? 'Estágio' : 'NEX',
            build.className == 'Sobrevivente'
                ? '${build.level}'
                : '${build.effectiveNex}%',
            accent,
          ),
        ]),
      ),
      _attributesPanel(accent, {
        for (final entry in OrdemCharacterBuild.attributeNames.entries)
          entry.value: '${build.attributes[entry.key] ?? 0}',
      }, format: (value) => '${value}d20'),
      _panel(
        'Identidade',
        Icons.badge_outlined,
        accent,
        Column(
          children: [
            _infoRow('Classe', build.className),
            _infoRow('Trilha', build.trailName),
            if (build.versatilitySummary.isNotEmpty)
              _infoRow('Versatilidade', build.versatilitySummary),
            _infoRow('Origem', build.origin),
            _infoRow(
              'Patente',
              build.className == 'Sobrevivente'
                  ? 'Sem patente (Sobrevivente)'
                  : '${build.patent.name} · ${build.prestigePoints} PP · crédito ${build.patent.creditLimit}',
            ),
            _infoRow('Resistências', build.resistances),
            _infoRow(
              'Carga',
              '${build.inventorySlotsUsed}/${build.maxLoad} espaços',
            ),
            _infoRow('DT de rituais', '${build.ritualDifficulty}'),
            if (classDef != null) _infoRow('Dica', classDef.beginnerTip),
          ],
        ),
      ),
      _panel(
        'Poder de origem',
        Icons.history_edu_outlined,
        accent,
        originPower == null
            ? _empty('Origem não selecionada.')
            : _card(
                title: originPower,
                subtitle:
                    OrdemParanormalRules.originPowerDescriptions[build
                        .origin] ??
                    build.description['originPowerDescription'] ??
                    'Concedido pela origem ${build.origin}. Registre os '
                        'detalhes do suplemento ou da mesa em habilidades manuais.',
                accent: accent,
              ),
      ),
      _panel(
        'Poderes de classe e paranormais',
        Icons.auto_awesome_outlined,
        accent,
        chosenPowers.isEmpty
            ? _empty('Nenhum poder registrado.')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final power in chosenPowers)
                    _card(
                      title: power,
                      subtitle: abilityDescription(power),
                      accent: accent,
                    ),
                ],
              ),
      ),
      if (features.isNotEmpty)
        _panel(
          'Características de classe',
          Icons.workspace_premium_outlined,
          accent,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final feature in features)
                _card(title: feature, accent: accent),
            ],
          ),
        ),
    ]);
  }

  Widget _dndSheetTab(Color accent) {
    final build = _dnd!;
    final abilities = <String, String>{
      for (final entry in Dnd5eCharacterBuild.abilityNames.entries)
        entry.value: '${build.abilities[entry.key] ?? 10}',
    };
    return _tabBody([
      _panel(
        'Recursos',
        Icons.favorite_border,
        accent,
        _statWrap([
          _stat('PV', '${build.currentHp}/${build.maxHp}', accent),
          _stat('PV temp.', '${build.temporaryHp}', accent),
          _stat('CA', '${build.armorClass}', accent),
          _stat('Iniciativa', _signed(build.initiativeBonus), accent),
          _stat('Proficiência', '+${build.proficiencyBonus}', accent),
          _stat('Deslocamento', build.speed, accent),
          _stat('Nível', '${build.level}', accent),
          _stat('Dado de vida', build.hitDice, accent),
        ]),
      ),
      _attributesPanel(
        accent,
        abilities,
        format: (value) {
          final score = int.tryParse(value) ?? 10;
          final modifier = ((score - 10) / 2).floor();
          return _signed(modifier);
        },
      ),
      _panel(
        'Identidade',
        Icons.badge_outlined,
        accent,
        Column(
          children: [
            _infoRow('Classe', build.className),
            _infoRow('Subclasse', build.subclass),
            _infoRow('Espécie', build.species),
            _infoRow('Antecedente', build.background),
            _infoRow('Alinhamento', build.alignment),
            _infoRow(
              'Conjuração',
              build.spellcastingAbility.isEmpty
                  ? 'Não conjura / não definido'
                  : '${Dnd5eCharacterBuild.abilityNames[build.spellcastingAbility]} · CD ${build.spellSaveDc} · ataque ${_signed(build.spellAttackBonus)}',
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _genericSheetTab(Color accent) {
    final attributes = <String, String>{};
    final identity = <Widget>[];
    final others = <Widget>[];
    final seenIdentity = <String>{};
    final seenAttributes = <String>{};
    const identityLabels = <String, String>{
      'classe': 'Classe',
      'classe e subclasse': 'Classe',
      'classe, origem ou tipo': 'Classe',
      'subclasse': 'Subclasse',
      'origem': 'Origem',
      'antecedente': 'Antecedente',
      'espécie': 'Espécie',
      'especie': 'Espécie',
      'raça': 'Espécie',
      'raca': 'Espécie',
      'alinhamento': 'Alinhamento',
      'alinhamento / conceito': 'Alinhamento',
      'patente': 'Patente',
      'nex': 'NEX',
      'sistema': 'Sistema',
    };
    for (final entry in _fields.entries) {
      if (_isTechnical(entry.key)) continue;
      final value = _plain(entry.value);
      if (value.isEmpty) continue;
      if (_isAttributeKey(entry.key)) {
        final label = _attributeLabel(entry.key);
        if (seenAttributes.add(label.toLowerCase())) {
          attributes[label] = value;
        }
      } else if (_isCombatKey(entry.key) ||
          _isSkillKey(entry.key) ||
          _isAbilityKey(entry.key) ||
          _isInventoryKey(entry.key) ||
          _isDescriptionKey(entry.key)) {
        continue;
      } else if (identityLabels.containsKey(entry.key.trim().toLowerCase())) {
        final label = identityLabels[entry.key.trim().toLowerCase()]!;
        if (seenIdentity.add(label.toLowerCase())) {
          identity.add(_infoRow(label, value));
        }
      } else if (entry.key.trim().toLowerCase() != 'personagem' &&
          entry.key.trim().toLowerCase() != 'jogador') {
        others.add(_infoRow(entry.key, value));
      }
    }
    final data = widget.data;
    final defense = _fieldAny(const [
      'Classe de Armadura',
      'Defesa',
      'CA',
      'Proteção',
    ]);
    final initiative = _fieldAny(const ['Iniciativa']);
    final speed = _fieldAny(const ['Deslocamento', 'Velocidade']);
    final sanity = _fieldAny(const ['Sanidade', 'SAN']);
    final energy = _fieldAny(const ['PE', 'Mana', 'Energia']);
    return _tabBody([
      _panel(
        'Recursos',
        Icons.favorite_border,
        accent,
        _statWrap([
          _stat('PV', '${data.hp}/${data.maxHp}', accent),
          _stat('Nível', '${data.level}', accent),
          if (defense.isNotEmpty) _stat('Defesa', defense, accent),
          if (initiative.isNotEmpty) _stat('Iniciativa', initiative, accent),
          if (speed.isNotEmpty) _stat('Deslocamento', speed, accent),
          if (sanity.isNotEmpty) _stat('Sanidade', sanity, accent),
          if (energy.isNotEmpty) _stat('Energia', energy, accent),
        ]),
      ),
      if (attributes.isNotEmpty)
        _attributesPanel(accent, attributes, format: (value) => value),
      if (identity.isNotEmpty)
        _panel(
          'Identidade',
          Icons.badge_outlined,
          accent,
          Column(children: identity),
        ),
      if (others.isNotEmpty)
        _panel(
          'Outros valores da ficha',
          Icons.tune_outlined,
          accent,
          Column(children: others),
        ),
      if (attributes.isEmpty &&
          identity.isEmpty &&
          others.isEmpty &&
          defense.isEmpty &&
          sanity.isEmpty &&
          energy.isEmpty)
        _panel(
          'Ficha',
          Icons.info_outline,
          accent,
          _empty(
            'Esta ficha ainda não tem valores cadastrados. Use “Editar e evoluir” para preencher.',
          ),
        ),
    ]);
  }

  String _signed(int value) => value >= 0 ? '+$value' : '$value';

  Widget _attributesPanel(
    Color accent,
    Map<String, String> attributes, {
    required String Function(String value) format,
  }) {
    if (attributes.isEmpty) return const SizedBox.shrink();
    final style = switch (_kind) {
      _SheetSystem.ordem => 'orb',
      _SheetSystem.dnd => 'ability',
      _SheetSystem.generic => 'compact',
      _SheetSystem.creature => 'compact',
    };
    return _panel(
      'Atributos',
      Icons.bubble_chart_outlined,
      accent,
      Wrap(
        spacing: 7,
        runSpacing: 7,
        children: [
          for (final entry in attributes.entries)
            if (style == 'orb')
              SizedBox(
                width: 82,
                height: 82,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    _SpinningPentagram(color: accent, size: 80),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _sheetBg.withValues(alpha: .92),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            entry.key.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 7,
                              letterSpacing: .5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white54,
                            ),
                          ),
                          Text(
                            entry.value,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            format(entry.value),
                            style: TextStyle(fontSize: 9, color: accent),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else if (style == 'ability')
              Container(
                width: 112,
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
                decoration: BoxDecoration(
                  color: _sheetPanelSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: .38)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.key.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 7.5,
                              letterSpacing: .6,
                              fontWeight: FontWeight.w800,
                              color: Colors.white54,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: .14),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            format(entry.value),
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.value,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        height: 1.05,
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                width: 88,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: BoxDecoration(
                  color: _sheetPanelSoft,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _sheetLine),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.key.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 7,
                        letterSpacing: .5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white54,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------- Combate

  Widget _combatTab(Color accent) {
    if (_kind == _SheetSystem.ordem) return _ordemCombatTab(accent);
    if (_kind == _SheetSystem.dnd) return _dndCombatTab(accent);
    return _genericCombatTab(accent);
  }

  Widget _ordemCombatTab(Color accent) {
    final build = _ordem!;
    final weapons = OrdemParanormalRules.weapons
        .where((weapon) => build.selectedWeapons.contains(weapon.name))
        .toList();
    final attacks = _structuredList('attacks');
    return _tabBody([
      _panel(
        'Defesa e movimento',
        Icons.shield_outlined,
        accent,
        _statWrap([
          _stat('Defesa', '${build.baseDefense}', accent),
          _stat('Esquiva', '${build.attributes['agilidade'] ?? 0}', accent),
          _stat('Bloqueio', '${build.attributes['forca'] ?? 0}', accent),
          _stat('Deslocamento', build.movement, accent),
          _stat('PE por turno', '${build.perTurnPeLimit}', accent),
        ]),
      ),
      _panel(
        'Ataques',
        Icons.gps_fixed_outlined,
        accent,
        Column(
          children: [
            if (weapons.isEmpty && attacks.isEmpty)
              _empty('Nenhuma arma ou ataque registrado.')
            else ...[
              for (final weapon in weapons)
                _card(
                  title: weapon.name,
                  subtitle:
                      '${weapon.group} · ${weapon.range} · ${weapon.damageType}',
                  detail:
                      'Dano ${weapon.damage} · Crítico ${weapon.critical} · Teste ${weapon.attackTest}',
                  trailing: 'Cat. ${weapon.category}',
                  accent: accent,
                ),
              for (final attack in attacks)
                _card(
                  title: _itemName(attack),
                  subtitle: [
                    _plain(attack['damage']),
                    _plain(attack['range']),
                    _plain(attack['attackTest']),
                  ].where((value) => value.isNotEmpty).join(' · '),
                  detail: _itemDetail(attack),
                  accent: accent,
                ),
            ],
          ],
        ),
      ),
      _panel(
        'Resistências e proficiências',
        Icons.verified_user_outlined,
        accent,
        Column(
          children: [
            _infoRow('Resistências', build.resistances),
            _infoRow(
              'Proteções',
              build.selectedProtections.isEmpty
                  ? ''
                  : build.selectedProtections.join(' · '),
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _dndCombatTab(Color accent) {
    final build = _dnd!;
    final attacks = _lines(build.notes['attacks'] ?? '');
    final saves = Dnd5eCharacterBuild.abilityNames.entries.map((entry) {
      final proficient = build.savingThrowProficiencies[entry.key] ?? false;
      final bonus =
          build.modifier(entry.key) + (proficient ? build.proficiencyBonus : 0);
      return '${entry.value} ${_signed(bonus)}${proficient ? ' (prof.)' : ''}';
    }).toList();
    return _tabBody([
      _panel(
        'Defesa e movimento',
        Icons.shield_outlined,
        accent,
        _statWrap([
          _stat('CA', '${build.armorClass}', accent),
          _stat('Iniciativa', _signed(build.initiativeBonus), accent),
          _stat('Deslocamento', build.speed, accent),
          _stat('Dado de vida', build.hitDice, accent),
          _stat('PV temp.', '${build.temporaryHp}', accent),
        ]),
      ),
      _panel(
        'Testes de resistência',
        Icons.verified_user_outlined,
        accent,
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (final save in saves) _chip(save, accent)],
        ),
      ),
      _panel(
        'Ataques e ações',
        Icons.gps_fixed_outlined,
        accent,
        _bullets(attacks, accent),
      ),
    ]);
  }

  Widget _genericCombatTab(Color accent) {
    final defense = _fieldAny(const [
      'Classe de Armadura',
      'Defesa',
      'CA',
      'Proteção',
    ]);
    final initiative = _fieldAny(const ['Iniciativa']);
    final speed = _fieldAny(const ['Deslocamento', 'Velocidade']);
    final sanity = _fieldAny(const ['Sanidade', 'SAN']);
    final energy = _fieldAny(const ['PE', 'Mana', 'Energia']);
    final proficiency = _fieldAny(const ['Proficiência', 'Proficiencia']);
    final usedKeys = <String>{
      'classe de armadura',
      'defesa',
      'ca',
      'proteção',
      'protecao',
      'iniciativa',
      'deslocamento',
      'velocidade',
      'sanidade',
      'san',
      'pe',
      'mana',
      'energia',
      'proficiência',
      'proficiencia',
      'nível',
      'nivel',
      'pv',
      'hp',
      'pv atual',
      'pv máximo',
    };
    final stats = <Widget>[
      if (defense.isNotEmpty) _stat('Defesa', defense, accent),
      if (initiative.isNotEmpty) _stat('Iniciativa', initiative, accent),
      if (speed.isNotEmpty) _stat('Deslocamento', speed, accent),
      if (sanity.isNotEmpty) _stat('Sanidade', sanity, accent),
      if (energy.isNotEmpty) _stat('Energia', energy, accent),
      if (proficiency.isNotEmpty) _stat('Proficiência', proficiency, accent),
    ];
    final combatEntries = <Widget>[];
    final attackLines = <String>[];
    for (final entry in _fields.entries) {
      if (_isTechnical(entry.key)) continue;
      final lower = entry.key.trim().toLowerCase();
      final value = _plain(entry.value);
      if (value.isEmpty) continue;
      if (const ['ataques / dano', 'ataques', 'combate'].contains(lower)) {
        attackLines.addAll(_lines(value));
        continue;
      }
      if (!_isCombatKey(entry.key)) continue;
      if (_isSkillKey(entry.key) ||
          _isAbilityKey(entry.key) ||
          _isInventoryKey(entry.key) ||
          _isDescriptionKey(entry.key)) {
        continue;
      }
      if (usedKeys.contains(lower)) continue;
      combatEntries.add(_infoRow(entry.key, value));
    }
    final structuredAttacks = _structuredList('attacks');
    return _tabBody([
      if (stats.isNotEmpty)
        _panel(
          'Defesa e movimento',
          Icons.shield_outlined,
          accent,
          _statWrap(stats),
        ),
      _panel(
        'Combate',
        Icons.gavel_outlined,
        accent,
        combatEntries.isEmpty
            ? _empty('Nenhum valor de combate registrado.')
            : Column(children: combatEntries),
      ),
      _panel(
        'Ataques e dano',
        Icons.gps_fixed_outlined,
        accent,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final attack in structuredAttacks)
              _card(
                title: _itemName(attack),
                subtitle: [
                  _plain(attack['damage']),
                  _plain(attack['damageType']),
                  _plain(attack['range']),
                  _plain(attack['attackBonus']),
                ].where((value) => value.isNotEmpty).join(' · '),
                detail: _itemDetail(attack),
                accent: accent,
              ),
            for (final line in attackLines) _card(title: line, accent: accent),
            if (structuredAttacks.isEmpty && attackLines.isEmpty)
              _empty('Nenhum ataque registrado nesta ficha.'),
          ],
        ),
      ),
    ]);
  }

  // --------------------------------------------------------------- Perícias

  Widget _skillsTab(Color accent) {
    if (_kind == _SheetSystem.ordem) return _ordemSkillsTab(accent);
    if (_kind == _SheetSystem.dnd) return _dndSkillsTab(accent);
    return _genericSkillsTab(accent);
  }

  Widget _ordemSkillsTab(Color accent) {
    final build = _ordem!;
    final rows = OrdemParanormalRules.skills.where((skill) {
      return (build.skillTraining[skill.name] ?? 0) > 0 ||
          (build.skillBonus[skill.name] ?? '0') != '0' ||
          (build.skillOther[skill.name] ?? '0') != '0';
    }).toList();
    return _tabBody([
      _panel(
        'Perícias treinadas',
        Icons.fact_check_outlined,
        accent,
        rows.isEmpty
            ? _empty(
                'Nenhuma perícia treinada. Abra “Editar e evoluir” para escolher as perícias da classe e da origem.',
              )
            : Column(
                children: [
                  for (final skill in rows)
                    _ordemSkillRow(build, skill, accent),
                ],
              ),
      ),
      _panel(
        'Como funciona',
        Icons.info_outline,
        accent,
        _empty(
          'Dados = atributo em d20 · Bônus = valor fixo ou dado extra · Treino = grau de treinamento · Outros = modificadores avulsos. Toque em uma perícia para ver a explicação.',
        ),
      ),
    ]);
  }

  Widget _ordemSkillRow(
    OrdemCharacterBuild build,
    OrdemSkillDefinition skill,
    Color accent,
  ) {
    final attributeKey = OrdemCharacterBuild.attributeNames.entries
        .where((entry) => entry.value == skill.attribute)
        .map((entry) => entry.key)
        .firstOrNull;
    final attributeValue = attributeKey == null
        ? 0
        : build.attributes[attributeKey] ?? 0;
    final training = build.skillTraining[skill.name] ?? 0;
    final bonus = build.skillBonus[skill.name] ?? '0';
    final other = build.skillOther[skill.name] ?? '0';
    return _card(
      title: skill.name,
      subtitle:
          'Dados: ${skill.attribute} ${attributeValue}d20 · Bônus: $bonus · Treino: +$training · Outros: $other',
      trailing: training > 0 ? '+$training' : '',
      accent: accent,
      onTap: () => _showSkillDialog(
        skill.name,
        skill.description,
        accent,
        details: [
          'Atributo-base: ${skill.attribute} ($attributeValue)',
          'Dados: ${skill.attribute} ${attributeValue}d20',
          'Bônus: $bonus',
          'Treino: +$training',
          'Outros: $other',
          if (skill.trainedOnly) 'Somente treinado',
          if (skill.loadPenalty) 'Sofre penalidade de carga',
          if (skill.requiresKit) 'Exige kit',
        ],
      ),
    );
  }

  Widget _dndSkillsTab(Color accent) {
    final build = _dnd!;
    return _tabBody([
      _panel(
        'Perícias',
        Icons.fact_check_outlined,
        accent,
        Column(
          children: [
            for (final skill in Dnd5eCharacterBuild.skills)
              _card(
                title: skill.name,
                subtitle:
                    '${Dnd5eCharacterBuild.abilityNames[skill.ability]} ${_signed(build.modifier(skill.ability))}${build.skillProficiencies[skill.name] == true ? ' · proficiência' : ''}',
                trailing: _signed(build.skillBonus(skill)),
                accent: accent,
                onTap: () => _showSkillDialog(
                  skill.name,
                  skill.summary,
                  accent,
                  details: [
                    'Atributo-base: ${Dnd5eCharacterBuild.abilityNames[skill.ability]}',
                    'Modificador: ${_signed(build.modifier(skill.ability))}',
                    'Proficiência: ${build.skillProficiencies[skill.name] == true ? 'sim' : 'não'}',
                    'Bônus total: ${_signed(build.skillBonus(skill))}',
                  ],
                ),
              ),
          ],
        ),
      ),
      _panel(
        'Testes de resistência',
        Icons.shield_outlined,
        accent,
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final entry in Dnd5eCharacterBuild.abilityNames.entries)
              _chip(
                '${entry.value} ${_signed(build.modifier(entry.key) + ((build.savingThrowProficiencies[entry.key] ?? false) ? build.proficiencyBonus : 0))}${build.savingThrowProficiencies[entry.key] == true ? ' · prof.' : ''}',
                accent,
              ),
          ],
        ),
      ),
    ]);
  }

  Widget _genericSkillsTab(Color accent) {
    final structured = _structuredList('skills');
    final lines = _fieldLines(const [
      'Perícias',
      'Pericias',
      'Proficiências',
      'Proficiencias',
    ]);
    return _tabBody([
      _panel(
        'Perícias e proficiências',
        Icons.fact_check_outlined,
        accent,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final item in structured)
              _card(
                title: _itemName(item),
                subtitle: [
                  _plain(item['attribute']),
                  _plain(item['trainingDegree']),
                  _plain(item['bonus']),
                ].where((value) => value.isNotEmpty).join(' · '),
                detail: _itemDetail(item),
                accent: accent,
              ),
            if (structured.isEmpty)
              for (final line in lines) _card(title: line, accent: accent),
            if (structured.isEmpty && lines.isEmpty)
              _empty('Nenhuma perícia registrada nesta ficha.'),
          ],
        ),
      ),
    ]);
  }

  void _showSkillDialog(
    String name,
    String description,
    Color accent, {
    List<String> details = const [],
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _sheetPanel,
        title: Row(
          children: [
            Icon(Icons.casino_outlined, color: accent, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(name)),
          ],
        ),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                description.isEmpty
                    ? 'Sem descrição registrada para esta perícia.'
                    : description,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color: Colors.white70,
                ),
              ),
              if (details.isNotEmpty) ...[
                const SizedBox(height: 12),
                for (final detail in details)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '• $detail',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white60,
                      ),
                    ),
                  ),
              ],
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
    );
  }

  // ------------------------------------------------------------ Habilidades

  Widget _abilitiesTab(Color accent) {
    if (_kind == _SheetSystem.ordem) return _ordemAbilitiesTab(accent);
    if (_kind == _SheetSystem.dnd) return _dndAbilitiesTab(accent);
    return _genericAbilitiesTab(accent);
  }

  Widget _ordemAbilitiesTab(Color accent) {
    final build = _ordem!;
    final selectedTrail = build.selectedClassDefinition?.trails
        .where((trail) => trail.name == build.trailName)
        .firstOrNull;
    final classFeatures = build.unlockedClassFeatures
        .map((entry) => entry.value)
        .where((value) => value.trim().isNotEmpty)
        .toList();
    final classPowers = build.selectedPowers
        .where((power) => !OrdemParanormalRules.generalPowers.contains(power))
        .toList();
    final generalPowers = build.selectedPowers
        .where(OrdemParanormalRules.generalPowers.contains)
        .toList();
    if (build.versatilitySummary.isNotEmpty) {
      classPowers.add(build.versatilitySummary);
    }
    final powersStructured = _structuredList('powers');
    final originPower =
        OrdemParanormalRules.originPowers[build.origin] ??
        build.description['originPower']?.trim();
    final originDescription =
        OrdemParanormalRules.originPowerDescriptions[build.origin] ??
        build.description['originPowerDescription'];
    return _tabBody([
      if (originPower != null)
        _panel(
          'Poder de origem · ${build.origin}',
          Icons.history_edu_outlined,
          accent,
          _card(
            title: originPower,
            subtitle:
                build
                    .description['userOriginPowerDescription:${build.origin}'] ??
                originDescription ??
                '',
            accent: accent,
          ),
        ),
      _panel(
        'Poderes de classe',
        Icons.auto_awesome_outlined,
        accent,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (classPowers.isEmpty && powersStructured.isEmpty)
              _empty('Nenhum poder escolhido.')
            else ...[
              for (final power in classPowers)
                _card(
                  title: power,
                  subtitle:
                      build.description['userPowerDescription:$power'] ?? '',
                  accent: accent,
                ),
              for (final power in powersStructured)
                _card(
                  title: _itemName(power),
                  detail: _itemDetail(power),
                  subtitle: [
                    _plain(power['cost']),
                    _plain(power['peCost']),
                  ].where((value) => value.isNotEmpty).join(' · '),
                  accent: accent,
                ),
            ],
          ],
        ),
      ),
      _panel(
        'Poderes gerais',
        Icons.auto_awesome_outlined,
        accent,
        generalPowers.isEmpty
            ? _empty('Nenhum poder geral escolhido.')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final power in generalPowers)
                    _card(
                      title: power,
                      subtitle:
                          build.description['userPowerDescription:$power'] ??
                          '',
                      accent: accent,
                    ),
                ],
              ),
      ),
      if (build.selectedParanormalPowers.isNotEmpty)
        _panel(
          'Poderes paranormais',
          Icons.blur_on_outlined,
          accent,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final power in build.selectedParanormalPowers)
                _card(
                  title: power,
                  subtitle:
                      build.description['userPowerDescription:$power'] ?? '',
                  accent: accent,
                ),
            ],
          ),
        ),
      if (build.customAbilities.isNotEmpty)
        _panel(
          'Habilidades manuais / suplementos',
          Icons.edit_note_outlined,
          accent,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final ability in build.customAbilities)
                _card(
                  title: ability['name']?.toString() ?? 'Habilidade',
                  subtitle:
                      build
                          .description['userManualAbilityDescription:${ability['name']}'] ??
                      ability['description']?.toString() ??
                      '',
                  accent: accent,
                ),
            ],
          ),
        ),
      if (classFeatures.isNotEmpty)
        _panel(
          'Habilidades de classe',
          Icons.shield_outlined,
          accent,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final feature in classFeatures)
                _card(
                  title: feature,
                  subtitle:
                      build
                          .description['userPowerDescription:${build.className}:${build.trailName}:${build.unlockedClassFeatures.where((entry) => entry.value == feature).firstOrNull?.key}:$feature'] ??
                      OrdemParanormalRules.classFeatureDescriptions[feature] ??
                      '',
                  accent: accent,
                ),
            ],
          ),
        ),
      if ((build.description['classAbilities'] ?? '').trim().isNotEmpty)
        _panel(
          'Habilidades de classe registradas',
          Icons.shield_outlined,
          accent,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final entry
                  in build.description['classAbilities']!
                      .split('\n')
                      .map((line) => line.trim())
                      .where((line) => line.isNotEmpty))
                _card(title: entry, accent: accent),
            ],
          ),
        ),
      if (selectedTrail != null)
        _panel(
          'Trilha · ${selectedTrail.name}',
          Icons.route_outlined,
          accent,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final entry
                  in selectedTrail.abilities.entries.toList()
                    ..sort((left, right) => left.key.compareTo(right.key)))
                _card(
                  title: entry.value,
                  detail: build.className == 'Sobrevivente'
                      ? 'Estágio ${entry.key}'
                      : 'NEX ${entry.key}%',
                  subtitle: build.className == 'Sobrevivente'
                      ? build.level >= entry.key
                            ? 'Desbloqueada'
                            : 'Ainda não desbloqueada'
                      : build.effectiveNex >= entry.key
                      ? 'Desbloqueada'
                      : 'Ainda não desbloqueada',
                  accent: accent,
                ),
            ],
          ),
        ),
      if (build.selectedRituals.isNotEmpty)
        _panel(
          'Rituais',
          Icons.auto_fix_high_outlined,
          accent,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final ritual in build.selectedRituals)
                _card(title: ritual, accent: accent),
            ],
          ),
        ),
      if (build.isOverloaded)
        _panel(
          'Sobrecarga',
          Icons.warning_amber_rounded,
          accent,
          Text(
            build.exceedsMaximumLoad
                ? 'Carga ${build.inventorySlotsUsed}/${build.maxLoad} espaços '
                      'ultrapassa o máximo carregável de '
                      '${build.maximumLoadWithOverload} espaços.'
                : 'Carga ${build.inventorySlotsUsed}/${build.maxLoad} espaços: '
                      '–5 em Defesa e em testes afetados pela carga, e '
                      'deslocamento –3 m. O máximo carregável é '
                      '${build.maximumLoadWithOverload} espaços.',
            style: const TextStyle(height: 1.4),
          ),
        ),
    ]);
  }

  Widget _rituaisTab(Color accent) {
    final build = _ordem!;
    return FutureBuilder<List<OrdemRitualDefinition>>(
      future: _ritualCatalog,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _tabBody([
            _panel(
              'Rituais',
              Icons.auto_fix_high_outlined,
              accent,
              const Center(child: CircularProgressIndicator()),
            ),
          ]);
        }
        if (snapshot.hasError || snapshot.data == null) {
          return _tabBody([
            _panel(
              'Rituais',
              Icons.auto_fix_high_outlined,
              accent,
              _empty('Não foi possível carregar as descrições dos rituais.'),
            ),
          ]);
        }
        final definitions = snapshot.data!
            .where((ritual) => build.selectedRituals.contains(ritual.name))
            .toList();
        final catalogNames = snapshot.data!
            .map((ritual) => ritual.name.toLowerCase())
            .toSet();
        final customDefinitions = build.customRituals
            .where(
              (ritual) =>
                  build.selectedRituals.contains(
                    ritual['name']?.toString() ?? '',
                  ) &&
                  !catalogNames.contains(
                    (ritual['name']?.toString() ?? '').toLowerCase(),
                  ),
            )
            .toList();
        int customCircle(Map<String, dynamic> ritual) =>
            int.tryParse(ritual['circle']?.toString() ?? '1') ?? 1;
        final circles = <int>{
          ...definitions.map((ritual) => ritual.circle),
          ...customDefinitions.map(customCircle),
        }.toList()..sort();
        return _tabBody([
          _panel(
            'Rituais conhecidos',
            Icons.auto_fix_high_outlined,
            accent,
            definitions.isEmpty && customDefinitions.isEmpty
                ? _empty('Nenhum ritual registrado na ficha.')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final circle in circles)
                        _ritualCircleGroup(
                          circle: circle,
                          count:
                              customDefinitions
                                  .where(
                                    (ritual) => customCircle(ritual) == circle,
                                  )
                                  .length +
                              definitions
                                  .where((ritual) => ritual.circle == circle)
                                  .length,
                          accent: accent,
                          keyPrefix: 'ritual-sheet-circle',
                          children: [
                            for (final ritual in customDefinitions)
                              if (customCircle(ritual) == circle)
                                _card(
                                  title: ritual['name']?.toString() ?? 'Ritual',
                                  subtitle: [
                                    build.description['userRitualDescription:${ritual['name']}'] ??
                                        ritual['description']?.toString() ??
                                        '',
                                    if ((ritual['discente']?.toString() ?? '')
                                        .isNotEmpty)
                                      'Discente: ${ritual['discente']}',
                                    if ((ritual['verdadeiro']?.toString() ?? '')
                                        .isNotEmpty)
                                      'Verdadeiro: ${ritual['verdadeiro']}',
                                  ].where((value) => value.trim().isNotEmpty).join('\n\n'),
                                  detail:
                                      [
                                            ritual['element']?.toString() ?? '',
                                            '$circleº círculo',
                                            '${switch (circle) {
                                              1 => 1,
                                              2 => 3,
                                              3 => 6,
                                              4 => 10,
                                              _ => 0,
                                            }} PE',
                                            ritual['execution']?.toString() ??
                                                '',
                                            ritual['range']?.toString() ?? '',
                                            ritual['target']?.toString() ?? '',
                                            ritual['duration']?.toString() ??
                                                '',
                                            if ((ritual['resistance']
                                                        ?.toString() ??
                                                    '')
                                                .isNotEmpty)
                                              'Resistência: ${ritual['resistance']}',
                                          ]
                                          .where(
                                            (value) => value.trim().isNotEmpty,
                                          )
                                          .join(' · '),
                                  accent: accent,
                                ),
                            for (final ritual in definitions)
                              if (ritual.circle == circle)
                                _card(
                                  title: ritual.name,
                                  subtitle: [
                                    ritual.detailedSummary.isNotEmpty
                                        ? (build.description['userRitualDescription:${ritual.name}'] ??
                                              ritual.detailedSummary)
                                        : (build.description['userRitualDescription:${ritual.name}'] ??
                                              ritual.summary),
                                    if (ritual.discenteSummary
                                        .trim()
                                        .isNotEmpty)
                                      'Discente${ritual.discentePeCost == null ? '' : ' (+${ritual.discentePeCost} PE; total ${ritual.basePeCost + ritual.discentePeCost!} PE)'}${ritual.discenteIsSuggestion ? ' · SUGESTÃO DE MESA' : ''}: ${ritual.discenteSummary.trim()}',
                                    if (ritual.verdadeiroSummary
                                        .trim()
                                        .isNotEmpty)
                                      'Verdadeiro${ritual.verdadeiroPeCost == null ? '' : ' (+${ritual.verdadeiroPeCost} PE; total ${ritual.basePeCost + ritual.verdadeiroPeCost!} PE)'}${ritual.verdadeiroIsSuggestion ? ' · SUGESTÃO DE MESA' : ''}: ${ritual.verdadeiroSummary.trim()}',
                                    if (ritual.name == 'Amaldiçoar Arma' &&
                                        build.ritualChoices[ritual.name] !=
                                            null)
                                      'Elemento escolhido: ${build.ritualChoices[ritual.name]}',
                                  ].where((value) => value.trim().isNotEmpty).join('\n'),
                                  detail:
                                      [
                                            ritual.element,
                                            '${ritual.circle}º círculo',
                                            '${ritual.basePeCost} PE',
                                            ritual.execution,
                                            ritual.range,
                                            ritual.target,
                                            ritual.duration,
                                            if (ritual.resistance.isNotEmpty)
                                              'Resistência: ${ritual.resistance}',
                                          ]
                                          .where(
                                            (value) => value.trim().isNotEmpty,
                                          )
                                          .join(' · '),
                                  accent: accent,
                                ),
                          ],
                        ),
                    ],
                  ),
          ),
        ]);
      },
    );
  }

  Widget _dndAbilitiesTab(Color accent) {
    final build = _dnd!;
    final features = _lines(build.notes['features'] ?? '');
    final spells = _lines(build.notes['spells'] ?? '');
    return _tabBody([
      _panel(
        'Traços e habilidades',
        Icons.auto_awesome_outlined,
        accent,
        _bullets(features, accent),
      ),
      _panel(
        'Magias e truques',
        Icons.auto_fix_high_outlined,
        accent,
        _bullets(spells, accent),
      ),
      if (build.spellcastingAbility.isNotEmpty)
        _panel(
          'Conjuração',
          Icons.bolt_outlined,
          accent,
          _statWrap([
            _stat(
              'Atributo',
              Dnd5eCharacterBuild.abilityNames[build.spellcastingAbility] ?? '',
              accent,
            ),

            _stat('CD', '${build.spellSaveDc}', accent),
            _stat('Ataque', _signed(build.spellAttackBonus), accent),
          ]),
        ),
    ]);
  }

  Widget _genericAbilitiesTab(Color accent) {
    final cards = <Widget>[];
    for (final entry in _fields.entries) {
      if (_isTechnical(entry.key) || !_isAbilityKey(entry.key)) continue;
      final value = _plain(entry.value);
      if (value.isEmpty) continue;
      final split = _lines(value);
      if (split.length == 1 && entry.key.length < 30) {
        cards.add(_card(title: '${entry.key}: ${split.first}', accent: accent));
      } else {
        for (final line in split) {
          cards.add(_card(title: line, accent: accent));
        }
      }
    }
    for (final item in [
      ..._structuredList('powers'),
      ..._structuredList('rituals'),
    ]) {
      cards.add(
        _card(
          title: _itemName(item),
          subtitle: [
            _plain(item['type']),
            _plain(item['circle']),
            _plain(item['cost']),
            _plain(item['peCost']),
            _plain(item['circleLabel']),
          ].where((value) => value.isNotEmpty).join(' · '),
          detail: _itemDetail(item),
          accent: accent,
        ),
      );
    }
    return _tabBody([
      _panel(
        'Habilidades, poderes e magias',
        Icons.auto_awesome_outlined,
        accent,
        cards.isEmpty
            ? _empty('Nenhuma habilidade registrada nesta ficha.')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: cards,
              ),
      ),
    ]);
  }

  // -------------------------------------------------------------- Inventário

  Widget _inventoryTab(Color accent) {
    if (_kind == _SheetSystem.ordem) return _ordemInventoryTab(accent);
    if (_kind == _SheetSystem.dnd) return _dndInventoryTab(accent);
    return _genericInventoryTab(accent);
  }

  Widget _ordemInventoryTab(Color accent) {
    final build = _ordem!;
    final weapons = OrdemParanormalRules.weapons
        .where((weapon) => build.selectedWeapons.contains(weapon.name))
        .toList();
    final protections = OrdemParanormalRules.protections
        .where((item) => build.selectedProtections.contains(item.name))
        .toList();
    final items = OrdemParanormalRules.coreItems
        .where((item) => build.selectedCoreItems.contains(item.name))
        .toList();
    return _tabBody([
      _panel(
        'Carga',
        Icons.scale_outlined,
        accent,
        _statWrap([
          _stat('Usada', '${build.inventorySlotsUsed}', accent),
          _stat('Máxima', '${build.maxLoad}', accent),
          _stat(
            'Patente',
            build.className == 'Sobrevivente' ? 'Livre' : build.patent.name,
            accent,
          ),
        ]),
      ),
      if (weapons.isNotEmpty)
        _panel(
          'Armas',
          Icons.gps_fixed_outlined,
          accent,
          Column(
            children: [
              for (final weapon in weapons)
                _card(
                  title: weapon.name,
                  subtitle:
                      '${weapon.damage} · ${weapon.critical} · ${weapon.range} · ${weapon.damageType}',
                  trailing: '${weapon.slots} esp.',
                  accent: accent,
                ),
            ],
          ),
        ),
      if (protections.isNotEmpty)
        _panel(
          'Proteções',
          Icons.shield_outlined,
          accent,
          Column(
            children: [
              for (final protection in protections)
                _card(
                  title: protection.name,
                  subtitle: protection.description,
                  trailing:
                      '${protection.defenseBonus >= 0 ? '+' : ''}${protection.defenseBonus} Def',
                  accent: accent,
                ),
            ],
          ),
        ),
      if (items.isNotEmpty)
        _panel(
          'Itens',
          Icons.backpack_outlined,
          accent,
          Column(
            children: [
              for (final item in items)
                _card(
                  title: item.name,
                  subtitle: item.description,
                  trailing: '${item.slots} esp.',
                  accent: accent,
                ),
            ],
          ),
        ),
      if (build.customItems.isNotEmpty)
        _panel(
          'Itens personalizados',
          Icons.add_box_outlined,
          accent,
          Column(
            children: [
              for (final item in build.customItems)
                _card(
                  title: item['name']?.toString() ?? 'Item',
                  subtitle: [
                    'Categoria ${item['category'] ?? '0'}',
                    item['kind']?.toString() ?? '',
                    item['description']?.toString() ?? '',
                    'Bônus de carga +${item['loadBonus'] ?? 0}',
                  ].where((value) => value.isNotEmpty).join(' · '),
                  trailing: '×${item['quantity'] ?? 1}',
                  accent: accent,
                ),
            ],
          ),
        ),
      if (weapons.isEmpty &&
          protections.isEmpty &&
          items.isEmpty &&
          build.customItems.isEmpty)
        _panel(
          'Inventário',
          Icons.backpack_outlined,
          accent,
          _empty('Nenhum item registrado.'),
        ),
    ]);
  }

  Widget _dndInventoryTab(Color accent) {
    final equipment = _lines(_dnd!.notes['equipment'] ?? '');
    return _tabBody([
      _panel(
        'Equipamento',
        Icons.backpack_outlined,
        accent,
        _bullets(equipment, accent),
      ),
    ]);
  }

  Widget _genericInventoryTab(Color accent) {
    final structured = _structuredList('inventory');
    final lines = <String>[];
    final seenKeys = <String>{};
    for (final entry in _fields.entries) {
      if (_isTechnical(entry.key) || !_isInventoryKey(entry.key)) continue;
      final value = _plain(entry.value);
      if (value.isEmpty) continue;
      final normalized = entry.key.trim().toLowerCase();
      if (const [
        'inventário',
        'inventario',
        'equipamento',
      ].contains(normalized)) {
        lines.addAll(_lines(value));
      } else if (seenKeys.add(normalized)) {
        lines.add('${entry.key}: ${_lines(value).join(' · ')}');
      }
    }
    return _tabBody([
      _panel(
        'Inventário e equipamento',
        Icons.backpack_outlined,
        accent,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final item in structured)
              _card(
                title: _itemName(item),
                subtitle: [
                  _plain(item['itemType']),
                  _plain(item['quantity']),
                  _plain(item['slots']),
                  _plain(item['equipped']),
                ].where((value) => value.isNotEmpty).join(' · '),
                detail: _itemDetail(item),
                accent: accent,
              ),
            for (final line in lines) _card(title: line, accent: accent),
            if (structured.isEmpty && lines.isEmpty)
              _empty('Nenhum item registrado nesta ficha.'),
          ],
        ),
      ),
    ]);
  }

  // --------------------------------------------------------------- Descrição

  Widget _descriptionTab(Color accent) {
    if (_kind == _SheetSystem.ordem) return _ordemDescriptionTab(accent);
    if (_kind == _SheetSystem.dnd) return _dndDescriptionTab(accent);
    return _genericDescriptionTab(accent);
  }

  Widget _ordemDescriptionTab(Color accent) {
    final build = _ordem!;
    const labels = {
      'conceito': 'Conceito',
      'aparencia': 'Aparência',
      'personalidade': 'Personalidade',
      'historico': 'Histórico',
      'objetivo': 'Objetivo',
      'anotacao': 'Anotações',
    };
    final entries = build.description.entries
        .where((entry) => entry.value.trim().isNotEmpty)
        .toList();
    final fallback = <Widget>[];
    for (final entry in _fields.entries) {
      if (_isTechnical(entry.key) || !_isDescriptionKey(entry.key)) continue;
      final value = _plain(entry.value);
      if (value.isEmpty) continue;
      fallback.add(_infoRow(entry.key, value));
    }
    return _tabBody([
      _panel(
        'Descrição',
        Icons.menu_book_outlined,
        accent,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (entries.isEmpty && fallback.isEmpty)
              _empty(
                'Nenhuma descrição registrada. Use “Editar e evoluir” para escrever conceito, aparência, histórico e objetivo.',
              )
            else ...[
              for (final entry in entries)
                _infoRow(labels[entry.key] ?? entry.key, entry.value),
              ...fallback,
            ],
          ],
        ),
      ),
      if (build.missionReports.isNotEmpty)
        for (var index = 0; index < build.missionReports.length; index++)
          _panel(
            build.missionReports[index]['name']?.trim().isNotEmpty == true
                ? build.missionReports[index]['name']!
                : 'Relatório da missão ${index + 1}',
            Icons.assignment_outlined,
            accent,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final entry in const [
                  ('objective', 'Objetivo'),
                  ('initialSummary', 'Resumo inicial'),
                  ('clues', 'Pistas encontradas'),
                ])
                  if ((build.missionReports[index][entry.$1] ?? '')
                      .trim()
                      .isNotEmpty)
                    _infoRow(entry.$2, build.missionReports[index][entry.$1]!),
              ],
            ),
          ),
    ]);
  }

  Widget _dndDescriptionTab(Color accent) {
    final build = _dnd!;
    const labels = {
      'personality': 'Traços de personalidade',
      'ideals': 'Ideais',
      'bonds': 'Vínculos',
      'flaws': 'Defeitos',
      'backstory': 'História',
    };
    final entries = labels.entries
        .map((entry) => MapEntry(entry.value, build.notes[entry.key] ?? ''))
        .where((entry) => entry.value.trim().isNotEmpty)
        .toList();
    return _tabBody([
      _panel(
        'Descrição',
        Icons.menu_book_outlined,
        accent,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _infoRow('Espécie', build.species),
            _infoRow('Antecedente', build.background),
            _infoRow('Alinhamento', build.alignment),
            if (entries.isEmpty)
              _empty('Nenhuma descrição registrada nesta ficha.')
            else
              for (final entry in entries) _infoRow(entry.key, entry.value),
          ],
        ),
      ),
    ]);
  }

  Widget _genericDescriptionTab(Color accent) {
    const labels = <String, String>{
      'description.anotation': 'Anotações',
      'description.concept': 'Conceito',
      'description.physical': 'Aparência',
      'description.appearance': 'Aparência',
      'description.personal': 'Personalidade',
      'description.personality': 'Personalidade',
      'description.history': 'Histórico',
      'description.goal': 'Objetivo',
      'anotações': 'Anotações',
      'anotacoes': 'Anotações',
      'história': 'Histórico',
      'historia': 'Histórico',
      'descrição': 'Descrição',
      'descricao': 'Descrição',
      'backstory': 'História',
    };
    final entries = <Widget>[];
    final seen = <String>{};
    for (final entry in _fields.entries) {
      if (_isTechnical(entry.key) || !_isDescriptionKey(entry.key)) continue;
      final value = _plain(entry.value);
      if (value.isEmpty) continue;
      final normalized = entry.key.trim().toLowerCase();
      final label = labels[normalized] ?? entry.key;
      if (!seen.add('$label::$value')) continue;
      entries.add(_infoRow(label, value));
    }
    return _tabBody([
      _panel(
        'Descrição e história',
        Icons.menu_book_outlined,
        accent,
        entries.isEmpty
            ? _empty('Nenhuma descrição registrada nesta ficha.')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: entries,
              ),
      ),
    ]);
  }
}
