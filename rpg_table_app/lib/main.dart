import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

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
          colorScheme: ColorScheme.fromSeed(seedColor: _accent, brightness: Brightness.dark),
          fontFamily: 'Arial',
          useMaterial3: true,
        ),
        home: const GameRoomPage(),
      );
}

class GameCharacter {
  GameCharacter(Map<String, dynamic> json)
      : id = json['id'] as String,
        name = json['name'] as String,
        player = json['player'] as String,
        className = json['className'] as String,
        level = json['level'] as int,
        hp = json['hp'] as int,
        maxHp = json['maxHp'] as int,
        x = (json['x'] as num).toDouble(),
        y = (json['y'] as num).toDouble(),
        color = Color(int.parse((json['color'] as String).replaceFirst('#', '0xFF')));

  final String id, name, player, className;
  final int level, hp, maxHp;
  double x, y;
  final Color color;
}

class ActivityItem {
  ActivityItem(Map<String, dynamic> json)
      : text = json['text'] as String,
        time = json['time'] as String,
        type = json['type'] as String;
  final String text, time, type;
}

class GameRoomPage extends StatefulWidget {
  const GameRoomPage({super.key});

  @override
  State<GameRoomPage> createState() => _GameRoomPageState();
}

class _GameRoomPageState extends State<GameRoomPage> {
  static const _api = 'http://localhost:5080/api';
  final _client = http.Client();
  Timer? _refreshTimer;
  List<GameCharacter> _characters = [];
  List<ActivityItem> _activity = [];
  String _roomName = 'A Cripta das Cinzas';
  String _gameSystem = 'D&D 5e · sessão de demonstração';
  bool _isMaster = true;
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _lastRoll;
  bool _rolling = false;

  @override
  void initState() {
    super.initState();
    _loadSession();
    _refreshTimer = Timer.periodic(const Duration(seconds: 4), (_) => _loadSession(quiet: true));
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _client.close();
    super.dispose();
  }

  Future<void> _loadSession({bool quiet = false}) async {
    try {
      final response = await _client.get(Uri.parse('$_api/session/demo')).timeout(const Duration(seconds: 4));
      if (response.statusCode != 200) throw Exception('A API respondeu ${response.statusCode}.');
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _roomName = json['name'] as String;
        _gameSystem = json['gameSystem'] as String;
        _characters = (json['characters'] as List).map((item) => GameCharacter(item as Map<String, dynamic>)).toList();
        _activity = (json['activity'] as List).map((item) => ActivityItem(item as Map<String, dynamic>)).toList();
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

  Future<void> _moveCharacter(GameCharacter character, double x, double y) async {
    character.x = x.clamp(5, 95);
    character.y = y.clamp(8, 92);
    setState(() {});
    try {
      final response = await _client.post(
        Uri.parse('$_api/session/demo/characters/${character.id}/move'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'role': _isMaster ? 'Mestre' : 'Jogador', 'playerName': 'Você', 'x': character.x.round(), 'y': character.y.round()}),
      );
      if (response.statusCode >= 400 && mounted) {
        final message = (jsonDecode(response.body) as Map<String, dynamic>)['error'] as String? ?? 'Movimento não permitido.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
        await _loadSession(quiet: true);
      } else {
        await _loadSession(quiet: true);
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Falha ao atualizar o mapa.')));
    }
  }

  Future<void> _rollDice(String notation) async {
    if (_rolling) return;
    setState(() => _rolling = true);
    try {
      final response = await _client.post(Uri.parse('$_api/session/demo/roll'),
          headers: {'Content-Type': 'application/json'}, body: jsonEncode({'notation': notation, 'playerName': _isMaster ? 'Mestre' : 'Você'}));
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400) throw Exception(body['error'] ?? 'Não foi possível rolar os dados.');
      if (!mounted) return;
      setState(() => _lastRoll = body);
      await _loadSession(quiet: true);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _rolling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator(color: _accent)));
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 760;
    return Scaffold(
      body: SafeArea(
        child: Row(children: [
          _NavigationRail(compact: compact),
          Expanded(
            child: Column(children: [
              _TopBar(roomName: _roomName, gameSystem: _gameSystem, isMaster: _isMaster,
                  onRoleChanged: (value) => setState(() => _isMaster = value)),
              if (_error != null)
                MaterialBanner(
                  backgroundColor: const Color(0xFF492C25),
                  content: Text(_error!),
                  actions: [TextButton(onPressed: _loadSession, child: const Text('Tentar novamente'))],
                ),
              Expanded(
                child: compact
                    ? Column(children: [
                        Expanded(child: _Board(characters: _characters, onMove: _moveCharacter)),
                        SizedBox(height: 245, child: _RightPanel(characters: _characters, activity: _activity,
                            lastRoll: _lastRoll, rolling: _rolling, onRoll: _rollDice, compact: true)),
                      ])
                    : Row(children: [
                        Expanded(child: _Board(characters: _characters, onMove: _moveCharacter)),
                        if (width >= 1050)
                          SizedBox(width: 310, child: _RightPanel(characters: _characters, activity: _activity,
                              lastRoll: _lastRoll, rolling: _rolling, onRoll: _rollDice)),
                      ]),
              ),
              if (!compact) const _BottomBar(),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _NavigationRail extends StatelessWidget {
  const _NavigationRail({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context) => Container(
        width: compact ? 62 : 218,
        decoration: const BoxDecoration(color: Color(0xFF151713), border: Border(right: BorderSide(color: _line))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: EdgeInsets.symmetric(horizontal: compact ? 13 : 20, vertical: 21),
              child: Row(children: [const Icon(Icons.auto_awesome, color: _accent, size: 25), if (!compact) ...[
                const SizedBox(width: 10), const Text('MESA', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 16)),
              ]])),
          if (!compact) const Padding(padding: EdgeInsets.fromLTRB(20, 14, 12, 10), child: Text('SUA MESA', style: TextStyle(color: Colors.white38, fontSize: 10, letterSpacing: 1.6, fontWeight: FontWeight.bold))),
          _NavItem(icon: Icons.grid_view_rounded, label: 'Tabuleiro', active: true, compact: compact),
          _NavItem(icon: Icons.badge_outlined, label: 'Personagens', compact: compact),
          _NavItem(icon: Icons.tune_rounded, label: 'Criar sistema', compact: compact,
              onTap: () => launchUrl(Uri.parse('${Uri.base.origin}/sindicato'))),
          _NavItem(icon: Icons.library_music_outlined, label: 'Músicas', compact: compact),
          const Spacer(),
          if (!compact) Container(margin: const EdgeInsets.all(14), padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: const Color(0xFF20241C), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFF343C2C))),
              child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.tips_and_updates_outlined, color: _accent, size: 18), SizedBox(height: 8),
                Text('Dica da mesa', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)), SizedBox(height: 4),
                Text('Arraste os tokens para mover seus personagens pelo mapa.', style: TextStyle(fontSize: 11, color: Colors.white54, height: 1.4)),
              ])),
          _NavItem(icon: Icons.settings_outlined, label: 'Configurações', compact: compact),
          const SizedBox(height: 10),
        ]),
      );
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, this.active = false, required this.compact, this.onTap});
  final IconData icon;
  final String label;
  final bool active, compact;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(compact ? 8 : 12, 3, compact ? 8 : 12, 3),
        child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(9), child: Container(height: 42, decoration: BoxDecoration(color: active ? const Color(0xFF2B3422) : Colors.transparent, borderRadius: BorderRadius.circular(9)),
            child: Row(mainAxisAlignment: compact ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
              SizedBox(width: compact ? 42 : 44, child: Icon(icon, size: 19, color: active ? _accent : Colors.white54)),
              if (!compact) Text(label, style: TextStyle(color: active ? Colors.white : Colors.white60, fontSize: 13, fontWeight: active ? FontWeight.w600 : FontWeight.normal)),
            ]))),
      );
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.roomName, required this.gameSystem, required this.isMaster, required this.onRoleChanged});
  final String roomName, gameSystem;
  final bool isMaster;
  final ValueChanged<bool> onRoleChanged;
  @override
  Widget build(BuildContext context) => Container(
        height: 72, padding: const EdgeInsets.symmetric(horizontal: 22), decoration: const BoxDecoration(color: _bg, border: Border(bottom: BorderSide(color: _line))),
        child: Row(children: [
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(roomName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 3), Text(gameSystem, style: const TextStyle(fontSize: 11, color: Colors.white54)),
          ])),
          const Icon(Icons.circle, size: 8, color: _accent), const SizedBox(width: 7),
          const Text('4 online', style: TextStyle(fontSize: 12, color: Colors.white70)), const SizedBox(width: 16),
          Container(height: 34, padding: const EdgeInsets.all(3), decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(9), border: Border.all(color: _line)),
              child: Row(children: [
                _RoleButton(label: 'Mestre', active: isMaster, onTap: () => onRoleChanged(true)),
                _RoleButton(label: 'Jogador', active: !isMaster, onTap: () => onRoleChanged(false)),
              ])),
          const SizedBox(width: 10),
          Container(width: 34, height: 34, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFF42352A), borderRadius: BorderRadius.circular(11)),
              child: const Text('K', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFE4B47B)))),
        ]),
      );
}

class _RoleButton extends StatelessWidget {
  const _RoleButton({required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(onTap: onTap, borderRadius: BorderRadius.circular(7), child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: active ? const Color(0xFF343B2A) : Colors.transparent, borderRadius: BorderRadius.circular(7)),
      child: Text(label, style: TextStyle(fontSize: 11, color: active ? _accent : Colors.white54, fontWeight: FontWeight.w600))));
}

class _Board extends StatefulWidget {
  const _Board({required this.characters, required this.onMove});
  final List<GameCharacter> characters;
  final Future<void> Function(GameCharacter, double, double) onMove;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> {
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 12, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.map_outlined, size: 17, color: _accent), const SizedBox(width: 8),
            const Text('MAPA DA SESSÃO', style: TextStyle(fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.bold)),
            const Spacer(),
            _SmallIcon(icon: Icons.remove), const SizedBox(width: 6),
            Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6), decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(7), border: Border.all(color: _line)), child: const Text('100%', style: TextStyle(fontSize: 10, color: Colors.white70))),
            const SizedBox(width: 6), _SmallIcon(icon: Icons.add), const SizedBox(width: 9), _SmallIcon(icon: Icons.center_focus_strong_outlined),
          ]),
          const SizedBox(height: 12),
          Expanded(child: LayoutBuilder(builder: (context, constraints) {
            final w = constraints.maxWidth, h = constraints.maxHeight;
            return ClipRRect(borderRadius: BorderRadius.circular(14), child: Stack(children: [
              Positioned.fill(child: DecoratedBox(decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(-.25, -.3), radius: 1.25, colors: [Color(0xFF454333), Color(0xFF28291F), Color(0xFF1D211C)])))),
              Positioned.fill(child: CustomPaint(painter: _MapPainter())),
              Positioned(left: w * .07, top: h * .18, child: _MapDecoration(icon: Icons.account_tree_outlined, text: 'RUÍNAS ANTIGAS')),
              Positioned(right: w * .09, bottom: h * .16, child: _MapDecoration(icon: Icons.local_fire_department_outlined, text: 'FOGO ETERNO')),
              Positioned(left: w * .38, top: h * .17, child: Container(width: w * .23, height: h * .26, decoration: BoxDecoration(color: const Color(0x332C241A), border: Border.all(color: const Color(0x448F8061)), borderRadius: BorderRadius.circular(28)), child: const Center(child: Icon(Icons.blur_on, size: 37, color: Color(0x558F8061))))),
              ...widget.characters.map((character) => Positioned(left: w * character.x / 100 - 25, top: h * character.y / 100 - 32,
                  child: GestureDetector(onPanUpdate: (details) {
                    final box = context.findRenderObject() as RenderBox;
                    final local = box.globalToLocal(details.globalPosition);
                    setState(() {
                      character.x = (local.dx / w * 100).clamp(5, 95);
                      character.y = (local.dy / h * 100).clamp(8, 92);
                    });
                  }, onPanEnd: (_) => widget.onMove(character, character.x, character.y), child: _MapToken(character: character)))),
              Positioned(left: 12, bottom: 12, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: const Color(0xCC121410), borderRadius: BorderRadius.circular(7), border: Border.all(color: Colors.white12)), child: const Row(children: [Icon(Icons.pan_tool_alt_outlined, size: 13, color: Colors.white60), SizedBox(width: 6), Text('Arraste os tokens para mover', style: TextStyle(fontSize: 10, color: Colors.white70))]))),
              Positioned(right: 12, top: 12, child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6), decoration: BoxDecoration(color: const Color(0xCC171912), borderRadius: BorderRadius.circular(7), border: Border.all(color: Colors.white12)), child: const Row(children: [Icon(Icons.grid_4x4, size: 13, color: _accent), SizedBox(width: 6), Text('GRADE ATIVA', style: TextStyle(fontSize: 9, letterSpacing: .8, color: Colors.white70))]))),
            ]));
          })),
        ]),
      );
}

class _MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = const Color(0x16D2D4B2)..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 34) { canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid); }
    for (var y = 0.0; y < size.height; y += 34) { canvas.drawLine(Offset(0, y), Offset(size.width, y), grid); }
    final border = Paint()..color = const Color(0x445E6046)..style = PaintingStyle.stroke..strokeWidth = 2;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(18, 18, size.width - 36, size.height - 36), const Radius.circular(10)), border);
    final pathPaint = Paint()..color = const Color(0x358F8465)..style = PaintingStyle.stroke..strokeWidth = 12..strokeCap = StrokeCap.round;
    final path = Path()..moveTo(size.width * .1, size.height * .74)..cubicTo(size.width * .31, size.height * .82, size.width * .39, size.height * .48, size.width * .58, size.height * .54)..cubicTo(size.width * .72, size.height * .59, size.width * .82, size.height * .35, size.width * .92, size.height * .39);
    canvas.drawPath(path, pathPaint);
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MapDecoration extends StatelessWidget {
  const _MapDecoration({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Opacity(opacity: .67, child: Row(children: [Icon(icon, size: 13, color: const Color(0xFFD8CBA7)), const SizedBox(width: 4), Text(text, style: const TextStyle(fontSize: 8, letterSpacing: 1.2, color: Color(0xFFD8CBA7), fontWeight: FontWeight.bold))]));
}

class _MapToken extends StatelessWidget {
  const _MapToken({required this.character});
  final GameCharacter character;
  @override
  Widget build(BuildContext context) => SizedBox(width: 64, child: Column(children: [
        Container(width: 46, height: 46, decoration: BoxDecoration(color: character.color, shape: BoxShape.circle, border: Border.all(color: const Color(0xFFE9D8B2), width: 2), boxShadow: [BoxShadow(color: character.color.withValues(alpha: .38), blurRadius: 16)]),
            child: Icon(character.id == 'aria' ? Icons.visibility : character.id == 'bram' ? Icons.shield_outlined : Icons.auto_awesome, color: const Color(0xFF211F1A), size: 22)),
        const SizedBox(height: 4), Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3), decoration: BoxDecoration(color: const Color(0xE6121410), borderRadius: BorderRadius.circular(5), border: Border.all(color: Colors.white12)), child: Text(character.name, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white))),
      ]));
}

class _RightPanel extends StatelessWidget {
  const _RightPanel({required this.characters, required this.activity, required this.lastRoll, required this.rolling, required this.onRoll, this.compact = false});
  final List<GameCharacter> characters;
  final List<ActivityItem> activity;
  final Map<String, dynamic>? lastRoll;
  final bool rolling, compact;
  final ValueChanged<String> onRoll;
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: Color(0xFF151713), border: Border(left: BorderSide(color: _line))),
        child: compact
            ? Row(children: [Expanded(child: _CharacterList(characters: characters, compact: true)), Container(width: 1, color: _line), Expanded(child: _DicePanel(lastRoll: lastRoll, rolling: rolling, onRoll: onRoll, compact: true))])
            : Column(children: [
                _PanelTitle(title: 'PERSONAGENS', trailing: '${characters.length}'),
                Expanded(flex: 4, child: _CharacterList(characters: characters)),
                const Divider(height: 1, color: _line),
                _PanelTitle(title: 'ROLAGEM RÁPIDA', trailing: 'DADOS'),
                _DicePanel(lastRoll: lastRoll, rolling: rolling, onRoll: onRoll),
                const Divider(height: 1, color: _line),
                _PanelTitle(title: 'ATIVIDADE', trailing: 'AO VIVO'),
                Expanded(flex: 3, child: _ActivityList(activity: activity)),
              ]),
      );
}

class _PanelTitle extends StatelessWidget {
  const _PanelTitle({required this.title, required this.trailing});
  final String title, trailing;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(16, 15, 15, 9), child: Row(children: [
        Text(title, style: const TextStyle(fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.bold, color: Colors.white70)), const Spacer(),
        Text(trailing, style: const TextStyle(fontSize: 9, color: Colors.white38, letterSpacing: .7)),
      ]));
}

class _CharacterList extends StatelessWidget {
  const _CharacterList({required this.characters, this.compact = false});
  final List<GameCharacter> characters;
  final bool compact;
  @override
  Widget build(BuildContext context) => ListView(padding: EdgeInsets.fromLTRB(compact ? 9 : 15, 0, compact ? 9 : 15, 10), children: characters.map((character) {
    final ratio = character.hp / character.maxHp;
    return Container(margin: const EdgeInsets.only(bottom: 7), padding: EdgeInsets.all(compact ? 8 : 10), decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(10), border: Border.all(color: _line)), child: Row(children: [
      Container(width: compact ? 32 : 36, height: compact ? 32 : 36, decoration: BoxDecoration(color: character.color.withValues(alpha: .2), borderRadius: BorderRadius.circular(9)), child: Icon(Icons.person, size: 18, color: character.color)),
      const SizedBox(width: 9), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(character.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        Text('Nv. ${character.level} · ${character.className}', style: const TextStyle(fontSize: 10, color: Colors.white54)),
        const SizedBox(height: 6), ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: ratio, minHeight: 4, backgroundColor: const Color(0xFF343832), color: ratio < .35 ? const Color(0xFFE27D6F) : _accent)),
      ])),
      const SizedBox(width: 8), Text('${character.hp}/${character.maxHp}', style: const TextStyle(fontSize: 10, color: Colors.white70)),
    ]));
  }).toList());
}

class _DicePanel extends StatelessWidget {
  const _DicePanel({required this.lastRoll, required this.rolling, required this.onRoll, this.compact = false});
  final Map<String, dynamic>? lastRoll;
  final bool rolling, compact;
  final ValueChanged<String> onRoll;
  @override
  Widget build(BuildContext context) => Padding(padding: EdgeInsets.fromLTRB(compact ? 9 : 15, compact ? 9 : 0, compact ? 9 : 15, 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!compact) const SizedBox(height: 2),
        if (lastRoll != null) Container(width: double.infinity, margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: const Color(0xFF22291B), borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFF465135))), child: Row(children: [
          const Icon(Icons.casino_outlined, color: _accent, size: 17), const SizedBox(width: 7),
          Expanded(child: Text('${lastRoll!['notation']}  ·  ${(lastRoll!['dice'] as List).join(' + ')}${(lastRoll!['modifier'] as int) == 0 ? '' : ' ${lastRoll!['modifier']}'}', style: const TextStyle(fontSize: 10, color: Colors.white70))),
          Text('${lastRoll!['total']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _accent)),
        ])),
        Row(children: [
          Expanded(child: _DiceButton(label: 'D4', onTap: () => onRoll('d4'))), const SizedBox(width: 5),
          Expanded(child: _DiceButton(label: 'D6', onTap: () => onRoll('d6'))), const SizedBox(width: 5),
          Expanded(child: _DiceButton(label: 'D8', onTap: () => onRoll('d8'))), const SizedBox(width: 5),
          Expanded(child: _DiceButton(label: 'D10', onTap: () => onRoll('d10'))),
        ]),
        const SizedBox(height: 6), Row(children: [
          Expanded(child: _DiceButton(label: 'D12', onTap: () => onRoll('d12'))), const SizedBox(width: 5),
          Expanded(child: _DiceButton(label: 'D20', primary: true, onTap: () => onRoll('d20'))), const SizedBox(width: 5),
          Expanded(flex: 2, child: _DiceButton(label: rolling ? 'ROLANDO…' : '2D6', onTap: () => onRoll('2d6'))),
        ]),
      ]));
}

class _DiceButton extends StatelessWidget {
  const _DiceButton({required this.label, required this.onTap, this.primary = false});
  final String label;
  final VoidCallback onTap;
  final bool primary;
  @override
  Widget build(BuildContext context) => InkWell(onTap: onTap, borderRadius: BorderRadius.circular(8), child: Container(height: 34, alignment: Alignment.center, decoration: BoxDecoration(color: primary ? _accent : _panel, border: Border.all(color: primary ? _accent : _line), borderRadius: BorderRadius.circular(8)), child: Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: primary ? const Color(0xFF1D2414) : Colors.white70))));
}

class _ActivityList extends StatelessWidget {
  const _ActivityList({required this.activity});
  final List<ActivityItem> activity;
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(15, 0, 15, 9), children: activity.take(6).map((item) {
    final icon = item.type == 'dice' ? Icons.casino_outlined : item.type == 'person' ? Icons.person_add_alt : item.type == 'move' ? Icons.open_with : Icons.auto_awesome;
    return Padding(padding: const EdgeInsets.only(bottom: 11), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 15, color: item.type == 'dice' ? _accent : Colors.white38), const SizedBox(width: 9),
      Expanded(child: Text(item.text, style: const TextStyle(fontSize: 10, color: Colors.white70, height: 1.35))),
      Text(item.time, style: const TextStyle(fontSize: 9, color: Colors.white38)),
    ]));
  }).toList());
}

class _SmallIcon extends StatelessWidget {
  const _SmallIcon({required this.icon});
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(width: 29, height: 29, decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(7), border: Border.all(color: _line)), child: Icon(icon, size: 14, color: Colors.white60));
}

class _BottomBar extends StatelessWidget {
  const _BottomBar();
  @override
  Widget build(BuildContext context) => Container(height: 34, padding: const EdgeInsets.symmetric(horizontal: 19), decoration: const BoxDecoration(color: Color(0xFF151713), border: Border(top: BorderSide(color: _line))), child: const Row(children: [
        Icon(Icons.lock_outline, size: 12, color: _accent), SizedBox(width: 6), Text('SESSÃO PRIVADA', style: TextStyle(fontSize: 9, letterSpacing: .8, color: Colors.white60)),
        Spacer(), Icon(Icons.sync, size: 12, color: _accent), SizedBox(width: 5), Text('Sincronizado', style: TextStyle(fontSize: 9, color: Colors.white60)),
      ]));
}
