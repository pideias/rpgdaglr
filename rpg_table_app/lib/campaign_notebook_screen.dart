import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import 'campaign_access_screen.dart';

const _ink = Color(0xFF090B12);
const _lime = Color(0xFF00D2FF);

class CampaignNotebookScreen extends StatefulWidget {
  const CampaignNotebookScreen({
    super.key,
    required this.apiBase,
    required this.access,
    required this.gameSystem,
    this.onOpenPdfHandout,
  });

  final String apiBase;
  final CampaignAccess access;
  final String gameSystem;
  final VoidCallback? onOpenPdfHandout;

  @override
  State<CampaignNotebookScreen> createState() => _CampaignNotebookScreenState();
}

class _CampaignNotebookScreenState extends State<CampaignNotebookScreen> {
  final _http = http.Client();
  final _title = TextEditingController();
  final _content = TextEditingController();
  final _tags = TextEditingController();
  final _comment = TextEditingController();
  final _contentFocus = FocusNode();
  final _autosave = ValueNotifier<String>('');
  Timer? _saveTimer;
  WebSocketChannel? _socket;
  StreamSubscription<dynamic>? _socketSubscription;

  List<Map<String, dynamic>> _documents = [];
  List<Map<String, dynamic>> _players = [];
  Map<String, dynamic>? _selected;
  String _folder = 'mine';
  String _theme = 'journal';
  String _draftKey = '';
  bool _loading = true;
  bool _loadingSelection = false;
  bool _saving = false;
  bool _preview = false;
  String? _error;

  bool get _isMaster => widget.access.isMaster;
  String get _notesUrl =>
      '${widget.apiBase}/campaigns/${widget.access.campaignId}/documents/notes';
  Map<String, String> get _headers => {
    'Authorization': 'Bearer ${widget.access.token}',
    'Content-Type': 'application/json',
  };
  bool get _canEdit =>
      _selected == null ||
      _isMaster ||
      _selected!['ownerId'] == widget.access.participantId ||
      _selected!['isReadOnly'] != true;

  @override
  void initState() {
    super.initState();
    _title.addListener(_scheduleSave);
    _content.addListener(_scheduleSave);
    _tags.addListener(_scheduleSave);
    _loadDocuments();
    if (_isMaster) _loadPlayers();
    _connectRealtime();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _socketSubscription?.cancel();
    _socket?.sink.close();
    _http.close();
    _title.dispose();
    _content.dispose();
    _tags.dispose();
    _comment.dispose();
    _contentFocus.dispose();
    _autosave.dispose();
    super.dispose();
  }

  Future<void> _loadPlayers() async {
    try {
      final response = await _http.get(
        Uri.parse(
          '${widget.apiBase}/campaigns/${widget.access.campaignId}/participants',
        ),
        headers: _headers,
      );
      if (response.statusCode != 200) return;
      final list = jsonDecode(response.body) as List;
      if (!mounted) return;
      setState(() {
        _players = list
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .where((item) => item['role'] == 'Jogador')
            .toList();
      });
    } catch (_) {
      // The notebook stays usable when the participant list is unavailable.
    }
  }

  Future<void> _loadDocuments({String? selectId}) async {
    if (mounted) setState(() => _loading = true);
    try {
      final response = await _http.get(
        Uri.parse('$_notesUrl?folder=$_folder'),
        headers: _headers,
      );
      final body = jsonDecode(response.body);
      if (response.statusCode >= 400) {
        throw StateError(
          body is Map
              ? body['error'] ?? 'Falha ao carregar documentos.'
              : 'Falha ao carregar documentos.',
        );
      }
      final items = (body as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (!mounted) return;
      setState(() {
        _documents = items;
        _loading = false;
        _error = null;
      });
      if (selectId != null) {
        final matches = items.where((item) => item['id'] == selectId);
        final match = matches.isEmpty ? null : matches.first;
        if (match != null) _selectDocument(match);
      } else if (_selected != null) {
        final selectedId = _selected!['id'];
        final matches = items.where((item) => item['id'] == selectedId);
        if (matches.isNotEmpty) {
          setState(() => _selected = matches.first);
        } else if (items.isNotEmpty) {
          _selectDocument(items.first);
        } else {
          _selectFolderSelectionEmpty();
        }
      } else if (items.isNotEmpty) {
        _selectDocument(items.first);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString().replaceFirst('Bad state: ', '');
      });
    }
  }

  void _selectFolderSelectionEmpty() {
    _loadingSelection = true;
    setState(() {
      _selected = null;
      _title.clear();
      _content.clear();
      _tags.clear();
    });
    _loadingSelection = false;
  }

  Future<void> _connectRealtime() async {
    try {
      final ticketResponse = await _http.post(
        Uri.parse(
          '${widget.apiBase}/campaigns/${widget.access.campaignId}/documents/notifications-ticket',
        ),
        headers: _headers,
      );
      if (ticketResponse.statusCode != 200) return;
      final ticket =
          (jsonDecode(ticketResponse.body) as Map<String, dynamic>)['ticket']
              as String;
      final api = Uri.parse(widget.apiBase);
      final socketUri = Uri(
        scheme: api.scheme == 'https' ? 'wss' : 'ws',
        host: api.host,
        port: api.hasPort ? api.port : null,
        path: '/ws/documents',
        queryParameters: {'ticket': ticket},
      );
      final channel = WebSocketChannel.connect(socketUri);
      _socket = channel;
      _socketSubscription = channel.stream.listen(
        _onRealtimeMessage,
        onError: (_) {},
        onDone: () {},
      );
    } catch (_) {
      // The document list can still be refreshed manually if realtime is offline.
    }
  }

  void _onRealtimeMessage(dynamic raw) {
    try {
      final event = jsonDecode(raw as String) as Map<String, dynamic>;
      if (event['type'] != 'handout-delivered' || !mounted) return;
      final title = event['title'] as String? ?? 'Novo documento';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('O Mestre entregou: $title'),
          action: SnackBarAction(
            label: event['isPdf'] == true ? 'Abrir PDFs' : 'Abrir',
            onPressed: () {
              if (event['isPdf'] == true) {
                widget.onOpenPdfHandout?.call();
                return;
              }
              setState(() => _folder = 'received');
              _loadDocuments(selectId: event['documentId'] as String?);
            },
          ),
        ),
      );
      if (event['isPdf'] != true && _folder == 'received') _loadDocuments();
    } catch (_) {
      // Ignore malformed notifications; never interrupt editing.
    }
  }

  void _selectFolder(String folder) {
    _saveTimer?.cancel();
    _saveDocument();
    _loadingSelection = true;
    setState(() {
      _folder = folder;
      _selected = null;
      _title.clear();
      _content.clear();
      _tags.clear();
      _theme = _defaultTheme;
      _preview = false;
    });
    _draftKey = '';
    _loadingSelection = false;
    _loadDocuments();
  }

  String get _defaultTheme {
    final system = widget.gameSystem.toLowerCase();
    if (system.contains('cyber') ||
        system.contains('sci-fi') ||
        system.contains('sci fi'))
      return 'cyberpunk';
    if (system.contains('ordem') ||
        system.contains('cthulhu') ||
        system.contains('terror'))
      return 'archive';
    if (system.contains('d&d') ||
        system.contains('pathfinder') ||
        system.contains('fantasia'))
      return 'parchment';
    return 'journal';
  }

  void _selectDocument(Map<String, dynamic> document) {
    _saveTimer?.cancel();
    _saveDocument();
    _loadingSelection = true;
    _selected = document;
    _theme = document['themeTemplate'] as String? ?? _defaultTheme;
    _title.text = document['title'] as String? ?? '';
    _content.text = document['content'] as String? ?? '';
    _tags.text = ((document['tags'] as List?) ?? const []).join(', ');
    _preview = document['isReadOnly'] == true;
    _loadingSelection = false;
    if (mounted) setState(() {});
  }

  void _newDocument() {
    _saveTimer?.cancel();
    _saveDocument();
    if (_folder == 'received') _folder = _isMaster ? 'drafts' : 'mine';
    _loadingSelection = true;
    _selected = null;
    _draftKey = DateTime.now().microsecondsSinceEpoch.toString();
    _theme = _defaultTheme;
    _title.text = _isMaster && _folder == 'drafts'
        ? 'Nova pista'
        : 'Nova anotação';
    _content.clear();
    _tags.clear();
    _preview = false;
    _loadingSelection = false;
    setState(() {});
    _scheduleSave();
  }

  void _scheduleSave() {
    if (_loadingSelection || !_canEdit || !mounted) return;
    _autosave.value = 'Salvando…';
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 700), _saveDocument);
  }

  Map<String, dynamic> _documentBody() => {
    'title': _title.text.trim().isEmpty ? 'Nova anotação' : _title.text.trim(),
    'content': _content.text,
    'themeTemplate': _theme,
    'tags': _tags.text
        .split(',')
        .map((tag) => tag.trim().replaceFirst('#', ''))
        .where((tag) => tag.isNotEmpty)
        .toList(),
  };

  Future<void> _saveDocument() async {
    if (!_canEdit ||
        !mounted ||
        (_title.text.trim().isEmpty && _content.text.trim().isEmpty))
      return;
    if (_saving) {
      _saveTimer?.cancel();
      _saveTimer = Timer(const Duration(milliseconds: 400), _saveDocument);
      return;
    }
    final editingId = _selected?['id'] as String?;
    final draftKey = _draftKey;
    final documentBody = _documentBody();
    final uri = editingId == null
        ? Uri.parse(_notesUrl)
        : Uri.parse('$_notesUrl/$editingId');
    _saving = true;
    try {
      final response = editingId == null
          ? await _http.post(
              uri,
              headers: _headers,
              body: jsonEncode(documentBody),
            )
          : await _http.put(
              uri,
              headers: _headers,
              body: jsonEncode(documentBody),
            );
      final body = jsonDecode(response.body);
      if (response.statusCode >= 400) {
        throw StateError(
          body is Map
              ? body['error'] ?? 'Não foi possível salvar.'
              : 'Não foi possível salvar.',
        );
      }
      final document = Map<String, dynamic>.from(body as Map);
      if (!mounted) return;
      if ((_selected?['id'] as String?) == editingId &&
          (editingId != null || _draftKey == draftKey)) {
        setState(() {
          _selected = document;
          _documents = [
            document,
            ..._documents.where((item) => item['id'] != document['id']),
          ];
          _autosave.value = 'Salvo';
        });
      }
    } catch (error) {
      if (mounted)
        _autosave.value = error.toString().replaceFirst(
          'Bad state: ',
          'Falha ao salvar: ',
        );
    } finally {
      _saving = false;
    }
  }

  void _insertText(String before, [String after = '']) {
    if (!_canEdit) return;
    final value = _content.value;
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    final start = selection.start.clamp(0, value.text.length);
    final end = selection.end.clamp(start, value.text.length);
    final selectedText = value.text.substring(start, end);
    final replacement =
        '$before${selectedText.isEmpty ? 'texto' : selectedText}$after';
    final text = value.text.replaceRange(start, end, replacement);
    _content.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset:
            start +
            before.length +
            (selectedText.isEmpty ? 5 : selectedText.length),
      ),
    );
    _contentFocus.requestFocus();
  }

  Future<void> _insertImage() async {
    final selection = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
    );
    if (selection == null) return;
    final bytes = await selection.readAsBytes();
    if (bytes.length > 1024 * 1024) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A imagem pode ter até 1 MB.')),
        );
      return;
    }
    final ext = selection.name.split('.').last.toLowerCase();
    final mime = ext == 'jpg' ? 'jpeg' : ext;
    final data = base64Encode(bytes);
    _content.text += '\n![${selection.name}](data:image/$mime;base64,$data)\n';
    _content.selection = TextSelection.collapsed(offset: _content.text.length);
    _contentFocus.requestFocus();
  }

  Future<void> _deliverSelected() async {
    final documentId = _selected?['id'] as String?;
    if (!_isMaster || documentId == null) return;
    var allPlayers = false;
    var readOnly = true;
    final selectedPlayers = <String>{};
    final result = await showDialog<({List<String> recipients, bool readOnly})>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF0F1320),
          title: const Text('Entregar handout'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CheckboxListTile(
                  value: allPlayers,
                  onChanged: (value) =>
                      setDialogState(() => allPlayers = value ?? false),
                  title: const Text('Todos os jogadores'),
                  activeColor: _lime,
                ),
                if (!allPlayers)
                  ..._players.map((player) {
                    final id = player['id'] as String;
                    return CheckboxListTile(
                      value: selectedPlayers.contains(id),
                      onChanged: (value) => setDialogState(() {
                        if (value == true)
                          selectedPlayers.add(id);
                        else
                          selectedPlayers.remove(id);
                      }),
                      title: Text(
                        player['displayName'] as String? ?? 'Jogador',
                      ),
                      activeColor: _lime,
                    );
                  }),
                SwitchListTile(
                  value: readOnly,
                  onChanged: (value) => setDialogState(() => readOnly = value),
                  title: const Text('Somente leitura'),
                  subtitle: const Text(
                    'Jogadores podem adicionar comentários privados.',
                  ),
                  activeThumbColor: _lime,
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
              onPressed: () => Navigator.pop(context, (
                recipients: allPlayers ? ['all'] : selectedPlayers.toList(),
                readOnly: readOnly,
              )),
              child: const Text('Entregar'),
            ),
          ],
        ),
      ),
    );
    if (result == null || result.recipients.isEmpty) return;
    try {
      final response = await _http.post(
        Uri.parse('$_notesUrl/$documentId/deliver'),
        headers: _headers,
        body: jsonEncode({
          'recipients': result.recipients,
          'isReadOnly': result.readOnly,
        }),
      );
      final body = jsonDecode(response.body);
      if (response.statusCode >= 400)
        throw StateError(
          body is Map
              ? body['error'] ?? 'Não foi possível entregar.'
              : 'Não foi possível entregar.',
        );
      if (!mounted) return;
      setState(() => _selected = Map<String, dynamic>.from(body as Map));
      await _loadDocuments(selectId: documentId);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Documento entregue aos jogadores.')),
      );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Bad state: ', '')),
          ),
        );
    }
  }

  Future<void> _addComment() async {
    final id = _selected?['id'] as String?;
    final text = _comment.text.trim();
    if (id == null || text.isEmpty) return;
    try {
      final response = await _http.post(
        Uri.parse('$_notesUrl/$id/comments'),
        headers: _headers,
        body: jsonEncode({'content': text, 'isPrivate': true}),
      );
      if (response.statusCode >= 400)
        throw StateError('Não foi possível salvar o comentário.');
      _comment.clear();
      await _loadDocuments(selectId: id);
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Bad state: ', '')),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 850;
    final theme = _NotebookTheme.fromId(_theme);
    final docItems = _documents;
    return Container(
      color: const Color(0xFF11130F),
      child: Column(
        children: [
          _NotebookHeader(
            isMaster: _isMaster,
            saving: _autosave,
            onNew: _newDocument,
            onRefresh: _loadDocuments,
          ),
          Expanded(
            child: compact
                ? Column(
                    children: [
                      _FolderBar(
                        folder: _folder,
                        isMaster: _isMaster,
                        onSelect: _selectFolder,
                      ),
                      SizedBox(
                        height: 90,
                        child: _DocumentList(
                          documents: docItems,
                          selectedId: _selected?['id'] as String?,
                          onSelect: _selectDocument,
                        ),
                      ),
                      Expanded(child: _editor(theme)),
                    ],
                  )
                : Row(
                    children: [
                      SizedBox(
                        width: 250,
                        child: Column(
                          children: [
                            _FolderBar(
                              folder: _folder,
                              isMaster: _isMaster,
                              onSelect: _selectFolder,
                            ),
                            Expanded(
                              child: _DocumentList(
                                documents: docItems,
                                selectedId: _selected?['id'] as String?,
                                onSelect: _selectDocument,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(child: _editor(theme)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _editor(_NotebookTheme theme) {
    final doc = _selected;
    if (_loading)
      return const Center(child: CircularProgressIndicator(color: _lime));
    if (_error != null && doc == null)
      return Center(
        child: Text(_error!, style: const TextStyle(color: Colors.white70)),
      );
    if (doc == null) return _emptyEditor();
    final readOnly = !_canEdit;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: theme.paper,
        border: Border.all(color: theme.border),
        borderRadius: BorderRadius.circular(theme.radius),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _PaperTexturePainter(_theme, theme)),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 12, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _title,
                        readOnly: readOnly,
                        style: TextStyle(
                          color: theme.ink,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          fontFamily: theme.font,
                        ),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: 'Título do documento',
                          hintStyle: TextStyle(
                            color: theme.ink.withValues(alpha: .45),
                          ),
                        ),
                      ),
                    ),
                    if (_isMaster &&
                        doc['ownerId'] == widget.access.participantId)
                      FilledButton.icon(
                        onPressed: _deliverSelected,
                        icon: const Icon(Icons.send_rounded, size: 16),
                        label: const Text('Entregar'),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    DropdownButton<String>(
                      value: _theme,
                      underline: const SizedBox.shrink(),
                      dropdownColor: const Color(0xFF22251F),
                      onChanged: readOnly
                          ? null
                          : (value) {
                              if (value != null)
                                setState(() {
                                  _theme = value;
                                  _scheduleSave();
                                });
                            },
                      items: const [
                        DropdownMenuItem(
                          value: 'parchment',
                          child: Text('Pergaminho'),
                        ),
                        DropdownMenuItem(
                          value: 'journal',
                          child: Text('Diário pautado'),
                        ),
                        DropdownMenuItem(
                          value: 'archive',
                          child: Text('Arquivo confidencial'),
                        ),
                        DropdownMenuItem(
                          value: 'cyberpunk',
                          child: Text('Datapad sci-fi'),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: TextField(
                        controller: _tags,
                        readOnly: readOnly,
                        style: TextStyle(color: theme.ink, fontSize: 12),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: 'Tags: NPC, Pista, Poderes',
                        ),
                      ),
                    ),
                    Text(
                      _autosave.value,
                      style: TextStyle(
                        color: theme.ink.withValues(alpha: .55),
                        fontSize: 11,
                      ),
                    ),
                    if (!_canEdit)
                      const Padding(
                        padding: EdgeInsets.only(left: 8),
                        child: Icon(Icons.lock_outline, size: 16),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              if (!readOnly)
                _EditorToolbar(
                  theme: theme,
                  preview: _preview,
                  onPreview: () => setState(() => _preview = !_preview),
                  onBold: () => _insertText('**', '**'),
                  onItalic: () => _insertText('*', '*'),
                  onHeading: () => _insertText('\n## '),
                  onQuote: () => _insertText('\n> '),
                  onChecklist: () => _insertText('\n- [ ] '),
                  onImage: _insertImage,
                  onTag: (tag) => _insertText(' #$tag '),
                ),
              if (readOnly)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  child: Text(
                    'Somente leitura · comentários abaixo são privados para você',
                    style: TextStyle(
                      color: theme.ink.withValues(alpha: .65),
                      fontSize: 11,
                    ),
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                  child: _preview
                      ? SingleChildScrollView(
                          child: _MarkdownPreview(
                            source: _content.text,
                            theme: theme,
                          ),
                        )
                      : TextField(
                          controller: _content,
                          focusNode: _contentFocus,
                          readOnly: readOnly,
                          expands: true,
                          minLines: null,
                          maxLines: null,
                          textAlignVertical: TextAlignVertical.top,
                          style: TextStyle(
                            color: theme.ink,
                            fontFamily: theme.font,
                            fontSize: 15,
                            height: 1.55,
                          ),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: 'Escreva anotações, relações com NPCs, pistas, poderes e planos…',
                            hintStyle: TextStyle(
                              color: theme.ink.withValues(alpha: .45),
                            ),
                          ),
                        ),
                ),
              ),
              if (readOnly)
                _commentsSection(theme, (doc['comments'] as List? ?? const [])),
              if (_isMaster &&
                  doc['sharedWith'] is List &&
                  (doc['sharedWith'] as List).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                  child: Text(
                    'Compartilhado · ${doc['isReadOnly'] == true ? 'somente leitura' : 'editável'}',
                    style: TextStyle(
                      color: theme.ink.withValues(alpha: .55),
                      fontSize: 10,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _commentsSection(_NotebookTheme theme, List comments) => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
    decoration: BoxDecoration(
      border: Border(
        top: BorderSide(color: theme.border.withValues(alpha: .6)),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Anotações à margem',
          style: TextStyle(
            color: theme.ink,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
        for (final item in comments.whereType<Map>().take(3))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${item['authorName'] ?? 'Jogador'}: ${item['content'] ?? ''}',
              style: TextStyle(
                color: theme.ink.withValues(alpha: .8),
                fontSize: 11,
              ),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _comment,
                style: TextStyle(color: theme.ink, fontSize: 12),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Adicionar uma anotação privada…',
                  hintStyle: TextStyle(color: theme.ink.withValues(alpha: .45)),
                ),
              ),
            ),
            IconButton(
              onPressed: _addComment,
              icon: const Icon(Icons.send_rounded, color: _lime, size: 18),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _emptyEditor() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.auto_stories_outlined,
          size: 44,
          color: Colors.white24,
        ),
        const SizedBox(height: 12),
        Text(
          _folder == 'received'
              ? 'Nenhum documento recebido'
              : 'Seu caderno está vazio',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Crie uma anotação para começar.',
          style: TextStyle(color: Colors.white38, fontSize: 12),
        ),
        if (_folder != 'received') ...[
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _newDocument,
            icon: const Icon(Icons.add),
            label: const Text('Novo documento'),
          ),
        ],
      ],
    ),
  );
}

class _NotebookHeader extends StatelessWidget {
  const _NotebookHeader({
    required this.isMaster,
    required this.saving,
    required this.onNew,
    required this.onRefresh,
  });
  final bool isMaster;
  final ValueListenable<String> saving;
  final VoidCallback onNew;
  final VoidCallback onRefresh;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    decoration: const BoxDecoration(
      color: Color(0xFF0F1320),
      border: Border(bottom: BorderSide(color: Color(0xFF343A2D))),
    ),
    child: Row(
      children: [
        const Icon(Icons.auto_stories_rounded, color: _lime, size: 19),
        const SizedBox(width: 9),
        const Expanded(
          child: Text(
            'CADERNO & HANDOUTS',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.1,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        ValueListenableBuilder<String>(
          valueListenable: saving,
          builder: (context, value, _) => Text(
            value,
            style: const TextStyle(fontSize: 10, color: Colors.white38),
          ),
        ),
        IconButton(
          onPressed: onRefresh,
          tooltip: 'Atualizar',
          icon: const Icon(Icons.refresh, size: 18),
        ),
        if (!isMaster)
          FilledButton.icon(
            onPressed: onNew,
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Nova anotação'),
          ),
        if (isMaster)
          FilledButton.icon(
            onPressed: onNew,
            icon: const Icon(Icons.note_add_outlined, size: 16),
            label: const Text('Nova pista'),
          ),
      ],
    ),
  );
}

class _FolderBar extends StatelessWidget {
  const _FolderBar({
    required this.folder,
    required this.isMaster,
    required this.onSelect,
  });
  final String folder;
  final bool isMaster;
  final ValueChanged<String> onSelect;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(8),
    decoration: const BoxDecoration(
      color: Color(0xFF070A11),
      border: Border(right: BorderSide(color: Color(0xFF2C3028))),
    ),
    child: Column(
      children: [
        _FolderButton(
          label: 'Meu Diário',
          icon: Icons.edit_note_rounded,
          selected: folder == 'mine',
          onTap: () => onSelect('mine'),
        ),
        _FolderButton(
          label: 'Documentos Recebidos',
          icon: Icons.inbox_outlined,
          selected: folder == 'received',
          onTap: () => onSelect('received'),
        ),
        if (isMaster)
          _FolderButton(
            label: 'Rascunhos do Mestre',
            icon: Icons.visibility_off_outlined,
            selected: folder == 'drafts',
            onTap: () => onSelect('drafts'),
          ),
      ],
    ),
  );
}

class _FolderButton extends StatelessWidget {
  const _FolderButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    selected: selected,
    selectedTileColor: const Color(0xFF29331E),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    leading: Icon(icon, size: 18, color: selected ? _lime : Colors.white54),
    title: Text(
      label,
      style: TextStyle(
        fontSize: 11,
        color: selected ? Colors.white : Colors.white70,
      ),
    ),
    onTap: onTap,
  );
}

class _DocumentList extends StatelessWidget {
  const _DocumentList({
    required this.documents,
    required this.selectedId,
    required this.onSelect,
  });
  final List<Map<String, dynamic>> documents;
  final String? selectedId;
  final ValueChanged<Map<String, dynamic>> onSelect;
  @override
  Widget build(BuildContext context) => ListView.builder(
    padding: const EdgeInsets.all(8),
    itemCount: documents.length,
    itemBuilder: (context, index) {
      final document = documents[index];
      final selected = document['id'] == selectedId;
      return Card(
        color: selected ? const Color(0xFF101522) : const Color(0xFF0F1320),
        child: ListTile(
          dense: true,
          selected: selected,
          leading: Icon(
            document['isReadOnly'] == true
                ? Icons.lock_outline
                : Icons.description_outlined,
            size: 17,
            color: _lime,
          ),
          title: Text(
            document['title'] as String? ?? 'Sem título',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
          subtitle: Text(
            document['themeTemplate'] as String? ?? 'journal',
            style: const TextStyle(fontSize: 9, color: Colors.white38),
          ),
          onTap: () => onSelect(document),
        ),
      );
    },
  );
}

class _EditorToolbar extends StatelessWidget {
  const _EditorToolbar({
    required this.theme,
    required this.preview,
    required this.onPreview,
    required this.onBold,
    required this.onItalic,
    required this.onHeading,
    required this.onQuote,
    required this.onChecklist,
    required this.onImage,
    required this.onTag,
  });
  final _NotebookTheme theme;
  final bool preview;
  final VoidCallback onPreview,
      onBold,
      onItalic,
      onHeading,
      onQuote,
      onChecklist,
      onImage;
  final ValueChanged<String> onTag;
  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 2,
    children: [
      IconButton(
        tooltip: 'Negrito',
        onPressed: onBold,
        icon: Icon(Icons.format_bold, color: theme.ink),
      ),
      IconButton(
        tooltip: 'Itálico',
        onPressed: onItalic,
        icon: Icon(Icons.format_italic, color: theme.ink),
      ),
      IconButton(
        tooltip: 'Título',
        onPressed: onHeading,
        icon: Icon(Icons.title, color: theme.ink),
      ),
      IconButton(
        tooltip: 'Citação',
        onPressed: onQuote,
        icon: Icon(Icons.format_quote, color: theme.ink),
      ),
      IconButton(
        tooltip: 'Checklist de missão',
        onPressed: onChecklist,
        icon: Icon(Icons.checklist, color: theme.ink),
      ),
      IconButton(
        tooltip: 'Inserir imagem',
        onPressed: onImage,
        icon: Icon(Icons.image_outlined, color: theme.ink),
      ),
      for (final tag in ['NPC', 'Poderes', 'Pista'])
        TextButton(
          onPressed: () => onTag(tag),
          child: Text(
            '#$tag',
            style: TextStyle(color: theme.accent, fontSize: 11),
          ),
        ),
      TextButton.icon(
        onPressed: onPreview,
        icon: Icon(
          preview ? Icons.edit_outlined : Icons.visibility_outlined,
          size: 16,
        ),
        label: Text(preview ? 'Editar' : 'Prévia'),
        style: TextButton.styleFrom(foregroundColor: theme.accent),
      ),
    ],
  );
}

class _MarkdownPreview extends StatelessWidget {
  const _MarkdownPreview({required this.source, required this.theme});
  final String source;
  final _NotebookTheme theme;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: source.split('\n').map(_buildLine).toList(),
  );

  Widget _buildLine(String line) {
    final image = RegExp(
      r'^!\[([^\]]*)\]\(data:image/[^;]+;base64,([A-Za-z0-9+/=]+)\)$',
    ).firstMatch(line);
    if (image != null) {
      try {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Image.memory(
            base64Decode(image.group(2)!),
            height: 220,
            fit: BoxFit.contain,
            alignment: Alignment.centerLeft,
            semanticLabel: image.group(1),
          ),
        );
      } catch (_) {
        return const Text('[Imagem inválida]');
      }
    }
    if (line.startsWith('### '))
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: _rich(line.substring(4), 17, true),
      );
    if (line.startsWith('## '))
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: _rich(line.substring(3), 21, true),
      );
    if (line.startsWith('# '))
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: _rich(line.substring(2), 26, true),
      );
    if (line.startsWith('> '))
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.only(left: 12),
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: theme.accent, width: 3)),
        ),
        child: _rich(line.substring(2), 15, false, italic: true),
      );
    if (line.startsWith('- [ ] '))
      return _rich('☐  ${line.substring(6)}', 15, false);
    if (line.startsWith('- [x] ') || line.startsWith('- [X] '))
      return _rich('☑  ${line.substring(6)}', 15, false, strike: true);
    if (line.startsWith('- ') || line.startsWith('* '))
      return _rich('•  ${line.substring(2)}', 15, false);
    if (line.trim().isEmpty) return const SizedBox(height: 8);
    return _rich(line, 15, false);
  }

  Widget _rich(
    String value,
    double size,
    bool bold, {
    bool italic = false,
    bool strike = false,
  }) {
    final pattern = RegExp(r'(\*\*[^*]+\*\*|\*[^*]+\*|`[^`]+`|#[\w-]+)');
    final spans = <TextSpan>[];
    var cursor = 0;
    for (final match in pattern.allMatches(value)) {
      if (match.start > cursor)
        spans.add(TextSpan(text: value.substring(cursor, match.start)));
      final token = match.group(0)!;
      if (token.startsWith('**')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        );
      } else if (token.startsWith('*')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      } else if (token.startsWith('`')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: TextStyle(
              fontFamily: 'monospace',
              backgroundColor: theme.ink.withValues(alpha: .08),
            ),
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: token,
            style: TextStyle(color: theme.accent, fontWeight: FontWeight.bold),
          ),
        );
      }
      cursor = match.end;
    }
    if (cursor < value.length)
      spans.add(TextSpan(text: value.substring(cursor)));
    return RichText(
      text: TextSpan(
        style: TextStyle(
          color: theme.ink,
          fontFamily: theme.font,
          fontSize: size,
          height: 1.6,
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          fontStyle: italic ? FontStyle.italic : FontStyle.normal,
          decoration: strike ? TextDecoration.lineThrough : TextDecoration.none,
        ),
        children: spans,
      ),
    );
  }
}

class _NotebookTheme {
  const _NotebookTheme(
    this.paper,
    this.ink,
    this.border,
    this.accent,
    this.font,
    this.radius,
  );
  final Color paper, ink, border, accent;
  final String font;
  final double radius;
  static _NotebookTheme fromId(String id) => switch (id) {
    'parchment' => const _NotebookTheme(
      Color(0xFFE6D2A8),
      Color(0xFF342719),
      Color(0xFF8B6B3D),
      Color(0xFF8F3828),
      'Georgia',
      4,
    ),
    'archive' => const _NotebookTheme(
      Color(0xFFD7D8CE),
      Color(0xFF242720),
      Color(0xFF777A6D),
      Color(0xFF7C2D2D),
      'Courier New',
      2,
    ),
    'cyberpunk' => const _NotebookTheme(
      Color(0xFF111B2A),
      Color(0xFFE0FAFF),
      Color(0xFF24596A),
      Color(0xFF4DE8F2),
      'monospace',
      12,
    ),
    _ => const _NotebookTheme(
      Color(0xFFF1EFDF),
      Color(0xFF35342D),
      Color(0xFFC7C3B2),
      Color(0xFF667D38),
      'Courier New',
      6,
    ),
  };
}

class _PaperTexturePainter extends CustomPainter {
  const _PaperTexturePainter(this.template, this.theme);
  final String template;
  final _NotebookTheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    final rule = Paint()
      ..color = theme.border.withValues(
        alpha: template == 'cyberpunk' ? .16 : .25,
      )
      ..strokeWidth = 1;
    if (template == 'journal' || template == 'archive') {
      for (var y = 30.0; y < size.height; y += 27) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), rule);
      }
      if (template == 'journal') {
        final margin = Paint()
          ..color = const Color(0xFFB9645D).withValues(alpha: .25)
          ..strokeWidth = 1.4;
        canvas.drawLine(Offset(48, 0), Offset(48, size.height), margin);
      } else {
        final stamp = Paint()
          ..color = theme.accent.withValues(alpha: .35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(size.width - 150, 18, 120, 40),
            const Radius.circular(4),
          ),
          stamp,
        );
      }
    } else if (template == 'cyberpunk') {
      for (var x = 0.0; x < size.width; x += 28) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), rule);
      }
      for (var y = 0.0; y < size.height; y += 28) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), rule);
      }
    } else {
      for (var i = 0; i < 42; i++) {
        final x = ((i * 97) % 997) / 997 * size.width;
        final y = ((i * 193) % 991) / 991 * size.height;
        canvas.drawCircle(Offset(x, y), 1.1 + (i % 3) * .45, rule);
      }
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.transparent, theme.accent.withValues(alpha: .08)],
          ).createShader(Offset.zero & size),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PaperTexturePainter oldDelegate) =>
      oldDelegate.template != template || oldDelegate.theme != theme;
}
