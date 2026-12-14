# Built-in map assets

O catálogo oficial do editor é `assets/map_asset_registry.json`. Ele registra IDs, caminhos, categoria, estilo, escala padrão, tags e licença; o Flutter e a API leem a mesma lista. Os itens marcados como indisponíveis são apenas referências legadas e não podem ser escolhidos em mapas novos.

## Props

Props recortados do pacote **Kenney Roguelike**, folha `roguelikeSheet_transparent.png`. Cada sprite tem 16 × 16 px, com margem de 1 px entre células. Os PNGs são recortes transparentes e renderizados sem suavização.

Licença: `LICENSE-KENNEY-ROGUELIKE.txt` (CC0 1.0; uso comercial permitido). A origem e licença por asset também constam no catálogo.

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

## Terrenos

Os tiles vêm do **Kenney RPG Pack**, sob CC0 1.0. Consulte `assets/map_tiles/LICENSE-KENNEY-RPG.txt`.

## Manutenção

Para adicionar um builtin, inclua o registro e o arquivo licenciado no bundle. O teste `map_asset_registry_test.dart` falha se um item disponível não tiver arquivo, licença ou fonte. A API lê o mesmo registro no startup; IDs históricos sem arquivo são preservados somente para mapas que já os referenciam e não aparecem na biblioteca.
