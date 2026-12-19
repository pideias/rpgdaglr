import 'dart:ui' show Offset, Size;

class MapEditorPoint {
  const MapEditorPoint(this.x, this.y);
  final double x;
  final double y;

  factory MapEditorPoint.fromJson(Map<String, dynamic> json) => MapEditorPoint(
    (json['x'] as num).toDouble(),
    (json['y'] as num).toDouble(),
  );

  Map<String, double> toJson() => {'x': x, 'y': y};
}

class MapEditorRoad {
  const MapEditorRoad({
    required this.id,
    required this.points,
    required this.width,
    required this.color,
    this.type = 'road',
  });
  final String id;
  final List<MapEditorPoint> points;
  final double width;
  final String color;
  final String type;

  factory MapEditorRoad.fromJson(Map<String, dynamic> json) => MapEditorRoad(
    id: json['id'] as String,
    points: (json['points'] as List? ?? const [])
        .map(
          (point) =>
              MapEditorPoint.fromJson(Map<String, dynamic>.from(point as Map)),
        )
        .toList(),
    width: (json['width'] as num?)?.toDouble() ?? .018,
    color: json['color'] as String? ?? '#716B57',
    type: (json['type'] as String?)?.isNotEmpty == true
        ? json['type'] as String
        : ((json['color'] as String? ?? '#716B57') == '#343434'
              ? 'wall'
              : 'road'),
  );

  Map<String, Object> toJson() => {
    'id': id,
    'points': points.map((point) => point.toJson()).toList(),
    'width': width,
    'color': color,
    'type': type,
  };
}

class MapEditorElement {
  const MapEditorElement({
    required this.id,
    required this.kind,
    required this.name,
    required this.x,
    required this.y,
    required this.scale,
    this.assetId,
    this.isOpen = false,
    this.isOn = false,
    this.rotation = 0,
  });

  final String id;
  final String kind;
  final String name;
  final String? assetId;
  final double x;
  final double y;
  final double scale;
  final bool isOpen;
  final bool isOn;
  final double rotation;

  MapEditorElement copyWith({
    String? name,
    double? x,
    double? y,
    double? scale,
    bool? isOpen,
    bool? isOn,
    double? rotation,
  }) => MapEditorElement(
    id: id,
    kind: kind,
    name: name ?? this.name,
    assetId: assetId,
    x: x ?? this.x,
    y: y ?? this.y,
    scale: scale ?? this.scale,
    isOpen: isOpen ?? this.isOpen,
    isOn: isOn ?? this.isOn,
    rotation: rotation ?? this.rotation,
  );

  factory MapEditorElement.fromJson(Map<String, dynamic> json) =>
      MapEditorElement(
        id: json['id'] as String,
        kind: json['kind'] as String,
        name: json['name'] as String? ?? '',
        assetId: json['assetId'] as String?,
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        scale: (json['scale'] as num?)?.toDouble() ?? 1,
        isOpen: json['isOpen'] == true,
        isOn: json['isOn'] == true,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind,
    'name': name,
    'assetId': assetId,
    'x': x,
    'y': y,
    'scale': scale,
    'isOpen': isOpen,
    'isOn': isOn,
    'rotation': rotation,
  };
}

class MapEditorProject {
  static const currentSchemaVersion = 1;
  static const defaultWorldWidth = 1000.0;
  static const defaultWorldHeight = 1000.0;
  static const maxElements = 500;
  static const maxRoads = 300;
  static const maxPointsPerRoad = 5000;

  const MapEditorProject({
    required this.id,
    required this.name,
    required this.elements,
    required this.roads,
    this.schemaVersion = currentSchemaVersion,
    this.worldWidth = defaultWorldWidth,
    this.worldHeight = defaultWorldHeight,
    this.backgroundAssetId,
    this.fogEnabled = false,
    this.fogOpacity = .82,
    this.visionRadius = .16,
  });

  final String id;
  final String name;
  final int schemaVersion;
  final double worldWidth;
  final double worldHeight;
  final String? backgroundAssetId;
  final List<MapEditorElement> elements;
  final List<MapEditorRoad> roads;
  final bool fogEnabled;
  final double fogOpacity;
  final double visionRadius;

  MapEditorCoordinateTransform coordinateTransform(Size canvasSize) =>
      MapEditorCoordinateTransform(
        worldWidth: worldWidth,
        worldHeight: worldHeight,
        canvasSize: canvasSize,
      );

  MapEditorProject copyWith({
    String? name,
    int? schemaVersion,
    double? worldWidth,
    double? worldHeight,
    String? backgroundAssetId,
    bool clearBackground = false,
    List<MapEditorElement>? elements,
    List<MapEditorRoad>? roads,
    bool? fogEnabled,
    double? fogOpacity,
    double? visionRadius,
  }) => MapEditorProject(
    id: id,
    name: name ?? this.name,
    schemaVersion: schemaVersion ?? this.schemaVersion,
    worldWidth: worldWidth ?? this.worldWidth,
    worldHeight: worldHeight ?? this.worldHeight,
    backgroundAssetId: clearBackground
        ? null
        : backgroundAssetId ?? this.backgroundAssetId,
    elements: elements ?? this.elements,
    roads: roads ?? this.roads,
    fogEnabled: fogEnabled ?? this.fogEnabled,
    fogOpacity: fogOpacity ?? this.fogOpacity,
    visionRadius: visionRadius ?? this.visionRadius,
  );

  factory MapEditorProject.fromJson(Map<String, dynamic> json) {
    final schemaVersion = (json['schemaVersion'] as num?)?.toInt() ?? 0;
    if (schemaVersion < 0) {
      throw const FormatException('A versão do formato do mapa é inválida.');
    }
    if (schemaVersion > currentSchemaVersion) {
      throw FormatException(
        'Este mapa usa o formato $schemaVersion, mas esta versão do HomeDice '
        'suporta até o formato $currentSchemaVersion. O arquivo original foi mantido.',
      );
    }
    final worldWidth = (json['worldWidth'] as num?)?.toDouble();
    final worldHeight = (json['worldHeight'] as num?)?.toDouble();
    final hasWorldCoordinates =
        worldWidth != null &&
        worldWidth.isFinite &&
        worldWidth > 0 &&
        worldHeight != null &&
        worldHeight.isFinite &&
        worldHeight > 0;
    if (schemaVersion > 0 && !hasWorldCoordinates) {
      throw const FormatException(
        'O mapa está incompleto: faltam dimensões válidas do mundo.',
      );
    }
    final width = hasWorldCoordinates ? worldWidth : defaultWorldWidth;
    final height = hasWorldCoordinates ? worldHeight : defaultWorldHeight;
    final elements = (json['elements'] as List? ?? const []).map((element) {
      final values = Map<String, dynamic>.from(element as Map);
      if (!hasWorldCoordinates) {
        values['x'] = ((values['x'] as num).toDouble() * width)
            .clamp(0, width)
            .toDouble();
        values['y'] = ((values['y'] as num).toDouble() * height)
            .clamp(0, height)
            .toDouble();
      }
      return MapEditorElement.fromJson(values);
    }).toList();
    final roads = (json['roads'] as List? ?? const []).map((road) {
      final values = Map<String, dynamic>.from(road as Map);
      if (!hasWorldCoordinates) {
        values['points'] = (values['points'] as List? ?? const []).map((point) {
          final coordinates = Map<String, dynamic>.from(point as Map);
          coordinates['x'] = ((coordinates['x'] as num).toDouble() * width)
              .clamp(0, width)
              .toDouble();
          coordinates['y'] = ((coordinates['y'] as num).toDouble() * height)
              .clamp(0, height)
              .toDouble();
          return coordinates;
        }).toList();
      }
      return MapEditorRoad.fromJson(values);
    }).toList();

    return MapEditorProject(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Mapa sem título',
      schemaVersion: currentSchemaVersion,
      worldWidth: width,
      worldHeight: height,
      backgroundAssetId: json['backgroundAssetId'] as String?,
      elements: elements,
      roads: roads,
      fogEnabled: json['fogEnabled'] == true,
      fogOpacity: (json['fogOpacity'] as num?)?.toDouble() ?? .82,
      visionRadius: (json['visionRadius'] as num?)?.toDouble() ?? .16,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'schemaVersion': currentSchemaVersion,
    'worldWidth': worldWidth,
    'worldHeight': worldHeight,
    'backgroundAssetId': backgroundAssetId,
    'elements': elements.map((element) => element.toJson()).toList(),
    'roads': roads.map((road) => road.toJson()).toList(),
    'fogEnabled': fogEnabled,
    'fogOpacity': fogOpacity,
    'visionRadius': visionRadius,
  };
}

class MapEditorCoordinateTransform {
  const MapEditorCoordinateTransform({
    required this.worldWidth,
    required this.worldHeight,
    required this.canvasSize,
  });

  final double worldWidth;
  final double worldHeight;
  final Size canvasSize;

  Offset canvasToWorld(Offset point) => Offset(
    canvasSize.width == 0
        ? 0
        : (point.dx / canvasSize.width * worldWidth)
              .clamp(0, worldWidth)
              .toDouble(),
    canvasSize.height == 0
        ? 0
        : (point.dy / canvasSize.height * worldHeight)
              .clamp(0, worldHeight)
              .toDouble(),
  );

  Offset worldToCanvas(Offset point) => Offset(
    worldWidth == 0 ? 0 : point.dx / worldWidth * canvasSize.width,
    worldHeight == 0 ? 0 : point.dy / worldHeight * canvasSize.height,
  );
}

class MapEditorAsset {
  const MapEditorAsset({
    required this.id,
    required this.name,
    required this.extension,
    required this.sizeBytes,
  });
  final String id;
  final String name;
  final String extension;
  final int sizeBytes;

  factory MapEditorAsset.fromJson(Map<String, dynamic> json) => MapEditorAsset(
    id: json['id'] as String,
    name: json['name'] as String? ?? 'Asset do mapa',
    extension: json['extension'] as String? ?? '.png',
    sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
  );
}

class MapScenario {
  const MapScenario({
    required this.id,
    required this.name,
    required this.assetId,
    required this.gridCellSize,
    required this.sizeBytes,
  });

  final String id;
  final String name;
  final String assetId;
  final int gridCellSize;
  final int sizeBytes;

  factory MapScenario.fromJson(Map<String, dynamic> json) => MapScenario(
    id: json['id'] as String,
    name: json['name'] as String,
    assetId: json['assetId'] as String,
    gridCellSize: (json['gridCellSize'] as num).toInt(),
    sizeBytes: (json['sizeBytes'] as num).toInt(),
  );
}

class MapScenarioLibrary {
  const MapScenarioLibrary({
    required this.scenarios,
    required this.activeScenarioId,
    this.playerScenarioIds = const {},
  });

  final List<MapScenario> scenarios;
  final String? activeScenarioId;
  final Map<String, String> playerScenarioIds;

  MapScenario? get activeScenario {
    for (final scenario in scenarios) {
      if (scenario.id == activeScenarioId) return scenario;
    }
    return null;
  }

  factory MapScenarioLibrary.fromJson(Map<String, dynamic> json) =>
      MapScenarioLibrary(
        scenarios: (json['scenarios'] as List? ?? const [])
            .map(
              (item) =>
                  MapScenario.fromJson(Map<String, dynamic>.from(item as Map)),
            )
            .toList(),
        activeScenarioId: json['activeScenarioId'] as String?,
        playerScenarioIds:
            (json['playerScenarioIds'] as Map<String, dynamic>? ?? const {})
                .map((key, value) => MapEntry(key, value as String)),
      );
}
