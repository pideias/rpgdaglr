import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_table_app/map_visuals.dart';

void main() {
  test('identifica água e árvores que soltam folhas', () {
    expect(isWaterAsset('builtin:rpgTile013.png'), isTrue);
    expect(isWaterAsset('builtin:rpgTile039.png'), isFalse);
    expect(
      leafColorFor('builtin:props/kenney_tree_green.png'),
      const Color(0xFF7DB84A),
    );
    expect(
      leafColorFor('builtin:props/kenney_tree_orange.png'),
      const Color(0xFFE08A2E),
    );
    expect(leafColorFor('builtin:props/modern_sofa.png'), isNull);
    expect(leafColorFor('https://example.com/tree.png'), isNull);
  });

  test('resolve o caminho dos assets embutidos', () {
    expect(
      builtinAssetPath('builtin:props/kenney_tree_teal.png'),
      'assets/map_props/kenney_tree_teal.png',
    );
    expect(
      builtinAssetPath('builtin:rpgTile039.png'),
      'assets/map_tiles/rpgTile039.png',
    );
    expect(isBuiltinAsset('builtin:rpgTile039.png'), isTrue);
    expect(isBuiltinAsset(null), isFalse);
  });

  testWidgets('respeita reduzir movimento nos efeitos de água e folhagem', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: const Column(
            children: [
              MapBuiltinVisual(
                assetId: 'builtin:rpgTile013.png',
                size: 48,
                tile: true,
              ),
              MapBuiltinVisual(
                assetId: 'builtin:props/kenney_tree_green.png',
                size: 48,
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
