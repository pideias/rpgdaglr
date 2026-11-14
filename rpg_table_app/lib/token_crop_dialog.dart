import 'dart:collection';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image/image.dart' as image;

const _cropAccent = Color(0xFFC8F169);

Future<Uint8List?> showTokenCropDialog(
  BuildContext context,
  Uint8List source,
) => showDialog<Uint8List>(
  context: context,
  builder: (_) => _TokenCropDialog(source: source),
);

class _TokenCropDialog extends StatefulWidget {
  const _TokenCropDialog({required this.source});
  final Uint8List source;

  @override
  State<_TokenCropDialog> createState() => _TokenCropDialogState();
}

class _TokenCropDialogState extends State<_TokenCropDialog> {
  final _cropKey = GlobalKey();
  late final image.Image _decoded;
  bool _removePlainBackground = true;
  bool _cropping = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final decoded = image.decodeImage(widget.source);
    if (decoded == null) {
      _error = 'Não consegui abrir esta imagem.';
      _decoded = image.Image(width: 1, height: 1);
    } else {
      _decoded = decoded;
    }
  }

  Future<void> _crop() async {
    if (_cropping || _error != null) return;
    setState(() => _cropping = true);
    try {
      final boundary =
          _cropKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null)
        throw Exception('A área de recorte ainda não está pronta.');
      final resultImage = await boundary.toImage(pixelRatio: 2);
      final data = await resultImage.toByteData(format: ui.ImageByteFormat.png);
      resultImage.dispose();
      if (data == null) throw Exception('Não consegui gerar o recorte.');
      var output = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      if (_removePlainBackground) output = _removeFlatEdgeBackground(output);
      if (output.length > 2 * 1024 * 1024)
        throw Exception(
          'O recorte ficou grande demais; reduza a imagem e tente novamente.',
        );
      if (mounted) Navigator.pop(context, output);
    } catch (error) {
      if (mounted)
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
    } finally {
      if (mounted) setState(() => _cropping = false);
    }
  }

  Uint8List _removeFlatEdgeBackground(Uint8List bytes) {
    final decoded = image.decodePng(bytes);
    if (decoded == null || decoded.width < 3 || decoded.height < 3)
      return bytes;
    final width = decoded.width;
    final height = decoded.height;
    final probes = [
      decoded.getPixel(width ~/ 2, 1),
      decoded.getPixel(width ~/ 2, height - 2),
      decoded.getPixel(1, height ~/ 2),
      decoded.getPixel(width - 2, height ~/ 2),
    ].where((pixel) => pixel.a.toInt() > 200).toList();
    if (probes.isEmpty) return bytes;
    final red =
        probes.map((pixel) => pixel.r.toInt()).reduce((a, b) => a + b) ~/
        probes.length;
    final green =
        probes.map((pixel) => pixel.g.toInt()).reduce((a, b) => a + b) ~/
        probes.length;
    final blue =
        probes.map((pixel) => pixel.b.toInt()).reduce((a, b) => a + b) ~/
        probes.length;
    final light = red > 210 && green > 210 && blue > 210;
    final dark = red < 45 && green < 45 && blue < 45;
    if (!light && !dark) return bytes;

    final visited = Uint8List(width * height);
    final queue = Queue<int>();
    void seed(int x, int y) {
      final index = y * width + x;
      final pixel = decoded.getPixel(x, y);
      if (visited[index] != 0 ||
          pixel.a.toInt() == 0 ||
          !_near(pixel, red, green, blue, light ? 66 : 48))
        return;
      visited[index] = 1;
      queue.add(index);
    }

    for (var x = 0; x < width; x += 2) {
      seed(x, 0);
      seed(x, height - 1);
    }
    for (var y = 0; y < height; y += 2) {
      seed(0, y);
      seed(width - 1, y);
    }
    while (queue.isNotEmpty) {
      final index = queue.removeFirst();
      final x = index % width;
      final y = index ~/ width;
      decoded.setPixelRgba(x, y, 0, 0, 0, 0);
      if (x > 0) seed(x - 1, y);
      if (x + 1 < width) seed(x + 1, y);
      if (y > 0) seed(x, y - 1);
      if (y + 1 < height) seed(x, y + 1);
    }
    return Uint8List.fromList(image.encodePng(decoded));
  }

  bool _near(image.Pixel pixel, int red, int green, int blue, int tolerance) =>
      (pixel.r.toInt() - red).abs() <= tolerance &&
      (pixel.g.toInt() - green).abs() <= tolerance &&
      (pixel.b.toInt() - blue).abs() <= tolerance;

  @override
  Widget build(BuildContext context) {
    final aspect = _decoded.width / _decoded.height;
    final side = MediaQuery.sizeOf(context).width < 480 ? 230.0 : 300.0;
    final imageWidth = aspect >= 1 ? side * aspect : side;
    final imageHeight = aspect >= 1 ? side : side / aspect;
    return AlertDialog(
      backgroundColor: const Color(0xFF191C18),
      title: const Text('Recortar token'),
      content: SizedBox(
        width: side + 20,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              key: _cropKey,
              child: SizedBox.square(
                dimension: side,
                child: ClipOval(
                  child: ColoredBox(
                    color: const Color(0xFF0B0D0A),
                    child: Center(
                      child: InteractiveViewer(
                        constrained: false,
                        alignment: Alignment.center,
                        minScale: 1,
                        maxScale: 4,
                        child: SizedBox(
                          width: imageWidth,
                          height: imageHeight,
                          child: Image.memory(widget.source, fit: BoxFit.fill),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Arraste e aproxime para enquadrar o token.',
              style: TextStyle(fontSize: 11, color: Colors.white60),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text(
                'Remover fundo branco ou preto simples',
                style: TextStyle(fontSize: 11),
              ),
              value: _removePlainBackground,
              onChanged: (value) =>
                  setState(() => _removePlainBackground = value),
              activeTrackColor: _cropAccent,
            ),
            if (_error != null)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: Color(0xFFFFB4A6),
                    fontSize: 10,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _cropping ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _cropping ? null : _crop,
          icon: _cropping
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.crop, size: 16),
          label: Text(_cropping ? 'Recortando…' : 'Usar token'),
          style: FilledButton.styleFrom(
            backgroundColor: _cropAccent,
            foregroundColor: const Color(0xFF1D2414),
          ),
        ),
      ],
    );
  }
}
