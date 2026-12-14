import 'dart:convert';

import 'package:flutter/services.dart';

class MapBuiltinAssetDefinition {
  const MapBuiltinAssetDefinition({
    required this.id,
    required this.name,
    required this.path,
    required this.category,
    required this.style,
    required this.defaultScale,
    required this.tags,
    required this.license,
    required this.source,
    required this.author,
    required this.available,
  });

  final String id;
  final String name;
  final String? path;
  final String category;
  final String style;
  final double defaultScale;
  final List<String> tags;
  final String license;
  final String source;
  final String author;
  final bool available;

  factory MapBuiltinAssetDefinition.fromJson(Map<String, dynamic> json) =>
      MapBuiltinAssetDefinition(
        id: json['id'] as String,
        name: json['name'] as String,
        path: json['path'] as String?,
        category: json['category'] as String,
        style: json['style'] as String,
        defaultScale: (json['defaultScale'] as num).toDouble(),
        tags: (json['tags'] as List).cast<String>(),
        license: json['license'] as String,
        source: json['source'] as String,
        author: json['author'] as String,
        available: json['available'] != false,
      );
}

Future<List<MapBuiltinAssetDefinition>> loadMapBuiltinAssetRegistry() async {
  final source = await rootBundle.loadString('assets/map_asset_registry.json');
  final document = Map<String, dynamic>.from(jsonDecode(source) as Map);
  if (document['version'] != 1 || document['assets'] is! List) {
    throw const FormatException('O catálogo de assets do mapa é inválido.');
  }
  final entries = (document['assets'] as List)
      .map(
        (item) => MapBuiltinAssetDefinition.fromJson(
          Map<String, dynamic>.from(item as Map),
        ),
      )
      .toList();
  final ids = entries.map((asset) => asset.id).toSet();
  if (ids.length != entries.length) {
    throw const FormatException('O catálogo contém IDs de asset duplicados.');
  }
  return entries.where((asset) => asset.available).toList();
}
