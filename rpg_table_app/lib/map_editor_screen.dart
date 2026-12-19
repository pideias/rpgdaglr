import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'map_3d_scene.dart';
import 'map_asset_registry.dart';
import 'map_editor_models.dart';
import 'map_visuals.dart';

const _editorAccent = Color(0xFF00D2FF);
const _editorPanel = Color(0xFF0F1320);
const _editorLine = Color(0xFF252B3A);

class MapEditorScreen extends StatefulWidget {
  const MapEditorScreen({
    super.key,
    required this.apiBase,
    required this.campaignId,
    required this.token,
  }) : standalone = false;

  const MapEditorScreen.standalone({super.key})
    : apiBase = '',
      campaignId = '',
      token = '',
      standalone = true;

  final String apiBase, campaignId, token;
  final bool standalone;

  @override
  State<MapEditorScreen> createState() => _MapEditorScreenState();
}

class _MapEditorScreenState extends State<MapEditorScreen> {
  final _client = http.Client();
  final _nameController = TextEditingController();
  final GlobalKey _mapCanvasKey = GlobalKey();
  List<MapEditorProject> _projects = [];
  List<MapEditorAsset> _assets = [];
  List<MapBuiltinAssetDefinition> _assetRegistry = [];
  MapEditorProject? _project;
  String? _selectedElementId;
  String? _erasePreviewElementId;
  String? _erasePreviewRoadId;
  Offset? _toolPreviewLocalPosition;
  String? _error;
  String _saveState = 'Salvo';
  bool _loading = true;
  bool _saving = false;
  bool _saveQueued = false;
  bool _exitWhenSaved = false;
  bool _limitNoticeShown = false;
  String _activeTool = 'select';
  bool _uploading = false;
  bool _publishing = false;
  List<MapEditorPoint> _currentRoad = [];
  String _paletteMode = 'terrain';
  String _selectedTerrain = 'rpgTile039.png';
  String _selectedProp = 'kenney_tree_green.png';
  String? _lastPaintedCell;
  int _gridSize = 32;
  double _zoom = 1;
  Offset _pan = Offset.zero;
  String _viewMode = '2d';
  MapCamera? _camera3d;
  bool _panningWithMouse = false;
  Timer? _saveDebounce;
  final List<MapEditorProject> _undoStack = [];
  final List<MapEditorProject> _redoStack = [];
  MapEditorProject? _transactionBefore;
  bool _editTransactionActive = false;
  static const _historyLimit = 100;
  Timer? _draftDebounce;

  String get _editorApi =>
      '${widget.apiBase}/campaigns/${widget.campaignId}/map-editor';
  List<(String, String)> get _terrainBrushes => _assetRegistry
      .where((asset) => asset.category == 'terrain')
      .map((asset) => (asset.name, asset.id.substring('builtin:'.length)))
      .toList();
  List<(String, String)> get _propBrushes => _assetRegistry
      .where((asset) => asset.id.startsWith('builtin:props/'))
      .map((asset) => (asset.name, asset.id.substring('builtin:props/'.length)))
      .toList();

  MapBuiltinAssetDefinition _builtinAsset(String assetId) =>
      _assetRegistry.firstWhere((asset) => asset.id == assetId);

  Map<String, String> get _authHeaders => widget.standalone
      ? const {}
      : {'Authorization': 'Bearer ${widget.token}'};

  static const _localProjectsKey = 'rpgdaglr.map-editor.local-projects';
  static const _draftKeyPrefix = 'rpgdaglr.map-editor.recovery';

  @override
  void initState() {
    super.initState();
    if (widget.standalone) _activeTool = 'tile';
    _loadProjects();
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    _draftDebounce?.cancel();
    final project = _project;
    if (project != null && _saveState != 'Salvo') {
      unawaited(_persistRecoveryDraft(project));
    }
    _client.close();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadProjects() async {
    try {
      _assetRegistry = await loadMapBuiltinAssetRegistry();
      if (widget.standalone) {
        await _loadLocalProjects();
        return;
      }
      final responses = await Future.wait([
        _client.get(Uri.parse('$_editorApi/projects'), headers: _authHeaders),
        _client.get(Uri.parse('$_editorApi/assets'), headers: _authHeaders),
      ]);
      if (responses.any((response) => response.statusCode != 200)) {
        throw Exception(
          'A API respondeu ${responses.firstWhere((r) => r.statusCode != 200).statusCode}.',
        );
      }
      final projects = (jsonDecode(responses[0].body) as List)
          .map(
            (item) => MapEditorProject.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
      final assets = (jsonDecode(responses[1].body) as List)
          .map(
            (item) =>
                MapEditorAsset.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _projects = projects;
        _assets = assets;
        _project = projects.isEmpty
            ? MapEditorProject(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                name: 'Mapa sem título',
                elements: const [],
                roads: const [],
              )
            : projects.first;
        _nameController.text = _project!.name;
        _loading = false;
        _error = null;
        _saveState = projects.isEmpty ? 'Não salvo' : 'Salvo';
      });
      if (projects.isNotEmpty) await _offerRecoveryDraft(_project!);
      if (projects.isEmpty) await _saveProject(quiet: true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _loadLocalProjects() async {
    final preferences = await SharedPreferences.getInstance();
    final savedProjects = preferences.getString(_localProjectsKey);
    final projects = savedProjects == null
        ? <MapEditorProject>[]
        : (jsonDecode(savedProjects) as List)
              .map(
                (item) => MapEditorProject.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ),
              )
              .toList();
    final project = projects.isEmpty
        ? MapEditorProject(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            name: 'Mapa sem título',
            elements: const [],
            roads: const [],
          )
        : projects.first;
    if (!mounted) return;
    setState(() {
      _projects = projects;
      _assets = _embeddedAssets(projects);
      _project = project;
      _nameController.text = project.name;
      _loading = false;
      _error = null;
      _saveState = projects.isEmpty ? 'Não salvo' : 'Salvo';
    });
    if (projects.isNotEmpty) await _offerRecoveryDraft(project);
    if (projects.isEmpty) await _saveProject(quiet: true);
  }

  List<MapEditorAsset> _embeddedAssets(List<MapEditorProject> projects) {
    final ids = <String>{};
    for (final project in projects) {
      if (project.backgroundAssetId?.startsWith('data:image/') == true) {
        ids.add(project.backgroundAssetId!);
      }
      for (final element in project.elements) {
        if (element.assetId?.startsWith('data:image/') == true) {
          ids.add(element.assetId!);
        }
      }
    }
    return ids.map((id) {
      final header = id.substring(0, id.indexOf(';'));
      final extension = switch (header) {
        'data:image/jpeg' => '.jpg',
        'data:image/webp' => '.webp',
        'data:image/gif' => '.gif',
        _ => '.png',
      };
      final encodedLength = id.length - id.indexOf(',') - 1;
      return MapEditorAsset(
        id: id,
        name: 'Imagem local',
        extension: extension,
        sizeBytes: (encodedLength * .75).round(),
      );
    }).toList();
  }

  Future<void> _selectProject(String id) async {
    try {
      if (_saveState != 'Salvo') {
        await _saveProject();
        if (_saveState != 'Salvo') return;
      }
      if (widget.standalone) {
        final project = _projects.firstWhere((item) => item.id == id);
        setState(() {
          _project = project;
          _nameController.text = project.name;
          _selectedElementId = null;
          _error = null;
          _clearHistory();
        });
        unawaited(_offerRecoveryDraft(project));
        return;
      }
      final response = await _client.get(
        Uri.parse('$_editorApi/projects/$id'),
        headers: _authHeaders,
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400)
        throw Exception(body['error'] ?? 'Não consegui abrir esse mapa.');
      final project = MapEditorProject.fromJson(body);
      if (!mounted) return;
      setState(() {
        _project = project;
        _nameController.text = project.name;
        _selectedElementId = null;
        _error = null;
        _clearHistory();
      });
      unawaited(_offerRecoveryDraft(project));
    } catch (error) {
      if (mounted)
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
    }
  }

  void _changeProject(MapEditorProject project) {
    final previous = _project;
    if (previous != null && !identical(previous, project)) {
      if (_editTransactionActive) {
        _transactionBefore ??= previous;
      } else {
        _pushUndo(previous);
      }
      _redoStack.clear();
    }
    setState(() {
      _project = project;
      _saveState = 'Salvando…';
    });
    _scheduleProjectSave();
    _scheduleRecoveryDraft(project);
  }

  void _scheduleProjectSave() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(
      const Duration(milliseconds: 700),
      () => _saveProject(quiet: true),
    );
  }

  String _recoveryDraftKey(String projectId) =>
      '$_draftKeyPrefix.${widget.standalone ? 'local' : widget.campaignId}.$projectId';

  void _scheduleRecoveryDraft(MapEditorProject project) {
    _draftDebounce?.cancel();
    _draftDebounce = Timer(
      const Duration(milliseconds: 150),
      () => unawaited(_persistRecoveryDraft(project)),
    );
  }

  Future<void> _persistRecoveryDraft(MapEditorProject project) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        _recoveryDraftKey(project.id),
        jsonEncode({
          'savedAt': DateTime.now().toUtc().toIso8601String(),
          'project': project.toJson(),
        }),
      );
    } catch (_) {
      // Recovery is best-effort; normal save/export remains the source of truth.
    }
  }

  Future<void> _clearRecoveryDraft(String projectId) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(_recoveryDraftKey(projectId));
    } catch (_) {
      // A stale recovery draft is safer than interrupting a successful save.
    }
  }

  Future<void> _offerRecoveryDraft(MapEditorProject project) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final key = _recoveryDraftKey(project.id);
      final encodedDraft = preferences.getString(key);
      if (encodedDraft == null || !mounted) return;
      final envelope = jsonDecode(encodedDraft);
      if (envelope is! Map ||
          envelope['project'] is! Map ||
          envelope['savedAt'] is! String) {
        await preferences.remove(key);
        return;
      }
      final savedAt = DateTime.tryParse(envelope['savedAt'] as String);
      if (savedAt == null ||
          DateTime.now().toUtc().difference(savedAt.toUtc()).inDays > 7) {
        await preferences.remove(key);
        return;
      }
      final recovered = MapEditorProject.fromJson(
        Map<String, dynamic>.from(envelope['project'] as Map),
      );
      if (jsonEncode(recovered.toJson()) == jsonEncode(project.toJson())) {
        await preferences.remove(key);
        return;
      }
      final restore = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Rascunho recuperável'),
          content: Text(
            'Há alterações locais recentes para “${project.name}”. '
            'Deseja recuperar o rascunho?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Descartar rascunho'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Recuperar'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (restore == true) {
        setState(() {
          _project = recovered;
          _nameController.text = recovered.name;
          _selectedElementId = null;
          _saveState = 'Não salvo';
          _clearHistory();
        });
        _scheduleProjectSave();
      } else if (restore == false) {
        await preferences.remove(key);
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error =
              'Não consegui recuperar o rascunho: '
              '${error.toString().replaceFirst('Exception: ', '')}',
        );
      }
    }
  }

  void _pushUndo(MapEditorProject project) {
    _undoStack.add(project);
    if (_undoStack.length > _historyLimit) _undoStack.removeAt(0);
  }

  void _clearHistory() {
    _undoStack.clear();
    _redoStack.clear();
    _transactionBefore = null;
    _editTransactionActive = false;
  }

  void _beginEditTransaction() {
    if (_editTransactionActive) return;
    _editTransactionActive = true;
    _transactionBefore = null;
  }

  void _commitEditTransaction() {
    if (!_editTransactionActive) return;
    _editTransactionActive = false;
    final before = _transactionBefore;
    _transactionBefore = null;
    if (before != null) _pushUndo(before);
  }

  void _undo() {
    if (_undoStack.isEmpty || _project == null) return;
    _commitEditTransaction();
    final previous = _undoStack.removeLast();
    _redoStack.add(_project!);
    setState(() {
      _project = previous;
      _nameController.text = previous.name;
      _selectedElementId = null;
      _saveState = 'Salvando…';
    });
    _scheduleProjectSave();
    _scheduleRecoveryDraft(previous);
  }

  void _redo() {
    if (_redoStack.isEmpty || _project == null) return;
    _commitEditTransaction();
    final next = _redoStack.removeLast();
    _pushUndo(_project!);
    setState(() {
      _project = next;
      _nameController.text = next.name;
      _selectedElementId = null;
      _saveState = 'Salvando…';
    });
    _scheduleProjectSave();
    _scheduleRecoveryDraft(next);
  }

  Future<void> _saveProject({bool quiet = false}) async {
    final project = _project;
    if (project == null) return;
    if (_saving) {
      _saveQueued = true;
      return;
    }
    _saving = true;
    var saveSucceeded = false;
    if (mounted) setState(() => _saveState = 'Salvando…');
    try {
      late final MapEditorProject saved;
      if (widget.standalone) {
        final preferences = await SharedPreferences.getInstance();
        final projects = [
          project,
          ..._projects.where((item) => item.id != project.id),
        ];
        final stored = await preferences.setString(
          _localProjectsKey,
          jsonEncode(projects.map((item) => item.toJson()).toList()),
        );
        if (!stored) {
          throw Exception(
            'Não foi possível salvar no navegador. Exporte o mapa como JSON para manter uma cópia.',
          );
        }
        saved = project;
      } else {
        final response = await _client.post(
          Uri.parse('$_editorApi/projects'),
          headers: {..._authHeaders, 'Content-Type': 'application/json'},
          body: jsonEncode(project.toJson()),
        );
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        if (response.statusCode >= 400) {
          throw Exception(body['error'] ?? 'Falha ao salvar o mapa.');
        }
        saved = MapEditorProject.fromJson(body);
      }
      if (!mounted) return;
      saveSucceeded = true;
      final isCurrentProject = identical(_project, project);
      setState(() {
        if (isCurrentProject) _project = saved;
        _projects = [saved, ..._projects.where((item) => item.id != saved.id)];
        if (widget.standalone) _assets = _embeddedAssets(_projects);
        _saveState = isCurrentProject ? 'Salvo' : 'Salvando…';
        _error = null;
      });
      if (isCurrentProject) unawaited(_clearRecoveryDraft(project.id));
      if (isCurrentProject) _popAfterSuccessfulSave();
    } catch (error) {
      if (mounted) {
        setState(() {
          _saveState = 'Não salvo';
          _error = error.toString().replaceFirst('Exception: ', '');
        });
        if (!quiet) _showMessage(_error!);
      }
    } finally {
      _saving = false;
      final shouldSaveLatest =
          _saveQueued || (saveSucceeded && !identical(_project, project));
      _saveQueued = false;
      if (shouldSaveLatest && mounted) {
        unawaited(_saveProject(quiet: true));
      }
    }
  }

  Future<void> _saveBeforeExit() async {
    if (_project == null) return;
    _exitWhenSaved = true;
    await _saveProject();
    _popAfterSuccessfulSave();
  }

  void _popAfterSuccessfulSave() {
    if (!_exitWhenSaved ||
        !mounted ||
        _saveState != 'Salvo' ||
        !Navigator.canPop(context)) {
      return;
    }
    _exitWhenSaved = false;
    Navigator.pop(context);
  }

  bool get _isEditingText {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    return focusContext?.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  void _cancelCurrentTool() {
    setState(() {
      _currentRoad = [];
      _activeTool = 'select';
      _limitNoticeShown = false;
    });
    _commitEditTransaction();
  }

  KeyEventResult _handleEditorKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || _isEditingText) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    final command = keyboard.isControlPressed || keyboard.isMetaPressed;
    if (command && key == LogicalKeyboardKey.keyZ) {
      (keyboard.isShiftPressed ? _redo : _undo)();
      return KeyEventResult.handled;
    }
    if (command && key == LogicalKeyboardKey.keyY) {
      _redo();
      return KeyEventResult.handled;
    }
    final tool = switch (key) {
      LogicalKeyboardKey.keyV => 'select',
      LogicalKeyboardKey.keyB => 'tile',
      LogicalKeyboardKey.keyP => 'prop',
      LogicalKeyboardKey.keyE => 'erase',
      LogicalKeyboardKey.keyH => 'pan',
      LogicalKeyboardKey.keyR => 'room',
      LogicalKeyboardKey.keyW => 'wall',
      LogicalKeyboardKey.keyD => 'road',
      _ => null,
    };
    if (tool != null) {
      _selectTool(tool);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      _cancelCurrentTool();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete ||
        key == LogicalKeyboardKey.backspace) {
      _deleteSelected();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _newProject() async {
    if (_saveState != 'Salvo') {
      await _saveProject();
      if (_saveState != 'Salvo') return;
    }
    final project = MapEditorProject(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: 'Novo mapa',
      elements: const [],
      roads: const [],
    );
    setState(() {
      _project = project;
      _nameController.text = project.name;
      _selectedElementId = null;
      _clearHistory();
    });
    await _saveProject();
  }

  Future<void> _importProject() async {
    try {
      if (_saveState != 'Salvo') {
        await _saveProject();
        if (_saveState != 'Salvo') return;
      }
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (file == null) return;
      final decoded = jsonDecode(utf8.decode(await file.readAsBytes()));
      if (decoded is! Map)
        throw Exception('O arquivo não contém um mapa válido.');
      final imported = MapEditorProject.fromJson(
        Map<String, dynamic>.from(decoded),
      );
      final project = MapEditorProject(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: imported.name,
        backgroundAssetId: imported.backgroundAssetId,
        worldWidth: imported.worldWidth,
        worldHeight: imported.worldHeight,
        elements: imported.elements,
        roads: imported.roads,
        fogEnabled: imported.fogEnabled,
        fogOpacity: imported.fogOpacity,
        visionRadius: imported.visionRadius,
      );
      if (!mounted) return;
      setState(() {
        _project = project;
        _nameController.text = project.name;
        _selectedElementId = null;
        _clearHistory();
      });
      await _saveProject();
    } catch (error) {
      _showMessage(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _exportProject() async {
    final project = _project;
    if (project == null) return;
    try {
      final fileName =
          '${project.name.trim().replaceAll(RegExp(r'[^\w-]+'), '_')}.json';
      final saved = await FilePicker.saveFile(
        fileName: fileName == '.json' ? 'mapa.json' : fileName,
        bytes: Uint8List.fromList(
          utf8.encode(JsonEncoder.withIndent('  ').convert(project.toJson())),
        ),
        mimeType: 'application/json',
      );
      if (saved != null) _showMessage('Cópia JSON exportada.');
    } catch (error) {
      _showMessage(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<MapEditorAsset?> _uploadAsset() async {
    if (_uploading) return null;
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'gif'],
    );
    if (file == null) return null;
    final length = await file.length();
    if (length == null || length == 0) throw Exception('O arquivo está vazio.');
    final maxBytes = widget.standalone ? 1024 * 1024 : 20 * 1024 * 1024;
    if (length > maxBytes) {
      throw Exception(
        widget.standalone
            ? 'No editor local, cada imagem pode ter até 1 MB para caber no armazenamento do navegador.'
            : 'Cada asset pode ter até 20 MB.',
      );
    }
    final bytes = await file.readAsBytes();
    if (!mounted) return null;
    setState(() => _uploading = true);
    try {
      if (widget.standalone) {
        final extension = file.name.split('.').last.toLowerCase();
        final mimeType = switch (extension) {
          'jpg' || 'jpeg' => 'image/jpeg',
          'webp' => 'image/webp',
          'gif' => 'image/gif',
          _ => 'image/png',
        };
        final dataUri = 'data:$mimeType;base64,${base64Encode(bytes)}';
        final asset = MapEditorAsset(
          id: dataUri,
          name: file.name,
          extension: '.$extension',
          sizeBytes: length,
        );
        setState(
          () => _assets = [
            asset,
            ..._assets.where((item) => item.id != asset.id),
          ],
        );
        return asset;
      }
      final request =
          http.MultipartRequest('POST', Uri.parse('$_editorApi/assets'))
            ..headers.addAll(_authHeaders)
            ..files.add(
              http.MultipartFile.fromBytes('file', bytes, filename: file.name),
            );
      final response = await http.Response.fromStream(
        await request.send().timeout(const Duration(minutes: 2)),
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400)
        throw Exception(body['error'] ?? 'Falha ao enviar o asset.');
      final asset = MapEditorAsset.fromJson(body);
      if (mounted)
        setState(
          () => _assets = [
            asset,
            ..._assets.where((item) => item.id != asset.id),
          ],
        );
      return asset;
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _setBackground() async {
    try {
      final asset = await _uploadAsset();
      if (asset == null || _project == null) return;
      _changeProject(_project!.copyWith(backgroundAssetId: asset.id));
    } catch (error) {
      _showMessage(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _addUploadedAsset() async {
    try {
      final asset = await _uploadAsset();
      if (asset == null || _project == null) return;
      _addElement('asset', asset.name, assetId: asset.id);
    } catch (error) {
      _showMessage(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _addFurniture() async {
    const options = <(String, IconData)>[
      ('Mesa', Icons.table_restaurant_outlined),
      ('Cadeira', Icons.chair_outlined),
      ('Cama', Icons.bed_outlined),
      ('Estante', Icons.inventory_2_outlined),
      ('Baú', Icons.all_inbox_outlined),
    ];
    final name = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _editorPanel,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('Adicionar móvel')),
            ...options.map(
              (option) => ListTile(
                leading: Icon(option.$2, color: _editorAccent),
                title: Text(option.$1),
                onTap: () => Navigator.pop(context, option.$1),
              ),
            ),
          ],
        ),
      ),
    );
    if (name != null) _addElement('furniture', name);
  }

  Future<void> _configureFog() async {
    final project = _project;
    if (project == null) return;
    var enabled = project.fogEnabled;
    var opacity = project.fogOpacity;
    var radius = project.visionRadius;
    final result = await showDialog<(bool, double, double)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: _editorPanel,
          title: const Text('Fog of war'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ativar névoa'),
                value: enabled,
                onChanged: (value) => setDialogState(() => enabled = value),
              ),
              const SizedBox(height: 8),
              Text('Opacidade ${(opacity * 100).round()}%'),
              Slider(
                value: opacity,
                min: .2,
                max: .95,
                activeColor: _editorAccent,
                onChanged: (value) => setDialogState(() => opacity = value),
              ),
              Text('Alcance de visão ${(radius * 100).round()}% do mapa'),
              Slider(
                value: radius,
                min: .05,
                max: .5,
                activeColor: _editorAccent,
                onChanged: (value) => setDialogState(() => radius = value),
              ),
              const Text(
                'A área visível acompanha a posição dos tokens durante a sessão.',
                style: TextStyle(color: Colors.white54, fontSize: 11),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, (enabled, opacity, radius)),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) {
      _changeProject(
        project.copyWith(
          fogEnabled: result.$1,
          fogOpacity: result.$2,
          visionRadius: result.$3,
        ),
      );
    }
  }

  Future<void> _chooseExistingAsset() async {
    if (_assets.isEmpty) {
      _showMessage('Envie uma imagem ou GIF primeiro.');
      return;
    }
    final asset = await showModalBottomSheet<MapEditorAsset>(
      context: context,
      backgroundColor: _editorPanel,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Assets enviados',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            ..._assets.map(
              (item) => ListTile(
                leading: const Icon(Icons.image_outlined, color: _editorAccent),
                title: Text(item.name),
                subtitle: Text(
                  '${item.extension} · ${(item.sizeBytes / 1024).ceil()} KB',
                ),
                onTap: () => Navigator.pop(context, item),
              ),
            ),
          ],
        ),
      ),
    );
    if (asset != null) _addElement('asset', asset.name, assetId: asset.id);
  }

  void _addElement(String kind, String name, {String? assetId}) {
    final project = _project;
    if (project == null) return;
    if (project.elements.length >= MapEditorProject.maxElements) {
      _showMapLimit('O mapa já tem o limite de 500 objetos.');
      return;
    }
    final element = MapEditorElement(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      kind: kind,
      name: name,
      assetId: assetId,
      x: project.worldWidth / 2,
      y: project.worldHeight / 2,
      scale: 1,
      isOpen: false,
      isOn: kind == 'light',
    );
    _selectedElementId = element.id;
    _activeTool = 'select';
    _changeProject(project.copyWith(elements: [...project.elements, element]));
  }

  void _updateElement(MapEditorElement element) {
    final project = _project;
    if (project == null) return;
    _changeProject(
      project.copyWith(
        elements: project.elements
            .map((item) => item.id == element.id ? element : item)
            .toList(),
      ),
    );
  }

  void _deleteSelected() {
    final project = _project;
    final selected = _selectedElementId;
    if (project == null || selected == null) return;
    _changeProject(
      project.copyWith(
        elements: project.elements
            .where((item) => item.id != selected)
            .toList(),
      ),
    );
    setState(() => _selectedElementId = null);
  }

  MapEditorPoint _worldPointFromLocal(Offset local, Size size) {
    final world = _project!.coordinateTransform(size).canvasToWorld(local);
    return MapEditorPoint(world.dx, world.dy);
  }

  Offset _canvasLocalFromGlobal(Offset global) {
    final renderObject = _mapCanvasKey.currentContext?.findRenderObject();
    return renderObject is RenderBox
        ? renderObject.globalToLocal(global)
        : global;
  }

  void _startRoad(Offset global, Size size) {
    if (_activeTool == 'select') return;
    final local = _canvasLocalFromGlobal(global);
    setState(() => _currentRoad = [_worldPointFromLocal(local, size)]);
  }

  void _extendRoad(Offset global, Size size) {
    if (_activeTool == 'select' || _currentRoad.isEmpty) return;
    if (_currentRoad.length >= MapEditorProject.maxPointsPerRoad) {
      _showMapLimit('Um traço pode ter no máximo 5.000 pontos.');
      return;
    }
    final local = _canvasLocalFromGlobal(global);
    final point = _worldPointFromLocal(local, size);
    final last = _currentRoad.last;
    final project = _project!;
    if ((last.x - point.x).abs() / project.worldWidth +
            (last.y - point.y).abs() / project.worldHeight <
        .004) {
      return;
    }
    setState(() => _currentRoad = [..._currentRoad, point]);
  }

  void _finishRoad() {
    if (_currentRoad.length < 2 || _project == null) {
      setState(() => _currentRoad = []);
      return;
    }
    if (_project!.roads.length >= MapEditorProject.maxRoads) {
      _showMapLimit('O mapa pode ter no máximo 300 traços.');
      setState(() => _currentRoad = []);
      return;
    }
    if (_activeTool == 'room' &&
        ((_currentRoad.first.x - _currentRoad.last.x).abs() < .01 ||
            (_currentRoad.first.y - _currentRoad.last.y).abs() < .01)) {
      setState(() => _currentRoad = []);
      return;
    }
    final points = _activeTool == 'room'
        ? [
            _currentRoad.first,
            MapEditorPoint(_currentRoad.last.x, _currentRoad.first.y),
            _currentRoad.last,
            MapEditorPoint(_currentRoad.first.x, _currentRoad.last.y),
            _currentRoad.first,
          ]
        : _currentRoad;
    final road = MapEditorRoad(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      points: points,
      width: _activeTool == 'room'
          ? .008
          : (_activeTool == 'wall' ? .012 : .018),
      color: _activeTool == 'road' ? '#76664F' : '#343434',
      type: switch (_activeTool) {
        'room' => 'room',
        'wall' => 'wall',
        'road' => 'road',
        _ => 'freehand',
      },
    );
    setState(() {
      _currentRoad = [];
      _activeTool = 'select';
    });
    _changeProject(_project!.copyWith(roads: [..._project!.roads, road]));
  }

  void _selectTool(String tool) {
    setState(() {
      _activeTool = tool;
      if (tool == 'tile') _paletteMode = 'terrain';
      if (tool == 'prop') _paletteMode = 'props';
      _currentRoad = [];
    });
  }

  void _selectTerrain(String assetName) {
    setState(() {
      _selectedTerrain = assetName;
      _activeTool = 'tile';
      _paletteMode = 'terrain';
      _currentRoad = [];
      _lastPaintedCell = null;
    });
  }

  void _selectProp(String assetName) {
    setState(() {
      _selectedProp = assetName;
      _activeTool = 'prop';
      _paletteMode = 'props';
      _currentRoad = [];
    });
  }

  void _placePropAt(Offset global, Size size) {
    _placePropAtLocal(_canvasLocalFromGlobal(global), size);
  }

  void _placePropAtLocal(Offset local, Size size) {
    final project = _project;
    if (project == null || _propBrushes.isEmpty) return;
    if (project.elements.length >= MapEditorProject.maxElements) {
      _showMapLimit('O mapa já tem o limite de 500 objetos.');
      return;
    }
    final worldPoint = project.coordinateTransform(size).canvasToWorld(local);
    final asset = _builtinAsset('builtin:props/$_selectedProp');
    final element = MapEditorElement(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      kind: 'asset',
      name: asset.name,
      assetId: asset.id,
      x: worldPoint.dx,
      y: worldPoint.dy,
      scale: asset.defaultScale,
    );
    _selectedElementId = null;
    _changeProject(project.copyWith(elements: [...project.elements, element]));
  }

  void _paintTerrainAt(Offset global, Size size) {
    _paintTerrainAtLocal(_canvasLocalFromGlobal(global), size);
  }

  void _paintTerrainAtLocal(Offset local, Size size) {
    final project = _project;
    if (project == null) return;
    final cellX = (local.dx.clamp(0, size.width - 1) / _gridSize).floor();
    final cellY = (local.dy.clamp(0, size.height - 1) / _gridSize).floor();
    final cellKey = '$cellX:$cellY';
    if (_lastPaintedCell == cellKey) return;
    _lastPaintedCell = cellKey;

    final transform = project.coordinateTransform(size);
    final cellCenter = transform.canvasToWorld(
      Offset((cellX + .5) * _gridSize, (cellY + .5) * _gridSize),
    );
    final centerX = cellCenter.dx;
    final centerY = cellCenter.dy;
    final existingIndex = project.elements.indexWhere((element) {
      if (element.kind != 'tile') return false;
      final tileCanvasPoint = transform.worldToCanvas(
        Offset(element.x, element.y),
      );
      return (tileCanvasPoint.dx - (cellX + .5) * _gridSize).abs() <
              _gridSize / 2 &&
          (tileCanvasPoint.dy - (cellY + .5) * _gridSize).abs() < _gridSize / 2;
    });
    if (existingIndex < 0 &&
        project.elements.length >= MapEditorProject.maxElements) {
      _showMapLimit('O mapa já tem o limite de 500 objetos.');
      return;
    }
    final oldTile = existingIndex < 0 ? null : project.elements[existingIndex];
    final asset = _builtinAsset('builtin:$_selectedTerrain');
    final tile = MapEditorElement(
      id: oldTile?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      kind: 'tile',
      name: asset.name,
      assetId: asset.id,
      x: centerX,
      y: centerY,
      scale: _gridSize / 64,
    );
    final elements = [...project.elements];
    if (existingIndex < 0) {
      elements.add(tile);
    } else {
      elements[existingIndex] = tile;
    }
    _selectedElementId = null;
    _changeProject(project.copyWith(elements: elements));
  }

  Future<void> _addLabel() async {
    final controller = TextEditingController(text: 'Novo rótulo');
    final label = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _editorPanel,
        title: const Text('Adicionar rótulo'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 48,
          decoration: const InputDecoration(
            hintText: 'Ex.: Entrada da caverna',
          ),
          onSubmitted: (value) => Navigator.pop(context, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (label != null && label.trim().isNotEmpty)
      _addElement('label', label.trim());
  }

  Future<void> _publish() async {
    final project = _project;
    if (project == null || _publishing) return;
    setState(() => _publishing = true);
    try {
      await _saveProject(quiet: true);
      final response = await _client.post(
        Uri.parse('$_editorApi/projects/${project.id}/publish'),
        headers: _authHeaders,
      );
      final body = jsonDecode(response.body);
      if (response.statusCode >= 400) {
        final message = body is Map ? body['error'] : null;
        throw Exception(message ?? 'Não consegui publicar o mapa.');
      }
      if (mounted) _showMessage('Mapa publicado na sessão.');
    } catch (error) {
      if (mounted)
        _showMessage(error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _showMapLimit(String message) {
    if (_limitNoticeShown) return;
    _limitNoticeShown = true;
    _showMessage('$message O conteúdo salvo permanece intacto.');
  }

  String _assetUrl(String id) =>
      id.startsWith('data:image/') ? id : '$_editorApi/assets/$id';

  Widget _assetImage(
    String id, {
    required BoxFit fit,
    required ImageErrorWidgetBuilder errorBuilder,
  }) {
    if (id.startsWith('builtin:')) {
      final assetName = id.substring('builtin:'.length);
      final assetPath = assetName.startsWith('props/')
          ? 'assets/map_props/${assetName.substring('props/'.length)}'
          : 'assets/map_tiles/$assetName';
      return Image.asset(
        assetPath,
        fit: fit,
        errorBuilder: errorBuilder,
        filterQuality: FilterQuality.none,
      );
    }
    if (id.startsWith('data:image/')) {
      return Image.memory(
        base64Decode(id.substring(id.indexOf(',') + 1)),
        fit: fit,
        errorBuilder: errorBuilder,
        filterQuality: FilterQuality.none,
      );
    }
    return Image.network(
      _assetUrl(id),
      headers: _authHeaders,
      fit: fit,
      errorBuilder: errorBuilder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final project = _project;
    final mobile = MediaQuery.sizeOf(context).width < 600;
    return Focus(
      autofocus: true,
      onKeyEvent: _handleEditorKeyEvent,
      child: PopScope<Object?>(
        canPop: project == null || _saveState == 'Salvo',
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && project != null) unawaited(_saveBeforeExit());
        },
        child: Scaffold(
          backgroundColor: const Color(0xFF090B12),
          appBar: AppBar(
            backgroundColor: const Color(0xFF070A11),
            title: Text(
              widget.standalone ? 'Editor de mapa local' : 'Criador de mapas',
            ),
            actions: mobile
                ? [
                    IconButton(
                      onPressed: _saving ? null : _saveProject,
                      tooltip: 'Salvar mapa · $_saveState',
                      icon: const Icon(Icons.save_outlined),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Mais ações do mapa',
                      onSelected: (action) {
                        switch (action) {
                          case 'undo':
                            _undo();
                          case 'redo':
                            _redo();
                          case 'new':
                            _newProject();
                          case 'import':
                            _importProject();
                          case 'export':
                            _exportProject();
                          case 'publish':
                            _publish();
                        }
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: 'undo',
                          enabled: _undoStack.isNotEmpty,
                          child: const Row(
                            children: [
                              Icon(Icons.undo),
                              SizedBox(width: 12),
                              Text('Desfazer'),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'redo',
                          enabled: _redoStack.isNotEmpty,
                          child: const Row(
                            children: [
                              Icon(Icons.redo),
                              SizedBox(width: 12),
                              Text('Refazer'),
                            ],
                          ),
                        ),
                        if (project != null)
                          const PopupMenuItem(
                            value: 'new',
                            child: Row(
                              children: [
                                Icon(Icons.add_box_outlined),
                                SizedBox(width: 12),
                                Text('Novo mapa'),
                              ],
                            ),
                          ),
                        const PopupMenuItem(
                          value: 'import',
                          child: Row(
                            children: [
                              Icon(Icons.file_open_outlined),
                              SizedBox(width: 12),
                              Text('Importar mapa'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'export',
                          child: Row(
                            children: [
                              Icon(Icons.file_download_outlined),
                              SizedBox(width: 12),
                              Text('Exportar mapa'),
                            ],
                          ),
                        ),
                        if (!widget.standalone)
                          const PopupMenuItem(
                            value: 'publish',
                            child: Row(
                              children: [
                                Icon(Icons.publish),
                                SizedBox(width: 12),
                                Text('Usar na sessão'),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ]
                : [
                    IconButton(
                      onPressed: _undoStack.isEmpty ? null : _undo,
                      tooltip: 'Desfazer',
                      icon: const Icon(Icons.undo),
                    ),
                    IconButton(
                      onPressed: _redoStack.isEmpty ? null : _redo,
                      tooltip: 'Refazer',
                      icon: const Icon(Icons.redo),
                    ),
                    if (project != null)
                      IconButton(
                        onPressed: _newProject,
                        tooltip: 'Novo mapa',
                        icon: const Icon(Icons.add_box_outlined),
                      ),
                    IconButton(
                      onPressed: _importProject,
                      tooltip: 'Importar mapa JSON',
                      icon: const Icon(Icons.file_open_outlined),
                    ),
                    IconButton(
                      onPressed: _exportProject,
                      tooltip: 'Exportar mapa JSON',
                      icon: const Icon(Icons.file_download_outlined),
                    ),
                    TextButton.icon(
                      onPressed: _saving ? null : _saveProject,
                      icon: const Icon(Icons.save_outlined),
                      label: Text(_saveState),
                    ),
                    if (!widget.standalone)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: FilledButton.icon(
                          onPressed: _publishing ? null : _publish,
                          icon: const Icon(Icons.publish, size: 17),
                          label: Text(
                            _publishing ? 'Publicando…' : 'Usar na sessão',
                          ),
                        ),
                      ),
                  ],
          ),
          body: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: _editorAccent),
                )
              : project == null
              ? Center(child: Text(_error ?? 'Não consegui abrir os mapas.'))
              : Column(
                  children: [
                    _projectPicker(),
                    _toolBar(),
                    _terrainPalette(),
                    if (_error != null)
                      Container(
                        width: double.infinity,
                        color: const Color(0xFF492C25),
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          _error!,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final mapHeight = constraints.maxHeight;
                            return Row(
                              children: [
                                Expanded(child: _mapCanvas(mapHeight)),
                                if (constraints.maxWidth > 850 &&
                                    _selectedElementId != null) ...[
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 220,
                                    child: _propertiesPanel(),
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                    if (_selectedElementId != null) _mobilePropertiesBar(),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _projectPicker() {
    final project = _project!;
    final mobile = MediaQuery.sizeOf(context).width < 600;
    final nameField = TextField(
      controller: _nameController,
      style: const TextStyle(fontSize: 12),
      decoration: const InputDecoration(
        isDense: true,
        labelText: 'Nome do mapa',
      ),
      onChanged: (name) => _changeProject(project.copyWith(name: name)),
    );
    if (mobile) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
        child: Row(
          children: [
            const Icon(Icons.map_outlined, size: 17, color: _editorAccent),
            const SizedBox(width: 8),
            Expanded(child: nameField),
            if (_projects.isNotEmpty)
              PopupMenuButton<String>(
                tooltip: 'Abrir outro mapa',
                icon: const Icon(Icons.folder_open_outlined),
                onSelected: _selectProject,
                itemBuilder: (context) => _projects
                    .map(
                      (item) => PopupMenuItem(
                        value: item.id,
                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
              ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Row(
        children: [
          const Icon(Icons.map_outlined, size: 17, color: _editorAccent),
          const SizedBox(width: 8),
          SizedBox(width: 260, child: nameField),
          const Spacer(),
          if (_projects.isNotEmpty)
            DropdownButton<String>(
              value: _projects.any((item) => item.id == project.id)
                  ? project.id
                  : null,
              hint: const Text('Abrir mapa'),
              items: _projects
                  .map(
                    (item) => DropdownMenuItem(
                      value: item.id,
                      child: SizedBox(
                        width: 150,
                        child: Text(item.name, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (id) {
                if (id != null) _selectProject(id);
              },
            ),
        ],
      ),
    );
  }

  Widget _toolBar() => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: const BoxDecoration(
      color: Color(0xFF070A11),
      border: Border(
        bottom: BorderSide(color: _editorLine),
        top: BorderSide(color: _editorLine),
      ),
    ),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _modeButton(Icons.near_me_outlined, 'Selecionar', 'select'),
          _modeButton(Icons.brush_outlined, 'Pincel', 'tile'),
          _modeButton(Icons.widgets_outlined, 'Colocar', 'prop'),
          _modeButton(Icons.cleaning_services_outlined, 'Borracha', 'erase'),
          _modeButton(Icons.pan_tool_outlined, 'Mover mapa', 'pan'),
          _modeButton(Icons.crop_square, 'Sala', 'room'),
          _modeButton(Icons.show_chart, 'Parede', 'wall'),
          _modeButton(Icons.route_outlined, 'Estrada', 'road'),
          _toolButton(Icons.title, 'Rótulo', _addLabel),
          const SizedBox(width: 8),
          const SizedBox(
            height: 26,
            child: VerticalDivider(color: _editorLine),
          ),
          _moreToolsMenu(),
        ],
      ),
    ),
  );

  Widget _moreToolsMenu() => PopupMenuButton<String>(
    tooltip: 'Ferramentas avançadas',
    icon: const Icon(Icons.more_horiz, color: _editorAccent),
    onSelected: (action) {
      switch (action) {
        case 'background':
          unawaited(_setBackground());
        case 'upload':
          unawaited(_addUploadedAsset());
        case 'existing-asset':
          unawaited(_chooseExistingAsset());
        case 'building':
          _addElement('building', 'Construção');
        case 'door':
          _addElement('door', 'Porta');
        case 'light':
          _addElement('light', 'Luz');
        case 'furniture':
          unawaited(_addFurniture());
        case 'view':
          setState(() {
            _viewMode = _viewMode == '3d' ? '2d' : '3d';
            _selectedElementId = null;
          });
        case 'camera':
          setState(() => _camera3d = null);
        case 'fog':
          _changeProject(_project!.copyWith(fogEnabled: !_project!.fogEnabled));
        case 'fog-settings':
          unawaited(_configureFog());
        case 'grid':
          setState(
            () =>
                _gridSize = _gridSize == 32 ? 48 : (_gridSize == 48 ? 24 : 32),
          );
        case 'zoom':
          setState(() {
            _zoom = 1;
            _pan = Offset.zero;
          });
        case 'undo-road':
          _changeProject(
            _project!.copyWith(
              roads: _project!.roads.sublist(0, _project!.roads.length - 1),
            ),
          );
      }
    },
    itemBuilder: (context) => [
      const PopupMenuItem(enabled: false, child: Text('ASSETS E OBJETOS')),
      const PopupMenuItem(
        value: 'background',
        child: ListTile(
          dense: true,
          leading: Icon(Icons.image_outlined),
          title: Text('Imagem de fundo'),
        ),
      ),
      PopupMenuItem(
        value: 'upload',
        child: ListTile(
          dense: true,
          leading: const Icon(Icons.add_photo_alternate_outlined),
          title: Text(_uploading ? 'Enviando asset…' : 'Adicionar asset/GIF'),
        ),
      ),
      const PopupMenuItem(
        value: 'existing-asset',
        child: ListTile(
          dense: true,
          leading: Icon(Icons.collections_outlined),
          title: Text('Usar asset enviado'),
        ),
      ),
      const PopupMenuItem(
        value: 'building',
        child: ListTile(
          dense: true,
          leading: Icon(Icons.house_outlined),
          title: Text('Construção'),
        ),
      ),
      const PopupMenuItem(
        value: 'door',
        child: ListTile(
          dense: true,
          leading: Icon(Icons.door_front_door_outlined),
          title: Text('Porta'),
        ),
      ),
      const PopupMenuItem(
        value: 'light',
        child: ListTile(
          dense: true,
          leading: Icon(Icons.lightbulb_outline),
          title: Text('Luz dinâmica'),
        ),
      ),
      const PopupMenuItem(
        value: 'furniture',
        child: ListTile(
          dense: true,
          leading: Icon(Icons.chair_outlined),
          title: Text('Móveis'),
        ),
      ),
      const PopupMenuDivider(),
      PopupMenuItem(
        value: 'view',
        child: ListTile(
          dense: true,
          leading: Icon(
            _viewMode == '3d' ? Icons.map_outlined : Icons.view_in_ar,
          ),
          title: Text(_viewMode == '3d' ? 'Voltar ao 2D' : 'Ver em 3D'),
        ),
      ),
      if (_viewMode == '3d')
        const PopupMenuItem(
          value: 'camera',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.center_focus_strong_outlined),
            title: Text('Restaurar câmera 3D'),
          ),
        ),
      PopupMenuItem(
        value: 'fog',
        child: ListTile(
          dense: true,
          leading: const Icon(Icons.blur_on),
          title: Text(_project!.fogEnabled ? 'Desativar fog' : 'Ativar fog'),
        ),
      ),
      const PopupMenuItem(
        value: 'fog-settings',
        child: ListTile(
          dense: true,
          leading: Icon(Icons.tune),
          title: Text('Configurar fog of war'),
        ),
      ),
      PopupMenuItem(
        value: 'grid',
        child: ListTile(
          dense: true,
          leading: const Icon(Icons.grid_4x4),
          title: Text('Grade: ${_gridSize}px'),
        ),
      ),
      PopupMenuItem(
        value: 'zoom',
        child: ListTile(
          dense: true,
          leading: const Icon(Icons.center_focus_strong_outlined),
          title: Text('Centralizar · ${(_zoom * 100).round()}%'),
        ),
      ),
      if (_project!.roads.isNotEmpty)
        const PopupMenuItem(
          value: 'undo-road',
          child: ListTile(
            dense: true,
            leading: Icon(Icons.undo),
            title: Text('Desfazer último traço'),
          ),
        ),
    ],
  );

  Widget _terrainPalette() => Container(
    height: 88,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: const BoxDecoration(
      color: Color(0xFF0B0F18),
      border: Border(bottom: BorderSide(color: _editorLine)),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 170,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'BIBLIOTECA',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  _libraryTab('Terreno', 'terrain'),
                  const SizedBox(width: 5),
                  _libraryTab('Props', 'props'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(
          height: 54,
          child: VerticalDivider(color: _editorLine, width: 18),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                if (_paletteMode == 'props' && _propBrushes.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(left: 4),
                    child: Text(
                      'Nenhum prop ainda. Adicione PNGs em assets/map_props.',
                      style: TextStyle(color: Colors.white54, fontSize: 10),
                    ),
                  ),
                for (final brush
                    in _paletteMode == 'terrain'
                        ? _terrainBrushes
                        : _propBrushes)
                  _librarySwatch(
                    brush.$1,
                    brush.$2,
                    isProp: _paletteMode == 'props',
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _libraryTab(String label, String mode) {
    final selected = _paletteMode == mode;
    return InkWell(
      borderRadius: BorderRadius.circular(5),
      onTap: () => setState(() {
        _paletteMode = mode;
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: selected
              ? _editorAccent.withValues(alpha: .18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: selected
                ? _editorAccent.withValues(alpha: .7)
                : Colors.white12,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? _editorAccent : Colors.white60,
            fontSize: 9,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _librarySwatch(String name, String assetName, {required bool isProp}) {
    final selected = isProp
        ? _selectedProp == assetName
        : _selectedTerrain == assetName;
    final imagePath = isProp
        ? 'assets/map_props/$assetName'
        : 'assets/map_tiles/$assetName';
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          if (isProp) {
            _selectProp(assetName);
          } else {
            _selectTerrain(assetName);
          }
        },
        child: Container(
          width: 66,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF172331) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? _editorAccent : Colors.white12,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Image.asset(
                    imagePath,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.none,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.white60,
                  fontSize: 8,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolButton(IconData icon, String label, VoidCallback action) =>
      Padding(
        padding: const EdgeInsets.only(right: 6),
        child: OutlinedButton.icon(
          onPressed: _uploading ? null : action,
          icon: Icon(icon, size: 16),
          label: Text(label, style: const TextStyle(fontSize: 10)),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white70,
            side: const BorderSide(color: _editorLine),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          ),
        ),
      );

  String? _toolShortcut(String tool) => switch (tool) {
    'select' => 'V',
    'tile' => 'B',
    'prop' => 'P',
    'erase' => 'E',
    'pan' => 'H',
    'room' => 'R',
    'wall' => 'W',
    'road' => 'D',
    _ => null,
  };

  Widget _modeButton(IconData icon, String label, String tool) {
    final shortcut = _toolShortcut(tool);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Tooltip(
        message: shortcut == null ? label : '$label · $shortcut',
        child: OutlinedButton.icon(
          onPressed: () => _selectTool(tool),
          icon: Icon(icon, size: 16),
          label: Text(label, style: const TextStyle(fontSize: 10)),
          style: OutlinedButton.styleFrom(
            foregroundColor: _activeTool == tool
                ? const Color(0xFF071018)
                : Colors.white70,
            backgroundColor: _activeTool == tool
                ? _editorAccent
                : Colors.transparent,
            side: BorderSide(
              color: _activeTool == tool ? _editorAccent : _editorLine,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          ),
        ),
      ),
    );
  }

  void _onCanvasPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final factor = event.scrollDelta.dy > 0 ? .9 : 1.1;
    final nextZoom = (_zoom * factor).clamp(.4, 3.0).toDouble();
    final layoutPoint = (event.localPosition - _pan) / _zoom;
    setState(() {
      _zoom = nextZoom;
      _pan = event.localPosition - layoutPoint * nextZoom;
    });
  }

  void _onCanvasPointerDown(PointerDownEvent event) {
    if (event.buttons & 4 != 0) _panningWithMouse = true;
  }

  void _onCanvasPointerMove(PointerMoveEvent event) {
    if (!_panningWithMouse) return;
    setState(() => _pan += event.delta);
  }

  void _onCanvasPointerUp(PointerUpEvent event) => _panningWithMouse = false;

  bool _isPaintedBuiltin(MapEditorElement element) =>
      (element.kind == 'tile' || element.kind == 'asset') &&
      isBuiltinAsset(element.assetId);

  void _eraseAt(Offset global, Size size) {
    _eraseAtLocal(_canvasLocalFromGlobal(global), size);
  }

  void _eraseAtLocal(Offset local, Size size) {
    final project = _project;
    if (project == null) return;
    final target = _eraseTargetAt(local, size);
    if (target == null) return;
    if (target.elementId != null) {
      if (_selectedElementId == target.elementId) _selectedElementId = null;
      final elements = project.elements
          .where((element) => element.id != target.elementId)
          .toList();
      _changeProject(project.copyWith(elements: elements));
    } else if (target.roadId != null) {
      final roads = project.roads
          .where((road) => road.id != target.roadId)
          .toList();
      _changeProject(project.copyWith(roads: roads));
    }
  }

  ({String? elementId, String? roadId})? _eraseTargetAt(
    Offset local,
    Size size,
  ) {
    final project = _project;
    if (project == null) return null;
    final transform = project.coordinateTransform(size);
    final radius = _gridSize * .6;
    final elementIndex = project.elements.lastIndexWhere((element) {
      final canvasPoint = transform.worldToCanvas(Offset(element.x, element.y));
      final delta = canvasPoint - local;
      return delta.distanceSquared < radius * radius;
    });
    if (elementIndex >= 0) {
      return (elementId: project.elements[elementIndex].id, roadId: null);
    }
    for (final road in project.roads.reversed) {
      for (var index = 1; index < road.points.length; index++) {
        final from = transform.worldToCanvas(
          Offset(road.points[index - 1].x, road.points[index - 1].y),
        );
        final to = transform.worldToCanvas(
          Offset(road.points[index].x, road.points[index].y),
        );
        if (_distanceToSegment(local, from, to) <= radius) {
          return (elementId: null, roadId: road.id);
        }
      }
    }
    return null;
  }

  double _distanceToSegment(Offset point, Offset start, Offset end) {
    final segment = end - start;
    final lengthSquared = segment.distanceSquared;
    if (lengthSquared == 0) return (point - start).distance;
    final projection =
        (((point - start).dx * segment.dx) +
            ((point - start).dy * segment.dy)) /
        lengthSquared;
    final t = projection.clamp(0, 1).toDouble();
    return (point - (start + segment * t)).distance;
  }

  void _updateCanvasHover(Offset global, Size size) {
    final local = _canvasLocalFromGlobal(global);
    final previewPosition =
        const {'tile', 'prop', 'erase'}.contains(_activeTool) ? local : null;
    final target = _activeTool == 'erase' ? _eraseTargetAt(local, size) : null;
    final elementId = target?.elementId;
    final roadId = target?.roadId;
    if (_toolPreviewLocalPosition == previewPosition &&
        _erasePreviewElementId == elementId &&
        _erasePreviewRoadId == roadId) {
      return;
    }
    setState(() {
      _toolPreviewLocalPosition = previewPosition;
      _erasePreviewElementId = elementId;
      _erasePreviewRoadId = roadId;
    });
  }

  void _clearCanvasHover() {
    if (_toolPreviewLocalPosition == null &&
        _erasePreviewElementId == null &&
        _erasePreviewRoadId == null) {
      return;
    }
    setState(() {
      _toolPreviewLocalPosition = null;
      _erasePreviewElementId = null;
      _erasePreviewRoadId = null;
    });
  }

  Widget? _toolCursorPreview() {
    final local = _toolPreviewLocalPosition;
    if (local == null) return null;
    if (_activeTool == 'erase') {
      final diameter = _gridSize * 1.2;
      return Positioned(
        key: const ValueKey('map-tool-cursor-preview'),
        left: local.dx - diameter / 2,
        top: local.dy - diameter / 2,
        child: IgnorePointer(
          child: Container(
            width: diameter,
            height: diameter,
            decoration: BoxDecoration(
              color: _editorAccent.withValues(alpha: .08),
              shape: BoxShape.circle,
              border: Border.all(
                color: _editorAccent.withValues(alpha: .8),
                width: 1.5,
              ),
            ),
          ),
        ),
      );
    }

    if (_activeTool == 'tile') {
      final cellX = (local.dx / _gridSize).floor();
      final cellY = (local.dy / _gridSize).floor();
      final center = Offset((cellX + .5) * _gridSize, (cellY + .5) * _gridSize);
      return Positioned(
        key: const ValueKey('map-tool-cursor-preview'),
        left: center.dx - _gridSize / 2,
        top: center.dy - _gridSize / 2,
        child: IgnorePointer(
          child: Opacity(
            opacity: .58,
            child: Image.asset(
              _builtinAsset('builtin:$_selectedTerrain').path!,
              width: _gridSize.toDouble(),
              height: _gridSize.toDouble(),
              fit: BoxFit.fill,
              filterQuality: FilterQuality.none,
            ),
          ),
        ),
      );
    }

    if (_activeTool == 'prop') {
      final asset = _builtinAsset('builtin:props/$_selectedProp');
      final propSize = 64 * asset.defaultScale;
      return Positioned(
        key: const ValueKey('map-tool-cursor-preview'),
        left: local.dx - propSize / 2,
        top: local.dy - propSize / 2,
        child: IgnorePointer(
          child: Opacity(
            opacity: .58,
            child: Image.asset(
              asset.path!,
              width: propSize,
              height: propSize,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.none,
            ),
          ),
        ),
      );
    }
    return null;
  }

  void _onCanvasPanStart(Offset global, Size size) {
    _limitNoticeShown = false;
    if (_activeTool != 'pan') _beginEditTransaction();
    if (_activeTool == 'tile') {
      _lastPaintedCell = null;
      _paintTerrainAt(global, size);
    } else if (_activeTool == 'erase') {
      _eraseAt(global, size);
    } else if (_activeTool != 'prop' && _activeTool != 'pan') {
      _startRoad(global, size);
    }
  }

  void _onCanvasPanUpdate(Offset delta, Offset global, Size size) {
    if (_activeTool == 'pan') {
      setState(() => _pan += delta);
    } else if (_activeTool == 'tile') {
      _paintTerrainAt(global, size);
    } else if (_activeTool == 'erase') {
      _eraseAt(global, size);
    } else if (_activeTool != 'prop') {
      _extendRoad(global, size);
    }
  }

  void _onCanvasPanEnd() {
    _lastPaintedCell = null;
    if (!const {'tile', 'prop', 'pan', 'erase'}.contains(_activeTool)) {
      _finishRoad();
    }
    _commitEditTransaction();
    _limitNoticeShown = false;
  }

  void _onCanvasPanCancel() {
    _onCanvasPanEnd();
  }

  void _onEdit3d(Offset local, Size size) {
    switch (_activeTool) {
      case 'tile':
        _paintTerrainAtLocal(local, size);
      case 'erase':
        _eraseAtLocal(local, size);
    }
  }

  Widget _mapCanvas3d(double height) {
    final project = _project!;
    final paints = _activeTool == 'tile' || _activeTool == 'erase';
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, height);
          return Stack(
            children: [
              Positioned.fill(
                child: MapScene3D(
                  project: project,
                  mapSize: size,
                  gridSize: _gridSize.toDouble(),
                  camera: _camera3d ??= MapCamera.initial(size),
                  onCameraChanged: (camera) =>
                      setState(() => _camera3d = camera),
                  onPaint: paints ? (local) => _onEdit3d(local, size) : null,
                  onPlace: _activeTool == 'prop'
                      ? (local) => _placePropAtLocal(local, size)
                      : null,
                ),
              ),
              Positioned(left: 10, top: 10, child: _mapHint()),
            ],
          );
        },
      ),
    );
  }

  Widget _mapCanvas(double height) {
    if (_viewMode == '3d') return _mapCanvas3d(height);
    final project = _project!;
    return Listener(
      onPointerSignal: _onCanvasPointerSignal,
      onPointerDown: _onCanvasPointerDown,
      onPointerMove: _onCanvasPointerMove,
      onPointerUp: _onCanvasPointerUp,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Transform(
          transform: Matrix4.identity()
            ..translate(_pan.dx, _pan.dy)
            ..scale(_zoom, _zoom),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(constraints.maxWidth, height);
              final backgroundId = project.backgroundAssetId;
              return Stack(
                key: _mapCanvasKey,
                children: [
                  Positioned.fill(
                    child: backgroundId == null
                        ? const DecoratedBox(
                            decoration: BoxDecoration(
                              image: DecorationImage(
                                image: AssetImage(
                                  'assets/map_tiles/rpgTile039.png',
                                ),
                                repeat: ImageRepeat.repeat,
                                filterQuality: FilterQuality.none,
                              ),
                            ),
                          )
                        : _assetImage(
                            backgroundId,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) =>
                                const ColoredBox(color: Color(0xFF20231E)),
                          ),
                  ),
                  ...project.elements
                      .where((element) => element.kind == 'tile')
                      .map((element) => _elementWidget(element, size)),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _EditorRoadPainter(
                          project.roads,
                          _currentRoad,
                          drawing: _activeTool != 'select',
                          tool: _activeTool,
                          size: size,
                          gridSize: _gridSize,
                          paper: backgroundId == null,
                          worldWidth: project.worldWidth,
                          worldHeight: project.worldHeight,
                          previewRoadId: _erasePreviewRoadId,
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    key: const ValueKey('map-canvas-gestures'),
                    child: MouseRegion(
                      onHover: (event) =>
                          _updateCanvasHover(event.position, size),
                      onExit: (_) => _clearCanvasHover(),
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTapUp: _activeTool == 'tile'
                            ? (details) {
                                _limitNoticeShown = false;
                                _paintTerrainAt(details.globalPosition, size);
                              }
                            : _activeTool == 'prop'
                            ? (details) {
                                _limitNoticeShown = false;
                                _placePropAt(details.globalPosition, size);
                              }
                            : _activeTool == 'erase'
                            ? (details) =>
                                  _eraseAt(details.globalPosition, size)
                            : null,
                        onPanStart: _activeTool == 'select'
                            ? null
                            : (details) => _onCanvasPanStart(
                                details.globalPosition,
                                size,
                              ),
                        onPanUpdate: _activeTool == 'select'
                            ? null
                            : (details) => _onCanvasPanUpdate(
                                details.delta,
                                details.globalPosition,
                                size,
                              ),
                        onPanEnd: _activeTool == 'select'
                            ? null
                            : (_) => _onCanvasPanEnd(),
                        onPanCancel: _activeTool == 'select'
                            ? null
                            : _onCanvasPanCancel,
                      ),
                    ),
                  ),
                  ...project.elements
                      .where((element) => element.kind != 'tile')
                      .map((element) => _elementWidget(element, size)),
                  if (_toolCursorPreview() case final preview?) preview,
                  Positioned(left: 10, top: 10, child: _mapHint()),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _elementWidget(MapEditorElement element, Size size) {
    final diameter = (element.kind == 'label' ? 180 : 64) * element.scale;
    final selected =
        element.id == _selectedElementId ||
        element.id == _erasePreviewElementId;
    Widget content;
    if ((element.kind == 'asset' || element.kind == 'tile') &&
        element.assetId != null) {
      content = isBuiltinAsset(element.assetId)
          ? MapBuiltinVisual(
              assetId: element.assetId!,
              size: diameter,
              tile: element.kind == 'tile',
            )
          : _assetImage(
              element.assetId!,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.broken_image_outlined,
                color: Colors.white54,
              ),
            );
    } else if (element.kind == 'label') {
      content = Center(
        child: Text(
          element.name,
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF282722),
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    } else if (element.kind == 'door') {
      content = AnimatedRotation(
        turns: element.isOpen ? .22 : 0,
        duration: const Duration(milliseconds: 350),
        child: const Icon(
          Icons.door_front_door,
          size: 42,
          color: Color(0xFFD2AF76),
        ),
      );
    } else if (element.kind == 'light') {
      content = Icon(
        Icons.lightbulb,
        size: 40,
        color: element.isOn ? _editorAccent : Colors.white38,
      );
    } else if (element.kind == 'furniture') {
      final icon = switch (element.name.toLowerCase()) {
        'cadeira' => Icons.chair_outlined,
        'cama' => Icons.bed_outlined,
        'estante' => Icons.inventory_2_outlined,
        'baú' => Icons.all_inbox_outlined,
        _ => Icons.table_restaurant_outlined,
      };
      content = Icon(icon, size: 42, color: const Color(0xFFC7AE86));
    } else {
      content = Icon(
        element.kind == 'tree' ? Icons.park : Icons.house,
        size: 42,
        color: element.kind == 'tree'
            ? const Color(0xFF83A973)
            : const Color(0xFFB9A98B),
      );
    }
    final canvasPoint = _project!
        .coordinateTransform(size)
        .worldToCanvas(Offset(element.x, element.y));
    return Positioned(
      key: ValueKey(element.id),
      left: canvasPoint.dx - diameter / 2,
      top: canvasPoint.dy - diameter / 2,
      child: GestureDetector(
        onPanStart: _activeTool == 'select'
            ? (_) => _beginEditTransaction()
            : null,
        onTapUp: _activeTool == 'erase'
            ? (details) => _eraseAt(details.globalPosition, size)
            : null,
        onTap: _activeTool == 'select'
            ? () {
                setState(() => _selectedElementId = element.id);
                if (element.kind == 'door')
                  _updateElement(element.copyWith(isOpen: !element.isOpen));
                if (element.kind == 'light')
                  _updateElement(element.copyWith(isOn: !element.isOn));
              }
            : null,
        onPanUpdate: _activeTool != 'select'
            ? null
            : (details) {
                final local = _canvasLocalFromGlobal(details.globalPosition);
                final worldPoint = _project!
                    .coordinateTransform(size)
                    .canvasToWorld(local);
                _updateElement(
                  element.copyWith(x: worldPoint.dx, y: worldPoint.dy),
                );
              },
        onPanEnd: _activeTool == 'select'
            ? (_) => _commitEditTransaction()
            : null,
        onPanCancel: _activeTool == 'select' ? _commitEditTransaction : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: diameter,
          height: diameter,
          padding: EdgeInsets.all(
            element.kind == 'asset' || element.kind == 'tile' ? 0 : 7,
          ),
          decoration: BoxDecoration(
            color: _isPaintedBuiltin(element)
                ? Colors.transparent
                : element.kind == 'tile'
                ? Colors.transparent
                : element.kind == 'label'
                ? (selected ? const Color(0xFFFFF8D8) : const Color(0xDDF1E8C8))
                : (selected
                      ? const Color(0xCC26301F)
                      : const Color(0xAA171A16)),
            borderRadius: BorderRadius.circular(
              element.kind == 'label' ? 4 : (element.kind == 'tile' ? 0 : 12),
            ),
            border: _isPaintedBuiltin(element) && !selected
                ? Border.all(color: Colors.transparent, width: 0)
                : Border.all(
                    color: selected
                        ? _editorAccent
                        : (element.isOn
                              ? _editorAccent
                              : (element.kind == 'label'
                                    ? const Color(0xFF7F7662)
                                    : Colors.white24)),
                    width: selected ? 2 : 1,
                  ),
            boxShadow: element.kind == 'light' && element.isOn
                ? [
                    BoxShadow(
                      color: _editorAccent.withValues(alpha: .55),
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

  Widget _mapHint() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: _project!.backgroundAssetId == null
          ? const Color(0xEFFFFFFF)
          : const Color(0xCC121410),
      borderRadius: BorderRadius.circular(7),
    ),
    child: Text(
      _viewMode == '3d'
          ? (_activeTool == 'tile' ||
                    _activeTool == 'erase' ||
                    _activeTool == 'prop'
                ? 'Clique ou arraste no chão · botão do meio ou arrastar com outra ferramenta gira a câmera'
                : 'Arraste para girar · roda do mouse aproxima · use 2D para editar traços')
          : _activeTool == 'tile'
          ? 'Pinte o terreno arrastando pelo mapa'
          : _activeTool == 'prop'
          ? 'Clique no mapa para colocar o objeto'
          : _activeTool == 'pan'
          ? 'Arraste para mover a visão · roda do mouse aproxima · botão do meio também move'
          : _activeTool == 'erase'
          ? 'Arraste sobre texturas e objetos para apagar'
          : _activeTool == 'room'
          ? 'Arraste para desenhar uma sala'
          : _activeTool == 'wall'
          ? 'Arraste para desenhar paredes'
          : _activeTool == 'road'
          ? 'Arraste para desenhar uma estrada'
          : 'Arraste objetos para mover · toque em porta/luz para testar',
      style: TextStyle(
        fontSize: 9,
        color: _project!.backgroundAssetId == null
            ? const Color(0xFF343434)
            : Colors.white70,
      ),
    ),
  );

  Widget _propertiesPanel() {
    final project = _project!;
    final index = project.elements.indexWhere(
      (element) => element.id == _selectedElementId,
    );
    if (index < 0) return const SizedBox.shrink();
    final element = project.elements[index];
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _editorPanel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _editorLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            key: ValueKey('element-name-${element.id}'),
            initialValue: element.name,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              labelText: element.kind == 'label' ? 'Texto' : 'Nome do objeto',
              isDense: true,
            ),
            onChanged: (value) => _updateElement(element.copyWith(name: value)),
          ),
          const SizedBox(height: 5),
          Text(
            'X ${element.x.round()} · Y ${element.y.round()}',
            style: const TextStyle(fontSize: 10, color: Colors.white54),
          ),
          if (element.kind == 'door')
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Porta aberta'),
              value: element.isOpen,
              onChanged: (value) =>
                  _updateElement(element.copyWith(isOpen: value)),
            ),
          if (element.kind == 'light')
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Luz acesa'),
              value: element.isOn,
              onChanged: (value) =>
                  _updateElement(element.copyWith(isOn: value)),
            ),
          const SizedBox(height: 8),
          Text(
            'Tamanho ${(element.scale * 100).round()}%',
            style: const TextStyle(fontSize: 10, color: Colors.white60),
          ),
          Slider(
            value: element.scale.clamp(.4, 3).toDouble(),
            min: .4,
            max: 3,
            onChanged: (value) =>
                _updateElement(element.copyWith(scale: value)),
            activeColor: _editorAccent,
          ),
          Text(
            'Rotação ${_displayRotation(element.rotation).round()}°',
            style: const TextStyle(fontSize: 10, color: Colors.white60),
          ),
          Slider(
            value: _displayRotation(element.rotation),
            min: -180,
            max: 180,
            onChanged: (value) =>
                _updateElement(element.copyWith(rotation: value)),
            activeColor: _editorAccent,
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: _deleteSelected,
              icon: const Icon(Icons.delete_outline, size: 16),
              label: const Text('Remover objeto'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFE58C7E),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mobilePropertiesBar() {
    final index = _project!.elements.indexWhere(
      (element) => element.id == _selectedElementId,
    );
    if (index < 0) return const SizedBox.shrink();
    final element = _project!.elements[index];
    final mobile = MediaQuery.sizeOf(context).width < 600;
    final toggleButton = element.kind == 'door' || element.kind == 'light'
        ? IconButton(
            onPressed: element.kind == 'door'
                ? () =>
                      _updateElement(element.copyWith(isOpen: !element.isOpen))
                : () => _updateElement(element.copyWith(isOn: !element.isOn)),
            tooltip: element.kind == 'door'
                ? (element.isOpen ? 'Fechar porta' : 'Abrir porta')
                : (element.isOn ? 'Apagar luz' : 'Acender luz'),
            icon: Icon(
              element.kind == 'door' ? Icons.door_front_door : Icons.lightbulb,
              color: element.isOn || element.isOpen
                  ? _editorAccent
                  : Colors.white54,
              size: 18,
            ),
          )
        : null;
    final deleteButton = IconButton(
      onPressed: _deleteSelected,
      tooltip: 'Remover',
      icon: const Icon(
        Icons.delete_outline,
        color: Color(0xFFE58C7E),
        size: 18,
      ),
    );
    final scaleSlider = Slider(
      value: element.scale.clamp(.4, 3).toDouble(),
      min: .4,
      max: 3,
      onChanged: (value) => _updateElement(element.copyWith(scale: value)),
      activeColor: _editorAccent,
    );
    final rotationSlider = Slider(
      value: _displayRotation(element.rotation),
      min: -180,
      max: 180,
      onChanged: (value) => _updateElement(element.copyWith(rotation: value)),
      activeColor: _editorAccent,
    );
    return Container(
      color: _editorPanel,
      padding: EdgeInsets.symmetric(
        horizontal: mobile ? 10 : 14,
        vertical: mobile ? 7 : 5,
      ),
      child: mobile
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        element.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (toggleButton != null) toggleButton,
                    deleteButton,
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            'Tamanho ${(element.scale * 100).round()}%',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.white60,
                            ),
                          ),
                          scaleSlider,
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            'Rotação ${_displayRotation(element.rotation).round()}°',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.white60,
                            ),
                          ),
                          rotationSlider,
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Text(
                    '${element.name} · tamanho ${(element.scale * 100).round()}% · ${_displayRotation(element.rotation).round()}°',
                    style: const TextStyle(fontSize: 10),
                  ),
                ),
                SizedBox(width: 140, child: scaleSlider),
                SizedBox(width: 140, child: rotationSlider),
                if (toggleButton != null) toggleButton,
                deleteButton,
              ],
            ),
    );
  }

  double _displayRotation(double degrees) => ((degrees + 180) % 360) - 180;
}

class _EditorRoadPainter extends CustomPainter {
  const _EditorRoadPainter(
    this.roads,
    this.current, {
    required this.drawing,
    required this.tool,
    required this.size,
    required this.gridSize,
    required this.paper,
    required this.worldWidth,
    required this.worldHeight,
    this.previewRoadId,
  });
  final List<MapEditorRoad> roads;
  final List<MapEditorPoint> current;
  final bool drawing;
  final String tool;
  final Size size;
  final int gridSize;
  final bool paper;
  final double worldWidth;
  final double worldHeight;
  final String? previewRoadId;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final transform = MapEditorCoordinateTransform(
      worldWidth: worldWidth,
      worldHeight: worldHeight,
      canvasSize: size,
    );
    for (final road in roads) {
      _draw(
        canvas,
        road.points
            .map((point) => transform.worldToCanvas(Offset(point.x, point.y)))
            .toList(),
        road.id == previewRoadId ? '#00D2FF' : road.color,
        road.width,
      );
    }
    if (drawing && current.length > 1) {
      final previewPoints = tool == 'room'
          ? [
              current.first,
              MapEditorPoint(current.last.x, current.first.y),
              current.last,
              MapEditorPoint(current.first.x, current.last.y),
              current.first,
            ]
          : current;
      _draw(
        canvas,
        previewPoints
            .map((point) => transform.worldToCanvas(Offset(point.x, point.y)))
            .toList(),
        tool == 'road' ? '#76664F' : '#343434',
        tool == 'room' ? .008 : .012,
      );
    }
    final grid = Paint()
      ..color = paper ? const Color(0x1C57564F) : const Color(0x20FFFFFF)
      ..strokeWidth = 1;
    for (var x = 0.0; x < canvasSize.width; x += gridSize)
      canvas.drawLine(Offset(x, 0), Offset(x, canvasSize.height), grid);
    for (var y = 0.0; y < canvasSize.height; y += gridSize)
      canvas.drawLine(Offset(0, y), Offset(canvasSize.width, y), grid);
  }

  void _draw(Canvas canvas, List<Offset> points, String color, double width) {
    if (points.length < 2) return;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) path.lineTo(point.dx, point.dy);
    final colorValue = Color(int.parse(color.replaceFirst('#', '0xFF')));
    final paint = Paint()
      ..color = colorValue
      ..strokeWidth = size.shortestSide * width
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _EditorRoadPainter oldDelegate) =>
      oldDelegate.roads != roads ||
      oldDelegate.current != current ||
      oldDelegate.drawing != drawing ||
      oldDelegate.tool != tool ||
      oldDelegate.gridSize != gridSize ||
      oldDelegate.paper != paper ||
      oldDelegate.previewRoadId != previewRoadId ||
      oldDelegate.size != size;
}
