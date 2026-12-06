# Built-in map props

Props recortados do pacote **Kenney Roguelike/RPG** (CC0), arquivo `roguelikeSheet_transparent.png`.
Cada sprite tem 16 x 16 px, com margem de 1 px entre células na folha. Os PNGs aqui são recortes de 16 x 16 px com fundo transparente, renderizados sem suavização para manter o estilo pixel art.

Licença: `LICENSE-KENNEY-ROGUELIKE.txt` (CC0, uso livre inclusive comercial).

| Arquivo | Célula da folha (coluna, linha) |
| --- | --- |
| `kenney_tree_green.png` | 13, 9 |
| `kenney_tree_orange.png` | 14, 9 |
| `kenney_tree_teal.png` | 15, 9 |
| `kenney_pine_green.png` | 16, 9 |
| `kenney_pine_orange.png` | 17, 9 |
| `kenney_pine_teal.png` | 18, 9 |
| `kenney_bush_green.png` | 21, 9 |
| `kenney_bush_orange.png` | 20, 9 |
| `kenney_hedge_green.png` | 19, 10 |
| `kenney_campfire.png` | 13, 0 |
| `kenney_cauldron.png` | 12, 0 |
| `kenney_table_wood.png` | 16, 0 |
| `kenney_chest_green.png` | 17, 6 |
| `kenney_barrel.png` | 19, 3 |
| `kenney_tombstone.png` | 51, 10 |
| `kenney_tombstone_cross.png` | 53, 10 |
| `kenney_rocks.png` | 44, 10 |
| `kenney_coins.png` | 45, 10 |

Para adicionar um prop: recorte a célula com 16 x 16 px, registre em `_propBrushes` no editor (`map_editor_screen.dart`), em `_defaultPropScale` se precisar de outra escala, e em `BuiltInMapAssetIds` na API.
