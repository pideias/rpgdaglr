// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:js' as js;
import 'dart:js_util' as js_util;

import 'package:flutter/material.dart';

const _diceGreen = Color(0xFF00D2FF);

void playDiceRollSound() {
  try {
    js.context.callMethod('rpgDice3dPlayRollSound');
  } catch (_) {
    // Audio is optional; a blocked browser sound must not block a roll.
  }
}

typedef DiceRollRequest = Future<Map<String, dynamic>?> Function(
  String notation,
);

/// Bottom dice dock. The Three.js tray lives in the DOM (see web/dice-roller-3d.js).
/// Each thrown die is sent to the API with its own throw id, so its result is
/// delivered back to that exact die, regardless of other rolls in the page.
class DiceRollerDock extends StatefulWidget {
  const DiceRollerDock({
    super.key,
    required this.lastRoll,
    required this.rolling,
    required this.onRoll,
  });

  final Map<String, dynamic>? lastRoll;
  final bool rolling;
  final DiceRollRequest onRoll;

  @override
  State<DiceRollerDock> createState() => _DiceRollerDockState();
}

class _ThrowRequest {
  _ThrowRequest(this.id, this.notation);
  final int id;
  final String notation;
}

class _DiceRollerDockState extends State<DiceRollerDock> {
  static const _sides = [4, 6, 8, 10, 12, 20, 100];
  final _viewId = 'rpg-dice-${DateTime.now().microsecondsSinceEpoch}';
  final _history = <String>[];
  final _queue = <_ThrowRequest>[];
  int _nextThrowId = 1;
  bool _open = false;
  bool _sending = false;
  int _modifier = 0;

  String _notation(int sides) {
    final modifier = _modifier == 0
        ? ''
        : _modifier > 0
        ? '+$_modifier'
        : '$_modifier';
    return 'd$sides$modifier';
  }

  @override
  void initState() {
    super.initState();
    js.context.callMethod('rpgDice3dCreate', [_viewId]);
    js.context.callMethod('rpgDice3dSetOnThrow', [
      _viewId,
      js_util.allowInterop((dynamic sides, dynamic throwId) {
        _queue.add(
          _ThrowRequest(
            (throwId as num).toInt(),
            _notation((sides as num).toInt()),
          ),
        );
        _flush();
      }),
    ]);
    js.context.callMethod('rpgDice3dSetOnClose', [
      _viewId,
      js_util.allowInterop(() {
        if (mounted) setState(() => _open = false);
      }),
    ]);
  }

  @override
  void didUpdateWidget(covariant DiceRollerDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rolling && !widget.rolling) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _flush());
    }
  }

  @override
  void dispose() {
    js.context.callMethod('rpgDice3dDestroy', [_viewId]);
    super.dispose();
  }

  Future<void> _flush() async {
    if (_sending || !mounted || widget.rolling || _queue.isEmpty) return;
    _sending = true;
    final request = _queue.removeAt(0);
    final body = await widget.onRoll(request.notation);
    _sending = false;
    if (!mounted) return;
    _deliver(request.id, body);
    _flush();
  }

  void _deliver(int throwId, Map<String, dynamic>? body) {
    final dice = body?['dice'];
    final total = body?['total'];
    if (body == null || dice is! List || dice.isEmpty || total is! num) {
      js.context.callMethod('rpgDice3dResult', [_viewId, throwId, null, null]);
      return;
    }
    _history.insert(0, '${body['notation']} = ${total.toInt()}');
    if (_history.length > 15) _history.removeLast();
    js.context.callMethod('rpgDice3dResult', [
      _viewId,
      throwId,
      (dice.first as num).toInt(),
      total.toInt(),
    ]);
  }

  void _spawn(int sides) {
    js.context.callMethod('rpgDice3dSpawn', [_viewId, sides]);
    setState(() => _open = true);
  }

  void _toggleTray() {
    final next = !_open;
    js.context.callMethod(next ? 'rpgDice3dShow' : 'rpgDice3dHide', [
      _viewId,
      false,
    ]);
    setState(() => _open = next);
  }

  void _clearTray() {
    js.context.callMethod('rpgDice3dClear', [_viewId]);
  }

  void _showHistory() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF191B20),
        title: const Text('Histórico de rolagens'),
        content: SizedBox(
          width: 290,
          child: _history.isEmpty
              ? const Text(
                  'Nenhuma rolagem nesta sessão.',
                  style: TextStyle(color: Colors.white60),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: _history.length,
                  itemBuilder: (_, index) => ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.casino_outlined,
                      color: _diceGreen,
                    ),
                    title: Text(_history[index]),
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => setState(_history.clear),
            child: const Text('Limpar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final modifierLabel = _modifier == 0
        ? '±0'
        : _modifier > 0
        ? '+$_modifier'
        : '$_modifier';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width - 16),
        child: Material(
          color: const Color(0xF01B1D24),
          elevation: 16,
          borderRadius: BorderRadius.circular(18),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final sides in _sides)
                  _DieButton(
                    label: 'd$sides',
                    highlighted: sides == 20,
                    onTap: () => _spawn(sides),
                  ),
                const _Divider(),
                IconButton(
                  tooltip: 'Diminuir modificador',
                  onPressed: () => setState(() => _modifier--),
                  icon: const Icon(Icons.remove, size: 18),
                ),
                Text(
                  modifierLabel,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  tooltip: 'Aumentar modificador',
                  onPressed: () => setState(() => _modifier++),
                  icon: const Icon(Icons.add, size: 18),
                ),
                const _Divider(),
                IconButton(
                  tooltip: 'Limpar rolagens',
                  onPressed: _clearTray,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                ),
                IconButton(
                  tooltip: 'Histórico',
                  onPressed: _showHistory,
                  icon: const Icon(Icons.history_rounded, size: 20),
                ),
                IconButton(
                  tooltip: _open ? 'Esconder bandeja' : 'Mostrar bandeja',
                  onPressed: _toggleTray,
                  icon: Icon(
                    _open
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.keyboard_arrow_up_rounded,
                    color: _diceGreen,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DieButton extends StatelessWidget {
  const _DieButton({
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 44,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF2B2E37),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: highlighted ? _diceGreen : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 11,
            color: highlighted ? _diceGreen : Colors.white70,
          ),
        ),
      ),
    ),
  );
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 26,
    margin: const EdgeInsets.symmetric(horizontal: 6),
    color: Colors.white12,
  );
}
