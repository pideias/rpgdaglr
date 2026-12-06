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
  const MapEditorRoad({required this.id, required this.points, required this.width, required this.color});
  final String id;
  final List<MapEditorPoint> points;
  final double width;
  final String color;

  factory MapEditorRoad.fromJson(Map<String, dynamic> json) => MapEditorRoad(
        id: json['id'] as String,
        points: (json['points'] as List? ?? const [])
            .map((point) => MapEditorPoint.fromJson(Map<String, dynamic>.from(point as Map)))
            .toList(),
        width: (json['width'] as num?)?.toDouble() ?? .018,
        color: json['color'] as String? ?? '#716B57',
      );

  Map<String, Object> toJson() => {
        'id': id,
        'points': points.map((point) => point.toJson()).toList(),
        'width': width,
        'color': color,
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

  MapEditorElement copyWith({String? name, double? x, double? y, double? scale, bool? isOpen, bool? isOn, double? rotation}) => MapEditorElement(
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

  factory MapEditorElement.fromJson(Map<String, dynamic> json) => MapEditorElement(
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
  const MapEditorProject({
    required this.id,
    required this.name,
    required this.elements,
    required this.roads,
    this.backgroundAssetId,
    this.fogEnabled = false,
    this.fogOpacity = .82,
    this.visionRadius = .16,
  });

  final String id;
  final String name;
  final String? backgroundAssetId;
  final List<MapEditorElement> elements;
  final List<MapEditorRoad> roads;
  final bool fogEnabled;
  final double fogOpacity;
  final double visionRadius;

  MapEditorProject copyWith({
    String? name,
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
        backgroundAssetId: clearBackground ? null : backgroundAssetId ?? this.backgroundAssetId,
        elements: elements ?? this.elements,
        roads: roads ?? this.roads,
        fogEnabled: fogEnabled ?? this.fogEnabled,
        fogOpacity: fogOpacity ?? this.fogOpacity,
        visionRadius: visionRadius ?? this.visionRadius,
      );

  factory MapEditorProject.fromJson(Map<String, dynamic> json) => MapEditorProject(
        id: json['id'] as String,
        name: json['name'] as String? ?? 'Mapa sem título',
        backgroundAssetId: json['backgroundAssetId'] as String?,
        elements: (json['elements'] as List? ?? const [])
            .map((element) => MapEditorElement.fromJson(Map<String, dynamic>.from(element as Map)))
            .toList(),
        roads: (json['roads'] as List? ?? const [])
            .map((road) => MapEditorRoad.fromJson(Map<String, dynamic>.from(road as Map)))
            .toList(),
        fogEnabled: json['fogEnabled'] == true,
        fogOpacity: (json['fogOpacity'] as num?)?.toDouble() ?? .82,
        visionRadius: (json['visionRadius'] as num?)?.toDouble() ?? .16,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'backgroundAssetId': backgroundAssetId,
        'elements': elements.map((element) => element.toJson()).toList(),
        'roads': roads.map((road) => road.toJson()).toList(),
        'fogEnabled': fogEnabled,
        'fogOpacity': fogOpacity,
        'visionRadius': visionRadius,
      };
}

class MapEditorAsset {
  const MapEditorAsset({required this.id, required this.name, required this.extension, required this.sizeBytes});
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
  });

  final List<MapScenario> scenarios;
  final String? activeScenarioId;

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
      );
}
