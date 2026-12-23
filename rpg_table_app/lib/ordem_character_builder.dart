import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ordem_paranormal_rules.dart';
import 'rotating_pentagram.dart';
import 'token_crop_dialog.dart';

const _background = Color(0xFF090B12);
const _panelColor = Color(0xFF0F1320);
const _line = Color(0xFF252B3A);
const _accent = Color(0xFF00D2FF);

class OrdemCharacterBuilderScreen extends StatefulWidget {
  const OrdemCharacterBuilderScreen({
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
  State<OrdemCharacterBuilderScreen> createState() =>
      _OrdemCharacterBuilderScreenState();
}

class _OrdemCharacterBuilderScreenState
    extends State<OrdemCharacterBuilderScreen> {
  late OrdemCharacterBuild _build;
  late final TextEditingController _characterNameController;
  late final TextEditingController _playerNameController;
  late final TextEditingController _movementController;
  late final TextEditingController _resistancesController;
  late final TextEditingController _classController;
  late final TextEditingController _trailController;
  late final TextEditingController _originController;
  late final FocusNode _classFocusNode;
  late final FocusNode _trailFocusNode;
  late final FocusNode _originFocusNode;
  late final Map<String, TextEditingController> _skillBonusControllers;
  late final Map<String, TextEditingController> _skillOtherControllers;
  Uint8List? _tokenImage;
  final _ritualSearchController = TextEditingController();
  final _abilitySearchController = TextEditingController();
  final _inventorySearchController = TextEditingController();
  final _skillSearchController = TextEditingController();
  final _paranormalPowerSearchController = TextEditingController();
  final _coreItemSearchController = TextEditingController();
  final _savedAbilitySearchController = TextEditingController();
  List<Map<String, String>> _savedAbilityLibrary = const [];
  final _descriptionControllers = <String, TextEditingController>{};
  List<OrdemRitualDefinition> _rituals = const [];
  bool _loadingRituals = true;
  String _ritualFilter = 'Todos';
  String _ritualCircleFilter = 'Todos';
  String _ritualCostFilter = 'Todos';
  String _ritualsSubview = 'catalog';

  @override
  void initState() {
    super.initState();
    _build = widget.initialBuild == null
        ? OrdemCharacterBuild(manualProgression: true)
        : OrdemCharacterBuild.fromJson(widget.initialBuild!);
    _characterNameController = TextEditingController(
      text: widget.characterName,
    );
    _playerNameController = TextEditingController(text: widget.playerName);
    _movementController = TextEditingController(text: _build.movement);
    _resistancesController = TextEditingController(text: _build.resistances);
    _classController = TextEditingController(text: _build.className);
    _trailController = TextEditingController(text: _build.trailName);
    _originController = TextEditingController(text: _build.origin);
    _classFocusNode = FocusNode();
    _trailFocusNode = FocusNode();
    _originFocusNode = FocusNode();
    _skillBonusControllers = {
      for (final skill in OrdemParanormalRules.skills)
        skill.name: TextEditingController(
          text: _build.skillBonus[skill.name] ?? '0',
        ),
    };
    _skillOtherControllers = {
      for (final skill in OrdemParanormalRules.skills)
        skill.name: TextEditingController(
          text: _build.skillOther[skill.name] ?? '0',
        ),
    };
    _tokenImage = widget.tokenImage;
    for (final section in const [
      'conceito',
      'aparencia',
      'historico',
      'objetivo',
    ]) {
      _descriptionControllers[section] = TextEditingController(
        text: _build.description[section] ?? '',
      );
    }
    for (var index = 0; index < _build.missionReports.length; index++) {
      for (final field in const [
        'name',
        'objective',
        'initialSummary',
        'clues',
      ]) {
        final key = 'mission.$index.$field';
        _descriptionControllers[key] = TextEditingController(
          text: _build.missionReports[index][field] ?? '',
        );
      }
    }
    _loadRituals();
    _loadSavedAbilityLibrary();
  }

  @override
  void dispose() {
    _characterNameController.dispose();
    _playerNameController.dispose();
    _movementController.dispose();
    _resistancesController.dispose();
    _classController.dispose();
    _trailController.dispose();
    _originController.dispose();
    _classFocusNode.dispose();
    _trailFocusNode.dispose();
    _originFocusNode.dispose();
    for (final controller in _skillBonusControllers.values) {
      controller.dispose();
    }
    for (final controller in _skillOtherControllers.values) {
      controller.dispose();
    }
    _ritualSearchController.dispose();
    _abilitySearchController.dispose();
    _inventorySearchController.dispose();
    _skillSearchController.dispose();
    _paranormalPowerSearchController.dispose();
    _coreItemSearchController.dispose();
    _savedAbilitySearchController.dispose();
    for (final controller in _descriptionControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadRituals() async {
    try {
      final rituals = await OrdemParanormalRules.loadCoreRituals();
      if (mounted) {
        setState(() {
          _rituals = rituals;
          _loadingRituals = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingRituals = false);
    }
  }

  OrdemClassDefinition? get _selectedClass => _build.selectedClassDefinition;

  String get _itemLimitLabel => _build.className == 'Sobrevivente'
      ? 'limite do Sobrevivente'
      : 'limite da categoria';

  void _update(VoidCallback update) {
    setState(() {
      update();
      _build.currentPv = (_build.currentPv ?? _build.maxPv)
          .clamp(0, _build.maxPv)
          .toInt();
      _build.currentPe = (_build.currentPe ?? _build.maxPe)
          .clamp(0, _build.maxPe)
          .toInt();
      _build.currentSan = (_build.currentSan ?? _build.maxSan)
          .clamp(0, _build.maxSan)
          .toInt();
      if (_build.manualMaxPd != null) {
        _build.currentPd = _build.currentPd
            .clamp(0, _build.manualMaxPd!)
            .toInt();
      }
    });
  }

  void _finish() {
    if (_selectedClass == null) {
      _showMessage('Escolha uma classe para continuar.');
      return;
    }
    if (_build.origin.isEmpty) {
      _showMessage('Escolha uma origem para continuar.');
      return;
    }
    final needsTrail = _build.className == 'Sobrevivente'
        ? _build.level >= 2
        : _build.effectiveNex >= 10;
    if (needsTrail &&
        !_selectedClass!.trails.any(
          (trail) => trail.name == _build.trailName,
        )) {
      _showMessage('Escolha uma trilha para continuar.');
      return;
    }
    final result = _build.toJson()
      ..['characterName'] = _characterNameController.text.trim()
      ..['playerName'] = _playerNameController.text.trim()
      ..['tokenImage'] = _tokenImage == null
          ? null
          : base64Encode(_tokenImage!);
    Navigator.of(context).pop(result);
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
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final cropped = await showTokenCropDialog(context, bytes);
      if (cropped != null && mounted) setState(() => _tokenImage = cropped);
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  void _changeMode(OrdemProgressionMode mode) {
    _update(() {
      if (mode == _build.progressionMode) return;
      if (mode == OrdemProgressionMode.level) {
        _build.level = OrdemCharacterBuild.levelForNex(_build.nex);
        _build.nex = OrdemCharacterBuild.levelToNex(_build.level);
      } else {
        _build.nex = _build.nex >= 99
            ? 99
            : OrdemCharacterBuild.levelToNex(_build.level);
        _build.level = OrdemCharacterBuild.levelForNex(_build.nex);
      }
      _build.progressionMode = mode;
    });
  }

  Widget _panel({
    required String title,
    required String subtitle,
    required IconData icon,
    required Widget child,
  }) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: _panelColor,
      border: Border(
        top: BorderSide(color: _accent.withValues(alpha: .24)),
        bottom: const BorderSide(color: _line),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: _accent, size: 19),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );

  Widget _progressionPanel() {
    final nextUnlock = _upcomingUnlocks().firstOrNull;
    return _panel(
      title: 'Progressão',
      subtitle: _build.className == 'Sobrevivente'
          ? 'Sobrevivente usa NEX 0% e avança por estágios, de 1 a 5.'
          : 'NEX e nível são campos independentes. Edite cada um manualmente.',
      icon: Icons.trending_up,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  key: ValueKey('manual-level-${_build.className}'),
                  initialValue: '${_build.level}',
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: _build.className == 'Sobrevivente'
                        ? 'Estágio'
                        : 'Nível',
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    final parsed = int.tryParse(value);
                    if (parsed != null) {
                      _update(
                        () => _build.level = parsed
                            .clamp(
                              1,
                              _build.className == 'Sobrevivente' ? 5 : 100,
                            )
                            .toInt(),
                      );
                    }
                  },
                ),
              ),
              if (_build.className != 'Sobrevivente') ...[
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    key: const ValueKey('manual-nex'),
                    initialValue: '${_build.nex}',
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'NEX (%)',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) {
                      final parsed = int.tryParse(value);
                      if (parsed != null) {
                        _update(
                          () => _build.nex = parsed.clamp(0, 100).toInt(),
                        );
                      }
                    },
                  ),
                ),
              ] else ...[
                const SizedBox(width: 8),
                const Expanded(
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'NEX',
                      border: OutlineInputBorder(),
                    ),
                    child: Text('0% · não se aplica'),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                key: const ValueKey('edit-pe-turn-limit'),
                avatar: const Icon(Icons.edit_outlined, size: 14),
                label: Text('Limite de PE/turno · ${_build.perTurnPeLimit}'),
                onPressed: _editPeTurnLimit,
              ),
              if (_build.className == 'Ocultista' ||
                  (_build.className == 'Sobrevivente' &&
                      _build.trailName == 'Esotérico' &&
                      _build.level >= 4))
                _statChip('Círculo máximo', '${_build.maximumRitualCircle}º'),
              if (_build.className == 'Ocultista')
                _statChip('DT dos rituais', '${_build.ritualDifficulty}'),
              if (_build.className == 'Ocultista' ||
                  (_build.className == 'Sobrevivente' &&
                      _build.trailName == 'Esotérico'))
                _statChip('Rituais conhecidos', '${_build.ritualCapacity}'),
            ],
          ),
          const Divider(color: _line, height: 18),
          if (_build.className.isNotEmpty) ...[
            _unlockRow(
              label: 'Poderes de classe',
              detail: _build.className == 'Sobrevivente'
                  ? 'Habilidades fixas do estágio'
                  : '${_availableClassPowerCount()} escolhas liberadas',
              unlocked: true,
            ),
            _unlockRow(
              label: 'Grau máximo de perícia',
              detail: _maximumSkillTrainingLabel,
              unlocked: true,
            ),
            if (_build.className == 'Ocultista')
              _unlockRow(
                label: 'Rituais',
                detail:
                    '${_build.ritualCapacity} conhecidos · círculo ${_build.maximumRitualCircle}º',
                unlocked: true,
              ),
            if (nextUnlock != null)
              _unlockRow(
                label: 'Próximo',
                detail:
                    '${nextUnlock.label} · ${_build.className == 'Sobrevivente' ? 'Estágio ${nextUnlock.threshold}' : _milestoneLabel(nextUnlock.threshold)}',
                unlocked: false,
              ),
          ] else
            const Text(
              'Escolha uma classe para ver o que já pode selecionar.',
              style: TextStyle(color: Colors.white60, fontSize: 10),
            ),
        ],
      ),
    );
  }

  Widget _ruleSearchField({
    required Key key,
    required TextEditingController controller,
    required FocusNode focusNode,
    required String label,
    required String helperText,
    required Iterable<String> Function(String query) candidates,
    required ValueChanged<String> onChanged,
    required ValueChanged<String> onSelected,
  }) {
    return RawAutocomplete<String>(
      textEditingController: controller,
      focusNode: focusNode,
      displayStringForOption: (option) => option,
      optionsBuilder: (value) {
        final query = value.text.trim().toLowerCase();
        return candidates(query).where(
          (option) => query.isEmpty || option.toLowerCase().contains(query),
        );
      },
      onSelected: onSelected,
      fieldViewBuilder:
          (context, textController, fieldFocusNode, onFieldSubmitted) =>
              TextField(
                key: key,
                controller: textController,
                focusNode: fieldFocusNode,
                onChanged: onChanged,
                onSubmitted: (_) => onFieldSubmitted(),
                decoration: InputDecoration(
                  labelText: label,
                  helperText: helperText,
                  border: const OutlineInputBorder(),
                ),
              ),
      optionsViewBuilder: (context, onSelect, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 8,
          color: _panelColor,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                for (final option in options)
                  ListTile(
                    key: ValueKey('suggestion-$label-$option'),
                    dense: true,
                    title: Text(option),
                    onTap: () => onSelect(option),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _classPanel() {
    return _panel(
      title: 'Classe, trilha e origem',
      subtitle: _build.className == 'Sobrevivente'
          ? 'O Sobrevivente usa estágios; escolha uma trilha no estágio 2.'
          : 'A trilha aparece a partir de NEX 10%; habilidades surgem nos marcos do livro.',
      icon: Icons.badge_outlined,
      child: Column(
        children: [
          _ruleSearchField(
            key: const ValueKey('ordem-class-name'),
            controller: _classController,
            focusNode: _classFocusNode,
            label: 'Classe',
            helperText:
                'Digite para ver sugestões ou mantenha uma classe livre.',
            candidates: (_) =>
                OrdemParanormalRules.classes.map((role) => role.name),
            onChanged: (value) => _update(() {
              _build.className = value;
              _build.versatilityTrailKey = '';
              final selected = _build.selectedClassDefinition;
              if (selected != null &&
                  !selected.trails.any(
                    (trail) => trail.name == _build.trailName,
                  )) {
                _build.trailName = '';
                _trailController.clear();
              }
            }),
            onSelected: (value) => _update(() {
              _build.className = value;
              _build.versatilityTrailKey = '';
              final selected = _build.selectedClassDefinition;
              if (selected != null &&
                  !selected.trails.any(
                    (trail) => trail.name == _build.trailName,
                  )) {
                _build.trailName = '';
                _trailController.clear();
              }
            }),
          ),
          const SizedBox(height: 10),
          _ruleSearchField(
            key: const ValueKey('ordem-trail-name'),
            controller: _trailController,
            focusNode: _trailFocusNode,
            label: 'Trilha',
            helperText: _selectedClass == null
                ? 'Escolha uma classe para sugerir suas trilhas.'
                : 'Sugestões da classe ${_selectedClass!.name}.',
            candidates: (_) =>
                _selectedClass?.trails.map((trail) => trail.name).toSet() ??
                const <String>{},
            onChanged: (value) => _update(() => _build.trailName = value),
            onSelected: (value) => _update(() => _build.trailName = value),
          ),
          const SizedBox(height: 10),
          _ruleSearchField(
            key: const ValueKey('ordem-origin-name'),
            controller: _originController,
            focusNode: _originFocusNode,
            label: 'Origem',
            helperText:
                'Digite para pesquisar ou use uma origem personalizada.',
            candidates: (_) => OrdemParanormalRules.origins,
            onChanged: (value) => _update(() {
              final exact = OrdemParanormalRules.origins
                  .where(
                    (origin) =>
                        origin.toLowerCase() == value.trim().toLowerCase(),
                  )
                  .firstOrNull;
              if (exact != null) {
                _build.selectOrigin(exact);
              } else {
                _build.origin = value;
                _build.originGrantedSkills.clear();
              }
            }),
            onSelected: (value) => _update(() => _build.selectOrigin(value)),
          ),
          if (_selectedClass != null) ...[
            const SizedBox(height: 6),
            Text(
              _selectedClass!.skillRule,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 9,
                height: 1.25,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _attributesPanel() => _panel(
    title: 'Atributos',
    subtitle: 'Toque em um valor para editar.',
    icon: Icons.tune,
    child: Column(
      children: [
        if (_build.className == 'Sobrevivente')
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Comece com atributos 1 e distribua 3 pontos (máximo 3). Você pode reduzir um atributo a 0 para ganhar 1 ponto; no estágio 3 recebe +1 ponto.',
                style: TextStyle(color: Colors.white60, fontSize: 10),
              ),
            ),
          ),
        _attributesDiagram(),
        const Divider(color: _line, height: 18),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _statChip('Defesa base', '${_build.baseDefense}'),
            ActionChip(
              key: const ValueKey('edit-max-load'),
              avatar: const Icon(Icons.edit_outlined, size: 14),
              label: Text('Carga máxima · ${_build.maxLoad} espaços'),
              onPressed: _editMaxLoad,
            ),
            IconButton(
              key: const ValueKey('extra-load-info'),
              tooltip: 'Ver limite de carga extra',
              visualDensity: VisualDensity.compact,
              onPressed: _showExtraLoadInfo,
              icon: const Icon(
                Icons.add_box_outlined,
                color: _accent,
                size: 20,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            SizedBox(
              width: 90,
              child: TextField(
                key: const ValueKey('ordem-movement'),
                controller: _movementController,
                onChanged: (value) => _build.movement = value,
                decoration: const InputDecoration(
                  labelText: 'Deslocamento',
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const ValueKey('ordem-resistances'),
                controller: _resistancesController,
                onChanged: (value) => _build.resistances = value,
                decoration: const InputDecoration(
                  labelText: 'Resistências / imunidades',
                  hintText: 'Nenhuma ou anote os efeitos',
                  isDense: true,
                ),
              ),
            ),
          ],
        ),
        if (_selectedClass != null) ...[
          const SizedBox(height: 8),
          _currentResource(
            'PV',
            _build.currentPv ?? _build.maxPv,
            _build.maxPv,
            (value) => _build.currentPv = value,
            color: const Color(0xFFFF5364),
          ),
          _currentResource(
            'PE',
            _build.currentPe ?? _build.maxPe,
            _build.maxPe,
            (value) => _build.currentPe = value,
            color: _accent,
          ),
          _currentResource(
            'SAN',
            _build.currentSan ?? _build.maxSan,
            _build.maxSan,
            (value) => _build.currentSan = value,
            color: const Color(0xFFA970FF),
          ),
          _currentResource(
            'PD',
            _build.currentPd,
            _build.maxPd,
            (value) => _build.currentPd = value,
            color: const Color(0xFFFFC857),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              key: const ValueKey('manual-trade-for-pd'),
              onPressed: _tradeForPd,
              icon: const Icon(Icons.swap_horiz, size: 16),
              label: const Text('Registrar troca PE/SAN por PD'),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _attributesDiagram() => LayoutBuilder(
    builder: (context, constraints) {
      final availableWidth = constraints.maxWidth.isFinite
          ? constraints.maxWidth
          : 560.0;
      final scale = (availableWidth / 560).clamp(.2, 1.0).toDouble();
      const width = 560.0;
      const orbSize = 74.0;
      const centerSize = 90.0;
      const diagramHeight = 250.0;
      const centerY = 125.0;
      final nodes = <({String key, String label, double left, double top})>[
        (key: 'agilidade', label: 'AGI', left: (width - orbSize) / 2, top: 0),
        (key: 'forca', label: 'FOR', left: 0, top: 70),
        (key: 'intelecto', label: 'INT', left: width - orbSize, top: 70),
        (key: 'vigor', label: 'VIG', left: 0, top: 176),
        (key: 'presenca', label: 'PRE', left: width - orbSize, top: 176),
      ];
      return Center(
        child: SizedBox(
          width: availableWidth,
          height: diagramHeight * scale,
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: width,
              height: diagramHeight,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _AttributeLinksPainter(
                        color: _accent.withValues(alpha: .48),
                      ),
                    ),
                  ),
                  Positioned(
                    left: (width - centerSize) / 2,
                    top: centerY - centerSize / 2,
                    width: centerSize,
                    height: centerSize,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _background,
                        border: Border.all(color: _line, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: _accent.withValues(alpha: .16),
                            blurRadius: 18,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 9),
                          child: Text(
                            'ATRIBUTOS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              letterSpacing: .7,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  for (final node in nodes)
                    Positioned(
                      left: node.left,
                      top: node.top,
                      width: orbSize,
                      height: orbSize,
                      child: _attributeOrb(node.key, node.label),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _attributeOrb(String key, String label) {
    final value = _build.attributes[key] ?? 1;
    return RotatingPentagram(
      id: key,
      value: value,
      label: label,
      onTap: () => _editAttribute(key),
    );
  }

  Future<void> _editAttribute(String key) async {
    final label = OrdemCharacterBuild.attributeNames[key] ?? key;
    var value = _build.attributes[key] ?? 1;
    final isSurvivor = _build.className == 'Sobrevivente';
    var manualProgression = isSurvivor && value > 3;
    final selected = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: _panelColor,
          title: Text('$label · atributo'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$value',
                  style: const TextStyle(
                    color: _accent,
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Slider(
                  key: ValueKey('ordem-attribute-$key'),
                  value: value.toDouble(),
                  min: 0,
                  max: isSurvivor && !manualProgression ? 3 : 5,
                  divisions: isSurvivor && !manualProgression ? 3 : 5,
                  label: '$value',
                  onChanged: (next) {
                    final updated = next.round();
                    if (!isSurvivor ||
                        manualProgression ||
                        _canSetSurvivorAttribute(key, updated)) {
                      setDialogState(() => value = updated);
                    }
                  },
                ),
                if (isSurvivor)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: manualProgression,
                    title: const Text(
                      'Evolução manual (permitir até 5)',
                      style: TextStyle(fontSize: 12),
                    ),
                    subtitle: const Text(
                      'Use para ajustar o atributo após a criação da ficha.',
                      style: TextStyle(fontSize: 10),
                    ),
                    onChanged: (enabled) => setDialogState(() {
                      manualProgression = enabled ?? false;
                      if (!manualProgression && value > 3) value = 3;
                    }),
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
              onPressed: () => Navigator.pop(dialogContext, value),
              child: const Text('Aplicar'),
            ),
          ],
        ),
      ),
    );
    if (selected != null && mounted) {
      _update(() => _build.attributes[key] = selected);
    }
  }

  Future<void> _editMaxLoad() async {
    final controller = TextEditingController(text: '${_build.maxLoad}');
    final selected = await showDialog<int?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panelColor,
        title: const Text('Carga máxima'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Espaços',
            helperText: 'Por padrão, calculada como 5 × Força (Força 0 = 2).',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, -1),
            child: const Text('Usar cálculo por Força'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text);
              if (value != null && value >= 0) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
    if (selected == null || !mounted) return;
    _update(() => _build.manualMaxLoad = selected < 0 ? null : selected);
  }

  Future<void> _showExtraLoadInfo() => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: _panelColor,
      title: const Text('Carga extra'),
      content: Text(
        'Carga máxima normal: ${_build.maxLoad} espaços.\n'
        'Com carga extra, o limite total é ${_build.maximumLoadWithOverload} '
        'espaços. Acima desse valor, o inventário ultrapassa o limite absoluto.',
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Entendi'),
        ),
      ],
    ),
  );

  bool _canSetSurvivorAttribute(String key, int value) {
    final otherValues = _build.attributes.entries
        .where((entry) => entry.key != key)
        .map((entry) => entry.value)
        .toList();
    if (value == 0 && otherValues.contains(0)) return false;
    final proposedValues = <int>[...otherValues, value];
    final total = proposedValues.fold<int>(0, (sum, item) => sum + item);
    final reducedAttributeBonus = proposedValues.contains(0) ? 1 : 0;
    final stageBonus = _build.level >= 3 ? 1 : 0;
    final maximumTotal = 5 + 3 + reducedAttributeBonus + stageBonus;
    return total <= maximumTotal;
  }

  Widget _currentResource(
    String label,
    int current,
    int maximum,
    ValueChanged<int> update, {
    required Color color,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Row(
      children: [
        SizedBox(
          width: 34,
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints.tightFor(width: 28, height: 28),
          padding: EdgeInsets.zero,
          onPressed: maximum <= 0 || current <= 0
              ? null
              : () => _update(() => update(current - 1)),
          icon: const Icon(Icons.remove, size: 16),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: maximum <= 0 ? 0 : (current / maximum).clamp(0, 1),
              minHeight: 13,
              backgroundColor: Colors.white.withValues(alpha: .1),
              color: color,
            ),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints.tightFor(width: 28, height: 28),
          padding: EdgeInsets.zero,
          onPressed: current >= maximum
              ? null
              : () => _update(() => update(current + 1)),
          icon: const Icon(Icons.add, size: 16),
        ),
        IconButton(
          tooltip: 'Adicionar 5',
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints.tightFor(width: 28, height: 28),
          padding: EdgeInsets.zero,
          onPressed: current >= maximum
              ? null
              : () => _update(
                  () => update((current + 5).clamp(0, maximum).toInt()),
                ),
          icon: const Icon(Icons.exposure_plus_2, size: 16),
        ),
        InkWell(
          onTap: () => _editResource(label, current, maximum, update),
          child: SizedBox(
            width: 62,
            child: Text(
              '$current / $maximum',
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Future<void> _editResource(
    String label,
    int current,
    int maximum,
    ValueChanged<int> updateCurrent,
  ) async {
    final currentController = TextEditingController(text: '$current');
    final maximumController = TextEditingController(text: '$maximum');
    final result = await showDialog<(int, int)>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Editar $label'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: '$label atual'),
            ),
            TextField(
              controller: maximumController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: '$label máximo'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, (
              int.tryParse(currentController.text) ?? current,
              int.tryParse(maximumController.text) ?? maximum,
            )),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    currentController.dispose();
    maximumController.dispose();
    if (result == null || !mounted) return;
    _update(() {
      final newMaximum = result.$2.clamp(0, 100000).toInt();
      switch (label) {
        case 'PV':
          _build.manualMaxPv = newMaximum;
        case 'PE':
          _build.manualMaxPe = newMaximum;
        case 'SAN':
          _build.manualMaxSan = newMaximum;
        case 'PD':
          _build.manualMaxPd = newMaximum;
      }
      updateCurrent(result.$1.clamp(0, newMaximum).toInt());
    });
  }

  Future<void> _editPeTurnLimit() async {
    final controller = TextEditingController(
      text: '${_build.manualPePerTurnLimit ?? _build.perTurnPeLimit}',
    );
    final value = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Limite de PE por turno'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Limite manual',
            helperText: 'Pode ser diferente do limite calculado pelas regras.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, -1),
            child: const Text('Usar cálculo'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, int.tryParse(controller.text)),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;
    _update(() {
      _build.manualPePerTurnLimit = value < 0
          ? null
          : value.clamp(0, 100000).toInt();
    });
  }

  Future<void> _tradeForPd() async {
    final amount = TextEditingController();
    final received = TextEditingController();
    String source = 'PE';
    final result = await showDialog<(String, int, int)>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Registrar troca por PD'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: source,
                decoration: const InputDecoration(labelText: 'Recurso gasto'),
                items: const ['PE', 'SAN']
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    )
                    .toList(),
                onChanged: (value) =>
                    setDialogState(() => source = value ?? source),
              ),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Quantidade gasta',
                ),
              ),
              TextField(
                controller: received,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'PD recebidos'),
              ),
              const SizedBox(height: 8),
              const Text(
                'Informe os dois valores manualmente; a ficha não presume uma taxa de conversão.',
                style: TextStyle(color: Colors.white60, fontSize: 10),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                final spent = int.tryParse(amount.text) ?? 0;
                final pd = int.tryParse(received.text) ?? 0;
                if (spent > 0 && pd >= 0) {
                  Navigator.pop(dialogContext, (source, spent, pd));
                }
              },
              child: const Text('Registrar'),
            ),
          ],
        ),
      ),
    );
    amount.dispose();
    received.dispose();
    if (result == null || !mounted) return;
    _update(() {
      if (result.$1 == 'PE') {
        _build.currentPe = ((_build.currentPe ?? _build.maxPe) - result.$2)
            .clamp(0, _build.maxPe)
            .toInt();
      } else {
        _build.currentSan = ((_build.currentSan ?? _build.maxSan) - result.$2)
            .clamp(0, _build.maxSan)
            .toInt();
      }
      _build.currentPd = (_build.currentPd + result.$3)
          .clamp(0, 100000)
          .toInt();
    });
  }

  Widget _skillsPanel() {
    final search = _skillSearchController.text.trim().toLowerCase();
    final skills = OrdemParanormalRules.skills
        .where((skill) => skill.name.toLowerCase().contains(search))
        .toList();
    final trainedCount = _build.skillTraining.values
        .where((degree) => degree >= 5)
        .length;
    return _panel(
      title: 'PERÍCIAS',
      subtitle: _build.className == 'Sobrevivente'
          ? '$trainedCount perícia(s) marcadas. Sobrevivente não avança para Veterano/Expert pelo NEX.'
          : '$trainedCount treinada(s) · Veterano em ${_milestoneLabel(35)} · Expert em ${_milestoneLabel(70)}.',
      icon: Icons.fact_check_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _skillSearchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: 'Pesquisar perícia',
              suffixIcon: IconButton(
                onPressed: () {
                  _skillSearchController.clear();
                  setState(() {});
                },
                icon: const Icon(Icons.close),
              ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _accent.withValues(alpha: .05),
              border: Border(
                left: BorderSide(color: _accent.withValues(alpha: .5)),
              ),
            ),
            child: Text(
              'GUIA · $_skillSelectionGuide',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 9,
                height: 1.4,
              ),
            ),
          ),
          if (_selectedClass != null)
            _unlockRow(
              label: _classTrainingMarkedCount > _classSkillChoiceTarget
                  ? 'Revise escolhas da classe'
                  : 'Perícias da classe',
              detail:
                  '$_classTrainingMarkedCount/$_classSkillChoiceTarget marcadas',
              unlocked: _classTrainingMarkedCount == _classSkillChoiceTarget,
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(2, 0, 4, 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'PERÍCIA  ·  DADOS',
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .6,
                    ),
                  ),
                ),
                SizedBox(
                  width: 42,
                  child: Text(
                    'BÔNUS',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .2,
                    ),
                  ),
                ),
                SizedBox(
                  width: 78,
                  child: Text(
                    'TREINO',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .2,
                    ),
                  ),
                ),
                SizedBox(
                  width: 42,
                  child: Text(
                    'OUTROS',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .2,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: _line, height: 1),
          for (final skill in skills) _skillRow(skill),
          if (skills.isEmpty)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                'Nenhuma perícia encontrada.',
                style: TextStyle(color: Colors.white60, fontSize: 11),
              ),
            ),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 7),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _accent.withValues(alpha: .05),
              border: Border(
                left: BorderSide(color: _accent.withValues(alpha: .5)),
              ),
            ),
            child: Text(
              'GUIA · $_skillSelectionGuide',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 9,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _skillRow(OrdemSkillDefinition skill) {
    const degreeOptions = <int>[0, 5, 10, 15];
    final selected = _build.skillTraining[skill.name] ?? 0;
    final attributeKey = OrdemCharacterBuild.attributeNames.entries
        .firstWhere((entry) => entry.value == skill.attribute)
        .key;
    final attributeValue = _build.attributes[attributeKey] ?? 1;
    final maximumUnlocked = _maximumSkillTraining;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        key: ValueKey('skill-name-${skill.name}'),
                        onPressed: () => _showSkillDetails(skill),
                        style: TextButton.styleFrom(
                          alignment: Alignment.centerLeft,
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 20),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(
                          skill.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      key: ValueKey('skill-info-${skill.name}'),
                      tooltip: 'Ver o que ${skill.name} permite fazer',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints.tightFor(
                        width: 23,
                        height: 22,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: () => _showSkillDetails(skill),
                      icon: const Icon(
                        Icons.info_outline,
                        color: _accent,
                        size: 14,
                      ),
                    ),
                  ],
                ),
                Text(
                  '${skill.attribute.substring(0, 3).toUpperCase()} · ${attributeValue}d20',
                  style: const TextStyle(color: Colors.white54, fontSize: 8),
                ),
              ],
            ),
          ),
          _skillAdjustmentField(
            key: ValueKey('skill-bonus-${skill.name}'),
            controller: _skillBonusControllers[skill.name]!,
            onChanged: (value) =>
                _update(() => _build.skillBonus[skill.name] = value),
          ),
          SizedBox(
            width: 78,
            child: DropdownButtonFormField<int>(
              key: ValueKey('skill-degree-${skill.name}-$selected'),
              initialValue: selected,
              isExpanded: true,
              isDense: true,
              decoration: const InputDecoration(
                border: UnderlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 6),
              ),
              items: [
                for (final degree in degreeOptions)
                  DropdownMenuItem(
                    value: degree,
                    enabled:
                        degree == selected ||
                        (degree <= maximumUnlocked &&
                            _canSelectSkillDegree(skill.name, degree)),
                    child: Text(switch (degree) {
                      5 => '+5',
                      10 => '+10',
                      15 => '+15',
                      _ => '—',
                    }, style: const TextStyle(fontSize: 9)),
                  ),
              ],
              onChanged: (degree) {
                if (degree != null) {
                  _update(() => _build.skillTraining[skill.name] = degree);
                }
              },
            ),
          ),
          _skillAdjustmentField(
            key: ValueKey('skill-other-${skill.name}'),
            controller: _skillOtherControllers[skill.name]!,
            onChanged: (value) =>
                _update(() => _build.skillOther[skill.name] = value),
          ),
        ],
      ),
    );
  }

  Widget _skillAdjustmentField({
    required Key key,
    required TextEditingController controller,
    required ValueChanged<String> onChanged,
  }) => SizedBox(
    width: 42,
    child: TextField(
      key: key,
      controller: controller,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 9),
      onChanged: onChanged,
      decoration: const InputDecoration(
        hintText: '0',
        isDense: true,
        border: UnderlineInputBorder(),
        contentPadding: EdgeInsets.symmetric(vertical: 7, horizontal: 1),
      ),
    ),
  );

  Future<void> _showSkillDetails(OrdemSkillDefinition skill) async {
    final attributeKey = OrdemCharacterBuild.attributeNames.entries
        .firstWhere((entry) => entry.value == skill.attribute)
        .key;
    final attributeValue = _build.attributes[attributeKey] ?? 1;
    final bonus = _build.skillBonus[skill.name] ?? '0';
    final training = _build.skillTraining[skill.name] ?? 0;
    final other = _build.skillOther[skill.name] ?? '0';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panelColor,
        title: Row(
          children: [
            const Icon(Icons.info_outline, color: _accent),
            const SizedBox(width: 8),
            Expanded(child: Text(skill.name)),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  skill.description,
                  style: const TextStyle(fontSize: 13, height: 1.5),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _detailChip('Atributo', skill.attribute),
                    _detailChip('Dados', '${attributeValue}d20'),
                    _detailChip('Bônus', bonus),
                    _detailChip('Treino', '+$training'),
                    _detailChip('Outros', other),
                  ],
                ),
                if (skill.trainedOnly ||
                    skill.requiresKit ||
                    skill.loadPenalty) ...[
                  const Divider(color: _line, height: 22),
                  const Text(
                    'LEMBRETES',
                    style: TextStyle(
                      color: _accent,
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (skill.trainedOnly)
                    _unlockRow(
                      label: 'Somente treinada',
                      detail: 'Marque Treino +5 na ficha para usar',
                      unlocked: training >= 5,
                    ),
                  if (skill.requiresKit)
                    _unlockRow(
                      label: 'Ferramentas',
                      detail: 'Alguns usos exigem kit apropriado',
                      unlocked: true,
                    ),
                  if (skill.loadPenalty)
                    _unlockRow(
                      label: 'Carga',
                      detail: 'Pode sofrer penalidade por carga',
                      unlocked: true,
                    ),
                ],
                const SizedBox(height: 9),
                const Text(
                  'Dica: descreva o que seu personagem tenta fazer; use esta explicação como referência e o mestre define a DT da situação.',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 10,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Voltar à lista'),
          ),
        ],
      ),
    );
  }

  Widget _classPowersPanel() {
    final abilityQuery = _abilitySearchController.text.trim().toLowerCase();
    bool matchesAbility(String name) =>
        abilityQuery.isEmpty || name.toLowerCase().contains(abilityQuery);
    final classDefinition = _selectedClass;
    if (classDefinition == null) {
      return _panel(
        title: 'Poderes da classe',
        subtitle: 'Escolha uma classe para ver suas opções.',
        icon: Icons.auto_awesome_outlined,
        child: const SizedBox.shrink(),
      );
    }
    final availablePowers = _availableClassPowerCount();
    final nextPowerNex = _nextClassPowerNex;
    final powerChoicesUsed = _powerChoicesUsed;
    final selectedTrail = classDefinition.trails
        .where((item) => item.name == _build.trailName)
        .firstOrNull;
    return _panel(
      title: 'Poderes e habilidades',
      subtitle: classDefinition.isSurvivor
          ? 'Habilidades liberadas pelo estágio atual do Sobrevivente.'
          : '$availablePowers escolha(s) liberadas · $powerChoicesUsed usada(s)${nextPowerNex == null ? '' : ' · próxima em ${_milestoneLabel(nextPowerNex)}'}.',
      icon: Icons.auto_awesome_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const ValueKey('search-ordem-abilities'),
            controller: _abilitySearchController,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: 'Pesquisar habilidades e poderes',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 9),
          if (classDefinition.isSurvivor) ...[
            for (final entry in _build.unlockedClassFeatures)
              if (matchesAbility(entry.value))
                _trailAbility(entry.key, entry.value),
            if (!_build.unlockedClassFeatures.any(
              (entry) => matchesAbility(entry.value),
            ))
              const Text(
                'Nenhuma habilidade liberada neste estágio.',
                style: TextStyle(color: Colors.white60, fontSize: 11),
              ),
          ] else ...[
            Text(
              'Poder de classe a cada 15 NEX desde 15%; em NEX 50%, Versatilidade abre uma escolha extra.',
              style: const TextStyle(color: Colors.white60, fontSize: 11),
            ),
            const SizedBox(height: 10),
            const Text(
              'Poderes da classe',
              style: TextStyle(color: _accent, fontWeight: FontWeight.w700),
            ),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final power in classDefinition.classPowers.where(
                  (power) =>
                      power != 'Transcender' &&
                      !OrdemParanormalRules.generalPowers.contains(power) &&
                      matchesAbility(power),
                ))
                  _classPowerChip(power),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Poderes gerais · Sobrevivendo ao Horror',
              style: TextStyle(color: _accent, fontWeight: FontWeight.w700),
            ),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final power in OrdemParanormalRules.generalPowers.where(
                  matchesAbility,
                ))
                  _classPowerChip(power),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Transcender · concede um poder paranormal',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
                IconButton(
                  tooltip: 'Remover uma escolha de Transcender',
                  onPressed: _build.transcenderChoices == 0
                      ? null
                      : () => _update(() {
                          _build.selectedPowers.remove('Transcender');
                        }),
                  icon: const Icon(Icons.remove_circle_outline, size: 19),
                ),
                Text(
                  '${_build.transcenderChoices}',
                  style: const TextStyle(
                    color: _accent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                IconButton(
                  tooltip: 'Adicionar uma escolha de Transcender',
                  onPressed: powerChoicesUsed >= availablePowers
                      ? null
                      : () => _update(
                          () => _build.selectedPowers.add('Transcender'),
                        ),
                  icon: const Icon(Icons.add_circle_outline, size: 19),
                ),
              ],
            ),
            if (_build.versatilityUnlocked) ...[
              const SizedBox(height: 8),
              _versatilityPicker(availablePowers),
            ],
          ],
          if (powerChoicesUsed > availablePowers)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Há mais poderes selecionados do que escolhas liberadas; revise a ficha.',
                style: TextStyle(color: Color(0xFFFFD166), fontSize: 11),
              ),
            ),
          if (selectedTrail != null) ...[
            const SizedBox(height: 14),
            const Text(
              'Habilidades da trilha',
              style: TextStyle(color: _accent, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 7),
            for (final entry
                in selectedTrail.abilities.entries
                    .where((entry) => matchesAbility(entry.value))
                    .toList()
                  ..sort((a, b) => a.key.compareTo(b.key)))
              _trailAbility(entry.key, entry.value),
            if (classDefinition.isSurvivor && _build.level < 2)
              Text(
                'A primeira habilidade da trilha libera no estágio 2.',
                style: TextStyle(color: Colors.white.withValues(alpha: .56)),
              )
            else if (!classDefinition.isSurvivor && _build.effectiveNex < 10)
              Text(
                'A primeira habilidade da trilha libera em NEX 10%.',
                style: TextStyle(color: Colors.white.withValues(alpha: .56)),
              ),
          ],
        ],
      ),
    );
  }

  Widget _classPowerChip(String power) {
    final descriptionKey = _powerDescriptionKey(power);
    final description = _build.description[descriptionKey];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilterChip(
              label: Text(power),
              selected: _build.selectedPowers.contains(power),
              onSelected:
                  _classPowerChoiceLimit == 0 &&
                      !_build.selectedPowers.contains(power)
                  ? null
                  : (selected) => _update(() {
                      if (selected) {
                        if (_build.selectedPowers.length <
                            _classPowerChoiceLimit) {
                          _build.selectedPowers.add(power);
                        }
                      } else {
                        _build.selectedPowers.remove(power);
                      }
                    }),
            ),
            IconButton(
              key: ValueKey('edit-power-description-$power'),
              tooltip: 'Editar texto deste poder',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 30, height: 34),
              padding: EdgeInsets.zero,
              onPressed: () => _editDescriptionOverride(
                key: descriptionKey,
                title: 'Texto · $power',
                initialText: description ?? _catalogPowerDescription(power),
              ),
              icon: const Icon(Icons.edit_outlined, size: 15, color: _accent),
            ),
          ],
        ),
        if (description?.trim().isNotEmpty == true)
          SizedBox(
            width: 230,
            child: Padding(
              padding: const EdgeInsets.only(left: 5, bottom: 4),
              child: Text(
                description!,
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 10,
                  height: 1.3,
                ),
              ),
            ),
          ),
      ],
    );
  }

  String _powerDescriptionKey(String name) => 'userPowerDescription:$name';

  String _catalogPowerDescription(String name) {
    for (final power in OrdemParanormalRules.paranormalPowers) {
      if (power.name == name) return power.summary;
    }
    return '';
  }

  Future<void> _editDescriptionOverride({
    required String key,
    required String title,
    required String initialText,
  }) async {
    final controller = TextEditingController(text: initialText);
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panelColor,
        title: Text(title),
        content: SizedBox(
          width: 460,
          child: TextField(
            key: ValueKey('description-editor-$key'),
            controller: controller,
            autofocus: true,
            minLines: 4,
            maxLines: 12,
            decoration: const InputDecoration(
              labelText: 'Texto personalizado',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
              helperText: 'Esse texto fica salvo nesta ficha.',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, ''),
            child: const Text('Restaurar texto padrão'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;
    _update(() {
      if (value.trim().isEmpty) {
        _build.description.remove(key);
      } else {
        _build.description[key] = value.trim();
      }
    });
  }

  Future<void> _editRitualPeCost(String name, int baseCost) async {
    final controller = TextEditingController(
      text: '${_build.ritualPeCost(name, baseCost)}',
    );
    final value = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panelColor,
        title: Text('Custo de PE · $name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Custo total ao conjurar (PE)',
            helperText: 'Valor manual nesta ficha; não altera o catálogo.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, baseCost),
            child: const Text('Restaurar padrão'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = int.tryParse(controller.text.trim());
              if (parsed != null && parsed >= 0) {
                Navigator.pop(dialogContext, parsed);
              }
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;
    _update(() {
      if (value == baseCost) {
        _build.ritualPeCostOverrides.remove(name);
      } else {
        _build.ritualPeCostOverrides[name] = value;
      }
    });
  }

  Widget _originPowerPanel() {
    final power =
        OrdemParanormalRules.originPowers[_build.origin] ??
        _build.description['originPower']?.trim();
    if (power == null) {
      return _panel(
        title: 'Poder de origem',
        subtitle: 'Escolha uma origem para receber seu poder.',
        icon: Icons.history_edu_outlined,
        child: const SizedBox.shrink(),
      );
    }
    final descriptionKey = 'userOriginPowerDescription:${_build.origin}';
    final description =
        _build.description[descriptionKey] ??
        OrdemParanormalRules.originPowerDescriptions[_build.origin] ??
        _build.description['originPowerDescription'] ??
        '';
    return _panel(
      title: 'Poder de origem · ${_build.origin}',
      subtitle: 'Concedido automaticamente pela origem escolhida.',
      icon: Icons.history_edu_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  power,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                key: const ValueKey('edit-origin-power-description'),
                tooltip: 'Editar texto do poder de origem',
                onPressed: () => _editDescriptionOverride(
                  key: descriptionKey,
                  title: 'Texto · $power',
                  initialText: description,
                ),
                icon: const Icon(Icons.edit_outlined, size: 17),
              ),
            ],
          ),
          if (description.trim().isNotEmpty)
            Text(
              description,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                height: 1.4,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _loadSavedAbilityLibrary() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString('homedice.ordem.savedAbilities.v1');
    if (encoded == null || encoded.isEmpty) return;
    try {
      final decoded = jsonDecode(encoded);
      if (decoded is List && mounted) {
        setState(() {
          _savedAbilityLibrary = decoded
              .whereType<Map>()
              .map(
                (item) => <String, String>{
                  'name': item['name']?.toString() ?? '',
                  'description': item['description']?.toString() ?? '',
                },
              )
              .where((item) => item['name']!.isNotEmpty)
              .toList();
        });
      }
    } catch (_) {
      // Uma biblioteca antiga/corrompida não impede editar a ficha.
    }
  }

  Future<void> _saveAbilityToLibrary(Map<String, dynamic> ability) async {
    final entry = <String, String>{
      'name': ability['name']?.toString() ?? '',
      'description': ability['description']?.toString() ?? '',
    };
    if (entry['name']!.trim().isEmpty) return;
    final next = [
      ..._savedAbilityLibrary.where(
        (item) => item['name']!.toLowerCase() != entry['name']!.toLowerCase(),
      ),
      entry,
    ];
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'homedice.ordem.savedAbilities.v1',
      jsonEncode(next),
    );
    if (mounted) setState(() => _savedAbilityLibrary = next);
  }

  Future<void> _editCustomAbility([Map<String, dynamic>? existing]) async {
    final name = TextEditingController(
      text: existing?['name']?.toString() ?? '',
    );
    final description = TextEditingController(
      text: existing?['description']?.toString() ?? '',
    );
    final ability = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panelColor,
        title: Text(
          existing == null
              ? 'Adicionar habilidade manualmente'
              : 'Editar habilidade manual',
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Nome'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: description,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Descrição / efeito',
                  alignLabelWithHint: true,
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
          FilledButton(
            onPressed: () {
              final title = name.text.trim();
              if (title.isNotEmpty) {
                Navigator.pop(dialogContext, {
                  'name': title,
                  'description': description.text.trim(),
                });
              }
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (ability == null || !mounted) return;
    _update(() {
      if (existing == null) {
        _build.customAbilities.add(ability);
      } else {
        final index = _build.customAbilities.indexOf(existing);
        if (index >= 0) {
          final oldName = existing['name']?.toString() ?? '';
          _build.customAbilities[index] = {...existing, ...ability};
          if (oldName != ability['name']) {
            final oldOverride = _build.description.remove(
              'userManualAbilityDescription:$oldName',
            );
            if (oldOverride != null) {
              _build.description['userManualAbilityDescription:${ability['name']}'] =
                  oldOverride;
            }
          }
        }
      }
    });
    await _saveAbilityToLibrary(ability);
  }

  Widget _customAbilitiesPanel() {
    final query = _savedAbilitySearchController.text.trim().toLowerCase();
    final matches = _savedAbilityLibrary
        .where(
          (ability) =>
              ability['name']!.toLowerCase().contains(query) ||
              ability['description']!.toLowerCase().contains(query),
        )
        .toList();
    return _panel(
      title: 'Habilidades adicionadas manualmente',
      subtitle: 'Cadastre habilidades e reutilize as salvas nesta biblioteca pesquisável.',
      icon: Icons.edit_note_outlined,
      child: Column(
        children: [
          TextField(
            key: const ValueKey('saved-ability-search'),
            controller: _savedAbilitySearchController,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: 'Pesquisar habilidades salvas',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          for (final saved in matches)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(saved['name']!),
              subtitle: Text(
                saved['description']!.isEmpty
                    ? 'Sem descrição.'
                    : saved['description']!,
                style: const TextStyle(color: Colors.white60, fontSize: 10),
              ),
              trailing: IconButton(
                tooltip:
                    _build.customAbilities.any(
                      (item) =>
                          item['name']?.toString().toLowerCase() ==
                          saved['name']!.toLowerCase(),
                    )
                    ? 'Já está nesta ficha'
                    : 'Adicionar à ficha',
                onPressed:
                    _build.customAbilities.any(
                      (item) =>
                          item['name']?.toString().toLowerCase() ==
                          saved['name']!.toLowerCase(),
                    )
                    ? null
                    : () => _update(() {
                        _build.customAbilities.add(
                          Map<String, dynamic>.from(saved),
                        );
                      }),
                icon: Icon(
                  _build.customAbilities.any(
                        (item) =>
                            item['name']?.toString().toLowerCase() ==
                            saved['name']!.toLowerCase(),
                      )
                      ? Icons.check_circle
                      : Icons.add_circle_outline,
                ),
              ),
            ),
          for (final ability in _build.customAbilities)
            Builder(
              builder: (context) {
                final name = ability['name']?.toString() ?? 'Habilidade';
                final key = 'userManualAbilityDescription:$name';
                final description =
                    _build.description[key] ??
                    ability['description']?.toString() ??
                    '';
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(name),
                  subtitle: Text(
                    description.trim().isNotEmpty
                        ? description
                        : 'Sem descrição.',
                    style: const TextStyle(color: Colors.white60, fontSize: 11),
                  ),
                  trailing: Wrap(
                    spacing: 0,
                    children: [
                      IconButton(
                        tooltip: 'Editar habilidade',
                        onPressed: () => _editCustomAbility(ability),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                      ),
                      IconButton(
                        tooltip: 'Editar texto da habilidade',
                        onPressed: () => _editDescriptionOverride(
                          key: key,
                          title: 'Texto · $name',
                          initialText: description,
                        ),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                      ),
                      IconButton(
                        tooltip: 'Remover habilidade',
                        onPressed: () => _update(
                          () => _build.customAbilities.remove(ability),
                        ),
                        icon: const Icon(Icons.delete_outline, size: 18),
                      ),
                    ],
                  ),
                );
              },
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: const ValueKey('add-custom-ordem-ability'),
              onPressed: _editCustomAbility,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Adicionar habilidade'),
            ),
          ),
        ],
      ),
    );
  }

  int _availableClassPowerCount() {
    final powersAtCurrentNex = OrdemParanormalRules.classPowerNexMilestones
        .where((nex) => nex <= _build.effectiveNex)
        .length;
    final versatility = _build.effectiveNex >= 50 ? 1 : 0;
    return powersAtCurrentNex + versatility;
  }

  Widget _versatilityPicker(int availableChoices) {
    final options = _versatilityOptions;
    final validKeys = options.map((option) => option.key).toSet();
    final currentKey = validKeys.contains(_build.versatilityTrailKey)
        ? _build.versatilityTrailKey
        : '';
    final selected = _selectedVersatilityOption;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          key: ValueKey('versatility-choice-$currentKey'),
          isExpanded: true,
          initialValue: currentKey,
          decoration: const InputDecoration(
            labelText: 'Versatilidade · NEX 50%',
            helperText: 'Use um poder da classe ou o primeiro poder de outra trilha (inclusive da sua classe).',
            isDense: true,
            border: OutlineInputBorder(),
          ),
          items: [
            const DropdownMenuItem(
              value: '',
              child: Text('Poder da própria classe'),
            ),
            for (final option in options)
              DropdownMenuItem(
                value: option.key,
                child: Text(
                  '${option.className} · ${option.trailName} — ${option.ability}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (value) {
            if (value == null) return;
            if (value.isNotEmpty &&
                _build.versatilityTrailKey.isEmpty &&
                _build.selectedPowers.length >= availableChoices) {
              _showMessage(
                'Libere uma escolha de poder de classe para usar Versatilidade em outra trilha.',
              );
              return;
            }
            _update(() => _build.versatilityTrailKey = value);
          },
        ),
        if (selected != null && currentKey.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Habilidade recebida: ${selected.ability} · ${selected.className}/${selected.trailName}. Esta escolha ocupa 1 espaço de poder.',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 9,
                height: 1.35,
              ),
            ),
          ),
      ],
    );
  }

  int? get _nextClassPowerNex => OrdemParanormalRules.classPowerNexMilestones
      .where((nex) => nex > _build.effectiveNex)
      .firstOrNull;

  int get _maximumSkillTraining => _build.effectiveNex >= 70
      ? 15
      : _build.effectiveNex >= 35
      ? 10
      : 5;

  int get _skillUpgradeLimit {
    final intelligence = _build.attributes['intelecto'] ?? 1;
    return switch (_build.className) {
      'Combatente' => 2 + intelligence,
      'Especialista' => 5 + intelligence,
      'Ocultista' => 3 + intelligence,
      _ => 0,
    };
  }

  int get _classSkillChoiceCount {
    final intelligence = _build.attributes['intelecto'] ?? 1;
    return switch (_build.className) {
      'Combatente' => 3 + intelligence,
      'Especialista' => 7 + intelligence,
      'Ocultista' => 4 + intelligence,
      'Sobrevivente' => 1 + intelligence,
      _ => 0,
    };
  }

  int get _classSkillChoiceTarget =>
      _classSkillChoiceCount +
      (_build.className == 'Sobrevivente' &&
              _build.trailName == 'Esperto' &&
              _build.level >= 2
          ? 1
          : 0) +
      _build.selectedPowers
          .where((power) => power == 'Treinamento em Perícia')
          .length;

  int get _trainedSkillCount =>
      _build.skillTraining.values.where((degree) => degree >= 5).length;

  int get _classTrainingMarkedCount => _build.skillTraining.entries
      .where(
        (entry) =>
            entry.value >= 5 && !_build.originGrantedSkills.contains(entry.key),
      )
      .length;

  String get _skillSelectionGuide {
    const columnKey =
        'Dados = atributo; Bônus e Outros = ajustes manuais; Treino = +5, +10 ou +15 conforme NEX.';
    if (_selectedClass == null) {
      return '$columnKey Escolha classe e origem para ver quantas perícias treinar.';
    }
    final originSkills =
        OrdemParanormalRules.originTrainedSkills[_build.origin] ??
        'duas perícias treinadas, conforme a origem';
    final originTrainingStatus = _build.origin.isEmpty
        ? 'Escolha uma origem para ver as perícias que ela concede.'
        : OrdemParanormalRules.originSkillSelections.containsKey(_build.origin)
        ? 'As perícias fixas dessa origem já foram marcadas como Treinado.'
        : _build.origin == 'Amnésico'
        ? 'As duas perícias do Amnésico são escolhidas com o mestre.'
        : 'A lista específica desta origem não foi confirmada nos PDFs consultados; confira o suplemento indicado na ficha.';
    if (_build.className == 'Sobrevivente') {
      final pathNote = switch (_build.trailName) {
        'Esperto' => 'Esperto dá +1 perícia no estágio 2; no estágio 4, escolha duas perícias já treinadas (exceto Luta/Pontaria) para receber +1d4.',
        '' => 'Se escolher Esperto, ele dá +1 perícia no estágio 2 e melhora duas perícias no estágio 4.',
        _ => 'Confira a aba Habilidades para ver o efeito da sua trilha nos estágios 2 e 4.',
      };
      return '$columnKey Sobrevivente: marque ${_classTrainingMarkedCount}/$_classSkillChoiceTarget perícias da classe + 2 da origem ($originSkills). $originTrainingStatus $pathNote No estágio 3, aumentar Intelecto também concede mais uma perícia treinada.';
    }
    final classRequirement = switch (_build.className) {
      'Combatente' => 'Separe uma escolha entre Luta/Pontaria e uma entre Fortitude/Reflexos.',
      'Ocultista' => 'Separe uma escolha entre Ocultismo/Vontade.',
      _ => '',
    };
    final rankAdvice = _build.effectiveNex < 35
        ? 'Em ${_milestoneLabel(35)}, até $_skillUpgradeLimit treinadas viram Veterano; em ${_milestoneLabel(70)}, até $_skillUpgradeLimit Veteranas viram Expert.'
        : _build.effectiveNex < 70
        ? 'Neste marco, até $_skillUpgradeLimit treinadas podem virar Veterano. Expert abre em ${_milestoneLabel(70)}.'
        : 'Neste NEX, até $_skillUpgradeLimit perícias Veteranas podem virar Expert.';
    return '$columnKey Classe: ${_classTrainingMarkedCount}/$_classSkillChoiceTarget escolhas + 2 da origem ($originSkills). $originTrainingStatus $classRequirement $rankAdvice';
  }

  bool _canSelectSkillDegree(String skill, int degree) {
    final current = _build.skillTraining[skill] ?? 0;
    // Permite rascunhar perícias antes de escolher a classe; ao selecionar a
    // classe, os limites são reaplicados sem apagar o que já foi preenchido.
    if (_build.className.isEmpty && degree <= 5) return true;
    if (degree <= 5) {
      if (degree == 0 || current >= 5) return true;
      if (_build.originGrantedSkills.contains(skill)) return true;
      if (_build.origin.isNotEmpty &&
          _build.origin != 'Amnésico' &&
          !OrdemParanormalRules.originSkillSelections.containsKey(
            _build.origin,
          )) {
        return true;
      }
      return _classTrainingMarkedCount < _classSkillChoiceTarget;
    }
    if (_build.className == 'Sobrevivente' || _skillUpgradeLimit == 0) {
      return false;
    }
    if (degree >= 10 && current < 5) return false;
    if (degree >= 15 && current < 10) return false;
    final veteranCount = _build.skillTraining.values
        .where((rank) => rank >= 10)
        .length;
    final expertCount = _build.skillTraining.values
        .where((rank) => rank >= 15)
        .length;
    if (degree >= 10 && current < 10 && veteranCount >= _skillUpgradeLimit) {
      return false;
    }
    if (degree >= 15 && current < 15 && expertCount >= _skillUpgradeLimit) {
      return false;
    }
    return true;
  }

  List<({String key, String className, String trailName, String ability})>
  get _versatilityOptions {
    final options =
        <({String key, String className, String trailName, String ability})>[];
    for (final role in OrdemParanormalRules.classes) {
      if (role.isSurvivor) continue;
      for (final trail in role.trails) {
        if (role.name == _build.className && trail.name == _build.trailName) {
          continue;
        }
        final abilities = trail.abilities.entries.toList()
          ..sort((a, b) => a.key.compareTo(b.key));
        if (abilities.isEmpty) continue;
        options.add((
          key: '${role.name}::${trail.name}',
          className: role.name,
          trailName: trail.name,
          ability: abilities.first.value,
        ));
      }
    }
    return options;
  }

  ({String key, String className, String trailName, String ability})?
  get _selectedVersatilityOption => _versatilityOptions
      .where((option) => option.key == _build.versatilityTrailKey)
      .firstOrNull;

  bool get _versatilityChoiceUsed =>
      _build.versatilityUnlocked && _build.versatilityTrailKey.isNotEmpty;

  int get _powerChoicesUsed =>
      _build.selectedPowers.length + (_versatilityChoiceUsed ? 1 : 0);

  int get _classPowerChoiceLimit =>
      (_availableClassPowerCount() - (_versatilityChoiceUsed ? 1 : 0)).clamp(
        0,
        100,
      );

  String get _maximumSkillTrainingLabel => switch (_maximumSkillTraining) {
    15 => 'Expert',
    10 => 'Veterano',
    _ => 'Treinado',
  };

  String _milestoneLabel(int nex) {
    if (_build.progressionMode == OrdemProgressionMode.level &&
        _build.className != 'Sobrevivente') {
      return 'NEX $nex% · Nível ${OrdemCharacterBuild.levelForNex(nex)}';
    }
    return 'NEX $nex%';
  }

  List<({int threshold, String label})> _upcomingUnlocks() {
    if (_selectedClass == null) return const [];
    final current = _build.className == 'Sobrevivente'
        ? _build.level
        : _build.effectiveNex;
    final upcoming = <({int threshold, String label})>[];
    void add(int threshold, String label) {
      if (threshold > current)
        upcoming.add((threshold: threshold, label: label));
    }

    if (_build.className == 'Sobrevivente') {
      if (_build.trailName.isEmpty) {
        add(2, 'Escolher trilha e receber a 1ª habilidade');
      } else {
        final trail = _selectedClass?.trails
            .where((item) => item.name == _build.trailName)
            .firstOrNull;
        if (trail != null) {
          for (final entry in trail.abilities.entries) {
            add(entry.key, 'Habilidade de trilha: ${entry.value}');
          }
        }
      }
      for (final entry
          in _selectedClass?.fixedFeatures.entries ??
              const <MapEntry<int, String>>[]) {
        add(entry.key, entry.value);
      }
    } else {
      for (final nex in OrdemParanormalRules.classPowerNexMilestones) {
        add(nex, '+1 escolha de poder de classe');
      }
      for (final nex in OrdemParanormalRules.attributeIncreaseNexMilestones) {
        add(
          nex,
          nex == 50
              ? 'Aumento de atributo + Versatilidade (poder ou 1ª habilidade de outra trilha)'
              : 'Aumento de atributo',
        );
      }
      for (final nex in OrdemParanormalRules.skillTrainingNexMilestones) {
        add(
          nex,
          nex == 35
              ? 'Até $_skillUpgradeLimit perícias podem virar Veterano'
              : 'Até $_skillUpgradeLimit perícias podem virar Expert',
        );
      }
      if (_build.className == 'Ocultista') {
        for (
          var index = 0;
          index < OrdemParanormalRules.ritualCircleNexMilestones.length;
          index++
        ) {
          final circle = index + 2;
          add(
            OrdemParanormalRules.ritualCircleNexMilestones[index],
            'Rituais de $circleº círculo',
          );
        }
      }
      final trail = _selectedClass?.trails
          .where((item) => item.name == _build.trailName)
          .firstOrNull;
      if (trail == null) {
        add(10, 'Escolher trilha e receber a 1ª habilidade');
      } else {
        for (final entry in trail.abilities.entries) {
          add(entry.key, 'Habilidade de trilha: ${entry.value}');
        }
      }
    }
    upcoming.sort((a, b) {
      final byThreshold = a.threshold.compareTo(b.threshold);
      return byThreshold != 0 ? byThreshold : a.label.compareTo(b.label);
    });
    return upcoming.take(4).toList();
  }

  Widget _unlockRow({
    required String label,
    required String detail,
    required bool unlocked,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          unlocked ? Icons.check_circle_outline : Icons.lock_outline,
          color: unlocked ? const Color(0xFF67D88D) : Colors.white38,
          size: 15,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            detail,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: unlocked ? Colors.white70 : const Color(0xFFFFD166),
              fontSize: 9,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _progressionGuidePanel() {
    final survivor = _build.className == 'Sobrevivente';
    final availablePowers = _availableClassPowerCount();
    final nextUnlocks = _upcomingUnlocks();
    final trail = _selectedClass?.trails
        .where((item) => item.name == _build.trailName)
        .firstOrNull;
    final currentTier = survivor
        ? 'Estágio ${_build.level} · NEX 0%'
        : _build.progressionMode == OrdemProgressionMode.level
        ? 'Nível ${_build.level} · NEX ${_build.effectiveNex}%'
        : 'NEX ${_build.effectiveNex}%';
    return _panel(
      title: 'O que posso pegar agora?',
      subtitle: 'Resumo automático para $currentTier.',
      icon: Icons.rule_folder_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            survivor ? 'HABILIDADES' : 'LIBERADO AGORA',
            style: const TextStyle(
              color: _accent,
              fontSize: 9,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 7),
          if (_selectedClass == null)
            const Text(
              'Escolha uma classe para calcular suas escolhas e limites.',
              style: TextStyle(color: Colors.white70, fontSize: 10),
            )
          else if (survivor) ...[
            _unlockRow(
              label: 'Habilidades da classe',
              detail: _build.unlockedClassFeatures.isEmpty
                  ? 'Nenhuma neste estágio'
                  : _build.unlockedClassFeatures
                        .map((entry) => entry.value)
                        .join(', '),
              unlocked: true,
            ),
            _unlockRow(
              label: 'Trilha',
              detail: _build.trailName.isEmpty
                  ? _build.level >= 2
                        ? 'Você já pode escolher'
                        : 'Disponível no estágio 2'
                  : '${_build.unlockedTrailAbilities.length}/${trail?.abilities.length ?? 0} habilidades',
              unlocked: _build.trailName.isNotEmpty || _build.level >= 2,
            ),
            _unlockRow(
              label: 'Perícias',
              detail: 'Treinamento comum · 1 + Intelecto escolhas',
              unlocked: true,
            ),
            _unlockRow(
              label: 'Equipamento',
              detail: 'Categoria 0 livre · 1 item de categoria I · sem patente',
              unlocked: true,
            ),
            if (_build.className == 'Sobrevivente' &&
                _build.trailName == 'Esotérico')
              _unlockRow(
                label: 'Ritual de 1º círculo',
                detail: _build.level >= 4
                    ? '1 ritual disponível'
                    : 'Disponível no estágio 4',
                unlocked: _build.level >= 4,
              ),
          ] else ...[
            _unlockRow(
              label: 'Poderes de classe',
              detail: '$_powerChoicesUsed/$availablePowers escolhas usadas',
              unlocked: true,
            ),
            _unlockRow(
              label: 'Trilha',
              detail: trail == null
                  ? _build.effectiveNex >= 10
                        ? 'Você já pode escolher'
                        : 'Disponível no NEX 10%'
                  : '${_build.unlockedTrailAbilities.length}/${trail.abilities.length} habilidades liberadas',
              unlocked: trail != null || _build.effectiveNex >= 10,
            ),
            _unlockRow(
              label: 'Treinamento de perícias',
              detail:
                  'Até $_maximumSkillTrainingLabel · até $_skillUpgradeLimit melhorias nos marcos 35% e 70%',
              unlocked: true,
            ),
            if (_build.className == 'Ocultista')
              _unlockRow(
                label: 'Rituais',
                detail:
                    '${_build.selectedRituals.length}/${_build.ritualCapacity} conhecidos · até ${_build.maximumRitualCircle}º círculo',
                unlocked: true,
              ),
            _unlockRow(
              label: 'Equipamento',
              detail:
                  '${_build.patent.name} · limites por patente/PP, não por NEX',
              unlocked: true,
            ),
          ],
          const Divider(color: _line, height: 18),
          Text(
            nextUnlocks.isEmpty ? 'SEM NOVOS MARCOS' : 'PRÓXIMOS DESBLOQUEIOS',
            style: const TextStyle(
              color: _accent,
              fontSize: 9,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 7),
          if (nextUnlocks.isEmpty)
            const Text(
              'Você já alcançou os marcos previstos para esta progressão.',
              style: TextStyle(color: Colors.white60, fontSize: 10),
            )
          else
            for (final unlock in nextUnlocks)
              _unlockRow(
                label: unlock.label,
                detail: survivor
                    ? 'Estágio ${unlock.threshold}'
                    : _milestoneLabel(unlock.threshold),
                unlocked: false,
              ),
          const Divider(color: _line, height: 18),
          Text(
            survivor
                ? 'O Sobrevivente usa estágios; não usa patente nem NEX normal.'
                : 'Nível é apenas uma conversão de NEX. Equipamentos seguem os limites de patente e PP.',
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 9,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _trailAbility(int nex, String name) {
    final descriptionKey =
        'userPowerDescription:${_build.className}:${_build.trailName}:$nex:$name';
    final description = _build.description[descriptionKey];
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                _abilityIsUnlocked(nex)
                    ? Icons.check_circle_outline
                    : Icons.lock_outline,
                color: _abilityIsUnlocked(nex) ? _accent : Colors.white38,
                size: 16,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  '${_build.className == 'Sobrevivente' ? 'Estágio $nex' : 'NEX $nex%'} · $name',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              Text(
                _abilityIsUnlocked(nex) ? 'Liberada' : 'Bloqueada',
                style: const TextStyle(color: Colors.white54, fontSize: 10),
              ),
              IconButton(
                key: ValueKey('edit-trail-ability-$nex-$name'),
                tooltip: 'Editar texto desta habilidade',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 30,
                ),
                padding: EdgeInsets.zero,
                onPressed: () => _editDescriptionOverride(
                  key: descriptionKey,
                  title: 'Texto · $name',
                  initialText: description ?? '',
                ),
                icon: const Icon(Icons.edit_outlined, size: 15, color: _accent),
              ),
            ],
          ),
          if (description?.trim().isNotEmpty == true)
            Padding(
              padding: const EdgeInsets.only(left: 23, right: 3, bottom: 5),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  description!,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 10,
                    height: 1.35,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  bool _abilityIsUnlocked(int threshold) => _build.className == 'Sobrevivente'
      ? _build.level >= threshold
      : _build.effectiveNex >= threshold;

  Widget _paranormalPowersPanel() {
    final search = _paranormalPowerSearchController.text.trim().toLowerCase();
    final powers = OrdemParanormalRules.paranormalPowers
        .where(
          (power) =>
              search.isEmpty ||
              power.name.toLowerCase().contains(search) ||
              power.element.toLowerCase().contains(search) ||
              power.summary.toLowerCase().contains(search),
        )
        .toList();
    return _panel(
      title: 'Poderes paranormais',
      subtitle: 'Escolha Transcender em Poderes e habilidades para liberar escolhas deste catálogo.',
      icon: Icons.bolt_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _paranormalPowerSearchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: 'Pesquisar poderes paranormais',
              suffixIcon: IconButton(
                onPressed: () {
                  _paranormalPowerSearchController.clear();
                  setState(() {});
                },
                icon: const Icon(Icons.close),
              ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Escolhas Transcender: ${_build.selectedParanormalPowers.length}/${_build.transcenderChoices}',
            style: const TextStyle(color: Colors.white60, fontSize: 10),
          ),
          const SizedBox(height: 7),
          for (final power in powers) _paranormalPowerRow(power),
        ],
      ),
    );
  }

  Widget _paranormalPowerRow(OrdemParanormalPowerDefinition power) {
    final selected = _build.selectedParanormalPowers.contains(power.name);
    final descriptionKey = _powerDescriptionKey(power.name);
    final description = _build.description[descriptionKey] ?? power.summary;
    final unlocked = _build.paranormalPowerIsUnlocked(power);
    final canAdd =
        selected ||
        (unlocked &&
            _build.selectedParanormalPowers.length < _build.transcenderChoices);
    final requirement = power.requiredElementPowers == 0
        ? ''
        : 'Exige ${power.requiredElementPowers} poder(es) de ${power.element}.';
    final lockedReason = _build.transcenderChoices == 0
        ? 'Escolha Transcender na seção de poderes de classe.'
        : _build.effectiveNex < power.minimumNex
        ? 'Libera a partir de NEX ${power.minimumNex}%.'
        : requirement;
    return Container(
      key: ValueKey('paranormal-power-${power.name}'),
      margin: const EdgeInsets.only(bottom: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF0A0D15),
        border: Border.all(
          color: selected ? _accent.withValues(alpha: .65) : _line,
        ),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          dense: true,
          leading: Icon(
            selected
                ? Icons.check_circle
                : unlocked
                ? Icons.bolt_outlined
                : Icons.lock_outline,
            color: selected || unlocked ? _accent : Colors.white38,
            size: 18,
          ),
          title: Text(
            power.name,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '${selected ? 'SELECIONADO · toque para remover · ' : ''}'
            '${power.element} · $description${unlocked ? '' : ' · $lockedReason'}',
            style: TextStyle(
              color: unlocked ? Colors.white60 : const Color(0xFFFFD166),
              fontSize: 9,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: ValueKey('edit-power-description-${power.name}'),
                tooltip: 'Editar texto deste poder',
                visualDensity: VisualDensity.compact,
                onPressed: () => _editDescriptionOverride(
                  key: descriptionKey,
                  title: 'Texto · ${power.name}',
                  initialText: description,
                ),
                icon: const Icon(Icons.edit_outlined, size: 16),
              ),
              IconButton(
                tooltip: selected ? 'Remover poder' : 'Selecionar poder',
                onPressed: !canAdd
                    ? null
                    : () => _update(() {
                        if (selected) {
                          _build.selectedParanormalPowers.remove(power.name);
                        } else {
                          _build.selectedParanormalPowers.add(power.name);
                        }
                      }),
                icon: Icon(
                  selected ? Icons.check_circle : Icons.add_circle_outline,
                  size: 18,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _selectedRitualsPanel() {
    final selectedNames = _build.selectedRituals;
    if (selectedNames.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(
          child: Text(
            'Você ainda não selecionou rituais. Abra a aba Catálogo para escolher.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white60, fontSize: 11),
          ),
        ),
      );
    }

    int circleFor(String name) {
      final catalogRitual = _rituals
          .where((ritual) => ritual.name == name)
          .firstOrNull;
      if (catalogRitual != null) return catalogRitual.circle;
      final customRitual = _build.customRituals
          .where((ritual) => ritual['name']?.toString() == name)
          .firstOrNull;
      return int.tryParse(customRitual?['circle']?.toString() ?? '1') ?? 1;
    }

    final circles = selectedNames.map(circleFor).toSet().toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${selectedNames.length}/${_build.ritualCapacity} rituais selecionados · até ${_build.maximumRitualCircle}º círculo',
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
        const SizedBox(height: 9),
        for (final circle in circles)
          Container(
            key: ValueKey('selected-ritual-circle-$circle'),
            margin: const EdgeInsets.only(bottom: 7),
            decoration: BoxDecoration(
              color: const Color(0xFF0A0D15),
              border: Border.all(color: _line),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Material(
              color: Colors.transparent,
              child: ExpansionTile(
                initiallyExpanded: circle == circles.first,
                tilePadding: const EdgeInsets.symmetric(horizontal: 10),
                childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                leading: Icon(Icons.auto_awesome, color: _accent, size: 18),
                title: Text(
                  '$circleº círculo',
                  style: const TextStyle(
                    color: _accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
                subtitle: Text(
                  '${selectedNames.where((name) => circleFor(name) == circle).length} ${selectedNames.where((name) => circleFor(name) == circle).length == 1 ? 'ritual selecionado' : 'rituais selecionados'}',
                  style: const TextStyle(color: Colors.white54, fontSize: 10),
                ),
                children: [
                  for (final name in selectedNames)
                    if (circleFor(name) == circle)
                      Builder(
                        builder: (context) {
                          final ritual = _rituals
                              .where((item) => item.name == name)
                              .firstOrNull;
                          if (ritual != null) return _ritualTile(ritual);
                          final custom = _build.customRituals
                              .where((item) => item['name']?.toString() == name)
                              .firstOrNull;
                          if (custom != null) return _customRitualTile(custom);
                          return ListTile(
                            title: Text(name),
                            trailing: IconButton(
                              tooltip: 'Remover ritual selecionado',
                              onPressed: () => _update(
                                () => _build.selectedRituals.remove(name),
                              ),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                          );
                        },
                      ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _ritualsPanel() {
    final query = _ritualSearchController.text.trim().toLowerCase();
    final filtered = _rituals.where((ritual) {
      final matchesQuery =
          query.isEmpty ||
          ritual.name.toLowerCase().contains(query) ||
          ritual.element.toLowerCase().contains(query) ||
          ritual.summary.toLowerCase().contains(query) ||
          ritual.detailedSummary.toLowerCase().contains(query) ||
          ritual.execution.toLowerCase().contains(query) ||
          ritual.range.toLowerCase().contains(query) ||
          ritual.target.toLowerCase().contains(query) ||
          ritual.duration.toLowerCase().contains(query) ||
          ritual.resistance.toLowerCase().contains(query);
      final matchesElement =
          _ritualFilter == 'Todos' || ritual.element == _ritualFilter;
      final matchesCircle =
          _ritualCircleFilter == 'Todos' ||
          ritual.circle == int.tryParse(_ritualCircleFilter);
      final matchesCost =
          _ritualCostFilter == 'Todos' ||
          ritual.basePeCost == int.tryParse(_ritualCostFilter);
      return matchesQuery && matchesElement && matchesCircle && matchesCost;
    }).toList();

    return _panel(
      title: 'Rituais',
      subtitle: _build.className == 'Ocultista'
          ? 'Conhece ${_build.selectedRituals.length} de ${_build.ritualCapacity} rituais; círculo máximo ${_build.maximumRitualCircle}º. Resumos do livro-base v1.3, pp. 124–143.'
          : _build.className == 'Sobrevivente'
          ? 'Catálogo completo. A trilha Esotérico libera um ritual no estágio 4. Resumos do livro-base v1.3, pp. 124–143.'
          : _build.ritualCapacity > 0
          ? 'Conhece ${_build.selectedRituals.length} de ${_build.ritualCapacity}; máximo ${_build.maximumRitualCircle}º círculo por Aprender Ritual. Resumos do livro-base v1.3, pp. 124–143.'
          : 'Catálogo completo. Outras classes aprendem rituais pelo poder paranormal Aprender Ritual. Resumos do livro-base v1.3, pp. 124–143.',
      icon: Icons.auto_awesome,
      child: Column(
        children: [
          SegmentedButton<String>(
            key: const ValueKey('rituals-subtabs'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: 'selected',
                icon: const Icon(Icons.bookmark_added_outlined, size: 16),
                label: Text('Selecionados (${_build.selectedRituals.length})'),
              ),
              const ButtonSegment(
                value: 'catalog',
                icon: Icon(Icons.search, size: 16),
                label: Text('Catálogo'),
              ),
            ],
            selected: {_ritualsSubview},
            onSelectionChanged: (selection) =>
                setState(() => _ritualsSubview = selection.first),
          ),
          const SizedBox(height: 10),
          if (_ritualsSubview == 'selected')
            _selectedRitualsPanel()
          else ...[
            TextField(
              controller: _ritualSearchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                labelText: 'Pesquisar ritual ou elemento',
                suffixIcon: IconButton(
                  onPressed: () {
                    _ritualSearchController.clear();
                    setState(() {});
                  },
                  icon: const Icon(Icons.close),
                ),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 9),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                key: const ValueKey('add-homebrew-ritual'),
                onPressed: _addCustomRitual,
                icon: const Icon(Icons.edit_note_outlined, size: 17),
                label: const Text('Adicionar ritual homebrew'),
              ),
            ),
            if (_build.customRituals.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final ritual in _build.customRituals)
                if ((query.isEmpty ||
                        '${ritual['name'] ?? ''} ${ritual['element'] ?? ''} ${ritual['description'] ?? ''} ${ritual['discente'] ?? ''} ${ritual['verdadeiro'] ?? ''}'
                            .toLowerCase()
                            .contains(query)) &&
                    (_ritualFilter == 'Todos' ||
                        ritual['element']?.toString() == _ritualFilter) &&
                    (_ritualCircleFilter == 'Todos' ||
                        ritual['circle']?.toString() == _ritualCircleFilter) &&
                    (_ritualCostFilter == 'Todos' ||
                        ({1: 1, 2: 3, 3: 6, 4: 10}[int.tryParse(
                                  ritual['circle']?.toString() ?? '1',
                                )] ??
                                0) ==
                            int.tryParse(_ritualCostFilter)))
                  _customRitualTile(ritual),
            ],
            const SizedBox(height: 9),
            DropdownButtonFormField<String>(
              key: ValueKey('ritual-filter-$_ritualFilter'),
              initialValue: _ritualFilter,
              decoration: const InputDecoration(
                labelText: 'Elemento',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items:
                  [
                    'Todos',
                    'Conhecimento',
                    'Energia',
                    'Morte',
                    'Sangue',
                    'Medo',
                    'Varia',
                  ].map((element) {
                    return DropdownMenuItem(
                      value: element,
                      child: Text(element),
                    );
                  }).toList(),
              onChanged: (value) =>
                  setState(() => _ritualFilter = value ?? 'Todos'),
            ),
            const SizedBox(height: 7),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('ritual-circle-filter-$_ritualCircleFilter'),
                    initialValue: _ritualCircleFilter,
                    decoration: const InputDecoration(
                      labelText: 'Círculo',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: 'Todos',
                        child: Text('Todos'),
                      ),
                      for (var circle = 1; circle <= 4; circle++)
                        DropdownMenuItem(
                          value: '$circle',
                          child: Text('$circleº'),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => _ritualCircleFilter = value ?? 'Todos'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('ritual-cost-filter-$_ritualCostFilter'),
                    initialValue: _ritualCostFilter,
                    decoration: const InputDecoration(
                      labelText: 'Custo base (PE)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Todos', child: Text('Todos')),
                      DropdownMenuItem(value: '1', child: Text('1 PE')),
                      DropdownMenuItem(value: '3', child: Text('3 PE')),
                      DropdownMenuItem(value: '6', child: Text('6 PE')),
                      DropdownMenuItem(value: '10', child: Text('10 PE')),
                    ],
                    onChanged: (value) =>
                        setState(() => _ritualCostFilter = value ?? 'Todos'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_loadingRituals)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Carregando catálogo…',
                  style: TextStyle(color: Colors.white60, fontSize: 11),
                ),
              )
            else if (_rituals.isEmpty)
              const Text(
                'Não consegui carregar o catálogo local de rituais.',
                style: TextStyle(color: Colors.white60, fontSize: 12),
              )
            else if (filtered.isEmpty)
              const Text(
                'Nenhum ritual encontrado com esse filtro.',
                style: TextStyle(color: Colors.white60, fontSize: 12),
              )
            else
              for (final ritual in filtered) _ritualTile(ritual),
          ],
        ],
      ),
    );
  }

  Future<void> _addCustomRitual() async {
    final name = TextEditingController();
    final description = TextEditingController();
    final discente = TextEditingController();
    final verdadeiro = TextEditingController();
    final execution = TextEditingController();
    final range = TextEditingController();
    final target = TextEditingController();
    final duration = TextEditingController();
    String element = 'Conhecimento';
    int circle = 1;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Ritual homebrew'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Nome'),
                ),
                DropdownButtonFormField<String>(
                  initialValue: element,
                  decoration: const InputDecoration(labelText: 'Elemento'),
                  items:
                      const [
                            'Conhecimento',
                            'Energia',
                            'Morte',
                            'Sangue',
                            'Medo',
                            'Varia',
                          ]
                          .map(
                            (value) => DropdownMenuItem(
                              value: value,
                              child: Text(value),
                            ),
                          )
                          .toList(),
                  onChanged: (value) =>
                      setDialogState(() => element = value ?? element),
                ),
                DropdownButtonFormField<int>(
                  initialValue: circle,
                  decoration: const InputDecoration(labelText: 'Círculo'),
                  items: [1, 2, 3, 4]
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text('$valueº'),
                        ),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setDialogState(() => circle = value ?? circle),
                ),
                TextField(
                  controller: execution,
                  decoration: const InputDecoration(labelText: 'Execução'),
                ),
                TextField(
                  controller: range,
                  decoration: const InputDecoration(labelText: 'Alcance'),
                ),
                TextField(
                  controller: target,
                  decoration: const InputDecoration(labelText: 'Alvo'),
                ),
                TextField(
                  controller: duration,
                  decoration: const InputDecoration(labelText: 'Duração'),
                ),
                TextField(
                  controller: description,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(labelText: 'Descrição'),
                ),
                TextField(
                  controller: discente,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Aprimoramento Discente · efeito completo',
                    alignLabelWithHint: true,
                  ),
                ),
                TextField(
                  controller: verdadeiro,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Aprimoramento Verdadeiro · efeito completo',
                    alignLabelWithHint: true,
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
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, {
                'name': name.text.trim(),
                'element': element,
                'circle': circle,
                'execution': execution.text.trim(),
                'range': range.text.trim(),
                'target': target.text.trim(),
                'duration': duration.text.trim(),
                'description': description.text.trim(),
                'discente': discente.text.trim(),
                'verdadeiro': verdadeiro.text.trim(),
              }),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    for (final controller in [
      name,
      description,
      discente,
      verdadeiro,
      execution,
      range,
      target,
      duration,
    ]) {
      controller.dispose();
    }
    if (result == null || (result['name'] as String).isEmpty || !mounted)
      return;
    _update(() {
      _build.customRituals.add(result);
    });
  }

  Widget _customRitualTile(Map<String, dynamic> ritual) => Card(
    color: const Color(0xFF0A0D15),
    child: Builder(
      builder: (context) {
        final name = ritual['name']?.toString() ?? 'Ritual';
        final descriptionKey = 'userRitualDescription:$name';
        final description =
            _build.description[descriptionKey] ??
            ritual['description']?.toString() ??
            '';
        return ListTile(
          title: Text(name),
          subtitle: Text(
            '${ritual['element'] ?? ''} · ${ritual['circle'] ?? 1}º círculo · '
            '${{1: 1, 2: 3, 3: 6, 4: 10}[int.tryParse(ritual['circle']?.toString() ?? '1')] ?? 0} PE\n'
            'Execução: ${ritual['execution'] ?? '—'} · Alcance: ${ritual['range'] ?? '—'} · '
            'Alvo: ${ritual['target'] ?? '—'} · Duração: ${ritual['duration'] ?? '—'}\n'
            '$description'
            '${(ritual['discente']?.toString().isNotEmpty ?? false) ? '\nDiscente: ${ritual['discente']}' : ''}'
            '${(ritual['verdadeiro']?.toString().isNotEmpty ?? false) ? '\nVerdadeiro: ${ritual['verdadeiro']}' : ''}',
          ),
          isThreeLine: false,
          trailing: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Checkbox(
                value: _build.selectedRituals.contains(name),
                onChanged: (selected) => _update(() {
                  if (selected == true) {
                    if (!_build.selectedRituals.contains(name)) {
                      _build.selectedRituals.add(name);
                    }
                  } else {
                    _build.selectedRituals.remove(name);
                  }
                }),
              ),
              IconButton(
                key: ValueKey('edit-ritual-description-$name'),
                tooltip: 'Editar texto deste ritual',
                onPressed: () => _editDescriptionOverride(
                  key: descriptionKey,
                  title: 'Texto · $name',
                  initialText: description,
                ),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Remover ritual homebrew',
                onPressed: () => _update(() {
                  _build.customRituals.remove(ritual);
                  _build.selectedRituals.remove(name);
                }),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        );
      },
    ),
  );

  Widget _ritualTile(OrdemRitualDefinition ritual) {
    final effectivePeCost = _build.ritualPeCost(ritual.name, ritual.basePeCost);
    final selected = _build.selectedRituals.contains(ritual.name);
    final unlocked = _build.ritualIsUnlocked(ritual);
    final selectedOverCapacity =
        selected && _build.selectedRituals.length > _build.ritualCapacity;
    final overKnownCapacity =
        !selected && _build.selectedRituals.length >= _build.ritualCapacity;
    final lockedReason = ritual.element == 'Medo'
        ? 'Exige a habilidade da trilha correspondente em ${_milestoneLabel(99)}.'
        : _build.className != 'Ocultista' &&
              _build.className != 'Sobrevivente' &&
              _build.ritualCapacity == 0
        ? 'Escolha o poder paranormal Aprender Ritual para aprender rituais.'
        : _build.className != 'Ocultista' &&
              ritual.circle > _build.maximumRitualCircle
        ? 'Aprender Ritual libera até ${_build.maximumRitualCircle}º círculo nesta progressão.'
        : 'Libera em ${_milestoneLabel(OrdemParanormalRules.requiredNexForCircle(ritual.circle))}.';
    final canAdd =
        unlocked &&
        (selected || _build.selectedRituals.length < _build.ritualCapacity);
    final descriptionKey = 'userRitualDescription:${ritual.name}';
    final originalDescription = ritual.detailedSummary.isNotEmpty
        ? ritual.detailedSummary
        : ritual.summary;
    final description =
        _build.description[descriptionKey] ?? originalDescription;

    return Container(
      key: ValueKey('ritual-${ritual.name}'),
      margin: const EdgeInsets.only(bottom: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF0A0D15),
        border: Border.all(
          color: selected ? _accent.withValues(alpha: .7) : _line,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Material(
        color: Colors.transparent,
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 11),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          leading: Icon(
            unlocked ? Icons.auto_awesome : Icons.lock_outline,
            color: unlocked ? _accent : Colors.white38,
            size: 19,
          ),
          title: Text(
            ritual.name,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '${selected ? 'SELECIONADO · use o botão para remover · ' : ''}'
            '${ritual.element} · ${ritual.circle}º círculo · $effectivePeCost PE · ${ritual.range.isEmpty ? 'área variável' : ritual.range}',
            style: const TextStyle(color: Colors.white60, fontSize: 10),
          ),
          trailing: IconButton(
            tooltip: selected ? 'Remover ritual' : 'Adicionar ritual',
            onPressed: (!canAdd && !selected)
                ? null
                : () => _update(() {
                    if (selected) {
                      _build.selectedRituals.remove(ritual.name);
                    } else {
                      _build.selectedRituals.add(ritual.name);
                    }
                  }),
            icon: Icon(
              selected ? Icons.check_circle : Icons.add_circle_outline,
              color: selected
                  ? _accent
                  : unlocked
                  ? Colors.white70
                  : Colors.white24,
            ),
          ),
          children: [
            if (ritual.name.toLowerCase() == 'amaldiçoar arma')
              DropdownButtonFormField<String>(
                initialValue:
                    const [
                      'Conhecimento',
                      'Energia',
                      'Morte',
                      'Sangue',
                    ].contains(_build.ritualChoices[ritual.name])
                    ? _build.ritualChoices[ritual.name]
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Elemento escolhido para Amaldiçoar Arma',
                  border: OutlineInputBorder(),
                ),
                items: const ['Conhecimento', 'Energia', 'Morte', 'Sangue']
                    .map(
                      (element) => DropdownMenuItem(
                        value: element,
                        child: Text(element),
                      ),
                    )
                    .toList(),
                onChanged: (element) {
                  if (element != null) {
                    _update(() => _build.ritualChoices[ritual.name] = element);
                  }
                },
              ),
            if (ritual.detailedSummary.isNotEmpty || ritual.summary.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'EFEITO',
                          style: TextStyle(
                            color: _accent,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .7,
                          ),
                        ),
                      ),
                      IconButton(
                        key: ValueKey('edit-ritual-description-${ritual.name}'),
                        tooltip: 'Editar texto deste ritual',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 32,
                          height: 32,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () => _editDescriptionOverride(
                          key: descriptionKey,
                          title: 'Texto · ${ritual.name}',
                          initialText: description,
                        ),
                        icon: const Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: _accent,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    description,
                    style: const TextStyle(fontSize: 11, height: 1.45),
                  ),
                ],
              ),
            if (ritual.discenteSummary.trim().isNotEmpty ||
                ritual.verdadeiroSummary.trim().isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'APRIMORAMENTOS',
                  style: TextStyle(
                    color: _accent,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .7,
                  ),
                ),
              ),
              if (ritual.discenteSummary.trim().isNotEmpty)
                _ritualEnhancementSummary(
                  'Discente',
                  ritual.discenteSummary,
                  ritual.discentePeCost,
                  ritual.basePeCost,
                  isSuggestion: ritual.discenteIsSuggestion,
                ),
              if (ritual.verdadeiroSummary.trim().isNotEmpty)
                _ritualEnhancementSummary(
                  'Verdadeiro',
                  ritual.verdadeiroSummary,
                  ritual.verdadeiroPeCost,
                  ritual.basePeCost,
                  isSuggestion: ritual.verdadeiroIsSuggestion,
                ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 5,
              children: [
                _detailChip('Custo', '$effectivePeCost PE'),
                ActionChip(
                  avatar: const Icon(Icons.edit_outlined, size: 14),
                  label: const Text('Editar custo'),
                  onPressed: () =>
                      _editRitualPeCost(ritual.name, ritual.basePeCost),
                ),
                _detailChip('Execução', ritual.execution),
                _detailChip('Alcance', ritual.range),
                _detailChip('Alvo', ritual.target),
                _detailChip('Duração', ritual.duration),
                if (ritual.resistance.isNotEmpty)
                  _detailChip('Resistência', ritual.resistance),
              ],
            ),
            if (!unlocked) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  lockedReason,
                  style: const TextStyle(
                    color: Color(0xFFFFD166),
                    fontSize: 10,
                  ),
                ),
              ),
            ],
            if (overKnownCapacity && unlocked) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Limite de rituais conhecidos atingido (${_build.ritualCapacity}). Ganhe mais progressão ou escolha outro ritual.',
                  style: const TextStyle(
                    color: Color(0xFFFFD166),
                    fontSize: 10,
                  ),
                ),
              ),
            ],
            if (selectedOverCapacity) ...[
              const SizedBox(height: 6),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Este ritual está acima do limite atual de rituais conhecidos.',
                  style: TextStyle(color: Color(0xFFFFD166), fontSize: 10),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _ritualEnhancementSummary(
    String version,
    String summary,
    int? extraPeCost,
    int basePeCost, {
    bool isSuggestion = false,
  }) {
    final peText = extraPeCost == null
        ? ''
        : ' · +$extraPeCost PE de aprimoramento '
              '(total ${basePeCost + extraPeCost} PE)';
    final draftText = isSuggestion ? ' · SUGESTÃO DE MESA' : '';
    final text = '$version$peText$draftText\n${summary.trim()}';
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 10,
            height: 1.35,
            color: Colors.white70,
          ),
        ),
      ),
    );
  }

  Future<void> _editCustomItem([Map<String, dynamic>? existing]) async {
    final name = TextEditingController(
      text: existing?['name']?.toString() ?? '',
    );
    final quantity = TextEditingController(
      text: '${existing?['quantity'] ?? 1}',
    );
    final slots = TextEditingController(text: '${existing?['slots'] ?? 1}');
    final loadBonus = TextEditingController(
      text: '${existing?['loadBonus'] ?? 0}',
    );
    final description = TextEditingController(
      text: existing?['description']?.toString() ?? '',
    );
    final defenseBonus = TextEditingController(
      text: '${existing?['defenseBonus'] ?? 0}',
    );
    final damage = TextEditingController(
      text: existing?['damage']?.toString() ?? '',
    );
    final critical = TextEditingController(
      text: existing?['critical']?.toString() ?? '',
    );
    final range = TextEditingController(
      text: existing?['range']?.toString() ?? '',
    );
    final attackTest = TextEditingController(
      text: existing?['attackTest']?.toString() ?? '',
    );
    String category = existing?['category']?.toString() ?? '0';
    String kind = existing?['kind']?.toString() ?? 'Equipamento';
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: _panelColor,
          title: Text(
            existing == null
                ? 'Adicionar item personalizado'
                : 'Editar item personalizado',
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    key: const ValueKey('custom-ordem-item-name'),
                    controller: name,
                    autofocus: true,
                    decoration: InputDecoration(labelText: 'Nome do item'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: kind,
                    decoration: const InputDecoration(labelText: 'Tipo'),
                    items: const [
                      DropdownMenuItem(
                        value: 'Equipamento',
                        child: Text('Equipamento'),
                      ),
                      DropdownMenuItem(
                        value: 'Proteção',
                        child: Text('Proteção'),
                      ),
                      DropdownMenuItem(
                        value: 'Consumível',
                        child: Text('Consumível'),
                      ),
                      DropdownMenuItem(value: 'Arma', child: Text('Arma')),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => kind = value ?? kind),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: InputDecoration(
                      labelText: _build.className == 'Sobrevivente'
                          ? 'Categoria'
                          : 'Categoria de patente',
                    ),
                    items: const ['0', 'I', 'II', 'III', 'IV']
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text('Categoria $value'),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setDialogState(() => category = value ?? category),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const ValueKey('custom-ordem-item-quantity'),
                          controller: quantity,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Quantidade',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          key: const ValueKey('custom-ordem-item-slots'),
                          controller: slots,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Espaços por unidade',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: loadBonus,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Bônus de carga máxima (espaços)',
                      helperText: 'Use 0 se o item não aumentar a carga.',
                    ),
                  ),
                  if (kind == 'Proteção') ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: defenseBonus,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Bônus de Defesa',
                      ),
                    ),
                  ],
                  if (kind == 'Arma') ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: attackTest,
                      decoration: const InputDecoration(
                        labelText: 'Teste de ataque',
                        hintText: 'ex.: Pontaria + Agilidade',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: damage,
                            decoration: const InputDecoration(
                              labelText: 'Dano',
                              hintText: 'ex.: 1d8+2',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: critical,
                            decoration: const InputDecoration(
                              labelText: 'Crítico',
                              hintText: 'ex.: 19/x3',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: range,
                      decoration: const InputDecoration(labelText: 'Alcance'),
                    ),
                  ],
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('custom-ordem-item-description'),
                    controller: description,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Descrição / efeito',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '$_itemLimitLabel: ${_build.itemLimit(category) >= 1000 ? 'ilimitado' : _build.itemLimit(category)} item(ns) da categoria $category.',
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              onPressed: () {
                final itemName = name.text.trim();
                final amount = int.tryParse(quantity.text) ?? 0;
                final itemSlots = int.tryParse(slots.text) ?? -1;
                if (itemName.isEmpty || amount < 1 || itemSlots < 0) return;
                Navigator.pop(dialogContext, {
                  'id':
                      existing?['id']?.toString() ??
                      DateTime.now().microsecondsSinceEpoch.toString(),
                  'name': itemName,
                  'kind': kind,
                  'category': category,
                  'quantity': amount,
                  'slots': itemSlots,
                  'loadBonus': int.tryParse(loadBonus.text) ?? 0,
                  'defenseBonus': int.tryParse(defenseBonus.text) ?? 0,
                  'attackTest': attackTest.text.trim(),
                  'damage': damage.text.trim(),
                  'critical': critical.text.trim(),
                  'range': range.text.trim(),
                  'description': description.text.trim(),
                });
              },
              icon: const Icon(Icons.add),
              label: Text(existing == null ? 'Adicionar' : 'Salvar alterações'),
            ),
          ],
        ),
      ),
    );
    // The dialog route still owns its TextFields during the reverse transition.
    // Once that route is removed, these local controllers become collectible.
    if (result == null || !mounted) return;
    final itemCategory = result['category'].toString();
    final amount = result['quantity'] as int;
    final allowed = _build.itemLimit(itemCategory);
    final previousCategory = existing?['category']?.toString();
    final wasCounted = previousCategory == itemCategory;
    final adjustedUsage =
        _build.categoryUsage(itemCategory) -
        (wasCounted ? (existing?['quantity'] as num?)?.toInt() ?? 0 : 0);
    if (adjustedUsage + amount > allowed) {
      _showMessage(
        '$_itemLimitLabel não libera essa quantidade da categoria $itemCategory.',
      );
      return;
    }
    _update(() {
      if (existing == null) {
        _build.customItems.add(result);
      } else {
        final index = _build.customItems.indexOf(existing);
        if (index >= 0) _build.customItems[index] = result;
      }
    });
  }

  Widget _coreItemsPicker() {
    final query = _coreItemSearchController.text.trim().toLowerCase();
    final items = OrdemParanormalRules.coreItems
        .where(
          (item) =>
              query.isEmpty ||
              item.name.toLowerCase().contains(query) ||
              item.kind.toLowerCase().contains(query) ||
              item.description.toLowerCase().contains(query),
        )
        .toList();
    return Material(
      color: Colors.transparent,
      child: ExpansionTile(
        key: const ValueKey('core-equipment-catalog'),
        tilePadding: EdgeInsets.zero,
        title: const Text(
          'Equipamento geral e paranormal do livro-base',
          style: TextStyle(color: _accent, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          _build.className == 'Sobrevivente'
              ? '${_build.selectedCoreItems.length} item(ns) selecionado(s) · categoria 0 livre e 1 item de categoria I'
              : '${_build.selectedCoreItems.length} item(ns) selecionado(s) · limites por patente',
          style: const TextStyle(color: Colors.white54, fontSize: 10),
        ),
        children: [
          TextField(
            key: const ValueKey('search-core-equipment'),
            controller: _coreItemSearchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: 'Pesquisar equipamento',
              suffixIcon: IconButton(
                onPressed: () {
                  _coreItemSearchController.clear();
                  setState(() {});
                },
                icon: const Icon(Icons.close),
              ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 7),
          for (final item in items)
            Material(
              color: Colors.transparent,
              child: CheckboxListTile(
                key: ValueKey('core-item-${item.name}'),
                contentPadding: EdgeInsets.zero,
                value: _build.selectedCoreItems.contains(item.name),
                onChanged: (value) {
                  if (value == true &&
                      _build.categoryUsage(item.category) >=
                          _build.itemLimit(item.category)) {
                    _showMessage(
                      'Limite da categoria ${item.category} atingido pelo $_itemLimitLabel.',
                    );
                    return;
                  }
                  _update(() {
                    if (value == true) {
                      _build.selectedCoreItems.add(item.name);
                    } else {
                      _build.selectedCoreItems.remove(item.name);
                    }
                  });
                },
                title: Text(
                  item.name,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '${item.kind} · Categoria ${item.category} · '
                  '${item.slots} espaço(s) · '
                  '${_build.categoryUsage(item.category)}/${_build.itemLimit(item.category)} '
                  'usados nesta categoria\n${item.description}',
                  style: const TextStyle(color: Colors.white60, fontSize: 9),
                ),
                activeColor: _accent,
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                'Nenhum equipamento encontrado.',
                style: TextStyle(color: Colors.white54, fontSize: 10),
              ),
            ),
        ],
      ),
    );
  }

  Widget _weaponsPanel() {
    final selected = _build.selectedWeapons.toSet();
    final inventoryQuery = _inventorySearchController.text.trim().toLowerCase();
    bool matchesInventory(String value) =>
        inventoryQuery.isEmpty || value.toLowerCase().contains(inventoryQuery);
    return _panel(
      title: _build.className == 'Sobrevivente'
          ? 'Inventário'
          : 'Patente e inventário',
      subtitle: _build.className == 'Sobrevivente'
          ? 'Categorias 0 são livres; demais limites seguem o valor manual ou 10 + limite de PE por turno + Presença.'
          : 'Limites por categoria seguem a patente calculada pelos PP. Você pode definir um override manual.',
      icon: Icons.gavel_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const ValueKey('search-ordem-inventory'),
            controller: _inventorySearchController,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: 'Pesquisar no inventário',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 9),
          if (_build.className != 'Sobrevivente') ...[
            Text(
              '${_build.patent.name} · ${_build.prestigePoints} PP · Crédito ${_build.patent.creditLimit}',
              style: const TextStyle(
                color: _accent,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            Slider(
              key: const ValueKey('ordem-prestige-points'),
              value: _build.prestigePoints.clamp(0, 200).toDouble(),
              min: 0,
              max: 200,
              divisions: 40,
              label: '${_build.prestigePoints} PP',
              onChanged: (value) =>
                  _update(() => _build.prestigePoints = value.round()),
            ),
          ],
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final category in const ['I', 'II', 'III', 'IV'])
                _statChip(
                  'Cat. $category',
                  '${_build.categoryUsage(category)}/${_build.itemLimit(category)}',
                ),
              _statChip(
                'Carga',
                '${_build.inventorySlotsUsed}/${_build.maxLoad}',
              ),
              _statChip(
                'Com carga extra',
                '${_build.inventorySlotsUsed}/${_build.maximumLoadWithOverload}',
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              'Carga extra: ultrapassar a carga máxima causa sobrecarga; o '
              'limite absoluto é o dobro. Acima dele, a ficha marca excesso '
              'de carga. '
              'Agentes: limites vêm da patente/PP; categoria 0 é livre. '
              'Sobreviventes usam o limite indicado pelo modo deles. O valor '
              'calculado pode ser substituído separadamente por categoria.',
              style: TextStyle(
                color: Colors.white60,
                fontSize: 10,
                height: 1.4,
              ),
            ),
          ),
          Wrap(
            spacing: 6,
            children: [
              for (final category in const ['I', 'II', 'III', 'IV'])
                ActionChip(
                  avatar: const Icon(Icons.edit_outlined, size: 14),
                  label: Text(
                    'Limite cat. $category: ${_build.itemLimit(category)}',
                  ),
                  onPressed: () => _editCategoryLimit(category),
                ),
            ],
          ),
          const Divider(color: _line, height: 22),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Itens personalizados',
                  style: TextStyle(color: _accent, fontWeight: FontWeight.w700),
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('add-custom-ordem-item'),
                onPressed: _editCustomItem,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Adicionar item'),
              ),
            ],
          ),
          if (_build.customItems.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 5),
              child: Text(
                'Inclua itens de campanha, homebrew ou suplementos que ainda não estejam no catálogo.',
                style: TextStyle(color: Colors.white54, fontSize: 10),
              ),
            )
          else
            for (final item in _build.customItems)
              if (matchesInventory(
                '${item['name'] ?? ''} ${item['kind'] ?? ''} ${item['description'] ?? ''} ${item['category'] ?? ''}',
              ))
                Material(
                  color: Colors.transparent,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${item['name'] ?? 'Item'} · Cat. ${item['category'] ?? '0'}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    subtitle: Text(
                      '${item['kind'] ?? 'Equipamento'} · Qtd. ${item['quantity'] ?? 1} · ${item['slots'] ?? 0} espaço(s) por unidade · bônus de carga +${item['loadBonus'] ?? 0}${(item['description']?.toString().isNotEmpty ?? false) ? ' · ${item['description']}' : ''}',
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 9,
                      ),
                    ),
                    trailing: Wrap(
                      children: [
                        IconButton(
                          tooltip: 'Editar item',
                          onPressed: () => _editCustomItem(item),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                        ),
                        IconButton(
                          tooltip: 'Remover item',
                          onPressed: () =>
                              _update(() => _build.customItems.remove(item)),
                          icon: const Icon(Icons.delete_outline, size: 18),
                        ),
                      ],
                    ),
                  ),
                ),
          const Divider(color: _line, height: 22),
          _coreItemsPicker(),
          const Divider(color: _line, height: 22),
          const SizedBox(height: 10),
          const Text(
            'Proteções do livro-base',
            style: TextStyle(color: _accent, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          for (final protection in OrdemParanormalRules.protections)
            if (matchesInventory(
              '${protection.name} ${protection.description} ${protection.category}',
            ))
              Material(
                color: Colors.transparent,
                child: CheckboxListTile(
                  key: ValueKey('protection-${protection.name}'),
                  contentPadding: EdgeInsets.zero,
                  value: _build.selectedProtections.contains(protection.name),
                  onChanged: (value) {
                    if (value == true &&
                        _build.categoryUsage(protection.category) >=
                            _build.itemLimit(protection.category)) {
                      _showMessage(
                        'Limite da categoria ${protection.category} atingido pelo $_itemLimitLabel.',
                      );
                      return;
                    }
                    _update(() {
                      if (value == true) {
                        _build.selectedProtections.add(protection.name);
                      } else {
                        _build.selectedProtections.remove(protection.name);
                      }
                    });
                  },
                  title: Text(
                    protection.name,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    '${protection.description} · Cat. ${protection.category} (${_build.categoryUsage(protection.category)}/${_build.itemLimit(protection.category)}) · Defesa +${protection.defenseBonus} · ${protection.slots} espaços',
                    style: const TextStyle(color: Colors.white60, fontSize: 9),
                  ),
                  activeColor: _accent,
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              ),
          const SizedBox(height: 8),
          const Text(
            'Armas do livro-base',
            style: TextStyle(color: _accent, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          for (final weapon in OrdemParanormalRules.weapons)
            if (matchesInventory(
              '${weapon.name} ${weapon.group} ${weapon.damageType} ${weapon.category}',
            ))
              Material(
                color: Colors.transparent,
                child: CheckboxListTile(
                  key: ValueKey('weapon-${weapon.name}'),
                  contentPadding: EdgeInsets.zero,
                  value: selected.contains(weapon.name),
                  onChanged: (value) {
                    if (value == true &&
                        _build.categoryUsage(weapon.category) >=
                            _build.itemLimit(weapon.category)) {
                      _showMessage(
                        'Limite da categoria ${weapon.category} atingido pelo $_itemLimitLabel.',
                      );
                      return;
                    }
                    _update(() {
                      if (value == true) {
                        _build.selectedWeapons.add(weapon.name);
                      } else {
                        _build.selectedWeapons.remove(weapon.name);
                      }
                    });
                  },
                  title: Text(
                    weapon.name,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    '${weapon.group} · Cat. ${weapon.category} (${_build.categoryUsage(weapon.category)}/${_build.itemLimit(weapon.category)}) · Ataque: ${weapon.attackTest} · Dano ${weapon.damage} ${weapon.damageType} · Crítico ${weapon.critical} · ${weapon.range} · ${weapon.slots} espaço(s)',
                    style: const TextStyle(color: Colors.white60, fontSize: 10),
                  ),
                  activeColor: _accent,
                  controlAffinity: ListTileControlAffinity.leading,
                ),
              ),
          if (_build.selectedWeapons.isNotEmpty) ...[
            const Divider(color: _line),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Carga ocupada: ${_build.inventorySlotsUsed} / ${_build.maxLoad} espaços',
                style: const TextStyle(color: _accent, fontSize: 11),
              ),
            ),
          ],
          if (_build.isOverloaded)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                _build.exceedsMaximumLoad
                    ? 'Carga acima do máximo carregável '
                          '(${_build.maximumLoadWithOverload} espaços).'
                    : 'Sobrecarga: –5 em Defesa e em testes afetados pela carga, '
                          'deslocamento –3 m. Máximo carregável: '
                          '${_build.maximumLoadWithOverload} espaços.',
                style: const TextStyle(
                  color: Color(0xFFFFD166),
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _editCategoryLimit(String category) async {
    final controller = TextEditingController(
      text:
          '${_build.manualItemCategoryLimits[category] ?? _build.itemLimit(category)}',
    );
    final value = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Limite da categoria $category'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Quantidade máxima',
            helperText: _build.className == 'Sobrevivente'
                ? 'Padrão atual: ${_build.itemLimit(category)}.'
                : 'Padrão de ${_build.patent.name} (${_build.prestigePoints} PP): ${_build.itemLimit(category)}.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, -1),
            child: const Text('Usar cálculo'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, int.tryParse(controller.text)),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;
    _update(() {
      if (value < 0) {
        _build.manualItemCategoryLimits.remove(category);
      } else {
        _build.manualItemCategoryLimits[category] = value
            .clamp(0, 1000)
            .toInt();
      }
    });
  }

  Widget _descriptionPanel() => _panel(
    title: 'Conceito e história',
    subtitle: 'Use estes campos para conectar as escolhas mecânicas ao personagem. São sugestões, não pré-requisitos.',
    icon: Icons.menu_book_outlined,
    child: Column(
      children: [
        _descriptionField(
          'conceito',
          'Conceito',
          'Quem é seu agente e o que o diferencia?',
        ),
        _descriptionField(
          'aparencia',
          'Aparência',
          'Idade, aparência, voz, marcas ou itens marcantes.',
        ),
        _descriptionField(
          'historico',
          'Histórico',
          'Como descobriu o paranormal? O que o trouxe até a Ordem?',
        ),
        _descriptionField(
          'objetivo',
          'Objetivo e vínculos',
          'O que busca? Quem ou o que pretende proteger?',
        ),
        const Divider(height: 24),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Relatórios de missão',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _addMissionReport,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Nova missão'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_build.missionReports.isEmpty)
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Registre pistas, objetivo e resumo de cada missão.',
              style: TextStyle(color: Colors.white60, fontSize: 10),
            ),
          ),
        for (var index = 0; index < _build.missionReports.length; index++) ...[
          const SizedBox(height: 8),
          Text(
            'Missão ${index + 1}',
            style: const TextStyle(color: _accent, fontWeight: FontWeight.w800),
          ),
          _missionReportField(index, 'name', 'Nome da missão'),
          _missionReportField(index, 'objective', 'Objetivo'),
          _missionReportField(index, 'initialSummary', 'Resumo inicial'),
          _missionReportField(index, 'clues', 'Pistas encontradas'),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _removeMissionReport(index),
              icon: const Icon(Icons.delete_outline, size: 16),
              label: const Text('Remover missão'),
            ),
          ),
        ],
      ],
    ),
  );

  void _addMissionReport() {
    _update(() {
      final index = _build.missionReports.length;
      _build.missionReports.add({
        'name': '',
        'objective': '',
        'initialSummary': '',
        'clues': '',
      });
      for (final field in const [
        'name',
        'objective',
        'initialSummary',
        'clues',
      ]) {
        _descriptionControllers['mission.$index.$field'] =
            TextEditingController();
      }
    });
  }

  void _removeMissionReport(int index) {
    _update(() {
      _build.missionReports.removeAt(index);
      for (final controllerKey
          in _descriptionControllers.keys
              .where((key) => key.startsWith('mission.'))
              .toList()) {
        _descriptionControllers.remove(controllerKey)?.dispose();
      }
      for (
        var reportIndex = 0;
        reportIndex < _build.missionReports.length;
        reportIndex++
      ) {
        for (final field in const [
          'name',
          'objective',
          'initialSummary',
          'clues',
        ]) {
          final key = 'mission.$reportIndex.$field';
          _descriptionControllers[key] = TextEditingController(
            text: _build.missionReports[reportIndex][field] ?? '',
          );
        }
      }
    });
  }

  Widget _missionReportField(int index, String field, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      controller: _descriptionControllers['mission.$index.$field'],
      minLines: field == 'name' ? 1 : 2,
      maxLines: field == 'name' ? 1 : 4,
      onChanged: (value) => _build.missionReports[index][field] = value,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  Widget _descriptionField(String key, String label, String hint) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: TextField(
      controller: _descriptionControllers[key],
      minLines: 2,
      maxLines: 4,
      onChanged: (value) => _build.description[key] = value,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: true,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  Widget _guidePanel() {
    final suggestions = <String>[];
    final role = _selectedClass;
    if (role == null) {
      suggestions.add('Escolha uma classe para receber sugestões específicas.');
    } else {
      suggestions.add(role.beginnerTip);
      if (_build.trailName.isNotEmpty) {
        final trail = role.trails
            .where((item) => item.name == _build.trailName)
            .firstOrNull;
        if (trail != null) suggestions.add(trail.beginnerTip);
      }
      final originPower = OrdemParanormalRules.originPowers[_build.origin];
      final originSkills =
          OrdemParanormalRules.originTrainedSkills[_build.origin];
      if (originPower != null) {
        suggestions.add('Poder de origem: $originPower.');
      }
      if (originSkills != null) {
        suggestions.add('Perícias da origem: $originSkills.');
      }
      final trainedSkills = _build.skillTraining.values
          .where((degree) => degree >= 5)
          .length;
      if (_build.className == 'Ocultista' &&
          (_build.skillTraining['Ocultismo'] ?? 0) < 5) {
        suggestions.add(
          'Lembre de treinar Ocultismo, importante para conjurar e identificar o paranormal.',
        );
      }
      if (_build.className == 'Ocultista' &&
          (_build.skillTraining['Vontade'] ?? 0) < 5) {
        suggestions.add(
          'Vontade é uma perícia treinada da classe Ocultista; inclua-a na ficha.',
        );
      }
      if (_build.className == 'Especialista' &&
          trainedSkills < 7 + (_build.attributes['intelecto'] ?? 1)) {
        suggestions.add(
          'Confira as perícias: Especialista começa com 7 + Intelecto escolhas treinadas.',
        );
      }
      if (_build.className == 'Combatente' && trainedSkills < 3) {
        suggestions.add(
          'Confira as perícias básicas de Combatente: escolha uma entre Luta/Pontaria e uma entre Fortitude/Reflexos.',
        );
      }
      if (_build.className == 'Ocultista') {
        if ((_build.attributes['presenca'] ?? 0) < 2) {
          suggestions.add(
            'Considere Presença: ela aumenta PE, DT dos rituais e o limite de PE por turno.',
          );
        }
        if (_build.selectedRituals.isEmpty) {
          suggestions.add(
            'Comece com três rituais de 1º círculo e combine opções de ataque, defesa e utilidade.',
          );
        }
        if (_build.selectedRituals.length > _build.ritualCapacity) {
          suggestions.add(
            'Você selecionou mais rituais que o limite conhecido atual; remova alguns ou aumente o NEX.',
          );
        }
      }
      if (_build.trailName.isEmpty && _build.effectiveNex >= 10) {
        suggestions.add(
          'Escolha uma trilha; ela define habilidades nos marcos de NEX.',
        );
      }
      if (_build.selectedWeapons.isEmpty && _build.className == 'Combatente') {
        suggestions.add(
          'Inclua uma arma compatível com sua proficiência e função.',
        );
      }
    }

    return _panel(
      title: 'Guia de criação',
      subtitle: 'Dicas para iniciantes e lembretes conforme a ficha é montada.',
      icon: Icons.lightbulb_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final suggestion in suggestions)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.tips_and_updates_outlined,
                    color: _accent,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      suggestion,
                      style: const TextStyle(fontSize: 11, height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
          const Divider(color: _line),
          const Text(
            'Use isto como um passo a passo: a ficha calcula limites e mostra o próximo marco. Só as decisões que dependem da campanha ou do mestre ficam sinalizadas; você não precisa descobrir cada regra sozinha.',
            style: TextStyle(color: Colors.white54, fontSize: 10, height: 1.4),
          ),
          const SizedBox(height: 7),
          const Text(
            'Fontes: Ordem Paranormal RPG v1.3, pp. 16–20 e 25–34; Sobrevivendo ao Horror v1.3, pp. 11 e 30–32.',
            style: TextStyle(color: Colors.white38, fontSize: 9, height: 1.3),
          ),
        ],
      ),
    );
  }

  Widget _combatPanel() {
    final selectedWeapons = OrdemParanormalRules.weapons
        .where((weapon) => _build.selectedWeapons.contains(weapon.name))
        .toList();
    final customWeapons = _build.customItems
        .where((item) => item['kind']?.toString() == 'Arma')
        .toList();
    return _panel(
      title: 'Armas prontas',
      subtitle: 'Resumo rápido para a cena. Gerencie seus equipamentos na aba Inventário.',
      icon: Icons.gavel_outlined,
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 6,
              children: [
                _statChip('Defesa', '${_build.baseDefense}'),
                _statChip('Deslocamento', _build.movement),
                if (_build.resistances.trim().isNotEmpty)
                  _statChip('Resistências', _build.resistances.trim()),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (selectedWeapons.isEmpty && customWeapons.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 22),
              child: Text(
                'Nenhuma arma selecionada. Abra Inventário para escolher armas do catálogo ou adicionar uma personalizada.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ),
          for (final weapon in selectedWeapons)
            Card(
              color: Colors.white.withValues(alpha: .045),
              child: ListTile(
                leading: const Icon(Icons.expand_more, color: _accent),
                title: Text(
                  weapon.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${weapon.group}  ·  Ataque: ${weapon.attackTest}  ·  Dano: ${weapon.damage} ${weapon.damageType}  ·  Crítico: ${weapon.critical}  ·  Alcance: ${weapon.range}',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
                trailing: IconButton(
                  tooltip: 'Remover arma',
                  onPressed: () =>
                      _update(() => _build.selectedWeapons.remove(weapon.name)),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
              ),
            ),
          for (final weapon in customWeapons)
            Card(
              color: Colors.white.withValues(alpha: .045),
              child: ListTile(
                leading: const Icon(Icons.edit_note, color: _accent),
                title: Text(weapon['name']?.toString() ?? 'Arma personalizada'),
                subtitle: Text(
                  'Ataque: ${weapon['attackTest'] ?? '—'}  ·  Dano: ${weapon['damage'] ?? '—'}  ·  Crítico: ${weapon['critical'] ?? '—'}  ·  Alcance: ${weapon['range'] ?? '—'}${(weapon['description']?.toString().isNotEmpty ?? false) ? '  ·  Especial: ${weapon['description']}' : ''}',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ),
            ),
          if (selectedWeapons.isNotEmpty || customWeapons.isNotEmpty) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: _statChip(
                'Carga ocupada',
                '${_build.inventorySlotsUsed}/${_build.maxLoad}',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sheetHeader() {
    final progression = _build.className == 'Sobrevivente'
        ? 'Estágio ${_build.level} · NEX 0%'
        : _build.progressionMode == OrdemProgressionMode.level
        ? 'Nível ${_build.level} · NEX ${_build.effectiveNex}%'
        : 'NEX ${_build.effectiveNex}%';
    final characterClass = [
      if (_build.className.isNotEmpty) _build.className,
      if (_build.trailName.isNotEmpty) _build.trailName,
    ].join(' · ');
    final statusChips = <Widget>[
      _statChip('PROGRESSÃO', progression),
      if (_selectedClass != null)
        _statChip('PV', '${_build.currentPv ?? _build.maxPv}/${_build.maxPv}'),
      if (_selectedClass != null)
        _statChip('PE', '${_build.currentPe ?? _build.maxPe}/${_build.maxPe}'),
      if (_selectedClass != null)
        _statChip(
          'SAN',
          '${_build.currentSan ?? _build.maxSan}/${_build.maxSan}',
        ),
    ];
    Widget identityField(
      String label,
      String value, {
      TextEditingController? controller,
      String? hint,
      String? key,
    }) => Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 3),
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.white38)),
              ),
              child: controller == null
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 6, top: 2),
                      child: Text(
                        value.isEmpty ? '—' : value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14),
                      ),
                    )
                  : TextField(
                      key: key == null ? null : ValueKey(key),
                      controller: controller,
                      textCapitalization: TextCapitalization.words,
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: hint,
                        isDense: true,
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.only(
                          bottom: 6,
                          top: 2,
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
    final identityRows = Column(
      children: [
        Row(
          children: [
            identityField(
              'PERSONAGEM',
              _characterNameController.text,
              controller: _characterNameController,
              hint: 'Nome do personagem',
              key: 'ordem-character-name',
            ),
            identityField(
              'JOGADOR',
              _playerNameController.text,
              controller: _playerNameController,
              hint: 'Jogador (opcional)',
              key: 'ordem-player-name',
            ),
          ],
        ),
        const SizedBox(height: 9),
        Row(
          children: [
            identityField('ORIGEM', _build.origin),
            identityField('CLASSE / TRILHA', characterClass),
          ],
        ),
      ],
    );
    final portrait = Tooltip(
      message: _tokenImage == null
          ? 'Adicionar imagem do token'
          : 'Trocar imagem do token',
      child: InkWell(
        key: const ValueKey('ordem-token-image-picker'),
        borderRadius: BorderRadius.circular(4),
        onTap: _chooseTokenImage,
        child: SizedBox(
          width: 70,
          height: 70,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                radius: 31,
                backgroundColor: _accent.withValues(alpha: .08),
                backgroundImage: _tokenImage == null
                    ? null
                    : MemoryImage(_tokenImage!),
                child: _tokenImage == null
                    ? const Icon(Icons.person_outline, color: _accent, size: 33)
                    : null,
              ),
              Positioned(
                right: 2,
                bottom: 2,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: _accent,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _tokenImage == null ? Icons.add_a_photo : Icons.edit,
                    size: 12,
                    color: _background,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: _accent.withValues(alpha: .55), width: 2),
          bottom: const BorderSide(color: _line),
        ),
        color: const Color(0xFF080A10),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 900) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    portrait,
                    Expanded(child: identityRows),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 4, runSpacing: 2, children: statusChips),
              ],
            );
          }
          return Row(
            children: [
              portrait,
              Expanded(child: identityRows),
              const SizedBox(width: 14),
              SizedBox(
                width: constraints.maxWidth < 1260 ? 315 : 390,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 4,
                  runSpacing: 2,
                  children: statusChips,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _sheetOverviewPanel() => _panel(
    title: 'Visão geral da ficha',
    subtitle: 'Resumo da identidade e dos recursos calculados.',
    icon: Icons.badge_outlined,
    child: Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        _detailChip('Classe', _build.className),
        _detailChip('Trilha', _build.trailName),
        _detailChip('Origem', _build.origin),
        _detailChip(
          'Progressão',
          _build.className == 'Sobrevivente'
              ? 'Estágio ${_build.level} · NEX 0%'
              : _build.progressionMode == OrdemProgressionMode.level
              ? 'Nível ${_build.level} · NEX ${_build.effectiveNex}%'
              : 'NEX ${_build.effectiveNex}%',
        ),
        _detailChip('PV', '${_build.maxPv}'),
        _detailChip('PE', '${_build.maxPe}'),
        _detailChip('Sanidade', '${_build.maxSan}'),
        _detailChip('Defesa', '${_build.baseDefense}'),
        _detailChip('Deslocamento', _build.movement),
        _detailChip('Resistências', _build.resistances),
        _detailChip('Carga', '${_build.inventorySlotsUsed}/${_build.maxLoad}'),
      ],
    ),
  );

  static const _sheetTabs = <Tab>[
    Tab(key: ValueKey('ordem-tab-sheet'), text: 'Ficha'),
    Tab(key: ValueKey('ordem-tab-combat'), text: 'Combate'),
    Tab(key: ValueKey('ordem-tab-abilities'), text: 'Habilidades'),
    Tab(key: ValueKey('ordem-tab-rituals'), text: 'Rituais'),
    Tab(key: ValueKey('ordem-tab-inventory'), text: 'Inventário'),
    Tab(key: ValueKey('ordem-tab-description'), text: 'Descrição'),
  ];

  Widget _sheetTabBar() => Material(
    color: _panelColor,
    child: TabBar(
      tabs: _sheetTabs,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      labelColor: _accent,
      unselectedLabelColor: Colors.white60,
      indicatorColor: _accent,
      indicatorWeight: 3,
      dividerColor: _line,
      labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
      unselectedLabelStyle: const TextStyle(fontSize: 11),
    ),
  );

  Widget _sheetTabPage(int index, {required bool compact}) {
    final panels = switch (index) {
      0 =>
        compact
            ? [
                _classPanel(),
                _attributesPanel(),
                _progressionPanel(),
                _progressionGuidePanel(),
              ]
            : [_progressionGuidePanel(), _sheetOverviewPanel()],
      1 => [_combatPanel()],
      2 => [
        if (compact) _skillsPanel(),
        _originPowerPanel(),
        _classPowersPanel(),
        _paranormalPowersPanel(),
        _customAbilitiesPanel(),
      ],
      3 => [_ritualsPanel()],
      4 => [_weaponsPanel()],
      _ => [_descriptionPanel(), _guidePanel()],
    };
    return ListView(
      key: ValueKey('ordem-sheet-page-$index-${compact ? 'compact' : 'wide'}'),
      padding: const EdgeInsets.all(14),
      children: [
        for (final panel in panels) ...[panel, const SizedBox(height: 12)],
      ],
    );
  }

  Widget _wideSheet() => Column(
    children: [
      _sheetHeader(),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 325,
                child: ListView(
                  padding: const EdgeInsets.only(right: 10),
                  children: [
                    _classPanel(),
                    const SizedBox(height: 10),
                    _attributesPanel(),
                    const SizedBox(height: 10),
                    _progressionPanel(),
                  ],
                ),
              ),
              SizedBox(
                width: 335,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  children: [_skillsPanel()],
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    _sheetTabBar(),
                    Expanded(
                      child: TabBarView(
                        children: [
                          for (
                            var index = 0;
                            index < _sheetTabs.length;
                            index++
                          )
                            _sheetTabPage(index, compact: false),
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

  Widget _compactSheet() => Column(
    children: [
      _sheetHeader(),
      _sheetTabBar(),
      Expanded(
        child: TabBarView(
          children: [
            for (var index = 0; index < _sheetTabs.length; index++)
              _sheetTabPage(index, compact: true),
          ],
        ),
      ),
    ],
  );

  Widget _statChip(String label, String value) => Chip(
    label: Text('$label · $value', style: const TextStyle(fontSize: 10)),
    visualDensity: VisualDensity.compact,
    side: BorderSide(color: _accent.withValues(alpha: .3)),
    backgroundColor: _accent.withValues(alpha: .08),
  );

  Widget _detailChip(String label, String value) => Chip(
    label: Text(
      '$label: ${value.isEmpty ? '—' : value}',
      style: const TextStyle(fontSize: 9),
    ),
    visualDensity: VisualDensity.compact,
    backgroundColor: Colors.white.withValues(alpha: .05),
    side: const BorderSide(color: _line),
  );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: _sheetTabs.length,
    child: Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: const Color(0xFF070A11),
        title: const Text('HomeDice  /  Ordem Paranormal'),
        actions: [
          TextButton.icon(
            key: const ValueKey('ordem-builder-save'),
            onPressed: _finish,
            icon: const Icon(Icons.check),
            label: const Text('Usar ficha'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) =>
            constraints.maxWidth >= 1240 ? _wideSheet() : _compactSheet(),
      ),
    ),
  );
}

class _AttributeLinksPainter extends CustomPainter {
  const _AttributeLinksPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, 125);
    final points = [
      Offset(size.width / 2, 37),
      const Offset(37, 107),
      Offset(size.width - 37, 107),
      const Offset(37, 213),
      Offset(size.width - 37, 213),
    ];
    final connector = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    for (final point in points) {
      canvas.drawLine(center, point, connector);
    }
  }

  @override
  bool shouldRepaint(covariant _AttributeLinksPainter oldDelegate) =>
      oldDelegate.color != color;
}
