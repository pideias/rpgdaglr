import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/map_asset_registry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'catálogo expõe somente assets licenciados e presentes no bundle',
    () async {
      final assets = await loadMapBuiltinAssetRegistry();

      expect(assets, isNotEmpty);
      expect(assets.map((asset) => asset.id).toSet().length, assets.length);
      for (final asset in assets) {
        expect(File(asset.path!).existsSync(), isTrue, reason: asset.id);
        expect(asset.license, isNotEmpty, reason: asset.id);
        expect(asset.source, isNotEmpty, reason: asset.id);
        expect(asset.author, isNotEmpty, reason: asset.id);
      }

      expect(assets.any((asset) => asset.id.contains('modern_')), isFalse);
      expect(assets.any((asset) => asset.license == 'Unverified'), isFalse);
    },
  );
}
