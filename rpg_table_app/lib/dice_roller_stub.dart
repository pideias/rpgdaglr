import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

const _diceGreen = Color(0xFF00D2FF);
final AudioPlayer _diceSoundPlayer = AudioPlayer();
final Uint8List _diceSoundWave = _makeDiceSoundWave();

void playDiceRollSound() {
  unawaited(_playDiceRollSound());
}

Future<void> _playDiceRollSound() async {
  try {
    await _diceSoundPlayer.play(
      BytesSource(_diceSoundWave, mimeType: 'audio/wav'),
      volume: 0.42,
    );
  } catch (_) {
    // Keep dice usable when the platform has no audio output.
  }
}

Uint8List _makeDiceSoundWave() {
  const sampleRate = 22050;
  const seconds = 0.82;
  final sampleCount = (sampleRate * seconds).round();
  final bytes = Uint8List(44 + sampleCount * 2);
  final data = ByteData.sublistView(bytes);
  void writeText(int offset, String text) {
    for (var i = 0; i < text.length; i++) {
      bytes[offset + i] = text.codeUnitAt(i);
    }
  }

  writeText(0, 'RIFF');
  data.setUint32(4, bytes.length - 8, Endian.little);
  writeText(8, 'WAVE');
  writeText(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, sampleRate, Endian.little);
  data.setUint32(28, sampleRate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  writeText(36, 'data');
  data.setUint32(40, sampleCount * 2, Endian.little);

  final random = math.Random();
  var filteredNoise = 0.0;
  const clacks = [0.025, 0.12, 0.23, 0.37, 0.53, 0.67];
  for (var i = 0; i < sampleCount; i++) {
    final time = i / sampleRate;
    final noise = random.nextDouble() * 2 - 1;
    filteredNoise += (noise - filteredNoise) * 0.17;
    var value = filteredNoise * 0.22 * math.exp(-time * 3.1);
    for (var hit = 0; hit < clacks.length; hit++) {
      final sinceHit = time - clacks[hit];
      if (sinceHit < 0 || sinceHit > 0.045) continue;
      final envelope = math.exp(-sinceHit * 85) * (1 - hit * 0.08);
      final frequency = 190 - hit * 11;
      value += math.sin(2 * math.pi * frequency * sinceHit) * envelope * 0.25;
    }
    final pcm = (value.clamp(-1.0, 1.0) * 32767).round();
    data.setInt16(44 + i * 2, pcm, Endian.little);
  }
  return bytes;
}

/// Dice roller visual. The actual random value remains authoritative on the API;
/// this widget only animates the throw and reports the selected notation.
class DiceRollerDock extends StatefulWidget {
  const DiceRollerDock({
    super.key,
    required this.lastRoll,
    required this.rolling,
    required this.onRoll,
  });

  final Map<String, dynamic>? lastRoll;
  final bool rolling;
  final ValueChanged<String> onRoll;

  @override
  State<DiceRollerDock> createState() => _DiceRollerDockState();
}

class _DiceRollerDockState extends State<DiceRollerDock>
    with SingleTickerProviderStateMixin {
  static const _sides = [4, 6, 8, 10, 12, 20, 100];
  late final AnimationController _animation;
  bool _open = false;
  int _selectedSides = 20;
  int _count = 1;
  int _modifier = 0;
  int? _visibleResult;
  final List<String> _history = [];

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    );
  }

  @override
  void didUpdateWidget(covariant DiceRollerDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    final total = widget.lastRoll?['total'];
    if (total is num && widget.lastRoll != oldWidget.lastRoll) {
      final value = total.toInt();
      setState(() {
        _visibleResult = value;
        _history.insert(0, '${widget.lastRoll!['notation']} = $value');
        if (_history.length > 12) _history.removeLast();
      });
      if (!_animation.isAnimating) _animation.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  String get _notation {
    final count = _count == 1 ? '' : '$_count';
    final modifier = _modifier == 0
        ? ''
        : _modifier > 0
        ? '+$_modifier'
        : '$_modifier';
    return '$count d$_selectedSides$modifier'.replaceAll(' ', '');
  }

  void _roll([int? sides]) {
    if (widget.rolling) return;
    setState(() {
      _open = true;
      if (sides != null) _selectedSides = sides;
      _visibleResult = null;
    });
    _animation.forward(from: 0);
    widget.onRoll(_notation);
  }

  void _showHistory() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF191B20),
        title: const Text('Histórico de rolagens'),
        content: SizedBox(
          width: 280,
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
                      size: 18,
                    ),
                    title: Text(_history[index]),
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => setState(() => _history.clear()),
            child: const Text('Limpar histórico'),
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
    final compact = width < 650;
    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 8 : 24, 0, compact ? 8 : 24, 12),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: math.max(0, width - 16)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              child: !_open
                  ? const SizedBox.shrink()
                  : _Tray(
                      animation: _animation,
                      result: _visibleResult,
                      sides: _selectedSides,
                      rolling: widget.rolling,
                      onClear: () => setState(() => _visibleResult = null),
                      onClose: () => setState(() => _open = false),
                    ),
            ),
            _Dock(
              compact: compact,
              sides: _sides,
              selectedSides: _selectedSides,
              count: _count,
              modifier: _modifier,
              rolling: widget.rolling,
              onDie: _roll,
              onCount: (value) => setState(() => _count = value.clamp(1, 20)),
              onModifier: (value) =>
                  setState(() => _modifier = value.clamp(-100, 100)),
              onHistory: _showHistory,
              onOpen: () => setState(() => _open = true),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tray extends StatelessWidget {
  const _Tray({
    required this.animation,
    required this.result,
    required this.sides,
    required this.rolling,
    required this.onClear,
    required this.onClose,
  });

  final Animation<double> animation;
  final int? result;
  final int sides;
  final bool rolling;
  final VoidCallback onClear;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 700, minHeight: 240),
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
    decoration: BoxDecoration(
      color: const Color(0xF2141518),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFF5B3B27), width: 5),
      boxShadow: const [
        BoxShadow(
          color: Color(0xCC000000),
          blurRadius: 28,
          offset: Offset(0, 12),
        ),
        BoxShadow(color: Color(0xFF291A12), blurRadius: 0, spreadRadius: 2),
      ],
    ),
    child: Stack(
      children: [
        SizedBox(
          height: 230,
          width: double.infinity,
          child: AnimatedBuilder(
            animation: animation,
            builder: (_, __) => CustomPaint(
              painter: _TrayPainter(animation.value),
              child: Center(
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.001)
                    ..rotateX(animation.value * math.pi * 5)
                    ..rotateY(animation.value * math.pi * 7),
                  child: _DieFace(sides: sides, value: result, size: 106),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 2,
          child: IgnorePointer(
            child: Text(
              rolling ? 'ROLANDO…' : result?.toString() ?? '—',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: result == null ? 22 : 42,
                fontWeight: FontWeight.w900,
                color: result == null ? Colors.white54 : _diceGreen,
                shadows: const [Shadow(color: Colors.black, blurRadius: 8)],
              ),
            ),
          ),
        ),
        Positioned(
          right: 0,
          top: 0,
          child: Row(
            children: [
              IconButton(
                onPressed: onClear,
                tooltip: 'Limpar resultado',
                icon: const Icon(Icons.refresh_rounded, size: 21),
              ),
              IconButton(
                onPressed: onClose,
                tooltip: 'Recolher bandeja',
                icon: const Icon(Icons.close, size: 22),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Dock extends StatelessWidget {
  const _Dock({
    required this.compact,
    required this.sides,
    required this.selectedSides,
    required this.count,
    required this.modifier,
    required this.rolling,
    required this.onDie,
    required this.onCount,
    required this.onModifier,
    required this.onHistory,
    required this.onOpen,
  });

  final bool compact, rolling;
  final List<int> sides;
  final int selectedSides, count, modifier;
  final ValueChanged<int> onDie;
  final ValueChanged<int> onCount;
  final ValueChanged<int> onModifier;
  final VoidCallback onHistory, onOpen;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xF01B1D24),
    elevation: 14,
    borderRadius: BorderRadius.circular(18),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: compact ? 5 : 9, vertical: 5),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...sides.map(
              (side) => _DockButton(
                label: 'd$side',
                selected: side == selectedSides,
                enabled: !rolling,
                compact: compact,
                onPressed: () => onDie(side),
              ),
            ),
            const _DockDivider(),
            _DockButton(
              label: '−',
              enabled: !rolling,
              compact: compact,
              onPressed: () => onModifier(modifier - 1),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                modifier == 0
                    ? '±0'
                    : (modifier > 0 ? '+$modifier' : '$modifier'),
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.white70,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            _DockButton(
              label: '+',
              enabled: !rolling,
              compact: compact,
              onPressed: () => onModifier(modifier + 1),
            ),
            if (!compact) ...[
              const _DockDivider(),
              _DockButton(
                label: '×',
                enabled: true,
                compact: compact,
                onPressed: onHistory,
              ),
            ],
            if (compact)
              IconButton(
                onPressed: onHistory,
                tooltip: 'Histórico',
                icon: const Icon(
                  Icons.history,
                  size: 19,
                  color: Colors.white70,
                ),
              ),
            IconButton(
              onPressed: onOpen,
              tooltip: 'Abrir bandeja',
              icon: const Icon(
                Icons.keyboard_arrow_up_rounded,
                size: 21,
                color: _diceGreen,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.label,
    required this.onPressed,
    this.selected = false,
    this.enabled = true,
    this.compact = false,
  });
  final String label;
  final VoidCallback onPressed;
  final bool selected, enabled, compact;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2),
    child: InkWell(
      onTap: enabled ? onPressed : null,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: compact ? 44 : 38,
        height: compact ? 44 : 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? _diceGreen : const Color(0xFF2B2E37),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? _diceGreen : Colors.white12),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w900,
            color: selected ? const Color(0xFF061018) : Colors.white70,
          ),
        ),
      ),
    ),
  );
}

class _DockDivider extends StatelessWidget {
  const _DockDivider();
  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 25,
    margin: const EdgeInsets.symmetric(horizontal: 5),
    color: Colors.white12,
  );
}

class _DieFace extends StatelessWidget {
  const _DieFace({
    required this.sides,
    required this.value,
    required this.size,
  });
  final int sides;
  final int? value;
  final double size;
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _DiePainter(sides: sides, value: value),
  );
}

class _DiePainter extends CustomPainter {
  _DiePainter({required this.sides, required this.value});
  final int sides;
  final int? value;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * .43;
    final points = sides == 4
        ? 3
        : sides == 6
        ? 4
        : sides == 8
        ? 6
        : 8;
    final path = Path();
    for (var i = 0; i < points; i++) {
      final angle = -math.pi / 2 + i * 2 * math.pi / points;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      if (i == 0)
        path.moveTo(point.dx, point.dy);
      else
        path.lineTo(point.dx, point.dy);
    }
    path.close();
    canvas.drawShadow(path, Colors.black, 10, true);
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF69727D), Color(0xFF1F252D)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white54,
    );
    final text = TextPainter(
      text: TextSpan(
        text: value?.toString() ?? '✦',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 24,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
  }

  @override
  bool shouldRepaint(covariant _DiePainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.sides != sides;
}

class _TrayPainter extends CustomPainter {
  _TrayPainter(this.progress);
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF101216);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)),
      paint,
    );
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: .025)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 28)
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    for (var y = 0.0; y < size.height; y += 28)
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
  }

  @override
  bool shouldRepaint(covariant _TrayPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
