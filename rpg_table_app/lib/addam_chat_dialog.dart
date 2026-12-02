import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import 'campaign_access_screen.dart';

const _addamAccent = Color(0xFF00D2FF);
const _addamPanel = Color(0xFF0F1320);
const bool addamEnabled = bool.fromEnvironment(
  'ADDAM_ENABLED',
  defaultValue: false,
);

class _AddamImage {
  const _AddamImage({
    required this.id,
    required this.prompt,
    required this.width,
    required this.height,
    required this.createdByName,
  });

  factory _AddamImage.fromJson(Map<String, dynamic> json) => _AddamImage(
    id: json['id'] as String,
    prompt: json['prompt'] as String? ?? '',
    width: (json['width'] as num?)?.toInt() ?? 1024,
    height: (json['height'] as num?)?.toInt() ?? 1024,
    createdByName: json['createdByName'] as String? ?? '',
  );

  final String id;
  final String prompt;
  final int width;
  final int height;
  final String createdByName;
}

class _AddamMessage {
  _AddamMessage(
    this.role,
    this.content, {
    this.image,
    this.pendingImage = false,
  });
  final String role;
  final String content;
  final _AddamImage? image;
  final bool pendingImage;
}

class _ImageSize {
  const _ImageSize(this.label, this.width, this.height);
  final String label;
  final int width;
  final int height;
}

const _imageSizes = [
  _ImageSize('Quadrado', 1024, 1024),
  _ImageSize('Retrato', 768, 1024),
  _ImageSize('Paisagem', 1024, 768),
];

Future<void> showAddamChat(
  BuildContext context, {
  required String apiBase,
  required CampaignAccess access,
  required String gameSystem,
  required Future<void> Function() onCharacterCreated,
}) => showDialog<void>(
  context: context,
  builder: (_) => _AddamChatDialog(
    apiBase: apiBase,
    access: access,
    gameSystem: gameSystem,
    onCharacterCreated: onCharacterCreated,
    enabled: addamEnabled,
  ),
);

class _AddamChatDialog extends StatefulWidget {
  const _AddamChatDialog({
    required this.apiBase,
    required this.access,
    required this.gameSystem,
    required this.onCharacterCreated,
    required this.enabled,
  });
  final String apiBase;
  final CampaignAccess access;
  final String gameSystem;
  final Future<void> Function() onCharacterCreated;
  final bool enabled;

  @override
  State<_AddamChatDialog> createState() => _AddamChatDialogState();
}

class _AddamChatDialogState extends State<_AddamChatDialog> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_AddamMessage> _messages = addamEnabled
      ? [
          _AddamMessage(
            'assistant',
            'Olá! Sou o Addam. Posso ajudar com personagens, NPCs e criaturas.',
          ),
        ]
      : [];
  List<String> _suggestions = addamEnabled
      ? const [
          'Me ajude a criar um personagem',
          'Crie um conceito de NPC',
          'Pinte o vilão da campanha',
        ]
      : const [];
  bool _sending = false;
  bool _imageMode = false;
  _ImageSize _imageSize = _imageSizes.first;
  int _cooldownLeft = 0;
  Timer? _cooldownTimer;
  String? _error;

  String get _route =>
      '${widget.apiBase}/campaigns/${widget.access.campaignId}/addam';
  Map<String, String> get _authHeaders => {
    'Authorization': 'Bearer ${widget.access.token}',
  };
  String _imageUrl(String imageId) => '$_route/images/$imageId';

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send([String? suggested]) async {
    if (!widget.enabled) return;
    final text = (suggested ?? _input.text).trim();
    if (text.isEmpty || _sending) return;
    if (_imageMode) {
      if (_cooldownLeft > 0) return;
      await _generateImage(text);
      return;
    }
    if (_isCharacterCreationRequest(text)) {
      await _createCharacterFromRequest(text, spawn: _shouldSpawnOnBoard(text));
      return;
    }
    _input.clear();
    setState(() {
      _sending = true;
      _error = null;
      _messages.add(_AddamMessage('user', text));
    });
    _jumpToBottom();
    try {
      final response = await http
          .post(
            Uri.parse('$_route/chat'),
            headers: {..._authHeaders, 'Content-Type': 'application/json'},
            body: jsonEncode({'message': text, 'history': _history()}),
          )
          .timeout(const Duration(seconds: 75));
      final result = _decode(response);
      if (response.statusCode >= 400) {
        throw Exception(result['error'] ?? 'O Addam não conseguiu responder.');
      }
      if (!mounted) return;
      setState(() {
        _messages.add(
          _AddamMessage(
            'assistant',
            result['reply'] as String? ?? 'Não consegui montar uma resposta.',
          ),
        );
        _suggestions = (result['suggestions'] as List? ?? const [])
            .whereType<String>()
            .take(3)
            .toList();
      });
      _jumpToBottom();
    } catch (error) {
      if (mounted)
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  bool _shouldSpawnOnBoard(String text) => RegExp(
    r'\b(no mapa|ao mapa|no tabuleiro|ao tabuleiro|em jogo|na mesa|para o mapa|pro mapa)\b',
    caseSensitive: false,
  ).hasMatch(text);

  bool _isCharacterCreationRequest(String text) {
    if (_shouldSpawnOnBoard(text)) return true;
    final hasCreationVerb = RegExp(
      r'\b(cria|crie|criar|monta|monte|faça|faca|fazer|gera|gere|gerar|adiciona|adicionar)\b',
      caseSensitive: false,
    ).hasMatch(text);
    final hasCharacterSubject = RegExp(
      r'\b(ficha|personagem|npc|criatura|monstro|inimigo|aliado)\b',
      caseSensitive: false,
    ).hasMatch(text);
    return hasCreationVerb && hasCharacterSubject;
  }

  Future<void> _createCharacterFromRequest(
    String description, {
    required bool spawn,
  }) async {
    if (!widget.enabled) return;
    _input.clear();
    final index = _messages.length + 1;
    setState(() {
      _sending = true;
      _error = null;
      _messages.add(_AddamMessage('user', description));
      _messages.add(
        _AddamMessage(
          'assistant',
          spawn
              ? 'Preparando a ficha e o retrato do token…'
              : 'Preparando a ficha…',
          pendingImage: spawn,
        ),
      );
    });
    _jumpToBottom();
    try {
      final draftResponse = await http
          .post(
            Uri.parse('$_route/character-draft'),
            headers: {..._authHeaders, 'Content-Type': 'application/json'},
            body: jsonEncode({'description': description}),
          )
          .timeout(const Duration(seconds: 90));
      final draft = _decode(draftResponse);
      if (draftResponse.statusCode >= 400) {
        throw Exception(
          draft['error'] ?? 'O Addam não conseguiu preparar a ficha.',
        );
      }

      String? tokenImage;
      if (spawn) {
        final visualDescription = (draft['visualDescription'] as String? ?? '')
            .trim();
        final portraitSubject = visualDescription.isEmpty
            ? 'a faithful portrait of the character exactly as described by the user'
            : visualDescription;
        final imagePrompt =
            'Close-up character portrait of $portraitSubject, digital painting, fantasy RPG character art, detailed face, soft natural lighting, plain neutral softly blurred background, centered bust, no extra objects, no unrequested actions, no background action.';
        final imageResponse = await http
            .post(
              Uri.parse('$_route/image'),
              headers: {..._authHeaders, 'Content-Type': 'application/json'},
              body: jsonEncode({
                'prompt': imagePrompt,
                'width': 768,
                'height': 1024,
              }),
            )
            .timeout(const Duration(seconds: 150));
        final imageResult = _decode(imageResponse);
        if (imageResponse.statusCode >= 400) {
          final retry = (imageResult['retryAfterSeconds'] as num?)?.toInt();
          if (retry != null && retry > 0) _startCooldown(retry);
          throw Exception(
            imageResult['error'] ?? 'Não consegui gerar o retrato do token.',
          );
        }
        tokenImage = await _downloadTokenImage(imageResult['id'] as String);
      }

      final name = (draft['name'] as String? ?? 'Aventureiro').trim();
      final kind = switch (draft['kind']) {
        'npc' => 'npc',
        'creature' => 'creature',
        _ => 'character',
      };
      final rawFields = draft['fields'];
      final fields = rawFields is Map
          ? rawFields.map(
              (key, value) => MapEntry(key.toString(), value.toString()),
            )
          : <String, String>{};
      final characterRequest = <String, dynamic>{
        'name': name,
        'player': '',
        'className': draft['className'] as String? ?? '',
        'level': (draft['level'] as num?)?.toInt() ?? 1,
        'hp': (draft['hp'] as num?)?.toInt() ?? 10,
        'maxHp': (draft['maxHp'] as num?)?.toInt() ?? 10,
        'sheetFields': fields,
        'system': widget.gameSystem,
        'kind': kind,
        'visibleToPlayers': false,
        if (tokenImage != null) 'tokenImage': tokenImage,
        if (spawn) 'x': 50,
        if (spawn) 'y': 50,
      };
      final createResponse = await http
          .post(
            Uri.parse(
              '${widget.apiBase}/campaigns/${widget.access.campaignId}/characters',
            ),
            headers: {..._authHeaders, 'Content-Type': 'application/json'},
            body: jsonEncode(characterRequest),
          )
          .timeout(const Duration(seconds: 20));
      final created = _decode(createResponse);
      if (createResponse.statusCode >= 400) {
        throw Exception(created['error'] ?? 'Não foi possível salvar a ficha.');
      }
      await widget.onCharacterCreated();
      if (!mounted) return;
      setState(() {
        _messages[index] = _AddamMessage(
          'assistant',
          spawn
              ? 'Ficha de $name criada e token posicionado no centro do tabuleiro.'
              : 'Ficha de $name criada para ${widget.gameSystem}.',
        );
      });
      _jumpToBottom();
    } catch (error) {
      if (!mounted) return;
      final message = error.toString().replaceFirst('Exception: ', '');
      setState(() {
        _messages[index] = _AddamMessage(
          'assistant',
          'Não consegui concluir a criação: $message',
        );
      });
      _jumpToBottom();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<String> _downloadTokenImage(String imageId) async {
    final response = await http.get(
      Uri.parse(_imageUrl(imageId)),
      headers: _authHeaders,
    );
    if (response.statusCode >= 400)
      throw Exception('Não consegui baixar o retrato gerado.');
    final decoded = img.decodeImage(response.bodyBytes);
    if (decoded == null)
      throw Exception('O serviço de imagens retornou um formato inválido.');
    final side = decoded.width < decoded.height
        ? decoded.width
        : decoded.height;
    final cropped = img.copyCrop(
      decoded,
      x: (decoded.width - side) ~/ 2,
      y: (decoded.height - side) ~/ 2,
      width: side,
      height: side,
    );
    final token = img.copyResize(cropped, width: 256, height: 256);
    final png = Uint8List.fromList(img.encodePng(token));
    if (png.length > 2 * 1024 * 1024)
      throw Exception('O retrato ficou grande demais para usar como token.');
    return base64Encode(png);
  }

  Future<void> _generateImage(String prompt) async {
    if (!widget.enabled) return;
    _input.clear();
    final index = _messages.length + 1;
    setState(() {
      _sending = true;
      _error = null;
      _messages.add(_AddamMessage('user', prompt));
      _messages.add(_AddamMessage('assistant', prompt, pendingImage: true));
    });
    _jumpToBottom();
    try {
      final response = await http
          .post(
            Uri.parse('$_route/image'),
            headers: {..._authHeaders, 'Content-Type': 'application/json'},
            body: jsonEncode({
              'prompt': prompt,
              'width': _imageSize.width,
              'height': _imageSize.height,
            }),
          )
          .timeout(const Duration(seconds: 150));
      final result = _decode(response);
      if (response.statusCode >= 400) {
        final retry = (result['retryAfterSeconds'] as num?)?.toInt();
        if (retry != null && retry > 0) _startCooldown(retry);
        throw Exception(
          result['error'] ?? 'O Addam não conseguiu pintar a imagem.',
        );
      }
      final image = _AddamImage.fromJson(result);
      if (!mounted) return;
      setState(() {
        _messages[index] = _AddamMessage('assistant', prompt, image: image);
      });
      _jumpToBottom();
    } catch (error) {
      if (!mounted) return;
      final message = error.toString().replaceFirst('Exception: ', '');
      setState(() {
        if (index < _messages.length)
          _messages[index] = _AddamMessage(
            'assistant',
            'Não consegui gerar esta imagem: $message',
          );
        else
          _error = message;
      });
      _jumpToBottom();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  List<Map<String, String>> _history() => _messages
      .skip(1)
      .take(_messages.length - 2)
      .where((message) => message.image == null && !message.pendingImage)
      .map((message) => {'role': message.role, 'content': message.content})
      .toList();

  Map<String, dynamic> _decode(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : {};
    } catch (_) {
      return {};
    }
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    setState(() => _cooldownLeft = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _cooldownLeft = _cooldownLeft > 1 ? _cooldownLeft - 1 : 0);
      if (_cooldownLeft <= 0) timer.cancel();
    });
  }

  Future<void> _saveImage(_AddamImage image) async {
    try {
      final response = await http.get(
        Uri.parse('${_imageUrl(image.id)}?download=true'),
        headers: _authHeaders,
      );
      if (response.statusCode >= 400)
        throw Exception('Não foi possível baixar esta imagem.');
      final type = response.headers['content-type'] ?? 'image/png';
      final extension = type.contains('jpeg') || type.contains('jpg')
          ? 'jpg'
          : type.contains('webp')
          ? 'webp'
          : 'png';
      await FilePicker.saveFile(
        fileName: 'addam-${image.id}.$extension',
        bytes: response.bodyBytes,
        mimeType: type.split(';').first,
      );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
    }
  }

  void _previewImage(_AddamImage image) => showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: const Color(0xFF0E100C),
      insetPadding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: InteractiveViewer(
              maxScale: 4,
              child: Image.network(
                _imageUrl(image.id),
                headers: _authHeaders,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Não foi possível carregar a imagem.',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    image.prompt,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Colors.white60),
                  ),
                ),
                IconButton(
                  tooltip: 'Baixar',
                  onPressed: () => _saveImage(image),
                  icon: const Icon(
                    Icons.download_outlined,
                    color: _addamAccent,
                  ),
                ),
                IconButton(
                  tooltip: 'Fechar',
                  onPressed: () => Navigator.pop(dialogContext),
                  icon: const Icon(Icons.close, color: Colors.white60),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> _openGallery() async {
    if (!widget.enabled) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _AddamGalleryDialog(
        apiBase: widget.apiBase,
        access: widget.access,
        onPreview: _previewImage,
      ),
    );
  }

  void _jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients)
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
    });
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: _addamPanel,
    insetPadding: const EdgeInsets.all(18),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xFF273044)),
    ),
    child: SizedBox(
      width: 620,
      height: 660,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 15, 12, 13),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFF101522),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.auto_awesome, color: _addamAccent),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Addam · conselheiro HomeDice',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFF3F6FF),
                        ),
                      ),
                      Text(
                        'Contexto: ${widget.gameSystem} · ${widget.access.campaignName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white54,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Galeria da campanha',
                  onPressed: widget.enabled ? _openGallery : null,
                  icon: const Icon(
                    Icons.photo_library_outlined,
                    color: Colors.white60,
                  ),
                ),
                IconButton(
                  tooltip: 'Fechar',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white60),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFF252B3A)),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
            color: widget.enabled
                ? _addamAccent.withValues(alpha: .08)
                : const Color(0xFF221A2A),
            child: Text(
              widget.enabled
                  ? 'Imagens geradas para esta campanha ficam na galeria HomeDice.'
                  : 'Addam está desativado durante a fase de testes. Chat, criação assistida e imagens estão indisponíveis.',
              style: TextStyle(
                fontSize: 10,
                color: widget.enabled
                    ? Colors.white60
                    : const Color(0xFFE6C9FF),
                fontWeight: widget.enabled
                    ? FontWeight.normal
                    : FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length + (_sending && !_imageMode ? 1 : 0),
              itemBuilder: (context, index) {
                if (_sending && !_imageMode && index == _messages.length) {
                  return const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _addamAccent,
                        ),
                      ),
                    ),
                  );
                }
                return _buildMessage(_messages[index]);
              },
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: Color(0xFFFFB4A6),
                    fontSize: 10,
                  ),
                ),
              ),
            ),
          if (_suggestions.isNotEmpty)
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: _suggestions
                    .map(
                      (suggestion) => Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: ActionChip(
                          label: Text(
                            suggestion,
                            style: const TextStyle(fontSize: 10),
                          ),
                          onPressed:
                              !widget.enabled ||
                                  _sending ||
                                  (_imageMode && _cooldownLeft > 0)
                              ? null
                              : () => _send(suggestion),
                          side: const BorderSide(color: Color(0xFF273044)),
                          backgroundColor: _addamPanel,
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          _buildModeBar(),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    enabled: widget.enabled,
                    controller: _input,
                    minLines: 1,
                    maxLines: 4,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: !widget.enabled
                          ? 'Addam desativado nesta fase de testes'
                          : _imageMode
                          ? 'Descreva a cena que o Addam deve pintar…'
                          : 'Peça uma ideia para a campanha…',
                      filled: true,
                      fillColor: _addamPanel,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(11),
                        borderSide: const BorderSide(color: Color(0xFF273044)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(11),
                        borderSide: const BorderSide(color: Color(0xFF273044)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: _imageMode ? 'Gerar imagem' : 'Enviar',
                  onPressed: !widget.enabled || _sending || _cooldownLeft > 0
                      ? null
                      : _send,
                  icon: Icon(
                    _imageMode ? Icons.brush_outlined : Icons.send_rounded,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: _addamAccent,
                    foregroundColor: const Color(0xFF061018),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildModeBar() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: Row(
      children: [
        _modeChip('Conversa', Icons.chat_bubble_outline, !_imageMode, () {
          setState(() => _imageMode = false);
        }),
        const SizedBox(width: 6),
        _modeChip('Imagem', Icons.image_outlined, _imageMode, () {
          setState(() => _imageMode = true);
        }),
        const Spacer(),
        if (_imageMode && _cooldownLeft > 0)
          Text(
            'Aguarde ${_cooldownLeft}s',
            style: const TextStyle(fontSize: 10, color: Color(0xFFFFD08A)),
          )
        else if (_imageMode)
          DropdownButtonHideUnderline(
            child: DropdownButton<_ImageSize>(
              value: _imageSize,
              dropdownColor: _addamPanel,
              isDense: true,
              style: const TextStyle(fontSize: 10, color: Colors.white70),
              icon: const Icon(
                Icons.aspect_ratio,
                size: 15,
                color: Colors.white54,
              ),
              items: _imageSizes
                  .map(
                    (size) =>
                        DropdownMenuItem(value: size, child: Text(size.label)),
                  )
                  .toList(),
              onChanged: !widget.enabled || _sending
                  ? null
                  : (size) {
                      if (size != null) setState(() => _imageSize = size);
                    },
            ),
          ),
      ],
    ),
  );

  Widget _modeChip(
    String label,
    IconData icon,
    bool selected,
    VoidCallback onTap,
  ) => InkWell(
    onTap: !widget.enabled || _sending ? null : onTap,
    borderRadius: BorderRadius.circular(9),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFF101522) : _addamPanel,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: selected ? _addamAccent : const Color(0xFF273044),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: selected ? _addamAccent : Colors.white54),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: selected ? _addamAccent : Colors.white60,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildMessage(_AddamMessage message) {
    final own = message.role == 'user';
    final hasImage = message.image != null || message.pendingImage;
    final bubble = Container(
      constraints: BoxConstraints(maxWidth: hasImage ? 420 : 480),
      margin: const EdgeInsets.only(bottom: 9),
      padding: EdgeInsets.all(hasImage ? 9 : 12),
      decoration: BoxDecoration(
        color: own ? const Color(0xFF101522) : _addamPanel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: own ? const Color(0xFF273044) : const Color(0xFF252B3A),
        ),
      ),
      child: message.pendingImage
          ? _buildPendingImage(message.content)
          : message.image != null
          ? _buildImageCard(message.image!)
          : SelectableText(
              message.content,
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: Colors.white.withValues(alpha: .9),
              ),
            ),
    );
    return Align(
      alignment: own ? Alignment.centerRight : Alignment.centerLeft,
      child: bubble,
    );
  }

  Widget _buildImageCard(_AddamImage image) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: AspectRatio(
          aspectRatio: image.width / image.height,
          child: Image.network(
            _imageUrl(image.id),
            headers: _authHeaders,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, progress) => progress == null
                ? child
                : const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _addamAccent,
                      ),
                    ),
                  ),
            errorBuilder: (_, _, _) => const Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Não foi possível carregar a imagem.',
                  style: TextStyle(fontSize: 11, color: Colors.white60),
                ),
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 0, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                image.prompt,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, color: Colors.white54),
              ),
            ),
            IconButton(
              tooltip: 'Ampliar',
              visualDensity: VisualDensity.compact,
              onPressed: () => _previewImage(image),
              icon: const Icon(
                Icons.zoom_out_map,
                size: 17,
                color: Colors.white54,
              ),
            ),
            IconButton(
              tooltip: 'Baixar',
              visualDensity: VisualDensity.compact,
              onPressed: () => _saveImage(image),
              icon: const Icon(
                Icons.download_outlined,
                size: 17,
                color: _addamAccent,
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _buildPendingImage(String prompt) => SizedBox(
    width: 320,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: _imageSize.width / _imageSize.height,
          child: Container(
            decoration: BoxDecoration(
              color: _addamPanel,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF252B3A)),
            ),
            child: const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _addamAccent,
                    ),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Pintando a cena…',
                    style: TextStyle(fontSize: 11, color: Colors.white60),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Pode levar até um minuto.',
                    style: TextStyle(fontSize: 9, color: Colors.white38),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 2),
          child: Text(
            prompt,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: Colors.white54),
          ),
        ),
      ],
    ),
  );
}

class _AddamGalleryDialog extends StatefulWidget {
  const _AddamGalleryDialog({
    required this.apiBase,
    required this.access,
    required this.onPreview,
  });

  final String apiBase;
  final CampaignAccess access;
  final ValueChanged<_AddamImage> onPreview;

  @override
  State<_AddamGalleryDialog> createState() => _AddamGalleryDialogState();
}

class _AddamGalleryDialogState extends State<_AddamGalleryDialog> {
  List<_AddamImage> _images = const [];
  bool _loading = true;
  String? _error;

  String get _route =>
      '${widget.apiBase}/campaigns/${widget.access.campaignId}/addam/images';
  Map<String, String> get _headers => {
    'Authorization': 'Bearer ${widget.access.token}',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await http.get(Uri.parse(_route), headers: _headers);
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 400) {
        throw Exception(
          body is Map
              ? body['error'] ?? 'Não foi possível carregar a galeria.'
              : 'Não foi possível carregar a galeria.',
        );
      }
      if (!mounted) return;
      setState(() {
        _images = (body as List)
            .whereType<Map<String, dynamic>>()
            .map(_AddamImage.fromJson)
            .toList();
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

  Future<void> _save(_AddamImage image) async {
    try {
      final response = await http.get(
        Uri.parse('$_route/${image.id}?download=true'),
        headers: _headers,
      );
      if (response.statusCode >= 400)
        throw Exception('Não foi possível baixar esta imagem.');
      final type = response.headers['content-type'] ?? 'image/png';
      final extension = type.contains('jpeg') || type.contains('jpg')
          ? 'jpg'
          : type.contains('webp')
          ? 'webp'
          : 'png';
      await FilePicker.saveFile(
        fileName: 'addam-${image.id}.$extension',
        bytes: response.bodyBytes,
        mimeType: type.split(';').first,
      );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
    }
  }

  Future<void> _delete(_AddamImage image) async {
    try {
      final response = await http.delete(
        Uri.parse('$_route/${image.id}'),
        headers: _headers,
      );
      if (response.statusCode >= 400)
        throw Exception('Não foi possível remover a imagem.');
      setState(() => _images = _images.where((i) => i.id != image.id).toList());
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: _addamPanel,
    insetPadding: const EdgeInsets.all(24),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: Color(0xFF273044)),
    ),
    child: SizedBox(
      width: 720,
      height: 560,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 10, 10),
            child: Row(
              children: [
                const Icon(
                  Icons.photo_library_outlined,
                  color: _addamAccent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Imagens da campanha',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFF3F6FF),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Fechar',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white60),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFF252B3A)),
          Expanded(child: _body()),
        ],
      ),
    ),
  );

  Widget _body() {
    if (_loading)
      return const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2, color: _addamAccent),
        ),
      );
    if (_error != null)
      return Center(
        child: Text(
          _error!,
          style: const TextStyle(color: Color(0xFFFFB4A6), fontSize: 11),
        ),
      );
    if (_images.isEmpty)
      return const Center(
        child: Text(
          'Nenhuma imagem gerada ainda.\nUse o modo Imagem no chat do Addam.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: Colors.white54),
        ),
      );
    return GridView.builder(
      padding: const EdgeInsets.all(14),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 230,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: .82,
      ),
      itemCount: _images.length,
      itemBuilder: (context, index) {
        final image = _images[index];
        return Container(
          decoration: BoxDecoration(
            color: _addamPanel,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF252B3A)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(9),
                  ),
                  child: InkWell(
                    onTap: () => widget.onPreview(image),
                    child: Image.network(
                      '$_route/${image.id}',
                      headers: _headers,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, progress) =>
                          progress == null
                          ? child
                          : const Center(
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _addamAccent,
                                ),
                              ),
                            ),
                      errorBuilder: (_, _, _) => const Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          size: 18,
                          color: Colors.white38,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(9, 6, 4, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        image.prompt,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 9,
                          color: Colors.white54,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Baixar',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _save(image),
                      icon: const Icon(
                        Icons.download_outlined,
                        size: 16,
                        color: _addamAccent,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remover',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _delete(image),
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 16,
                        color: Colors.white38,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
