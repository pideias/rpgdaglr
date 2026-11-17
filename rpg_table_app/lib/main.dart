import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart'
    show PointerScrollEvent, kMiddleMouseButton, kSecondaryMouseButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'campaign_access_screen.dart';
import 'campaign_documents_panel.dart';
import 'campaign_notebook_screen.dart';
import 'addam_chat_dialog.dart';
import 'board_viewport.dart';
import 'token_crop_dialog.dart';
import 'sheet_import.dart';
import 'voice_screen.dart';
import 'map_editor_screen.dart';
import 'map_editor_models.dart';
import 'dice_roller.dart';
import 'browser_context_menu_stub.dart'
    if (dart.library.js_interop) 'browser_context_menu_web.dart' as browser_context_menu;
import 'pdf_editor_frame_stub.dart'
    if (dart.library.js_interop) 'pdf_editor_frame_web.dart' as pdf_editor_frame;
import 'syndicate_frame_stub.dart'
    if (dart.library.js_interop) 'syndicate_frame_web.dart' as syndicate_frame;

const _bg = Color(0xFF10120F);
const _panel = Color(0xFF191C18);
const _line = Color(0xFF2A2E28);
const _accent = Color(0xFFC8F169);

void main() => runApp(const RpgTableApp());

class RpgTableApp extends StatelessWidget {
  const RpgTableApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Mesa — RPG virtual',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: _bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _accent,
        brightness: Brightness.dark,
      ),
      fontFamily: 'Arial',
      useMaterial3: true,
    ),
    home: const HomePage(),
  );
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  String get _api => kIsWeb ? '${Uri.base.origin}/api' : 'http://localhost:5080/api';

  void _enterRoom(BuildContext context, {required bool isMaster}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CampaignAccessScreen(
          apiBase: _api,
          initialIsMaster: isMaster,
          onAccess: (access) => Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (_) => GameRoomPage(access: access)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 950;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0.65, -0.65),
            radius: 1.25,
            colors: [Color(0xFF252C1D), _bg, _bg],
            stops: [0, .48, 1],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 22 : 48,
                  vertical: compact ? 24 : 34,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: const Color(0xFF2B3422),
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(color: const Color(0xFF465336)),
                          ),
                          child: const Icon(
                            Icons.auto_awesome,
                            color: _accent,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'MESA',
                          style: TextStyle(
                            fontSize: 16,
                            letterSpacing: 2,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const _SyndicateStandalonePage(),
                            ),
                          ),
                          icon: const Icon(Icons.tune_rounded, size: 17),
                          label: Text(
                            compact ? 'Sindicato' : 'Sindicato · Criador de sistemas',
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: compact ? 54 : 82),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF20291A),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: const Color(0xFF3E4C2D)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.circle, size: 7, color: _accent),
                          SizedBox(width: 8),
                          Text(
                            'PORTAL DE CAMPANHAS · RPG ONLINE',
                            style: TextStyle(
                              fontSize: 9,
                              letterSpacing: 1.1,
                              color: Colors.white70,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Aventureiros,\na mesa está aberta.',
                      style: TextStyle(
                        fontSize: compact ? 42 : 64,
                        height: 1.04,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -2,
                      ),
                    ),
                    const SizedBox(height: 17),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 500),
                      child: const Text(
                        'Crie um mundo como mestre ou entre na campanha do seu grupo com um código de convite. Ordem Paranormal, D&D e sistemas do Sindicato.',
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.65,
                          color: Colors.white60,
                        ),
                      ),
                    ),
                    SizedBox(height: compact ? 35 : 48),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(compact ? 18 : 26),
                      decoration: BoxDecoration(
                        color: const Color(0xDD191C18),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFF343A2D)),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x33000000),
                            blurRadius: 35,
                            offset: Offset(0, 16),
                          ),
                        ],
                      ),
                      child: compact
                          ? _sessionCard(context, compact: true)
                          : Row(
                              children: [
                                Expanded(
                                  child: _sessionCard(context, compact: false),
                                ),
                                const SizedBox(width: 24),
                                _MapPreview(),
                              ],
                            ),
                    ),
                    const SizedBox(height: 30),
                    if (!compact)
                      const Row(
                        children: [
                          _HomeFeature(
                            icon: Icons.map_outlined,
                            title: 'Mesa tática',
                            detail: 'Mapas, móveis, tokens e fog of war.',
                          ),
                          SizedBox(width: 26),
                          _HomeFeature(
                            icon: Icons.casino_outlined,
                            title: 'Fichas por sistema',
                            detail: 'Personagens, NPCs e criaturas.',
                          ),
                          SizedBox(width: 26),
                          _HomeFeature(
                            icon: Icons.graphic_eq_rounded,
                            title: 'Diário da aventura',
                            detail: 'Anotações e documentos da campanha.',
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sessionCard(BuildContext context, {required bool compact}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Row(
        children: [
          Icon(Icons.local_fire_department_outlined, color: _accent, size: 18),
          SizedBox(width: 7),
          Text(
            'ACESSO À CAMPANHA',
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1.2,
              color: Colors.white54,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
      const SizedBox(height: 15),
      const Text(
        'Reúna sua guilda',
        style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 6),
      const Text(
        'Crie uma mesa ou continue sua aventura',
        style: TextStyle(fontSize: 12, color: Colors.white54),
      ),
      const SizedBox(height: 20),
      Wrap(
        spacing: 9,
        runSpacing: 9,
        children: [
          _EntryButton(
            label: 'Criar campanha · Mestre',
            icon: Icons.shield_outlined,
            primary: true,
            onPressed: () => _enterRoom(context, isMaster: true),
          ),
          _EntryButton(
            label: 'Entrar com convite · Jogador',
            icon: Icons.person_outline,
            onPressed: () => _enterRoom(context, isMaster: false),
          ),
        ],
      ),
    ],
  );
}

class _EntryButton extends StatelessWidget {
  const _EntryButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.primary = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) => primary
      ? FilledButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 17),
          label: Text(label),
          style: FilledButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: const Color(0xFF1D2414),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            textStyle: const TextStyle(fontWeight: FontWeight.bold),
          ),
        )
      : OutlinedButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 17),
          label: Text(label),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFF41463D)),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
        );
}

class _MapPreview extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: 220,
    height: 142,
    decoration: BoxDecoration(
      color: const Color(0xFF20251C),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFF39412F)),
    ),
    child: Stack(
      children: [
        Positioned.fill(child: CustomPaint(painter: _DungeonGridPainter())),
        const Positioned(
          left: 49,
          top: 37,
          child: _PreviewMapToken(color: Color(0xFFC8F169)),
        ),
        Positioned(
          right: 48,
          top: 71,
          child: _PreviewMapToken(color: Color(0xFFB78AF2)),
        ),
        Positioned(
          left: 117,
          bottom: 24,
          child: _PreviewMapToken(color: Color(0xFFE7A36E)),
        ),
        Center(
          child: Icon(Icons.castle_outlined, color: Colors.white12, size: 64),
        ),
      ],
    ),
  );
}

class _DungeonGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF9CA889).withValues(alpha: .14)
      ..strokeWidth = 1;
    for (var x = 12.0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 12.0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PreviewMapToken extends StatelessWidget {
  const _PreviewMapToken({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: 15,
    height: 15,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white70, width: 2),
      boxShadow: [
        BoxShadow(
          color: color.withValues(alpha: .45),
          blurRadius: 12,
          spreadRadius: 2,
        ),
      ],
    ),
  );
}

class _HomeFeature extends StatelessWidget {
  const _HomeFeature({
    required this.icon,
    required this.title,
    required this.detail,
  });
  final IconData icon;
  final String title, detail;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: _accent),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                detail,
                style: const TextStyle(
                  fontSize: 10,
                  color: Colors.white54,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class GameCharacter {
  GameCharacter(Map<String, dynamic> json)
    : id = json['id'] as String,
      name = json['name'] as String,
      player = json['player'] as String,
      className = json['className'] as String,
      system = json['system'] as String? ?? 'D&D 5e',
      kind = json['kind'] as String? ?? 'character',
      canViewSheet = json['canViewSheet'] != false,
      tokenImage = json['tokenImage'] as String?,
      visibleToPlayers = json['visibleToPlayers'] == true,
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
      sheetFields = (json['sheetFields'] as Map<String, dynamic>? ?? {}).map(
        (key, value) => MapEntry(key, value.toString()),
      );

  final String id, name, player, className, system, kind;
  final String? tokenImage;
  final bool canViewSheet, visibleToPlayers;
  final int level, hp, maxHp;
  double x, y, tokenScale, tokenRotation;
  final Color color;
  final Map<String, String> sheetFields;
}

class ActivityItem {
  ActivityItem(Map<String, dynamic> json)
    : text = json['text'] as String,
      time = json['time'] as String,
      type = json['type'] as String;
  final String text, time, type;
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

  DateTime? get effectiveExpirationUtc =>
      isPermanent ? null : expiresAtUtc ?? createdAtUtc.add(const Duration(seconds: 5));
}
class _CharacterManagerScreen extends StatefulWidget {
  const _CharacterManagerScreen({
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
  final _pasteController = TextEditingController();
  final _nameController = TextEditingController();
  final _playerController = TextEditingController();
  final _classController = TextEditingController();
  ImportedCharacter? _preview;
  String _importKind = 'character';
  String? _error;
  bool _importing = false;
  bool _loadingLink = false;

  Map<String, dynamic>? _getSyndicateSystem() {
    try {
      final raw = widget.systemDefinition ?? syndicate_frame.readSavedSyndicateSystemJson();
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _syncWithCris(GameCharacter character) async {
    final sourceUrl = character.sheetFields['cris.url'];
    if (sourceUrl == null || sourceUrl.isEmpty || _importing) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _panel,
        title: const Text('Sincronizar com o C.R.I.S.?'),
        content: Text(
          'A ficha “${character.name}” será atualizada com os dados atuais do C.R.I.S. '
          'Os dados da ficha no app serão substituídos pelos dados importados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sincronizar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _importing = true);
    try {
      final previewUri = Uri.parse(
        '${widget.apiBase}/session/demo/characters/import/cris-preview',
      ).replace(queryParameters: {'url': sourceUrl});
      final previewResponse = await http
          .get(previewUri)
          .timeout(const Duration(seconds: 30));
      final preview = jsonDecode(previewResponse.body) as Map<String, dynamic>;
      if (previewResponse.statusCode >= 400) {
        throw Exception(preview['error'] ?? 'Não foi possível ler a ficha do C.R.I.S.');
      }

      final fields = (preview['sheetFields'] as Map<String, dynamic>? ?? {})
          .map((key, value) => MapEntry(key, value.toString()));
      final update = <String, dynamic>{
        'name': preview['name'] ?? character.name,
        'player': character.player,
        'className': preview['className'] ?? character.className,
        'level': preview['level'] ?? character.level,
        'hp': preview['hp'] ?? character.hp,
        'maxHp': preview['maxHp'] ?? character.maxHp,
        'sheetFields': fields,
        'system': preview['system'] ?? character.system,
        'kind': character.kind,
        'visibleToPlayers': character.visibleToPlayers,
      };
      final updateResponse = await http.put(
        Uri.parse(
          '${widget.apiBase}/campaigns/${widget.campaignId}/characters/${character.id}',
        ),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode(update),
      );
      final result = jsonDecode(updateResponse.body) as Map<String, dynamic>;
      if (updateResponse.statusCode >= 400) {
        throw Exception(result['error'] ?? 'Não foi possível atualizar a ficha.');
      }

      if (mounted) await widget.onImported();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ficha sincronizada com o C.R.I.S.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _createCharacter({GameCharacter? existing}) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final player = TextEditingController(text: widget.isMaster ? existing?.player ?? '' : widget.displayName);
    final className = TextEditingController(text: existing?.className ?? '');
    final level = TextEditingController(text: '${existing?.level ?? 1}');
    final hp = TextEditingController(text: '${existing?.hp ?? 10}');
    final maxHp = TextEditingController(text: '${existing?.maxHp ?? 10}');
    final custom = _getSyndicateSystem();
    final customName = (custom?['name'] as String?)?.trim() ?? '';
    final systems = <String>{'Ordem Paranormal', 'D&D 5e', if (customName.isNotEmpty) customName, widget.gameSystem, if (existing != null) existing.system}.toList();
    final campaignSystem = widget.gameSystem == 'Sistema do Sindicato' && customName.isNotEmpty
        ? customName
        : widget.gameSystem;
    var selectedSystem = existing?.system ?? (systems.contains(campaignSystem) ? campaignSystem : 'D&D 5e');
    var selectedKind = existing?.kind ?? 'character';
    var visibleToPlayers = existing?.visibleToPlayers ?? false;
    Uint8List? tokenImage = existing?.tokenImage == null ? null : base64Decode(existing!.tokenImage!);
    final fieldControllers = <String, TextEditingController>{};

    List<String> attributesFor(String system) {
      if (system == 'Ordem Paranormal') {
        return [
          'NEX', 'Sanidade', 'PE', 'Defesa', 'Força', 'Agilidade', 'Intelecto',
          'Presença', 'Vigor', 'Perícias', 'Poderes', 'Rituais',
          'Ataques / dano', 'Inventário', 'Anotações',
        ];
      }
      if (system == 'D&D 5e') {
        return [
          'Classe de Armadura', 'Iniciativa', 'Deslocamento', 'Proficiência', 'XP',
          'Força', 'Destreza', 'Constituição', 'Inteligência', 'Sabedoria', 'Carisma',
          'Testes de resistência', 'Perícias', 'Ataques / dano', 'Magias',
          'Equipamento', 'Traços / habilidades', 'Anotações',
        ];
      }
      final attributes = custom?['attributes'];
      if (system == customName && attributes is List) {
        return attributes.whereType<Map>().map((item) => item['name']?.toString() ?? '').where((item) => item.isNotEmpty).take(30).toList();
      }
      return [];
    }

    void ensureAttributeControllers(String system) {
      for (final attribute in attributesFor(system)) {
        fieldControllers.putIfAbsent(attribute, () => TextEditingController(text: existing?.sheetFields[attribute] ?? ''));
      }
    }
    ensureAttributeControllers(selectedSystem);

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: _panel,
          title: Text(existing != null ? 'Editar ficha' : widget.isMaster ? 'Criar ficha de combate' : 'Criar personagem'),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.isMaster)
                    DropdownButtonFormField<String>(
                      initialValue: selectedKind,
                      decoration: const InputDecoration(labelText: 'Tipo de ficha'),
                      items: const [
                        DropdownMenuItem(value: 'character', child: Text('Personagem')),
                        DropdownMenuItem(value: 'npc', child: Text('NPC')),
                        DropdownMenuItem(value: 'creature', child: Text('Criatura / monstro')),
                      ],
                      onChanged: (value) => setDialogState(() => selectedKind = value ?? 'character'),
                    ),
                  TextField(controller: name, decoration: const InputDecoration(labelText: 'Nome')),
                  if (widget.isMaster)
                    TextField(controller: player, decoration: const InputDecoration(labelText: 'Jogador responsável (opcional)')),
                  TextField(controller: className, decoration: const InputDecoration(labelText: 'Classe, origem ou tipo')),
                  DropdownButtonFormField<String>(
                    initialValue: selectedSystem,
                    decoration: const InputDecoration(labelText: 'Sistema da ficha'),
                    items: systems.map((system) => DropdownMenuItem(value: system, child: Text(system))).toList(),
                    onChanged: (value) => setDialogState(() {
                      selectedSystem = value ?? selectedSystem;
                      ensureAttributeControllers(selectedSystem);
                    }),
                  ),
                  Row(children: [
                    Expanded(child: TextField(controller: level, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nível / ND'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: hp, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'PV atual'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: maxHp, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'PV máximo'))),
                  ]),
                  if (attributesFor(selectedSystem).isNotEmpty) ...[
                    const Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.only(top: 12), child: Text('Atributos do sistema', style: TextStyle(color: _accent, fontWeight: FontWeight.bold)))),
                    ...attributesFor(selectedSystem).map((attribute) => TextField(
                      controller: fieldControllers[attribute],
                      decoration: InputDecoration(labelText: attribute),
                    )),
                  ],
                  OutlinedButton.icon(
                    onPressed: () async {
                      final file = await FilePicker.pickFile(
                        type: FileType.custom,
                        allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
                      );
                      if (file == null) return;
                      final imageLength = await file.length();
                      if (imageLength == null || imageLength == 0 || imageLength > 12 * 1024 * 1024) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Escolha uma imagem de até 12 MB.')),
                          );
                        }
                        return;
                      }
                      final bytes = await file.readAsBytes();
                      if (!context.mounted) return;
                      final cropped = await showTokenCropDialog(context, bytes);
                      if (!context.mounted) return;
                      if (cropped != null) setDialogState(() => tokenImage = cropped);
                    },
                    icon: Icon(tokenImage == null ? Icons.add_photo_alternate_outlined : Icons.check_circle_outline),
                    label: Text(tokenImage == null ? 'Adicionar e recortar token' : 'Trocar imagem do token'),
                  ),
                  if (tokenImage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: CircleAvatar(radius: 30, backgroundImage: MemoryImage(tokenImage!)),
                    ),
                  if (widget.isMaster)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Permitir que jogadores vejam esta ficha', style: TextStyle(fontSize: 12)),
                      value: visibleToPlayers,
                      onChanged: (value) => setDialogState(() => visibleToPlayers = value),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancelar')),
            FilledButton.icon(
              onPressed: () {
                if (name.text.trim().isEmpty) return;
                final fields = Map<String, String>.from(existing?.sheetFields ?? const {});
                for (final attribute in attributesFor(selectedSystem)) {
                  final value = fieldControllers[attribute]?.text.trim() ?? '';
                  if (value.isEmpty) {
                    fields.remove(attribute);
                  } else {
                    fields[attribute] = value;
                  }
                }
                Navigator.pop(dialogContext, {
                  'name': name.text.trim(),
                  'player': player.text.trim(),
                  'className': className.text.trim(),
                  'level': int.tryParse(level.text) ?? 1,
                  'hp': int.tryParse(hp.text) ?? 10,
                  'maxHp': int.tryParse(maxHp.text) ?? 10,
                  'sheetFields': fields,
                  'system': selectedSystem,
                  'kind': selectedKind,
                  'visibleToPlayers': visibleToPlayers,
                  if (tokenImage != null) 'tokenImage': base64Encode(tokenImage!),
                });
              },
              icon: const Icon(Icons.auto_awesome, size: 16),
              label: Text(existing == null ? 'Salvar ficha' : 'Salvar alterações'),
            ),
          ],
        ),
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
      final response = existing == null
          ? await http.post(
              Uri.parse('${widget.apiBase}/campaigns/${widget.campaignId}/characters'),
              headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${widget.token}'},
              body: jsonEncode(result),
            )
          : await http.put(
              Uri.parse('${widget.apiBase}/campaigns/${widget.campaignId}/characters/${existing.id}'),
              headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${widget.token}'},
              body: jsonEncode(result),
            );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400) throw Exception(body['error'] ?? 'Não foi possível salvar a ficha.');
      await widget.onImported();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(existing == null ? 'Ficha adicionada à campanha.' : 'Ficha atualizada.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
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
        allowedExtensions: ['json', 'csv', 'txt'],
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
        throw Exception(result['error'] ?? 'Não consegui ler essa ficha pelo link.');
      }
      final fields = (result['sheetFields'] as Map<String, dynamic>? ?? {})
          .map((key, value) => MapEntry(key, value.toString()));
      final imported = ImportedCharacter(
        name: result['name'] as String? ?? '',
        player: result['player'] as String? ?? '',
        className: result['className'] as String? ?? '',
        level: (result['level'] as num?)?.toInt() ?? 1,
        hp: (result['hp'] as num?)?.toInt() ?? 10,
        maxHp: (result['maxHp'] as num?)?.toInt() ?? 10,
        fields: fields,
        system: result['system'] as String? ?? 'Ordem Paranormal',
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
        setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loadingLink = false);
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
      );
      final response = await http.post(
        Uri.parse('${widget.apiBase}/campaigns/${widget.campaignId}/characters'),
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
                color: const Color(0xFF2B3422),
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
                color: const Color(0xFF20291A),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF3E4C2D)),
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
            label: Text(widget.isMaster ? 'Criar personagem, NPC ou criatura' : 'Criar personagem'),
            style: FilledButton.styleFrom(backgroundColor: _accent, foregroundColor: const Color(0xFF1D2414), padding: const EdgeInsets.symmetric(vertical: 13)),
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
            label: const Text('Falar com o Addam'),
            style: OutlinedButton.styleFrom(foregroundColor: _accent, side: const BorderSide(color: Color(0xFF485339)), padding: const EdgeInsets.symmetric(vertical: 11)),
          ),
        ),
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
          'Cole um link compatível ou importe JSON/CSV. A ficha é organizada em seções e os campos extras são preservados.',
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
            fillColor: const Color(0xFF121410),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: _line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: const BorderSide(color: _line)),
          ),
        ),
        const SizedBox(height: 7),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _loadingLink ? null : _previewCrisLink,
            icon: _loadingLink
                ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.cloud_download_outlined, size: 17),
            label: Text(_loadingLink ? 'Lendo ficha do site…' : 'Ler ficha pelo link'),
            style: OutlinedButton.styleFrom(foregroundColor: _accent, side: const BorderSide(color: Color(0xFF485339)), padding: const EdgeInsets.symmetric(vertical: 12)),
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
              side: const BorderSide(color: Color(0xFF485339)),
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
            fillColor: const Color(0xFF121410),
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
              decoration: const InputDecoration(labelText: 'Importar como', isDense: true),
              items: const [
                DropdownMenuItem(value: 'character', child: Text('Personagem')),
                DropdownMenuItem(value: 'npc', child: Text('NPC')),
                DropdownMenuItem(value: 'creature', child: Text('Criatura / monstro')),
              ],
              onChanged: (value) => setState(() => _importKind = value ?? 'character'),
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
            'Nível ${_preview!.level} · PV ${_preview!.hp}/${_preview!.maxHp} · ${_preview!.fields.length} campos extras',
            style: const TextStyle(fontSize: 10, color: Colors.white54),
          ),
          if (_preview!.fields.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              _preview!.fields.entries
                  .take(6)
                  .map((entry) => '${entry.key}: ${entry.value}')
                  .join('  ·  '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 9, color: Colors.white38),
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
                foregroundColor: const Color(0xFF1D2414),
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
          child: Icon(character.kind == 'creature' ? Icons.pest_control_rodent : character.kind == 'npc' ? Icons.person_search_outlined : Icons.person_outline, color: character.color),
      ),
      title: Text(
        character.name,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (character.sheetFields['cris.url']?.isNotEmpty == true)
            IconButton(
              tooltip: 'Sincronizar com o C.R.I.S.',
              onPressed: widget.isMaster || character.player == widget.displayName
                  ? () => _syncWithCris(character)
                  : null,
              icon: const Icon(Icons.sync, size: 17),
            ),
          IconButton(
            tooltip: 'Editar ficha',
            onPressed: widget.isMaster || character.player == widget.displayName
                ? () => _createCharacter(existing: character)
                : null,
            icon: const Icon(Icons.edit_outlined, size: 16),
          ),
        ],
      ),
      subtitle: Text(
        character.canViewSheet
            ? '$kindLabel · ${character.system} · ${character.className} · Nv. ${character.level} · PV ${character.hp}/${character.maxHp} · ${character.player}'
            : '$kindLabel · ${character.system} · Ficha privada',
        style: const TextStyle(fontSize: 10, color: Colors.white54),
      ),
      iconColor: _accent,
      collapsedIconColor: Colors.white54,
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      children: !character.canViewSheet
          ? [
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Ficha completa não autorizada pelo mestre.', style: TextStyle(fontSize: 10, color: Colors.white38)),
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
          : [_ImportedSheetDetails(character: character)],
    ),
  );
  }
}

enum _CharacterDetailsView { full, status, inventory }

class _ImportedSheetDetails extends StatelessWidget {
  const _ImportedSheetDetails({
    required this.character,
    this.view = _CharacterDetailsView.full,
  });
  final GameCharacter character;
  final _CharacterDetailsView view;

  String _field(String name) => character.sheetFields[name] ?? '';

  List<Map<String, dynamic>> _list(String name) {
    final raw = _field(name);
    if (raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
        }
      } catch (_) {}
    }

    // O importador do C.R.I.S. achata listas em chaves como skills[0].name.
    final pattern = RegExp('^${RegExp.escape(name)}\\[(\\d+)\\]\\.(.+)\$');
    final grouped = <int, Map<String, dynamic>>{};
    for (final entry in character.sheetFields.entries) {
      final match = pattern.firstMatch(entry.key);
      if (match == null) continue;
      final index = int.tryParse(match.group(1)!);
      if (index == null) continue;
      grouped.putIfAbsent(index, () => <String, dynamic>{})[match.group(2)!] = entry.value;
    }
    final sortedEntries = grouped.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return sortedEntries.map((entry) => entry.value).toList();
  }

  String _plainText(Object? value) => (value?.toString() ?? '')
      .replaceAll(RegExp(r'<\s*br\s*/?\s*>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</\s*(p|div|li)\s*>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&#x27;', "'")
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  String _value(Map<String, dynamic> entry, String key) =>
      _plainText(entry[key]);

  String _attributeLabel(String value) => switch (value.toUpperCase()) {
    'FOR' => 'Força',
    'AGI' => 'Agilidade',
    'INT' => 'Intelecto',
    'PRE' => 'Presença',
    'VIG' => 'Vigor',
    'CON' => 'Constituição',
    'DEX' => 'Destreza',
    'STR' => 'Força',
    _ => value,
  };

  int? _attributeDice(Map<String, dynamic> skill) {
    final key = switch (_value(skill, 'attribute').toUpperCase()) {
      'FOR' || 'STR' => 'attributes.str',
      'AGI' || 'DEX' => 'attributes.dex',
      'INT' => 'attributes.int',
      'PRE' => 'attributes.pre',
      'VIG' || 'CON' => 'attributes.con',
      _ => '',
    };
    return key.isEmpty ? null : int.tryParse(_field(key));
  }

  int _skillBonus(Map<String, dynamic> skill) {
    final importedBonus = int.tryParse(_value(skill, 'bonus'));
    if (importedBonus != null) return importedBonus;
    final training = int.tryParse(_value(skill, 'trainingDegree')) ?? 0;
    final other = int.tryParse(_value(skill, 'otherBonus')) ?? 0;
    return training + other;
  }

  Widget _skillRollBadge(Map<String, dynamic> skill) {
    final dice = _attributeDice(skill);
    final bonus = _skillBonus(skill);
    final loadPenalty = _value(skill, 'loadPenalty').toLowerCase() == 'true';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF29321F),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: const Color(0xFF536638)),
          ),
          child: Text(
            '${dice == null ? '—' : '${dice}d20'}  ${bonus >= 0 ? '+' : ''}$bonus',
            style: const TextStyle(
              color: _accent,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (loadPenalty) ...[
          const SizedBox(width: 5),
          const Tooltip(
            message: 'Esta perícia pode sofrer penalidade de carga.',
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Color(0xFF3A2B20),
                borderRadius: BorderRadius.all(Radius.circular(6)),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.fitness_center, size: 12, color: Color(0xFFE5A66D)),
                    SizedBox(width: 3),
                    Text('Carga', style: TextStyle(fontSize: 9, color: Color(0xFFE5A66D))),
                  ],
                ),
              ),
            ),
          ),
        ],
        const SizedBox(width: 5),
        const Icon(Icons.expand_more, color: Colors.white54, size: 20),
      ],
    );
  }

  String _friendlyLabel(String key) {
    const labels = {
      'uid': 'Identificador externo',
      'proficiencies': 'Proficiências',
      'isNexLevelOn': 'NEX por nível',
      'bonusDefense': 'Bônus de defesa',
      'backgroundName': 'Origem',
      'currentSan': 'Sanidade atual',
      'maxSan': 'Sanidade máxima',
      'currentPe': 'PE atual',
      'maxPe': 'PE máximo',
      'movement': 'Deslocamento',
      'peTurn': 'PE por turno',
      'description.anotation': 'Anotações',
      'description.physical': 'Aparência',
      'description.personal': 'Personalidade',
      'description.history': 'Histórico',
      'description.goal': 'Objetivo',
    };
    if (labels.containsKey(key)) return labels[key]!;
    final words = key
        .replaceAll(RegExp(r'([a-z])([A-Z])'), r'$1 $2')
        .replaceAll(RegExp(r'[._]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (words.isEmpty) return key;
    return words[0].toUpperCase() + words.substring(1);
  }

  String _friendlyValue(String value) => switch (value.toLowerCase()) {
    'true' => 'Sim',
    'false' => 'Não',
    _ => _plainText(value),
  };

  List<MapEntry<String, String>> _extraFields() {
    final knownLists = {'skills', 'attacks', 'powers', 'rituals', 'inventory'};
    return character.sheetFields.entries
        .where((entry) {
          final key = entry.key;
          if (key.startsWith('cris.') || key == 'uid') return false;
          if (knownLists.contains(key)) return false;
          final listMatch = RegExp(r'^([^.\[]+)\[\d+\]\..+$').firstMatch(key);
          return listMatch == null || !knownLists.contains(listMatch.group(1));
        })
        .map((entry) => MapEntry(_friendlyLabel(entry.key), entry.value))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    const attributes = [
      ('FOR', 'attributes.str'),
      ('AGI', 'attributes.dex'),
      ('INT', 'attributes.int'),
      ('PRE', 'attributes.pre'),
      ('VIG', 'attributes.con'),
    ];
    final skillRows = _list('skills');
    final attackRows = _list('attacks');
    final powerRows = _list('powers');
    final ritualRows = _list('rituals');
    final inventoryRows = _list('inventory');
    final descriptionKeys = [
      ('Anotações', 'description.anotation'),
      ('Aparência', 'description.physical'),
      ('Personalidade', 'description.personal'),
      ('Histórico', 'description.history'),
      ('Objetivo', 'description.goal'),
    ];
    final showOverview = view != _CharacterDetailsView.inventory;
    final showLists = view != _CharacterDetailsView.status;
    final isFullSheet = view == _CharacterDetailsView.full;
    final hasAttributes = attributes.any((attribute) => _field(attribute.$2).isNotEmpty);
    final sanity = [_field('currentSan'), _field('maxSan')]
        .where((value) => value.isNotEmpty)
        .join(' / ');
    const statusKeys = {'isNexLevelOn', 'bonusDefense', 'proficiencies'};
    final statusFields = character.sheetFields.entries
        .where((entry) => statusKeys.contains(entry.key) && entry.value.isNotEmpty)
        .toList();
    final hasLists = skillRows.isNotEmpty || attackRows.isNotEmpty ||
        powerRows.isNotEmpty || ritualRows.isNotEmpty || inventoryRows.isNotEmpty;
    final hasDescriptions = descriptionKeys.any((item) => _field(item.$2).isNotEmpty);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showOverview)
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              _info('ORIGEM', _field('backgroundName')),
              _info('NEX', _field('nex')),
              _info('PE / TURNO', _field('peTurn')),
              _info('DESLOCAMENTO', _field('movement').isEmpty ? '' : '${_field('movement')} m'),
              _info('SANIDADE', sanity),
            ].where((item) => item != null).cast<Widget>().toList(),
          ),
        if (showOverview && hasAttributes) ...[
          const SizedBox(height: 12),
          _sectionTitle('ATRIBUTOS'),
          const SizedBox(height: 7),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: attributes.where((item) => _field(item.$2).isNotEmpty).map((item) => Container(
              width: 66,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(color: const Color(0xFF22261F), borderRadius: BorderRadius.circular(9), border: Border.all(color: _line)),
              child: Column(children: [
                Text(_field(item.$2), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _accent)),
                Text(item.$1, style: const TextStyle(fontSize: 9, letterSpacing: .7, color: Colors.white60, fontWeight: FontWeight.bold)),
              ]),
            )).toList(),
          ),
        ],
        if (view == _CharacterDetailsView.status && statusFields.isNotEmpty) ...[
          const SizedBox(height: 14),
          _sectionTitle('DEFESA E PROFICIÊNCIAS'),
          ...statusFields.map((entry) => _rowCard(
            _friendlyLabel(entry.key),
            _friendlyValue(entry.value),
          )),
        ],
        if (showLists && skillRows.isNotEmpty) ...[
          const SizedBox(height: 14),
          _sectionTitle('PERÍCIAS · ${skillRows.length}'),
          ...skillRows.map((skill) {
            final parts = <String>[];
            final attribute = _value(skill, 'attribute');
            final bonus = _value(skill, 'bonus');
            final training = int.tryParse(_value(skill, 'trainingDegree')) ?? 0;
            if (attribute.isNotEmpty) parts.add(_attributeLabel(attribute));
            if (bonus.isNotEmpty && bonus != '0') parts.add('Bônus +$bonus');
            if (training > 0) parts.add('Treinada');
            if (training == 0 && _value(skill, 'onlyTrained').toLowerCase() == 'true') {
              parts.add('Exige treino');
            }
            return _rowCard(
              _value(skill, 'name'),
              parts.join(' · '),
              detail: _value(skill, 'description'),
              trailing: _skillRollBadge(skill),
            );
          }),
        ],
        if (showLists && attackRows.isNotEmpty) ...[
          const SizedBox(height: 14),
          _sectionTitle('COMBATE'),
          ...attackRows.map((attack) {
            final damage = _value(attack, 'damage');
            final damageType = _value(attack, 'damageType');
            final criticalRange = _value(attack, 'criticalRange');
            final criticalExtra = int.tryParse(_value(attack, 'criticalMult'));
            final details = <String>[
              if (damage.isNotEmpty) 'Dano $damage ${damageType.isEmpty ? '' : '· $damageType'}',
              if (criticalRange.isNotEmpty) 'Crítico $criticalRange${criticalExtra == null ? '' : '/x${criticalExtra + 1}'}',
            ];
            return _rowCard(
              _value(attack, 'name'),
              details.join(' · '),
              detail: _value(attack, 'description'),
            );
          }),
        ],
        if (showLists && powerRows.isNotEmpty) ...[
          const SizedBox(height: 14),
          _sectionTitle('HABILIDADES'),
          ...powerRows.map((item) => _rowCard(
            _value(item, 'name'),
            '',
            detail: _value(item, 'description'),
          )),
        ],
        if (showLists && ritualRows.isNotEmpty) ...[
          const SizedBox(height: 14),
          _sectionTitle('RITUAIS'),
          ...ritualRows.map((item) {
            final details = [
              _value(item, 'circle'),
              _value(item, 'execution'),
            ].where((value) => value.isNotEmpty).join(' · ');
            return _rowCard(
              _value(item, 'name'),
              details,
              detail: _value(item, 'description'),
            );
          }),
        ],
        if (showLists && inventoryRows.isNotEmpty) ...[
          const SizedBox(height: 14),
          _sectionTitle('INVENTÁRIO · ${inventoryRows.length}'),
          ...inventoryRows.map((item) {
            final tag = _value(item, 'tag');
            final slots = _value(item, 'slots');
            final details = [
              if (tag.isNotEmpty) tag,
              if (slots.isNotEmpty) 'Espaços $slots',
            ].join(' · ');
            return _rowCard(
              _value(item, 'name'),
              details,
              detail: _value(item, 'description'),
            );
          }),
        ],
        if (isFullSheet && hasDescriptions) ...[
          const SizedBox(height: 14),
          _sectionTitle('DESCRIÇÃO'),
          ...descriptionKeys.where((item) => _field(item.$2).isNotEmpty).map(
            (item) => _rowCard(item.$1, _plainText(_field(item.$2))),
          ),
        ],
        if (isFullSheet && _extraFields().isNotEmpty) ...[
          const SizedBox(height: 12),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 8),
            title: Text('Outros detalhes (${_extraFields().length})', style: const TextStyle(fontSize: 11, color: Colors.white54)),
            children: _extraFields().map((entry) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 2, child: Text(entry.key, style: const TextStyle(fontSize: 10, color: Colors.white54))),
                const SizedBox(width: 10),
                Expanded(flex: 3, child: SelectableText(_friendlyValue(entry.value), style: const TextStyle(fontSize: 10, color: Colors.white70))),
              ]),
            )).toList(),
          ),
        ],
        if (view == _CharacterDetailsView.status && !hasAttributes && statusFields.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Ainda não há atributos ou recursos detalhados nesta ficha.', style: TextStyle(color: Colors.white60)),
          ),
        if (view == _CharacterDetailsView.inventory && !hasLists)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Ainda não há perícias, equipamentos ou habilidades cadastrados nesta ficha.', style: TextStyle(color: Colors.white60)),
          ),
      ],
    );
  }

  Widget? _info(String label, String value) {
    if (value.isEmpty) return null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(color: const Color(0xFF22261F), borderRadius: BorderRadius.circular(7), border: Border.all(color: _line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 8, letterSpacing: .6, color: Colors.white54, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2), Text(value, style: const TextStyle(fontSize: 10, color: Colors.white70)),
      ]),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(title, style: const TextStyle(fontSize: 9, letterSpacing: .9, color: _accent, fontWeight: FontWeight.bold)),
  );

  Widget _rowCard(String title, String subtitle, {String detail = '', Widget? trailing}) => Container(
    margin: const EdgeInsets.only(bottom: 5),
    decoration: BoxDecoration(color: const Color(0xFF1D201B), borderRadius: BorderRadius.circular(8)),
    child: ExpansionTile(
      dense: true,
      tilePadding: const EdgeInsets.symmetric(horizontal: 10),
      childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      title: Text(title.isEmpty ? 'Sem nome' : title, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
      subtitle: subtitle.isEmpty ? null : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9, color: Colors.white54)),
      trailing: trailing,
      children: detail.isEmpty ? const [] : [Align(alignment: Alignment.centerLeft, child: Text(detail, style: const TextStyle(fontSize: 9, color: Colors.white70, height: 1.4)))],
    ),
  );
}

class GameRoomPage extends StatefulWidget {
  const GameRoomPage({super.key, required this.access});

  final CampaignAccess access;

  @override
  State<GameRoomPage> createState() => _GameRoomPageState();
}

class _GameRoomPageState extends State<GameRoomPage> {
  String get _api =>
      kIsWeb ? '${Uri.base.origin}/api' : 'http://localhost:5080/api';
  String get _campaignApi => '$_api/campaigns/${widget.access.campaignId}';
  bool get _isMaster => widget.access.isMaster;
  Map<String, String> get _authHeaders => {'Authorization': 'Bearer ${widget.access.token}'};
  Duration _serverClockOffset = Duration.zero;
  DateTime _serverNowUtc() => DateTime.now().toUtc().add(_serverClockOffset);
  final _client = http.Client();
  Timer? _refreshTimer;
  List<GameCharacter> _characters = [];
  List<Offset> _fogReveals = [];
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

  @override
  void initState() {
    super.initState();
    _loadSession();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _loadSession(quiet: true),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _client.close();
    super.dispose();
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
      final serverTime = json['serverTimeUtc'];
      if (serverTime is String) {
        final midpoint = requestStartedAt.add(Duration(
          microseconds: responseReceivedAt.difference(requestStartedAt).inMicroseconds ~/ 2,
        ));
        _serverClockOffset = DateTime.parse(serverTime).toUtc().difference(midpoint);
      }
      if (!mounted) return;
      setState(() {
        _roomName = json['name'] as String;
        _gameSystem = json['gameSystem'] as String;
        _systemDefinition = json['systemDefinition'] as String?;
        _members = (json['members'] as num?)?.toInt() ?? widget.access.members;
        _characters = (json['characters'] as List)
            .map((item) => GameCharacter(item as Map<String, dynamic>))
            .toList();
        _fogReveals = (json['fogReveals'] as List? ?? const [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .map((item) => Offset((item['x'] as num).toDouble(), (item['y'] as num).toDouble()))
            .toList();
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
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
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
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _leaveCampaign() async {
    try {
      await http.post(
        Uri.parse('$_campaignApi/logout'),
        headers: {'Authorization': 'Bearer ${widget.access.token}'},
      ).timeout(const Duration(seconds: 5));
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
  ) async {
    character.x = x.clamp(5, 95);
    character.y = y.clamp(8, 92);
    setState(() {});
    try {
      final response = await _client.post(
        Uri.parse('$_campaignApi/characters/${character.id}/move'),
        headers: {..._authHeaders, 'Content-Type': 'application/json'},
        body: jsonEncode({
          'role': _isMaster ? 'Mestre' : 'Jogador',
          'playerName': 'Você',
          'x': character.x.round(),
          'y': character.y.round(),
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
        body: jsonEncode({'tokenScale': tokenScale, 'tokenRotation': tokenRotation}),
      );
      if (response.statusCode >= 400) {
        final message =
            (jsonDecode(response.body) as Map<String, dynamic>)['error'] as String? ??
                'Não foi possível salvar o tamanho e a rotação do token.';
        throw Exception(message);
      }
    } catch (error) {
      await _loadSession(quiet: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<Map<String, dynamic>?> _rollDice(String notation) async {
    if (_rolling) return null;
    playDiceRollSound();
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
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 760;
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            _NavigationRail(
              compact: compact,
              selectedPage: _selectedPage,
              isMaster: _isMaster,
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
                            : 0,
                      children: [
                        SizedBox.expand(
                          child: compact
                              ? Column(
                                  children: [
                                    Expanded(
                                      child: _Board(
                                        characters: _characters,
                                        fogReveals: _fogReveals,
                                        onMove: _moveCharacter,
                                        onAppearanceChanged: _updateCharacterAppearance,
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
                                        token: widget.access.token,
                                        isMaster: _isMaster,
                                      ),
                                    ),
                                    SizedBox(
                                      height: 245,
                                      child: _RightPanel(
                                        characters: _characters,
                                        activity: _activity,
                                        lastRoll: _lastRoll,
                                        rolling: _rolling,
                                        onRoll: _rollDice,
                                        compact: true,
                                      ),
                                    ),
                                  ],
                                )
                              : Row(
                                  children: [
                                    Expanded(
                                      child: _Board(
                                        characters: _characters,
                                        fogReveals: _fogReveals,
                                        onMove: _moveCharacter,
                                        onAppearanceChanged: _updateCharacterAppearance,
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
                                        token: widget.access.token,
                                        isMaster: _isMaster,
                                      ),
                                    ),
                                    if (width >= 1050)
                                      SizedBox(
                                        width: 310,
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
                          child: _PdfEditorSessionScreen(access: widget.access, gameSystem: _gameSystem),
                        ),
                        SizedBox.expand(
                          child: _isMaster
                              ? MapEditorScreen(
                                  apiBase: _api,
                                  campaignId: widget.access.campaignId,
                                  token: widget.access.token,
                                )
                              : const SizedBox.shrink(),
                        ),
                        ],
                        ),
                        if (_selectedPage == 'board')
                          DiceRollerDock(
                            lastRoll: _lastRoll,
                            rolling: _rolling,
                            onRoll: _rollDice,
                          ),
                      ],
                    ),
                  ),
                  if (!compact) const _BottomBar(),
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
    required this.isMaster,
    required this.onSelectPage,
  });
  final bool compact;
  final String selectedPage;
  final bool isMaster;
  final ValueChanged<String> onSelectPage;

  @override
  Widget build(BuildContext context) => Container(
    width: compact ? 62 : 218,
    decoration: const BoxDecoration(
      color: Color(0xFF151713),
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
              const Icon(Icons.auto_awesome, color: _accent, size: 25),
              if (!compact) ...[
                const SizedBox(width: 10),
                const Text(
                  'MESA',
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
              'SUA MESA',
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
        if (isMaster)
          _NavItem(
            icon: Icons.map_outlined,
            label: 'Criador de mapas',
            active: selectedPage == 'mapEditor',
            compact: compact,
            onTap: () => onSelectPage('mapEditor'),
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
              color: const Color(0xFF20241C),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF343C2C)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.tips_and_updates_outlined, color: _accent, size: 18),
                SizedBox(height: 8),
                Text(
                  'Dica da mesa',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 4),
                Text(
                  'Arraste os tokens para mover seus personagens pelo mapa.',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white54,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        _NavItem(
          icon: Icons.settings_outlined,
          label: 'Configurações',
          compact: compact,
        ),
        const SizedBox(height: 10),
      ],
    ),
  );
}

class _SyndicateStandalonePage extends StatelessWidget {
  const _SyndicateStandalonePage();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: const Color(0xFF151713),
          title: const Text('Sindicato · Criador de sistemas'),
        ),
        body: Padding(
          padding: const EdgeInsets.all(10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: syndicate_frame.buildSyndicateFrame('${Uri.base.origin}/sindicato'),
          ),
        ),
      );
}

class _PdfEditorSessionScreen extends StatefulWidget {
  const _PdfEditorSessionScreen({required this.access, required this.gameSystem});

  final CampaignAccess access;
  final String gameSystem;

  @override
  State<_PdfEditorSessionScreen> createState() => _PdfEditorSessionScreenState();
}

class _PdfEditorSessionScreenState extends State<_PdfEditorSessionScreen> {
  final _documentsKey = GlobalKey<CampaignDocumentsPanelState>();
  bool _showPdfEditor = false;

  @override
  Widget build(BuildContext context) {
    final access = widget.access;
    final isMaster = access.isMaster;
    final role = isMaster ? 'master' : 'player';
    final url = '${Uri.base.origin}/pdf-editor/editar-texto?rpgRole=$role'
        '&campaignId=${Uri.encodeComponent(access.campaignId)}'
        '&participantId=${Uri.encodeComponent(access.participantId)}'
        '&campaignName=${Uri.encodeComponent(access.campaignName)}'
        '&gameSystem=${Uri.encodeComponent(widget.gameSystem)}';
    final apiBase = kIsWeb ? '${Uri.base.origin}/api' : 'http://localhost:5080/api';
    final viewKey = '${access.campaignId}-${access.participantId}';
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          decoration: const BoxDecoration(
            color: Color(0xFF151713),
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
                    onOpenPdf: (fileName, bytes) =>
                        pdf_editor_frame.sendPdfToEditor(viewKey, fileName, bytes),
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
                              throw StateError('A tela de documentos ainda não está pronta.');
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
          color: active ? const Color(0xFF2B3422) : Colors.transparent,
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

class _MusicTrack {
  _MusicTrack(Map<String, dynamic> json)
    : id = json['id'] as String,
      name = json['name'] as String,
      sizeBytes = (json['sizeBytes'] as num).toInt();
  final String id, name;
  final int sizeBytes;
}

class _MusicScreen extends StatefulWidget {
  const _MusicScreen({required this.apiBase, required this.campaignId, required this.token, required this.isMaster});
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
  Duration _position = Duration.zero, _duration = Duration.zero;
  double _volume = .75;
  bool _loading = true, _uploading = false, _commandPending = false;
  bool _polling = false, _audioEnabled = false;
  String? _error;

  String get _musicApi => '${widget.apiBase}/campaigns/${widget.campaignId}/music';
  Map<String, String> get _authHeaders => {'Authorization': 'Bearer ${widget.token}'};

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
      }),
    );
    _subscriptions.add(
      _player.onPlayerComplete.listen((_) {
        if (mounted) {
          setState(() => _position = _duration);
          if (widget.isMaster) _sendCommand('stop');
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
    final changed =
        force ||
        revision != _revision ||
        trackId != _activeTrackId ||
        status != _playbackStatus;

    if (mounted) {
      setState(() {
        _revision = revision;
        _activeTrackId = trackId;
        _playbackStatus = status;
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
      await _player.setReleaseMode(ReleaseMode.release);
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

  Future<void> _sendCommand(String action, {int? positionMs}) async {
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
      if (mounted) setState(() => _commandPending = false);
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
                  color: const Color(0xFF2B3422),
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
                  color: const Color(0xFF20291A),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF3E4C2D)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.sync, size: 14, color: _accent),
                    SizedBox(width: 6),
                    Text(
                      'MESA SINCRONIZADA',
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
                colors: [Color(0xFF404B31), Color(0xFF25291F)],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFF586743)),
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
            inactiveColor: const Color(0xFF3A3E36),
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
                  foregroundColor: const Color(0xFF1D2414),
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
                inactiveColor: const Color(0xFF3A3E36),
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
                  color: const Color(0xFF252921),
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
                  side: const BorderSide(color: Color(0xFF485339)),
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
                              ? const Color(0xFF283020)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected
                                ? const Color(0xFF465336)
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
                                    ? const Color(0xFF3A482B)
                                    : const Color(0xFF252821),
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
  Widget build(BuildContext context) => Container(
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
            color: const Color(0xFF272D21),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF46513A)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(isMaster ? Icons.shield_outlined : Icons.person_outline, color: _accent, size: 17),
            const SizedBox(width: 7),
            Text(isMaster ? 'MESTRE' : 'JOGADOR', style: const TextStyle(fontSize: 10, letterSpacing: .8, color: _accent, fontWeight: FontWeight.bold)),
          ]),
        ),
        if (MediaQuery.sizeOf(context).width > 820) ...[
          const SizedBox(width: 12),
          Icon(Icons.groups_2_outlined, color: Colors.white54, size: 16),
          const SizedBox(width: 5),
          Text('$members na mesa', style: const TextStyle(fontSize: 10, color: Colors.white54)),
        ],
        const SizedBox(width: 8),
        if (isMaster)
          Tooltip(
            message: 'Copiar código de convite',
            child: OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: inviteCode));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Código da campanha copiado.')),
                  );
                }
              },
              icon: const Icon(Icons.link, size: 15),
              label: Text(inviteCode, style: const TextStyle(fontSize: 10, letterSpacing: 1.1)),
              style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFE9D8B2), side: const BorderSide(color: _line)),
            ),
          ),
        const SizedBox(width: 10),
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFF42352A),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Text(
            displayName.isEmpty ? '?' : displayName.substring(0, 1).toUpperCase(),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFFE4B47B),
            ),
          ),
        ),
        const SizedBox(width: 7),
        IconButton(
          tooltip: 'Sair da campanha',
          onPressed: onLeave,
          icon: const Icon(Icons.logout_rounded, color: Colors.white54, size: 18),
        ),
      ],
    ),
  );
}

class _Board extends StatefulWidget {
  const _Board({
    required this.characters,
    required this.fogReveals,
    required this.onMove,
    required this.onAppearanceChanged,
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
    required this.token,
    required this.isMaster,
  });

  final List<GameCharacter> characters;
  final List<Offset> fogReveals;
  final Future<void> Function(GameCharacter, double, double) onMove;
  final Future<void> Function(GameCharacter, double, double) onAppearanceChanged;
  final DateTime Function() nowUtc;
  final List<_MapPingInfo> pings;
  final Future<void> Function(double, double, bool) onPing;
  final Future<void> Function(String) onRemovePing;
  final bool gridActive;
  final int gridCellSize;
  final Future<void> Function(bool, int) onGridSettingsChanged;
  final Future<void> Function() onRefreshSession;
  final String apiBase, campaignId, token;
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

class _BoardState extends State<_Board> {
  Timer? _mapRefreshTimer;
  Timer? _contextMenuResetTimer;
  Timer? _pingExpiryTimer;
  Timer? _pingHoverTimer;
  MapEditorProject? _publishedProject;
  MapScenarioLibrary? _scenarioLibrary;
  String _lastMapFingerprint = '';
  Offset? _doubleTapPosition;
  bool _toolbeltOpen = false;
  String? _orbitalCharacterId;
  String? _hoveredCharacterId;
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

  void _showCharacterSheet(GameCharacter character) {
    showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF191C18),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(character.name, style: const TextStyle(color: Color(0xFFE9D8B2))),
              const SizedBox(height: 3),
              Text('${character.system} · ${_kindLabel(character.kind)}', style: const TextStyle(fontSize: 12, color: Colors.white54)),
            ],
          ),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!character.canViewSheet)
                    const Text('O mestre ainda não autorizou você a ver esta ficha completa.', style: TextStyle(color: Colors.white60))
                  else ...[
                    Text('${character.className} · Nível ${character.level}', style: const TextStyle(color: Colors.white70)),
                    const SizedBox(height: 5),
                    Text('Pontos de vida: ${character.hp}/${character.maxHp}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                  ],
                  if (character.canViewSheet && character.sheetFields.isEmpty)
                    const Text('Esta ficha ainda não tem atributos detalhados.', style: TextStyle(color: Colors.white60))
                  else if (character.canViewSheet)
                    _ImportedSheetDetails(character: character),
                ],
              ),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar'))],
        ),
      );
  }

  void _showCharacterData(GameCharacter character, {required bool inventory}) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF191C18),
        title: Row(children: [
          Icon(inventory ? Icons.backpack_outlined : Icons.accessibility_new, color: _accent),
          const SizedBox(width: 9),
          Expanded(child: Text(inventory ? 'Recursos e inventário · ${character.name}' : 'Status · ${character.name}')),
        ]),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!inventory) ...[
                  Text('Pontos de vida: ${character.hp}/${character.maxHp}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 9),
                ],
                if (!character.canViewSheet)
                  const Text('O mestre ainda não autorizou você a ver os dados detalhados desta ficha.', style: TextStyle(color: Colors.white60))
                else
                  _ImportedSheetDetails(
                    character: character,
                    view: inventory
                        ? _CharacterDetailsView.inventory
                        : _CharacterDetailsView.status,
                  ),
              ],
            ),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar'))],
      ),
    );
  }

  String _kindLabel(String kind) => switch (kind) {
        'npc' => 'NPC',
        'creature' => 'Criatura',
        _ => 'Personagem',
      };

  @override
  void initState() {
    super.initState();
    if (kIsWeb) browser_context_menu.registerTokenContextMenuHandler(_consumeTokenContextMenu);
    _loadMap();
    _schedulePingExpiry();
    _mapRefreshTimer = Timer.periodic(const Duration(seconds: 4), (_) => _loadMap(quiet: true));
  }

  @override
  void didUpdateWidget(covariant _Board oldWidget) {
    super.didUpdateWidget(oldWidget);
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
      if (_hoveredPingId != null && !widget.pings.any((ping) => ping.id == _hoveredPingId)) {
        _cancelPingHover(rebuild: false);
      }
      _schedulePingExpiry();
    }
  }

  @override
  void dispose() {
    _stopTokenAdjustment(persist: true);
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
      if (ping.isPermanent || expiration == null || !expiration.isAfter(now)) continue;
      if (nextExpiration == null || expiration.isBefore(nextExpiration)) nextExpiration = expiration;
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
      _screenMapX(_mapSize.width, character.x),
      _screenMapY(_mapSize.height, character.y),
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
      screenDiameter: math.max(46 * _tokenScale * character.tokenScale * _mapZoom, 28.0),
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
      scale = BoardViewport.scaleFromHorizontalDrag(
        initialScale: adjustment.initialScale,
        startX: adjustment.startGlobal.dx,
        currentX: globalPosition.dx,
        centerX: adjustment.centerGlobal.dx,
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
        (rotation == null || rotation == character.tokenRotation)) return;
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
        unawaited(widget.onAppearanceChanged(
          character,
          character.tokenScale,
          character.tokenRotation,
        ));
        break;
      }
    }
    _tokenAppearanceNeedsSave = false;
  }

  Future<void> _loadMap({bool quiet = false}) async {
    try {
      final responses = await Future.wait([
        http.get(
          Uri.parse('${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/published'),
          headers: {'Authorization': 'Bearer ${widget.token}'},
        ),
        http.get(
          Uri.parse('${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/scenarios'),
          headers: {'Authorization': 'Bearer ${widget.token}'},
        ),
      ]);
      final projectResponse = responses[0];
      final scenariosResponse = responses[1];
      final decodedProject = projectResponse.statusCode == 200 && projectResponse.body.trim().isNotEmpty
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
      final fingerprint = '${projectResponse.body}|${scenariosResponse.body}';
      if (!mounted || fingerprint == _lastMapFingerprint) return;
      _lastMapFingerprint = fingerprint;
      setState(() {
        if (_scenarioLibrary?.activeScenarioId !=
            scenarioLibrary.activeScenarioId) {
          _mapZoom = 1;
          _mapOffset = Offset.zero;
        }
        _publishedProject = project;
        _scenarioLibrary = scenarioLibrary;
      });
    } catch (_) {
      if (!quiet && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não consegui carregar o mapa compartilhado.')));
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
        Uri.parse('${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/published/elements/${element.id}/interact'),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${widget.token}'},
        body: jsonEncode({'role': widget.isMaster ? 'Mestre' : 'Jogador', 'action': action}),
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))));
      }
    }
  }

  Widget _sessionMapElement(MapEditorElement element, double width, double height) {
    final diameter = 58 * element.scale;
    Widget content;
    if (element.kind == 'asset' && element.assetId != null) {
      content = Image.network(
        '${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/assets/${element.assetId}',
        headers: {'Authorization': 'Bearer ${widget.token}'},
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image_outlined, color: Colors.white54),
      );
    } else if (element.kind == 'door') {
      content = AnimatedRotation(
        turns: element.isOpen ? .22 : 0,
        duration: const Duration(milliseconds: 350),
        child: const Icon(Icons.door_front_door, color: Color(0xFFD2AF76), size: 38),
      );
    } else if (element.kind == 'light') {
      content = Icon(Icons.lightbulb, color: element.isOn ? _accent : Colors.white38, size: 37);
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
      content = Icon(element.kind == 'tree' ? Icons.park : Icons.house, color: element.kind == 'tree' ? const Color(0xFF83A973) : const Color(0xFFB9A98B), size: 38);
    }

    return Positioned(
      left: width * element.x - diameter / 2,
      top: height * element.y - diameter / 2,
      child: GestureDetector(
        onTap: () => _interactWithMapElement(element),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: diameter,
          height: diameter,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: const Color(0xAA171A16),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: element.isOn ? _accent : Colors.white24),
            boxShadow: element.kind == 'light' && element.isOn
                ? [BoxShadow(color: _accent.withValues(alpha: .7), blurRadius: 28, spreadRadius: 7)]
                : const [],
          ),
          child: Transform.rotate(angle: element.rotation * 3.141592653589793 / 180, child: content),
        ),
      ),
    );
  }

  Widget _sessionLightGlow(MapEditorElement element, double width, double height) {
    final diameter = (width < height ? width : height) * 1.2 * element.scale;
    return Positioned(
      left: width * element.x - diameter / 2,
      top: height * element.y - diameter / 2,
      child: IgnorePointer(
        child: Container(
          width: diameter,
          height: diameter,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [Color(0x55FFE8A0), Color(0x22FFE8A0), Colors.transparent],
              stops: [0, .48, 1],
            ),
          ),
        ),
      ),
    );
  }

  (int columns, int rows) get _currentGridResolution => (
    math.max(1, (_mapSize.width / widget.gridCellSize).ceil()),
    math.max(1, (_mapSize.height / widget.gridCellSize).ceil()),
  );

  Future<void> _openGridSettings() async {
    if (!widget.isMaster) return;
    final (columns, rows) = _currentGridResolution;
    final cellSize = await showDialog<int>(
      context: context,
      builder: (_) => _GridResolutionDialog(
        currentCellSize: widget.gridCellSize,
        columns: columns,
        rows: rows,
      ),
    );
    if (cellSize != null) {
      await widget.onGridSettingsChanged(widget.gridActive, cellSize);
    }
  }

  Future<void> _openScenarioLibrary() async {
    final (columns, rows) = _currentGridResolution;
    await showDialog<void>(
      context: context,
      builder: (_) => _ScenarioLibraryDialog(
        library: _scenarioLibrary ??
            const MapScenarioLibrary(scenarios: [], activeScenarioId: null),
        assetBase: '${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/assets',
        assetHeaders: {'Authorization': 'Bearer ${widget.token}'},
        isMaster: widget.isMaster,
        currentCellSize: widget.gridCellSize,
        columns: columns,
        rows: rows,
        onImport: _importScenario,
        onUse: _useScenario,
        onDelete: _deleteScenario,
      ),
    );
  }

  Future<MapScenario?> _importScenario() async {
    if (!widget.isMaster) return null;
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'gif'],
      );
      if (file == null) return null;
      final length = await file.length();
      if (length == null || length == 0) {
        throw Exception('A imagem do cenário está vazia.');
      }
      if (length > 20 * 1024 * 1024) {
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
          currentCellSize: widget.gridCellSize,
          columns: columns,
          rows: rows,
        ),
      );
      if (details == null) return null;

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/scenarios'),
      )
        ..headers['Authorization'] = 'Bearer ${widget.token}'
        ..fields['role'] = 'Mestre'
        ..fields['name'] = details.name
        ..fields['gridCellSize'] = '${details.gridCellSize}'
        ..files.add(
          http.MultipartFile.fromBytes(
            'file',
            await file.readAsBytes(),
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
      await _loadMap(quiet: true);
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

  Future<void> _useScenario(String id) async {
    if (!widget.isMaster) return;
    try {
      final response = await http.post(
        Uri.parse('${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/scenarios/$id/use'),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${widget.token}'},
        body: jsonEncode({'role': 'Mestre'}),
      );
      final body = jsonDecode(response.body);
      if (response.statusCode >= 400) {
        final message = body is Map ? body['error'] as String? : null;
        throw Exception(message ?? 'Não consegui selecionar o cenário.');
      }
      setState(() {
        _mapZoom = 1;
        _mapOffset = Offset.zero;
      });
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

  Future<void> _deleteScenario(String id) async {
    if (!widget.isMaster) return;
    try {
      final response = await http.delete(
        Uri.parse('${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/scenarios/$id'),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${widget.token}'},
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

    final mapX = (_mapSize.width / 2 +
            (position.dx - _mapOffset.dx - _mapSize.width / 2) / _mapZoom) /
        _mapSize.width;
    final mapY = (_mapSize.height / 2 +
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
    final scale = math.min(math.min(scaleX, scaleY), 1.0)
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

  bool _isTokenAt(Offset position, double width, double height) => widget.characters.any((character) {
        final center = Offset(_screenMapX(width, character.x), _screenMapY(height, character.y));
        final scale = _tokenScale * character.tokenScale;
        return (center.dx - position.dx).abs() <= 32 * scale &&
            (center.dy - position.dy).abs() <= 36 * scale;
      });

  Widget _buildPingMarker(_MapPingInfo ping, double width, double height) {
    if (!_isPingActive(ping)) return const SizedBox.shrink();
    final target = _pingScreenPosition(ping, width, height);
    final isVisible = _isPingVisible(target, width, height);
    final color = ping.isPermanent ? const Color(0xFFFFC857) : _accent;
    final description = ping.isPermanent
        ? '${ping.characterName} · ping permanente'
        : '${ping.characterName} · ping';
    const visibleSize = 34.0;
    final edgePosition = isVisible ? target : _pingEdgePosition(target, width, height);
    final size = isVisible ? visibleSize : _edgePingSize(target, width, height);
    final center = isVisible ? Offset(target.dx, target.dy - size / 2 + 3) : edgePosition;
    final left = (center.dx - size / 2).clamp(0.0, math.max(0.0, width - size)).toDouble();
    final top = (center.dy - size / 2).clamp(0.0, math.max(0.0, height - size)).toDouble();
    const labelWidth = 190.0;
    const labelHeight = 25.0;
    final labelLeft = (center.dx - labelWidth / 2)
        .clamp(4.0, math.max(4.0, width - labelWidth - 4))
        .toDouble();
    final labelTop = (center.dy > labelHeight + size / 2 + 8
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
      marker = Transform.rotate(angle: math.atan2(direction.dy, direction.dx) + math.pi / 2, child: marker);
    }
    return Positioned(
      left: left,
      top: top,
      child: MouseRegion(
        onEnter: ping.isPermanent ? null : (_) => _startPingHover(ping),
        onExit: ping.isPermanent ? null : (_) => _cancelPingHover(pingId: ping.id),
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: Center(child: marker)),
              if (!ping.isPermanent && _hoveredPingId == ping.id && _isPingActive(ping))
                Positioned(
                  left: labelLeft - left,
                  top: labelTop - top,
                  width: labelWidth,
                  height: labelHeight,
                  child: IgnorePointer(
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xF0191C18),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: _line),
                        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8)],
                      ),
                      child: Text(
                        '${ping.characterName} • Ping • ${_hoveredPingSeconds ?? _pingRemainingSeconds(ping)}s',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10, color: Colors.white),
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
      width / 2 + (width * percent / 100 - width / 2) * _mapZoom + _mapOffset.dx;

  double _screenMapY(double height, double percent) =>
      height / 2 + (height * percent / 100 - height / 2) * _mapZoom + _mapOffset.dy;

  Offset _orbitMenuCenter(GameCharacter character, double width, double height) {
    return Offset(_screenMapX(width, character.x), _screenMapY(height, character.y));
  }

  double _tokenScreenRadius(GameCharacter character) =>
      23 * _tokenScale * character.tokenScale * _mapZoom;

  bool _isInsideOrbitMenu(Offset position, GameCharacter character, double width, double height) {
    final menuRadius = math.max(68.0, _tokenScreenRadius(character) + 50);
    return (position - _orbitMenuCenter(character, width, height)).distance <= menuRadius + 32;
  }

  Widget _orbitButton({required IconData icon, required String tooltip, required double size,
      required VoidCallback onTap, bool prominent = false}) => Tooltip(
    message: tooltip,
    child: Material(
      color: prominent ? const Color(0xFF29321F) : const Color(0xFF171A16),
      shape: const CircleBorder(),
      elevation: 8,
      shadowColor: Colors.black87,
      child: InkWell(
        customBorder: const CircleBorder(),
        hoverColor: _accent.withValues(alpha: .24),
        onTap: onTap,
        child: SizedBox(width: size, height: size,
          child: Icon(icon, size: prominent ? 20 : 17, color: prominent ? _accent : Colors.white70)),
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
    onPanDown: (details) => _startTokenAdjustment(character, mode, details.globalPosition),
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

  Widget _buildTokenOrbitMenu(GameCharacter character, double width, double height) {
    final tokenRadius = _tokenScreenRadius(character);
    final infoRadius = math.max(44.0, tokenRadius + 19);
    final center = _orbitMenuCenter(character, width, height);
    final adjustment = _tokenAdjustment;
    final rotationAngle = adjustment?.characterId == character.id &&
            adjustment?.mode == _TokenAdjustmentMode.rotation
        ? adjustment!.lastPointerAngle
        : -math.pi / 2;
    Widget place(double angle, double size, IconData icon, String tooltip, VoidCallback action,
        {bool prominent = false, double? orbitRadius}) {
      final ring = orbitRadius ?? infoRadius;
      final point = center + Offset(math.cos(angle) * ring, math.sin(angle) * ring);
      final x = point.dx.clamp(size / 2, math.max(size / 2, width - size / 2)).toDouble();
      final y = point.dy.clamp(size / 2, math.max(size / 2, height - size / 2)).toDouble();
      return Positioned(left: x - size / 2, top: y - size / 2,
        child: _orbitButton(icon: icon, tooltip: tooltip, size: size, prominent: prominent, onTap: action));
    }
    Widget placeDrag(double angle, IconData icon, String label, _TokenAdjustmentMode mode) {
      const size = 34.0;
      final orbitRadius = math.max(size / 2, tokenRadius - 6);
      final point = center + Offset(math.cos(angle) * orbitRadius, math.sin(angle) * orbitRadius);
      final x = point.dx.clamp(size / 2, math.max(size / 2, width - size / 2)).toDouble();
      final y = point.dy.clamp(size / 2, math.max(size / 2, height - size / 2)).toDouble();
      return Positioned(left: x - size / 2, top: y - size / 2,
        child: _orbitDragButton(
          character: character,
          icon: icon,
          label: label,
          mode: mode,
        ));
    }
    void closeThen(VoidCallback action) {
      setState(() => _orbitalCharacterId = null);
      action();
    }
    return Positioned.fill(child: Stack(clipBehavior: Clip.none, children: [
      place(2.35, 42, Icons.badge_outlined, 'Abrir ficha completa',
        () => closeThen(() => _showCharacterSheet(character)), prominent: true),
      place(math.pi / 2, 42, Icons.accessibility_new, 'Ver status do personagem',
        () => closeThen(() => _showCharacterData(character, inventory: false)), prominent: true),
      place(.79, 42, Icons.backpack_outlined, 'Abrir inventário e recursos',
        () => closeThen(() => _showCharacterData(character, inventory: true)), prominent: true),
      placeDrag(rotationAngle, Icons.rotate_right_rounded, 'rotacionar o token', _TokenAdjustmentMode.rotation),
      placeDrag(0, Icons.open_in_full_rounded, 'ajustar a escala do token', _TokenAdjustmentMode.scale),
    ]));
  }

  Widget _scaleButton(IconData icon, String tooltip, VoidCallback? onPressed) => Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(7),
          child: Container(
            width: 27,
            height: 27,
            decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(7), border: Border.all(color: _line)),
            child: Icon(icon, size: 14, color: onPressed == null ? Colors.white24 : Colors.white70),
          ),
        ),
      );

  Widget _scaleLabel(double scale, String tooltip, VoidCallback onTap) => Tooltip(
        message: '$tooltip · toque para redefinir',
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(7),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
            decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(7), border: Border.all(color: _line)),
            child: Text('${(scale * 100).round()}%', style: const TextStyle(fontSize: 9, color: Colors.white70)),
          ),
        ),
      );

  Widget _toolIconButton({
    required Widget icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) => Tooltip(
        message: tooltip,
        preferBelow: false,
        waitDuration: const Duration(milliseconds: 350),
        child: Material(
          color: const Color(0xCC191C18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: _line),
          ),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(8),
            hoverColor: _accent.withValues(alpha: .14),
            splashColor: _accent.withValues(alpha: .2),
            child: SizedBox(
              width: 34,
              height: 34,
              child: Center(child: icon),
            ),
          ),
        ),
      );

  Widget _gridStatusButton() => _toolIconButton(
        tooltip: widget.isMaster
            ? widget.gridActive
                ? 'Desativar as linhas visuais da grade'
                : 'Reativar as linhas visuais da grade'
            : 'Somente o mestre pode alterar a grade',
        onPressed: widget.isMaster
            ? () => unawaited(widget.onGridSettingsChanged(!widget.gridActive, widget.gridCellSize))
            : null,
        icon: Icon(
          Icons.grid_4x4,
          size: 17,
          color: widget.gridActive ? _accent : const Color(0xFFFF7777),
        ),
      );

  Widget _toolbeltButton(IconData icon, String label, VoidCallback? onPressed) =>
      _toolIconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: Icon(icon, size: 18, color: _accent),
      );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 18, 12, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                style: const TextStyle(fontSize: 11, letterSpacing: 1.1, fontWeight: FontWeight.bold),
              ),
            ),
            _scaleButton(
              Icons.remove,
              'Diminuir zoom do mapa',
              _mapZoom > .5 ? () => _changeMapZoom(_mapZoom - .1) : null,
            ),
            const SizedBox(width: 6),
            _scaleLabel(_mapZoom, 'Zoom do mapa', () => setState(() {
                  _mapZoom = 1;
                  _mapOffset = Offset.zero;
                })),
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
            const Icon(Icons.person_pin_circle_outlined, size: 15, color: _accent),
            _scaleButton(
              Icons.remove,
              'Diminuir tamanho dos tokens',
              _tokenScale > .5
                  ? () => setState(() => _tokenScale = (_tokenScale - .1).clamp(.5, 2).toDouble())
                  : null,
            ),
            _scaleLabel(_tokenScale, 'Escala dos tokens', () => setState(() => _tokenScale = 1)),
            _scaleButton(
              Icons.add,
              'Aumentar tamanho dos tokens',
              _tokenScale < 2
                  ? () => setState(() => _tokenScale = (_tokenScale + .1).clamp(.5, 2).toDouble())
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth, h = constraints.maxHeight;
              _mapSize = Size(w, h);
              GameCharacter? orbitalCharacter;
              for (final character in widget.characters) {
                if (character.id == _orbitalCharacterId) {
                  orbitalCharacter = character;
                  break;
                }
              }
              final activeScenario = _scenarioLibrary?.activeScenario;
              final backgroundAssetId = activeScenario?.assetId ??
                  _publishedProject?.backgroundAssetId;
              return Listener(
                onPointerSignal: (event) {
                  if (event is! PointerScrollEvent ||
                      event.scrollDelta.dy == 0) {
                    return;
                  }
                  final zoomFactor = event.scrollDelta.dy < 0 ? 1.1 : 1 / 1.1;
                  _changeMapZoomAt(
                    _mapZoom * zoomFactor,
                    event.localPosition,
                  );
                },
                key: _mapViewportKey,
                onPointerDown: (event) {
                  final selected = orbitalCharacter;
                  if (selected != null && !_isInsideOrbitMenu(event.localPosition, selected, w, h)) {
                    setState(() => _orbitalCharacterId = null);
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
                    if (_isTokenAt(event.localPosition, w, h)) {
                      _armTokenContextMenuSuppression();
                    } else if (widget.isMaster) {
                      final ping = _pingAt(event.localPosition, w, h);
                      if (ping != null) unawaited(widget.onRemovePing(ping.id));
                    }
                  }
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                  children: [
                    const Positioned.fill(child: ColoredBox(color: Color(0xFF171A16))),
                    Positioned.fill(
                      child: ClipRect(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanStart: (_) {
                            if (_orbitalCharacterId != null) setState(() => _orbitalCharacterId = null);
                          },
                          onPanUpdate: (details) => _panMap(details.delta),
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
                                child: Stack(children: [
                                  if (backgroundAssetId != null)
                                    Positioned.fill(
                                      child: Image.network(
                                        '${widget.apiBase}/campaigns/${widget.campaignId}/map-editor/assets/$backgroundAssetId',
                                        headers: {'Authorization': 'Bearer ${widget.token}'},
                                        fit: BoxFit.contain,
                                        errorBuilder: (context, error, stackTrace) => const ColoredBox(color: Color(0xFF242820)),
                                      ),
                                    )
                                  else
                                    const Positioned.fill(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: RadialGradient(
                                            center: Alignment(-.25, -.3),
                                            radius: 1.25,
                                            colors: [Color(0xFF454333), Color(0xFF28291F), Color(0xFF1D211C)],
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (backgroundAssetId != null)
                                    Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: .12))),
                                  Positioned.fill(
                                    child: CustomPaint(
                                      painter: _MapPainter(
                                        showPath: _publishedProject == null &&
                                            activeScenario == null,
                                        showGrid: widget.gridActive,
                                        cellSize: widget.gridCellSize,
                                        roads:
                                            _publishedProject?.roads ?? const [],
                                      ),
                                    ),
                                  ),
                                  ...?_publishedProject?.elements
                                      .where((element) => element.kind == 'light' && element.isOn)
                                      .map((element) => _sessionLightGlow(element, w, h)),
                                  if (_publishedProject == null &&
                                      activeScenario == null) ...[
                                    Positioned(left: w * .07, top: h * .18, child: const _MapDecoration(icon: Icons.account_tree_outlined, text: 'RUÍNAS ANTIGAS')),
                                    Positioned(right: w * .09, bottom: h * .16, child: const _MapDecoration(icon: Icons.local_fire_department_outlined, text: 'FOGO ETERNO')),
                                    Positioned(
                                      left: w * .38,
                                      top: h * .17,
                                      child: Container(
                                        width: w * .23,
                                        height: h * .26,
                                        decoration: BoxDecoration(color: const Color(0x332C241A), border: Border.all(color: const Color(0x448F8061)), borderRadius: BorderRadius.circular(28)),
                                        child: const Center(child: Icon(Icons.blur_on, size: 37, color: Color(0x558F8061))),
                                      ),
                                    ),
                                  ],
                                  ...?_publishedProject?.elements.map((element) => _sessionMapElement(element, w, h)),
                                  if (_publishedProject?.fogEnabled == true && !widget.isMaster)
                                    Positioned.fill(
                                      child: IgnorePointer(
                                        child: CustomPaint(
                                          painter: _FogPainter(
                                            revealPoints: widget.fogReveals,
                                            opacity: _publishedProject!.fogOpacity,
                                            visionRadius: _publishedProject!.visionRadius,
                                          ),
                                        ),
                                      ),
                                    ),
                                ]),
                                ),
                              ),
                            ),
                        ),
                      ),
                    ),
                    ...widget.characters.map((character) {
                      final center = Offset(_screenMapX(w, character.x), _screenMapY(h, character.y));
                      return Positioned(
                        left: center.dx - 32,
                        top: center.dy - 32,
                        child: MouseRegion(
                          onEnter: (_) => setState(() => _hoveredCharacterId = character.id),
                          onExit: (_) {
                            if (_hoveredCharacterId == character.id) {
                              setState(() => _hoveredCharacterId = null);
                            }
                          },
                          child: GestureDetector(
                          onSecondaryTap: () => setState(() => _orbitalCharacterId = character.id),
                          onLongPress: () => setState(() => _orbitalCharacterId = character.id),
                          onPanUpdate: (details) {
                            final mapDelta = BoardViewport.tokenDeltaFromScreen(details.delta, Size(w, h), _mapZoom);
                            setState(() {
                              character.x = (character.x + mapDelta.dx).clamp(5, 95);
                              character.y = (character.y + mapDelta.dy).clamp(8, 92);
                            });
                          },
                          onPanEnd: (_) => widget.onMove(character, character.x, character.y),
                          child: AnimatedScale(
                            scale: _tokenScale * character.tokenScale,
                            duration: const Duration(milliseconds: 160),
                            curve: Curves.easeOut,
                            child: _MapToken(
                              character: character,
                              rotation: character.tokenRotation,
                              showName: _hoveredCharacterId == character.id,
                            ),
                          ),
                          ),
                        ),
                      );
                    }),
                    ...widget.pings.map(
                      (ping) => _buildPingMarker(ping, w, h),
                    ),
                    if (orbitalCharacter != null) _buildTokenOrbitMenu(orbitalCharacter, w, h),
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
                    if (_publishedProject == null && activeScenario == null)
                      const Positioned(left: 12, top: 12, child: _MapDecoration(icon: Icons.map_outlined, text: 'PUBLIQUE UM MAPA NA TELA INICIAL')),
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
                                tooltip: 'Ferramentas',
                                onPressed: () => setState(
                                  () => _toolbeltOpen = !_toolbeltOpen,
                                ),
                                icon: AnimatedRotation(
                                  turns: _toolbeltOpen ? .25 : 0,
                                  duration: const Duration(milliseconds: 240),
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
                              child: _toolbeltOpen
                                  ? Padding(
                                      padding: const EdgeInsets.only(top: 7),
                                       child: Column(
                                         mainAxisSize: MainAxisSize.min,
                                         children: [
                                           _toolbeltButton(
                                             Icons.image_outlined,
                                             'Cenário',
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
                                         ],
                                       ),
                                    )
                                   : const SizedBox(width: 34, height: 0),
                            ),
                          ),
                        ],
                      ),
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
    final canSave = !_customResolution ||
        (customCellSize != null && customCellSize >= 12 && customCellSize <= 128);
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
              title: const Text('Resolução atual', style: TextStyle(fontSize: 13)),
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
              title: const Text('Resolução personalizada', style: TextStyle(fontSize: 13)),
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
              style: TextStyle(fontSize: 11, color: Colors.white54, height: 1.4),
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
                  _customResolution
                      ? customCellSize
                      : widget.currentCellSize,
                )
              : null,
          style: FilledButton.styleFrom(
            backgroundColor: _accent,
            foregroundColor: const Color(0xFF1D2414),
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
    final canSave = _nameController.text.trim().isNotEmpty &&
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
              title: const Text('Usar resolução atual', style: TextStyle(fontSize: 12)),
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
              title: const Text('Resolução personalizada', style: TextStyle(fontSize: 12)),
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
            foregroundColor: const Color(0xFF1D2414),
          ),
          child: const Text('Importar'),
        ),
      ],
    );
  }
}

class _ScenarioLibraryDialog extends StatefulWidget {
  const _ScenarioLibraryDialog({
    required this.library,
    required this.assetBase,
    required this.assetHeaders,
    required this.isMaster,
    required this.currentCellSize,
    required this.columns,
    required this.rows,
    required this.onImport,
    required this.onUse,
    required this.onDelete,
  });

  final MapScenarioLibrary library;
  final String assetBase;
  final Map<String, String> assetHeaders;
  final bool isMaster;
  final int currentCellSize;
  final int columns;
  final int rows;
  final Future<MapScenario?> Function() onImport;
  final Future<void> Function(String) onUse;
  final Future<void> Function(String) onDelete;

  @override
  State<_ScenarioLibraryDialog> createState() =>
      _ScenarioLibraryDialogState();
}

class _ScenarioLibraryDialogState extends State<_ScenarioLibraryDialog> {
  late List<MapScenario> _scenarios;
  late String? _activeScenarioId;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _scenarios = [...widget.library.scenarios];
    _activeScenarioId = widget.library.activeScenarioId;
  }

  Future<void> _importScenario() async {
    if (_busy || !widget.isMaster) return;
    setState(() => _busy = true);
    try {
      final scenario = await widget.onImport();
      if (scenario != null && mounted) {
        setState(() => _scenarios = [scenario, ..._scenarios]);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _useScenario(MapScenario scenario) async {
    if (_busy || !widget.isMaster) return;
    setState(() => _busy = true);
    try {
      await widget.onUse(scenario.id);
      if (mounted) setState(() => _activeScenarioId = scenario.id);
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
                      'Cenários',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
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
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final showActions = _hovered || !kIsWeb;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF10120F),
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
                        message: 'Usar',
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
  });
  final bool showPath;
  final bool showGrid;
  final int cellSize;
  final List<MapEditorRoad> roads;

  @override
  void paint(Canvas canvas, Size size) {
    if (showGrid) {
      final grid = Paint()
        ..color = const Color(0x16D2D4B2)
        ..strokeWidth = 1;
      for (var x = 0.0; x < size.width; x += cellSize) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
      }
      if (size.width % cellSize != 0) {
        canvas.drawLine(Offset(size.width, 0), Offset(size.width, size.height), grid);
      }
      for (var y = 0.0; y < size.height; y += cellSize) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
      }
      if (size.height % cellSize != 0) {
        canvas.drawLine(Offset(0, size.height), Offset(size.width, size.height), grid);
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
      final path = Path()
        ..moveTo(road.points.first.x * size.width, road.points.first.y * size.height);
      for (final point in road.points.skip(1)) {
        path.lineTo(point.x * size.width, point.y * size.height);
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
      oldDelegate.roads != roads;
}

class _FogPainter extends CustomPainter {
  const _FogPainter({required this.revealPoints, required this.opacity, required this.visionRadius});
  final List<Offset> revealPoints;
  final double opacity;
  final double visionRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.saveLayer(bounds, Paint());
    canvas.drawRect(bounds, Paint()..color = Color.fromRGBO(5, 7, 6, opacity));
    final clear = Paint()..blendMode = BlendMode.clear;
    final radius = size.shortestSide * visionRadius;
    for (final point in revealPoints) {
      canvas.drawCircle(Offset(size.width * point.dx / 100, size.height * point.dy / 100), radius, clear);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FogPainter oldDelegate) =>
      oldDelegate.revealPoints != revealPoints || oldDelegate.opacity != opacity || oldDelegate.visionRadius != visionRadius;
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
  const _MapToken({required this.character, required this.rotation, required this.showName});
  final GameCharacter character;
  final double rotation;
  final bool showName;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 64,
    child: Column(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: character.color,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFE9D8B2), width: 2),
            boxShadow: [
              BoxShadow(
                color: character.color.withValues(alpha: .38),
                blurRadius: 16,
              ),
            ],
          ),
          child: AnimatedRotation(
            turns: rotation / 360,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            child: character.tokenImage != null
                ? ClipOval(
                    child: Image.memory(
                      base64Decode(character.tokenImage!),
                      width: 46,
                      height: 46,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(Icons.person, color: const Color(0xFF211F1A), size: 22),
                    ),
                  )
                : Icon(
                    character.id == 'aria'
                        ? Icons.visibility
                        : character.id == 'bram'
                            ? Icons.shield_outlined
                            : Icons.auto_awesome,
                    color: const Color(0xFF211F1A),
                    size: 22,
                  ),
          ),
        ),
        if (showName) ...[
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xE6121410),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: Colors.white12),
            ),
            child: Text(
              character.name,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ],
    ),
  );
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
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Color(0xFF151713),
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
              ),
              Expanded(flex: 4, child: _CharacterList(characters: characters)),
              const Divider(height: 1, color: _line),
              _PanelTitle(title: 'ROLAGEM RÁPIDA', trailing: 'DADOS'),
              _DicePanel(lastRoll: lastRoll, rolling: rolling, onRoll: onRoll),
              const Divider(height: 1, color: _line),
              _PanelTitle(title: 'ATIVIDADE', trailing: 'AO VIVO'),
              Expanded(flex: 3, child: _ActivityList(activity: activity)),
            ],
          ),
  );
}

class _PanelTitle extends StatelessWidget {
  const _PanelTitle({required this.title, required this.trailing});
  final String title, trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 15, 15, 9),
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
                      child: Image.memory(base64Decode(character.tokenImage!), fit: BoxFit.cover),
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
                        backgroundColor: const Color(0xFF343832),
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
                color: const Color(0xFF22291B),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF465135)),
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
                  color: const Color(0xFF252921),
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
                  color: selected ? const Color(0xFF1D2414) : Colors.white70,
                ),
                backgroundColor: const Color(0xFF20231E),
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
                foregroundColor: const Color(0xFF1D2414),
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
      color: Color(0xFF151713),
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
