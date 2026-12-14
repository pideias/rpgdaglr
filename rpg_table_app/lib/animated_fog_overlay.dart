import 'dart:ui' as ui;

import 'package:flutter/material.dart';

class FogRevealMarker {
  const FogRevealMarker({
    required this.participantId,
    required this.sceneId,
    required this.x,
    required this.y,
    required this.isRevealed,
  });

  final String participantId;
  final String sceneId;
  final double x;
  final double y;
  final bool isRevealed;

  factory FogRevealMarker.fromJson(Map<String, dynamic> json) =>
      FogRevealMarker(
        participantId: json['participantId'] as String? ?? '',
        sceneId: json['sceneId'] as String? ?? 'default',
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        isRevealed: json['isRevealed'] != false,
      );
}

class AnimatedFogOverlay extends StatefulWidget {
  const AnimatedFogOverlay({
    super.key,
    required this.reveals,
    required this.sceneId,
    required this.opacity,
    required this.visionRadius,
  });

  final List<FogRevealMarker> reveals;
  final String sceneId;
  final double opacity;
  final double visionRadius;

  @override
  State<AnimatedFogOverlay> createState() => _AnimatedFogOverlayState();
}

class _AnimatedFogOverlayState extends State<AnimatedFogOverlay> {
  static const _smokeAsset = 'assets/fog/fog-smoke.gif';

  ImageStream? _stream;
  ImageStreamListener? _listener;
  ImageInfo? _frame;
  bool _assetFailed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadSmoke();
  }

  void _loadSmoke() {
    if (_stream != null) return;
    final stream = const AssetImage(_smokeAsset).resolve(
      createLocalImageConfiguration(context),
    );
    final listener = ImageStreamListener(
      (info, synchronousCall) {
        if (!mounted) {
          info.dispose();
          return;
        }
        final previous = _frame;
        setState(() {
          _frame = info;
          _assetFailed = false;
        });
        previous?.dispose();
      },
      onError: (Object error, StackTrace? stackTrace) {
        if (mounted) setState(() => _assetFailed = true);
      },
    );
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  @override
  void dispose() {
    final stream = _stream;
    final listener = _listener;
    if (stream != null && listener != null) stream.removeListener(listener);
    _frame?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _AnimatedFogPainter(
        frame: _assetFailed ? null : _frame?.image,
        reveals: widget.reveals
            .where((point) => point.sceneId == widget.sceneId)
            .toList(growable: false),
        opacity: widget.opacity.clamp(0, 1).toDouble(),
        visionRadius: widget.visionRadius.clamp(.01, .5).toDouble(),
      ),
      child: const SizedBox.expand(),
    ),
  );
}

class _AnimatedFogPainter extends CustomPainter {
  const _AnimatedFogPainter({
    required this.frame,
    required this.reveals,
    required this.opacity,
    required this.visionRadius,
  });

  final ui.Image? frame;
  final List<FogRevealMarker> reveals;
  final double opacity;
  final double visionRadius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final bounds = Offset.zero & size;
    canvas.saveLayer(bounds, Paint());
    _drawSmoke(canvas, size);

    final radius = size.shortestSide * visionRadius;
    for (final point in reveals) {
      final center = Offset(
        size.width * point.x / 100,
        size.height * point.y / 100,
      );
      if (point.isRevealed) {
        canvas.drawCircle(
          center,
          radius,
          Paint()..blendMode = BlendMode.clear,
        );
      } else {
        canvas.save();
        canvas.clipPath(
          Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
        );
        _drawSmoke(canvas, size);
        canvas.restore();
      }
    }

    canvas.restore();
  }

  void _drawSmoke(Canvas canvas, Size size) {
    final alpha = (opacity * 255).round().clamp(0, 255).toInt();
    final darkBase = Paint()
      ..color = Color.fromARGB(frame == null ? 255 : alpha, 8, 11, 10);
    canvas.drawRect(Offset.zero & size, darkBase);

    final image = frame;
    if (image == null) return;

    final sourceAspect = image.width / image.height;
    final targetAspect = size.width / size.height;
    late final Rect source;
    if (sourceAspect > targetAspect) {
      final cropWidth = image.height * targetAspect;
      source = Rect.fromLTWH(
        (image.width - cropWidth) / 2,
        0,
        cropWidth,
        image.height.toDouble(),
      );
    } else {
      final cropHeight = image.width / targetAspect;
      source = Rect.fromLTWH(
        0,
        (image.height - cropHeight) / 2,
        image.width.toDouble(),
        cropHeight,
      );
    }
    canvas.drawImageRect(
      image,
      source,
      Offset.zero & size,
      Paint()..color = Color.fromARGB(alpha, 255, 255, 255),
    );
  }

  @override
  bool shouldRepaint(covariant _AnimatedFogPainter oldDelegate) =>
      oldDelegate.frame != frame ||
      oldDelegate.reveals != reveals ||
      oldDelegate.opacity != opacity ||
      oldDelegate.visionRadius != visionRadius;
}
