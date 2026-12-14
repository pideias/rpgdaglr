import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'map_editor_models.dart';
import 'map_visuals.dart';

const _groundTile = 'builtin:rpgTile039.png';
const _tileSourceSize = 64.0;
const _wallFace = Color(0xFF8C8270);
const _wallCap = Color(0xFFD9CFB8);
const _voidColor = Color(0xFF0B0F18);
const _grassFallback = Color(0xFF3E5A2C);

class MapCamera {
  const MapCamera({
    required this.yaw,
    required this.pitch,
    required this.distance,
  });

  factory MapCamera.initial(Size mapSize) =>
      MapCamera(yaw: 0, pitch: 1.05, distance: mapSize.height * 1.5);

  final double yaw;
  final double pitch;
  final double distance;

  static const minPitch = .2;
  static const maxPitch = 1.5;

  MapCamera orbit(Offset delta) => MapCamera(
    yaw: yaw - delta.dx * .008,
    pitch: (pitch + delta.dy * .006).clamp(minPitch, maxPitch).toDouble(),
    distance: distance,
  );

  MapCamera zoom(double factor, Size mapSize) => MapCamera(
    yaw: yaw,
    pitch: pitch,
    distance: (distance * factor)
        .clamp(mapSize.height * .4, mapSize.height * 5)
        .toDouble(),
  );
}

class _Vec {
  const _Vec(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  _Vec operator +(_Vec other) => _Vec(x + other.x, y + other.y, z + other.z);
  _Vec operator -(_Vec other) => _Vec(x - other.x, y - other.y, z - other.z);
  _Vec operator *(double scalar) => _Vec(x * scalar, y * scalar, z * scalar);
  _Vec operator -() => _Vec(-x, -y, -z);

  double dot(_Vec other) => x * other.x + y * other.y + z * other.z;

  _Vec cross(_Vec other) => _Vec(
    y * other.z - z * other.y,
    z * other.x - x * other.z,
    x * other.y - y * other.x,
  );

  _Vec get normalized {
    final length = math.sqrt(dot(this));
    return this * (1 / length);
  }
}

typedef ScreenPoint = ({Offset screen, double depth});

class MapProjection {
  MapProjection({
    required MapCamera camera,
    required this.viewport,
    required this.mapSize,
  }) {
    final cosPitch = math.cos(camera.pitch);
    _eye = _Vec(
      camera.distance * cosPitch * math.sin(camera.yaw),
      camera.distance * math.sin(camera.pitch),
      camera.distance * cosPitch * math.cos(camera.yaw),
    );
    _forward = (-_eye).normalized;
    _right = _forward.cross(const _Vec(0, 1, 0)).normalized;
    _up = _right.cross(_forward);
    _focal = viewport.height * 1.25;
  }

  final Size viewport;
  final Size mapSize;
  late final _Vec _eye;
  late final _Vec _forward;
  late final _Vec _right;
  late final _Vec _up;
  late final double _focal;

  double scaleAt(double depth) => _focal / depth;

  ScreenPoint? _project(_Vec point) {
    final delta = point - _eye;
    final depth = delta.dot(_forward);
    if (depth < 1) return null;
    final scale = _focal / depth;
    return (
      screen: Offset(
        viewport.width / 2 + delta.dot(_right) * scale,
        viewport.height / 2 - delta.dot(_up) * scale,
      ),
      depth: depth,
    );
  }

  /// Projects a point in map pixels (the editor's layout space) at a height above the ground.
  ScreenPoint? projectMap(Offset local, {double height = 0}) => _project(
    _Vec(local.dx - mapSize.width / 2, height, local.dy - mapSize.height / 2),
  );

  /// Returns the map-space point under a screen position, or null when the ray misses the ground.
  Offset? mapPointAt(Offset screen) {
    final dx = (screen.dx - viewport.width / 2) / _focal;
    final dy = -(screen.dy - viewport.height / 2) / _focal;
    final direction = _forward + _right * dx + _up * dy;
    if (direction.y >= -1e-6) return null;
    final t = -_eye.y / direction.y;
    final hit = _eye + direction * t;
    return Offset(hit.x + mapSize.width / 2, hit.z + mapSize.height / 2);
  }
}

class _Mesh {
  final positions = <Offset>[];
  final uvs = <Offset>[];
  final indices = <int>[];

  void addQuad(List<Offset> screen, List<Offset> uv) {
    final base = positions.length;
    positions.addAll(screen);
    uvs.addAll(uv);
    indices.addAll([base, base + 1, base + 2, base, base + 2, base + 3]);
  }

  bool get isEmpty => indices.isEmpty;

  ui.Vertices get vertices => ui.Vertices(
    ui.VertexMode.triangles,
    positions,
    textureCoordinates: uvs,
    indices: indices,
  );
}

class MapScene3D extends StatefulWidget {
  const MapScene3D({
    super.key,
    required this.project,
    required this.mapSize,
    required this.gridSize,
    required this.camera,
    required this.onCameraChanged,
    this.onPaint,
    this.onPlace,
  });

  final MapEditorProject project;
  final Size mapSize;
  final double gridSize;
  final MapCamera camera;
  final ValueChanged<MapCamera> onCameraChanged;
  final ValueChanged<Offset>? onPaint;
  final ValueChanged<Offset>? onPlace;

  @override
  State<MapScene3D> createState() => _MapScene3DState();
}

class _MapScene3DState extends State<MapScene3D> {
  final Map<String, ui.Image> _images = {};
  final Set<String> _loading = {};
  bool _painting = false;
  bool _pendingPlace = false;
  Offset? _downPosition;

  @override
  void initState() {
    super.initState();
    _loadImages();
  }

  @override
  void didUpdateWidget(covariant MapScene3D oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadImages();
  }

  @override
  void dispose() {
    for (final image in _images.values) {
      image.dispose();
    }
    super.dispose();
  }

  Iterable<String> _neededAssetIds() sync* {
    yield _groundTile;
    final background = widget.project.backgroundAssetId;
    if (background != null) yield background;
    for (final element in widget.project.elements) {
      final assetId = element.assetId;
      if (assetId == null) continue;
      if (element.kind == 'tile' || element.kind == 'asset') yield assetId;
    }
  }

  void _loadImages() {
    for (final id in _neededAssetIds()) {
      if (_images.containsKey(id) || _loading.contains(id)) continue;
      _loading.add(id);
      _decode(id).then((image) {
        _loading.remove(id);
        if (image == null) return;
        if (!mounted) {
          image.dispose();
          return;
        }
        setState(() => _images[id] = image);
      });
    }
  }

  Future<ui.Image?> _decode(String id) async {
    try {
      if (id.startsWith('data:image/')) {
        final bytes = UriData.parse(id).contentAsBytes();
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        codec.dispose();
        return frame.image;
      }
      if (!isBuiltinAsset(id)) return null;
      final completer = Completer<ui.Image?>();
      final stream = AssetImage(builtinAssetPath(id))
          .resolve(ImageConfiguration.empty);
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (info, _) {
          stream.removeListener(listener);
          completer.complete(info.image.clone());
        },
        onError: (_, _) {
          stream.removeListener(listener);
          completer.complete(null);
        },
      );
      stream.addListener(listener);
      return await completer.future;
    } catch (_) {
      return null;
    }
  }

  Offset? _mapPoint(Offset screen) => MapProjection(
    camera: widget.camera,
    viewport: context.size ?? Size.zero,
    mapSize: widget.mapSize,
  ).mapPointAt(screen);

  void _onPointerDown(PointerDownEvent event) {
    _painting = false;
    _pendingPlace = false;
    if (event.buttons & 1 == 0) return;
    _downPosition = event.localPosition;
    if (widget.onPlace != null) {
      _pendingPlace = true;
    } else if (widget.onPaint != null) {
      final point = _mapPoint(event.localPosition);
      if (point == null) return;
      _painting = true;
      widget.onPaint!(point);
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (_pendingPlace && (_downPosition! - event.localPosition).distance > 6) {
      _pendingPlace = false;
    }
    if (_painting && event.buttons & 1 != 0) {
      final point = _mapPoint(event.localPosition);
      if (point != null) widget.onPaint!(point);
      return;
    }
    final orbiting =
        event.buttons & 6 != 0 ||
        (event.buttons & 1 != 0 && widget.onPaint == null);
    if (orbiting && !_painting) {
      widget.onCameraChanged(widget.camera.orbit(event.delta));
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    if (_pendingPlace) {
      final point = _mapPoint(_downPosition!);
      if (point != null) widget.onPlace?.call(point);
    }
    _pendingPlace = false;
    _painting = false;
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final factor = event.scrollDelta.dy > 0 ? 1.1 : .9;
    widget.onCameraChanged(widget.camera.zoom(factor, widget.mapSize));
  }

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerUp,
      onPointerSignal: _onPointerSignal,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _Scene3DPainter(
            project: widget.project,
            mapSize: widget.mapSize,
            gridSize: widget.gridSize,
            camera: widget.camera,
            images: _images,
          ),
        ),
      ),
    ),
  );
}

class _Scene3DPainter extends CustomPainter {
  const _Scene3DPainter({
    required this.project,
    required this.mapSize,
    required this.gridSize,
    required this.camera,
    required this.images,
  });

  final MapEditorProject project;
  final Size mapSize;
  final double gridSize;
  final MapCamera camera;
  final Map<String, ui.Image> images;

  @override
  void paint(Canvas canvas, Size size) {
    final projection = MapProjection(
      camera: camera,
      viewport: size,
      mapSize: mapSize,
    );
    canvas.drawRect(Offset.zero & size, Paint()..color = _voidColor);
    canvas.drawPath(_groundPath(projection), Paint()..color = _grassFallback);
    _paintGround(canvas, projection);
    _paintFlatRoads(canvas, projection);
    _paintTiles(canvas, projection);
    _paintWalls(canvas, projection);
    _paintProps(canvas, projection);
  }

  Path _groundPath(MapProjection projection) {
    final path = Path();
    final corners = [
      Offset.zero,
      Offset(mapSize.width, 0),
      Offset(mapSize.width, mapSize.height),
      Offset(0, mapSize.height),
    ];
    for (var index = 0; index < corners.length; index++) {
      final point = projection.projectMap(corners[index]);
      if (point == null) return Path();
      if (index == 0) {
        path.moveTo(point.screen.dx, point.screen.dy);
      } else {
        path.lineTo(point.screen.dx, point.screen.dy);
      }
    }
    return path..close();
  }

  void _paintGround(Canvas canvas, MapProjection projection) {
    final background = project.backgroundAssetId;
    final backgroundImage = background == null ? null : images[background];
    final image = backgroundImage ?? images[_groundTile];
    if (image == null) return;
    final repeat = backgroundImage == null;
    final mesh = _Mesh();
    final columns = (mapSize.width / gridSize).ceil();
    final rows = (mapSize.height / gridSize).ceil();
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final x0 = column * gridSize;
        final y0 = row * gridSize;
        final x1 = math.min(x0 + gridSize, mapSize.width);
        final y1 = math.min(y0 + gridSize, mapSize.height);
        final corners = [
          Offset(x0, y0),
          Offset(x1, y0),
          Offset(x1, y1),
          Offset(x0, y1),
        ];
        final screen = <Offset>[];
        for (final corner in corners) {
          final point = projection.projectMap(corner);
          if (point == null) break;
          screen.add(point.screen);
        }
        if (screen.length != 4) continue;
        final uv = corners.map((corner) {
          if (repeat) {
            return Offset(
              (corner.dx - x0) / gridSize * _tileSourceSize,
              (corner.dy - y0) / gridSize * _tileSourceSize,
            );
          }
          return Offset(
            corner.dx / mapSize.width * image.width,
            corner.dy / mapSize.height * image.height,
          );
        }).toList();
        mesh.addQuad(screen, uv);
      }
    }
    if (mesh.isEmpty) return;
    final mode = repeat ? ui.TileMode.repeated : ui.TileMode.clamp;
    canvas.drawVertices(
      mesh.vertices,
      BlendMode.srcOver,
      Paint()
        ..shader = ui.ImageShader(
          image,
          mode,
          mode,
          Matrix4.identity().storage,
          filterQuality: ui.FilterQuality.none,
        ),
    );
  }

  void _paintFlatRoads(Canvas canvas, MapProjection projection) {
    final transform = project.coordinateTransform(mapSize);
    for (final road in project.roads) {
      if (road.type == 'wall' ||
          road.type == 'room' ||
          road.points.length < 2) {
        continue;
      }
      final path = Path();
      var started = false;
      for (final point in road.points) {
        final projected = projection.projectMap(
          transform.worldToCanvas(Offset(point.x, point.y)),
        );
        if (projected == null) continue;
        if (started) {
          path.lineTo(projected.screen.dx, projected.screen.dy);
        } else {
          path.moveTo(projected.screen.dx, projected.screen.dy);
          started = true;
        }
      }
      final first = road.points.first;
      final depth = projection.projectMap(
        transform.worldToCanvas(Offset(first.x, first.y)),
      );
      if (depth == null) continue;
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = _colorFromHex(road.color)
          ..strokeWidth = math.max(
            1,
            road.width * mapSize.height * projection.scaleAt(depth.depth),
          ),
      );
    }
  }

  void _paintTiles(Canvas canvas, MapProjection projection) {
    final transform = project.coordinateTransform(mapSize);
    final meshes = <String, _Mesh>{};
    for (final element in project.elements) {
      final assetId = element.assetId;
      if (element.kind != 'tile' || assetId == null) continue;
      final image = images[assetId];
      if (image == null) continue;
      final center = transform.worldToCanvas(Offset(element.x, element.y));
      final centerX = center.dx;
      final centerY = center.dy;
      final half = element.scale * _tileSourceSize / 2;
      final corners = [
        Offset(centerX - half, centerY - half),
        Offset(centerX + half, centerY - half),
        Offset(centerX + half, centerY + half),
        Offset(centerX - half, centerY + half),
      ];
      final screen = <Offset>[];
      for (final corner in corners) {
        final point = projection.projectMap(corner);
        if (point == null) break;
        screen.add(point.screen);
      }
      if (screen.length != 4) continue;
      meshes.putIfAbsent(assetId, _Mesh.new).addQuad(screen, const [
        Offset(0, 0),
        Offset(_tileSourceSize, 0),
        Offset(_tileSourceSize, _tileSourceSize),
        Offset(0, _tileSourceSize),
      ]);
    }
    for (final entry in meshes.entries) {
      final image = images[entry.key]!;
      canvas.drawVertices(
        entry.value.vertices,
        BlendMode.srcOver,
        Paint()
          ..shader = ui.ImageShader(
            image,
            ui.TileMode.clamp,
            ui.TileMode.clamp,
            Matrix4.identity().storage,
            filterQuality: ui.FilterQuality.none,
          ),
      );
    }
  }

  void _paintWalls(Canvas canvas, MapProjection projection) {
    final transform = project.coordinateTransform(mapSize);
    final wallHeight = gridSize * .9;
    final segments = <({Offset a, Offset b, double depth})>[];
    for (final road in project.roads) {
      if (road.type != 'wall' && road.type != 'room') continue;
      for (var index = 1; index < road.points.length; index++) {
        final from = road.points[index - 1];
        final to = road.points[index];
        final a = transform.worldToCanvas(Offset(from.x, from.y));
        final b = transform.worldToCanvas(Offset(to.x, to.y));
        final mid = projection.projectMap((a + b) / 2, height: wallHeight / 2);
        if (mid == null) continue;
        segments.add((a: a, b: b, depth: mid.depth));
      }
    }
    segments.sort((left, right) => right.depth.compareTo(left.depth));
    final face = Paint()..color = _wallFace;
    final cap = Paint()
      ..color = _wallCap
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final segment in segments) {
      final bottomA = projection.projectMap(segment.a);
      final bottomB = projection.projectMap(segment.b);
      final topA = projection.projectMap(segment.a, height: wallHeight);
      final topB = projection.projectMap(segment.b, height: wallHeight);
      if (bottomA == null || bottomB == null || topA == null || topB == null) {
        continue;
      }
      final wall = Path()
        ..moveTo(bottomA.screen.dx, bottomA.screen.dy)
        ..lineTo(bottomB.screen.dx, bottomB.screen.dy)
        ..lineTo(topB.screen.dx, topB.screen.dy)
        ..lineTo(topA.screen.dx, topA.screen.dy)
        ..close();
      canvas.drawPath(wall, face);
      canvas.drawLine(topA.screen, topB.screen, cap);
    }
  }

  void _paintProps(Canvas canvas, MapProjection projection) {
    final transform = project.coordinateTransform(mapSize);
    final props =
        <({MapEditorElement element, ui.Image image, ScreenPoint point})>[];
    for (final element in project.elements) {
      final assetId = element.assetId;
      if (element.kind != 'asset' || assetId == null) continue;
      final image = images[assetId];
      if (image == null) continue;
      final point = projection.projectMap(
        transform.worldToCanvas(Offset(element.x, element.y)),
      );
      if (point == null) continue;
      props.add((element: element, image: image, point: point));
    }
    props.sort((a, b) => b.point.depth.compareTo(a.point.depth));
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: .38)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    final sprite = Paint()..filterQuality = FilterQuality.none;
    for (final prop in props) {
      final scale = projection.scaleAt(prop.point.depth);
      final diameter = prop.element.scale * _tileSourceSize * scale;
      final base = prop.point.screen;
      canvas.drawOval(
        Rect.fromCenter(
          center: base.translate(diameter * .04, -diameter * .03),
          width: diameter * .62,
          height: diameter * .26,
        ),
        shadow,
      );
      canvas.drawImageRect(
        prop.image,
        Rect.fromLTWH(
          0,
          0,
          prop.image.width.toDouble(),
          prop.image.height.toDouble(),
        ),
        Rect.fromLTWH(
          base.dx - diameter / 2,
          base.dy - diameter,
          diameter,
          diameter,
        ),
        sprite,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _Scene3DPainter oldDelegate) => true;
}

Color _colorFromHex(String hex) {
  final value = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
  return value == null ? const Color(0xFF716B57) : Color(0xFF000000 | value);
}
