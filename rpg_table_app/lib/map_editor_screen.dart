import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'map_editor_models.dart';

const _editorAccent = Color(0xFF00D2FF);
const _editorPanel = Color(0xFF0F1320);
const _editorLine = Color(0xFF252B3A);

class MapEditorScreen extends StatefulWidget {
  const MapEditorScreen({super.key, required this.apiBase, required this.campaignId, required this.token});
  final String apiBase, campaignId, token;

  @override
  State<MapEditorScreen> createState() => _MapEditorScreenState();
}

class _MapEditorScreenState extends State<MapEditorScreen> {
  final _client = http.Client();
  final _nameController = TextEditingController();
  List<MapEditorProject> _projects = [];
  List<MapEditorAsset> _assets = [];
  MapEditorProject? _project;
  String? _selectedElementId;
  String? _error;
  String _saveState = 'Salvo';
  bool _loading = true;
  bool _saving = false;
  bool _drawingRoad = false;
  bool _uploading = false;
  bool _publishing = false;
  List<MapEditorPoint> _currentRoad = [];
  Timer? _saveDebounce;

  String get _editorApi => '${widget.apiBase}/campaigns/${widget.campaignId}/map-editor';
  Map<String, String> get _authHeaders => {'Authorization': 'Bearer ${widget.token}'};

  @override
  void initState() {
    super.initState();
    _loadProjects();
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    _client.close();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadProjects() async {
    try {
      final responses = await Future.wait([
        _client.get(Uri.parse('$_editorApi/projects'), headers: _authHeaders),
        _client.get(Uri.parse('$_editorApi/assets'), headers: _authHeaders),
      ]);
      if (responses.any((response) => response.statusCode != 200)) {
        throw Exception('A API respondeu ${responses.firstWhere((r) => r.statusCode != 200).statusCode}.');
      }
      final projects = (jsonDecode(responses[0].body) as List)
          .map((item) => MapEditorProject.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
      final assets = (jsonDecode(responses[1].body) as List)
          .map((item) => MapEditorAsset.fromJson(Map<String, dynamic>.from(item as Map)))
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
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _selectProject(String id) async {
    try {
      final response = await _client.get(Uri.parse('$_editorApi/projects/$id'), headers: _authHeaders);
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400) throw Exception(body['error'] ?? 'Não consegui abrir esse mapa.');
      final project = MapEditorProject.fromJson(body);
      if (!mounted) return;
      setState(() {
        _project = project;
        _nameController.text = project.name;
        _selectedElementId = null;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    }
  }

  void _changeProject(MapEditorProject project) {
    setState(() {
      _project = project;
      _saveState = 'Salvando…';
    });
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 700), () => _saveProject(quiet: true));
  }

  Future<void> _saveProject({bool quiet = false}) async {
    final project = _project;
    if (project == null || _saving) return;
    _saving = true;
    try {
      final response = await _client.post(
        Uri.parse('$_editorApi/projects'),
        headers: {..._authHeaders, 'Content-Type': 'application/json'},
        body: jsonEncode(project.toJson()),
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400) throw Exception(body['error'] ?? 'Falha ao salvar o mapa.');
      final saved = MapEditorProject.fromJson(body);
      if (!mounted) return;
      setState(() {
        _project = saved;
        _projects = [saved, ..._projects.where((item) => item.id != saved.id)];
        _saveState = 'Salvo';
        _error = null;
      });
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
    }
  }

  Future<void> _newProject() async {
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
    });
    await _saveProject();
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
    if (length > 20 * 1024 * 1024) throw Exception('Cada asset pode ter até 20 MB.');
    final bytes = await file.readAsBytes();
    if (!mounted) return null;
    setState(() => _uploading = true);
    try {
      final request = http.MultipartRequest('POST', Uri.parse('$_editorApi/assets'))
        ..headers.addAll(_authHeaders)
        ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: file.name));
      final response = await http.Response.fromStream(await request.send().timeout(const Duration(minutes: 2)));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400) throw Exception(body['error'] ?? 'Falha ao enviar o asset.');
      final asset = MapEditorAsset.fromJson(body);
      if (mounted) setState(() => _assets = [asset, ..._assets.where((item) => item.id != asset.id)]);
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
            ...options.map((option) => ListTile(
                  leading: Icon(option.$2, color: _editorAccent),
                  title: Text(option.$1),
                  onTap: () => Navigator.pop(context, option.$1),
                )),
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
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(context, (enabled, opacity, radius)), child: const Text('Salvar')),
          ],
        ),
      ),
    );
    if (result != null && mounted) {
      _changeProject(project.copyWith(fogEnabled: result.$1, fogOpacity: result.$2, visionRadius: result.$3));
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
            const Padding(padding: EdgeInsets.all(16), child: Text('Assets enviados', style: TextStyle(fontWeight: FontWeight.bold))),
            ..._assets.map((item) => ListTile(
                  leading: const Icon(Icons.image_outlined, color: _editorAccent),
                  title: Text(item.name),
                  subtitle: Text('${item.extension} · ${(item.sizeBytes / 1024).ceil()} KB'),
                  onTap: () => Navigator.pop(context, item),
                )),
          ],
        ),
      ),
    );
    if (asset != null) _addElement('asset', asset.name, assetId: asset.id);
  }

  void _addElement(String kind, String name, {String? assetId}) {
    final project = _project;
    if (project == null) return;
    final element = MapEditorElement(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      kind: kind,
      name: name,
      assetId: assetId,
      x: .5,
      y: .5,
      scale: 1,
      isOpen: false,
      isOn: kind == 'light',
    );
    _selectedElementId = element.id;
    _changeProject(project.copyWith(elements: [...project.elements, element]));
  }

  void _updateElement(MapEditorElement element) {
    final project = _project;
    if (project == null) return;
    _changeProject(project.copyWith(
      elements: project.elements.map((item) => item.id == element.id ? element : item).toList(),
    ));
  }

  void _deleteSelected() {
    final project = _project;
    final selected = _selectedElementId;
    if (project == null || selected == null) return;
    _changeProject(project.copyWith(elements: project.elements.where((item) => item.id != selected).toList()));
    setState(() => _selectedElementId = null);
  }

  void _startRoad(Offset global, BuildContext context, Size size) {
    if (!_drawingRoad) return;
    final box = context.findRenderObject() as RenderBox;
    final local = box.globalToLocal(global);
    setState(() => _currentRoad = [MapEditorPoint((local.dx / size.width).clamp(0, 1).toDouble(), (local.dy / size.height).clamp(0, 1).toDouble())]);
  }

  void _extendRoad(Offset global, BuildContext context, Size size) {
    if (!_drawingRoad || _currentRoad.isEmpty) return;
    final box = context.findRenderObject() as RenderBox;
    final local = box.globalToLocal(global);
    final point = MapEditorPoint((local.dx / size.width).clamp(0, 1).toDouble(), (local.dy / size.height).clamp(0, 1).toDouble());
    final last = _currentRoad.last;
    if ((last.x - point.x).abs() + (last.y - point.y).abs() < .004) return;
    setState(() => _currentRoad = [..._currentRoad, point]);
  }

  void _finishRoad() {
    if (_currentRoad.length < 2 || _project == null) {
      setState(() => _currentRoad = []);
      return;
    }
    final road = MapEditorRoad(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      points: _currentRoad,
      width: .018,
      color: '#76664F',
    );
    setState(() {
      _currentRoad = [];
      _drawingRoad = false;
    });
    _changeProject(_project!.copyWith(roads: [..._project!.roads, road]));
  }

  Future<void> _publish() async {
    final project = _project;
    if (project == null || _publishing) return;
    setState(() => _publishing = true);
    try {
      await _saveProject(quiet: true);
      final response = await _client.post(Uri.parse('$_editorApi/projects/${project.id}/publish'), headers: _authHeaders);
      final body = jsonDecode(response.body);
      if (response.statusCode >= 400) {
        final message = body is Map ? body['error'] : null;
        throw Exception(message ?? 'Não consegui publicar o mapa.');
      }
      if (mounted) _showMessage('Mapa publicado na sessão.');
    } catch (error) {
      if (mounted) _showMessage(error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _assetUrl(String id) => '${_editorApi}/assets/$id';

  @override
  Widget build(BuildContext context) {
    final project = _project;
    return Scaffold(
      backgroundColor: const Color(0xFF090B12),
      appBar: AppBar(
        backgroundColor: const Color(0xFF070A11),
        title: const Text('Criador de mapas'),
        actions: [
          if (project != null)
            IconButton(onPressed: _newProject, tooltip: 'Novo mapa', icon: const Icon(Icons.add_box_outlined)),
          TextButton.icon(onPressed: _saving ? null : _saveProject, icon: const Icon(Icons.save_outlined), label: Text(_saveState)),
          Padding(padding: const EdgeInsets.only(right: 10), child: FilledButton.icon(onPressed: _publishing ? null : _publish, icon: const Icon(Icons.publish, size: 17), label: Text(_publishing ? 'Publicando…' : 'Usar na sessão'))),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _editorAccent))
          : project == null
              ? Center(child: Text(_error ?? 'Não consegui abrir os mapas.'))
              : Column(children: [
                  _projectPicker(),
                  _toolBar(),
                  if (_error != null) Container(width: double.infinity, color: const Color(0xFF492C25), padding: const EdgeInsets.all(8), child: Text(_error!, style: const TextStyle(fontSize: 11))),
                  Expanded(child: Padding(padding: const EdgeInsets.all(12), child: LayoutBuilder(builder: (context, constraints) {
                    final mapHeight = constraints.maxHeight;
                    return Row(children: [
                      Expanded(child: _mapCanvas(mapHeight)),
                      if (constraints.maxWidth > 850 && _selectedElementId != null) ...[
                        const SizedBox(width: 12),
                        SizedBox(width: 220, child: _propertiesPanel()),
                      ],
                    ]);
                  }))),
                  if (_selectedElementId != null) _mobilePropertiesBar(),
                ]),
    );
  }

  Widget _projectPicker() {
    final project = _project!;
    return Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 6), child: Row(children: [
      const Icon(Icons.map_outlined, size: 17, color: _editorAccent),
      const SizedBox(width: 8),
      SizedBox(width: 260, child: TextField(controller: _nameController, style: const TextStyle(fontSize: 12), decoration: const InputDecoration(isDense: true, labelText: 'Nome do mapa'), onChanged: (name) => _changeProject(project.copyWith(name: name)))),
      const Spacer(),
      if (_projects.isNotEmpty) DropdownButton<String>(value: _projects.any((item) => item.id == project.id) ? project.id : null, hint: const Text('Abrir mapa'), items: _projects.map((item) => DropdownMenuItem(value: item.id, child: SizedBox(width: 150, child: Text(item.name, overflow: TextOverflow.ellipsis)))).toList(), onChanged: (id) { if (id != null) _selectProject(id); }),
    ]));
  }

  Widget _toolBar() => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: const BoxDecoration(color: Color(0xFF070A11), border: Border(bottom: BorderSide(color: _editorLine), top: BorderSide(color: _editorLine))),
        child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          _toolButton(Icons.image_outlined, 'Imagem de fundo', _setBackground),
          _toolButton(Icons.add_photo_alternate_outlined, _uploading ? 'Enviando…' : 'Adicionar asset/GIF', _addUploadedAsset),
          _toolButton(Icons.collections_outlined, 'Biblioteca', _chooseExistingAsset),
          const SizedBox(width: 8),
          const SizedBox(height: 26, child: VerticalDivider(color: _editorLine)),
          _toolButton(Icons.park_outlined, 'Árvore', () => _addElement('tree', 'Árvore')),
          _toolButton(Icons.house_outlined, 'Construção', () => _addElement('building', 'Construção')),
          _toolButton(Icons.door_front_door_outlined, 'Porta', () => _addElement('door', 'Porta')),
          _toolButton(Icons.lightbulb_outline, 'Luz dinâmica', () => _addElement('light', 'Luz')),
          _toolButton(Icons.chair_outlined, 'Móveis', _addFurniture),
          FilterChip(
            avatar: Icon(Icons.blur_on, size: 16, color: _project!.fogEnabled ? const Color(0xFF061018) : _editorAccent),
            label: Text(_project!.fogEnabled ? 'Fog ativado' : 'Fog desativado'),
            selected: _project!.fogEnabled,
            onSelected: (value) => _changeProject(_project!.copyWith(fogEnabled: value)),
            selectedColor: _editorAccent,
            checkmarkColor: const Color(0xFF061018),
            labelStyle: TextStyle(fontSize: 10, color: _project!.fogEnabled ? const Color(0xFF061018) : Colors.white70),
          ),
          IconButton(tooltip: 'Configurar fog of war', onPressed: _configureFog, icon: const Icon(Icons.tune, color: _editorAccent, size: 18)),
          const SizedBox(width: 8),
          FilterChip(avatar: Icon(Icons.gesture, size: 16, color: _drawingRoad ? const Color(0xFF061018) : _editorAccent), label: Text(_drawingRoad ? 'Desenhe no mapa…' : 'Desenhar estrada'), selected: _drawingRoad, onSelected: (value) => setState(() { _drawingRoad = value; _currentRoad = []; }), selectedColor: _editorAccent, checkmarkColor: const Color(0xFF061018), labelStyle: TextStyle(fontSize: 10, color: _drawingRoad ? const Color(0xFF061018) : Colors.white70)),
        ])),
      );

  Widget _toolButton(IconData icon, String label, VoidCallback action) => Padding(padding: const EdgeInsets.only(right: 6), child: OutlinedButton.icon(onPressed: _uploading ? null : action, icon: Icon(icon, size: 16), label: Text(label, style: const TextStyle(fontSize: 10)), style: OutlinedButton.styleFrom(foregroundColor: Colors.white70, side: const BorderSide(color: _editorLine), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9))));

  Widget _mapCanvas(double height) {
    final project = _project!;
    return ClipRRect(borderRadius: BorderRadius.circular(14), child: LayoutBuilder(builder: (context, constraints) {
      final size = Size(constraints.maxWidth, height);
      final backgroundId = project.backgroundAssetId;
      return Stack(children: [
        Positioned.fill(child: backgroundId == null
            ? const DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: Alignment(-.25,-.3), radius: 1.2, colors: [Color(0xFF35382D), Color(0xFF20231E), Color(0xFF171A16)])), child: Center(child: Text('Envie um mapa de fundo ou comece com os assets.', style: TextStyle(color: Colors.white54, fontSize: 12))))
            : Image.network(_assetUrl(backgroundId), headers: _authHeaders, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF20231E)))),
        Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _EditorRoadPainter(project.roads, _currentRoad, drawing: _drawingRoad, size: size)))),
        Positioned.fill(child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onPanStart: _drawingRoad ? (details) => _startRoad(details.globalPosition, context, size) : null,
          onPanUpdate: _drawingRoad ? (details) => _extendRoad(details.globalPosition, context, size) : null,
          onPanEnd: _drawingRoad ? (_) => _finishRoad() : null,
        )),
        ...project.elements.map((element) => _elementWidget(element, size)),
        Positioned(left: 10, top: 10, child: _mapHint()),
      ]);
    }));
  }

  Widget _elementWidget(MapEditorElement element, Size size) {
    final diameter = 64 * element.scale;
    final selected = element.id == _selectedElementId;
    Widget content;
    if (element.kind == 'asset' && element.assetId != null) {
      content = Image.network(_assetUrl(element.assetId!), headers: _authHeaders, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white54));
    } else if (element.kind == 'door') {
      content = AnimatedRotation(turns: element.isOpen ? .22 : 0, duration: const Duration(milliseconds: 350), child: const Icon(Icons.door_front_door, size: 42, color: Color(0xFFD2AF76)));
    } else if (element.kind == 'light') {
      content = Icon(Icons.lightbulb, size: 40, color: element.isOn ? _editorAccent : Colors.white38);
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
      content = Icon(element.kind == 'tree' ? Icons.park : Icons.house, size: 42, color: element.kind == 'tree' ? const Color(0xFF83A973) : const Color(0xFFB9A98B));
    }
    return Positioned(
      left: element.x * size.width - diameter / 2,
      top: element.y * size.height - diameter / 2,
      child: GestureDetector(
        onTap: () {
          setState(() => _selectedElementId = element.id);
          if (element.kind == 'door') _updateElement(element.copyWith(isOpen: !element.isOpen));
          if (element.kind == 'light') _updateElement(element.copyWith(isOn: !element.isOn));
        },
          onPanUpdate: _drawingRoad ? null : (details) {
            final box = context.findRenderObject() as RenderBox;
            final local = box.globalToLocal(details.globalPosition);
            _updateElement(element.copyWith(x: (local.dx / size.width).clamp(0, 1).toDouble(), y: (local.dy / size.height).clamp(0, 1).toDouble()));
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: diameter,
          height: diameter,
          padding: EdgeInsets.all(element.kind == 'asset' ? 2 : 7),
          decoration: BoxDecoration(
            color: selected ? const Color(0xCC26301F) : const Color(0xAA171A16),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? _editorAccent : (element.isOn ? _editorAccent : Colors.white24), width: selected ? 2 : 1),
            boxShadow: element.kind == 'light' && element.isOn ? [BoxShadow(color: _editorAccent.withValues(alpha: .55), blurRadius: 28, spreadRadius: 7)] : const [],
          ),
          child: Transform.rotate(angle: element.rotation * 3.141592653589793 / 180, child: content),
        ),
      ),
    );
  }

  Widget _mapHint() => Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6), decoration: BoxDecoration(color: const Color(0xCC121410), borderRadius: BorderRadius.circular(7)), child: Text(_drawingRoad ? 'Desenhe a estrada arrastando' : 'Arraste objetos para mover · toque em porta/luz para testar', style: const TextStyle(fontSize: 9, color: Colors.white70)));

  Widget _propertiesPanel() {
    final project = _project!;
    final index = project.elements.indexWhere((element) => element.id == _selectedElementId);
    if (index < 0) return const SizedBox.shrink();
    final element = project.elements[index];
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: _editorPanel, borderRadius: BorderRadius.circular(12), border: Border.all(color: _editorLine)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(element.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text('Tamanho ${(element.scale * 100).round()}%', style: const TextStyle(fontSize: 10, color: Colors.white60)),
        Slider(value: element.scale.clamp(.4, 3).toDouble(), min: .4, max: 3, onChanged: (value) => _updateElement(element.copyWith(scale: value)), activeColor: _editorAccent),
        Text('Rotação ${_displayRotation(element.rotation).round()}°', style: const TextStyle(fontSize: 10, color: Colors.white60)),
        Slider(value: _displayRotation(element.rotation), min: -180, max: 180, onChanged: (value) => _updateElement(element.copyWith(rotation: value)), activeColor: _editorAccent),
        const Spacer(),
        SizedBox(width: double.infinity, child: TextButton.icon(onPressed: _deleteSelected, icon: const Icon(Icons.delete_outline, size: 16), label: const Text('Remover objeto'), style: TextButton.styleFrom(foregroundColor: const Color(0xFFE58C7E)))),
      ]),
    );
  }

  Widget _mobilePropertiesBar() {
    final index = _project!.elements.indexWhere((element) => element.id == _selectedElementId);
    if (index < 0) return const SizedBox.shrink();
    final element = _project!.elements[index];
    return Container(color: _editorPanel, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5), child: Row(children: [
      Expanded(child: Text('${element.name} · tamanho ${(element.scale * 100).round()}% · ${_displayRotation(element.rotation).round()}°', style: const TextStyle(fontSize: 10))),
      SizedBox(width: 140, child: Slider(value: element.scale.clamp(.4, 3).toDouble(), min: .4, max: 3, onChanged: (value) => _updateElement(element.copyWith(scale: value)), activeColor: _editorAccent)),
      SizedBox(width: 140, child: Slider(value: _displayRotation(element.rotation), min: -180, max: 180, onChanged: (value) => _updateElement(element.copyWith(rotation: value)), activeColor: _editorAccent)),
      IconButton(onPressed: _deleteSelected, tooltip: 'Remover', icon: const Icon(Icons.delete_outline, color: Color(0xFFE58C7E), size: 18)),
    ]));
  }

  double _displayRotation(double degrees) => ((degrees + 180) % 360) - 180;
}

class _EditorRoadPainter extends CustomPainter {
  const _EditorRoadPainter(this.roads, this.current, {required this.drawing, required this.size});
  final List<MapEditorRoad> roads;
  final List<MapEditorPoint> current;
  final bool drawing;
  final Size size;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    for (final road in roads) {
      _draw(canvas, road.points.map((point) => Offset(point.x, point.y)).toList(), road.color, road.width);
    }
    if (drawing && current.length > 1) {
      _draw(canvas, current.map((point) => Offset(point.x, point.y)).toList(), '#00D2FF', .012);
    }
    final grid = Paint()..color = const Color(0x12FFFFFF)..strokeWidth = 1;
    for (var x = 0.0; x < canvasSize.width; x += 32) canvas.drawLine(Offset(x, 0), Offset(x, canvasSize.height), grid);
    for (var y = 0.0; y < canvasSize.height; y += 32) canvas.drawLine(Offset(0, y), Offset(canvasSize.width, y), grid);
  }

  void _draw(Canvas canvas, List<Offset> points, String color, double width) {
    if (points.length < 2) return;
    final path = Path()..moveTo(points.first.dx * size.width, points.first.dy * size.height);
    for (final point in points.skip(1)) path.lineTo(point.dx * size.width, point.dy * size.height);
    final colorValue = Color(int.parse(color.replaceFirst('#', '0xFF')));
    final paint = Paint()..color = colorValue..strokeWidth = size.shortestSide * width..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _EditorRoadPainter oldDelegate) =>
      oldDelegate.roads != roads || oldDelegate.current != current || oldDelegate.drawing != drawing || oldDelegate.size != size;
}
